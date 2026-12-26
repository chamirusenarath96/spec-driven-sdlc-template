#!/usr/bin/env bash
# Repairs a failed `test` check on an agent's pull request, a limited number of
# times, and then asks a person. Used by auto-fix.yml. This script uses no AI;
# each attempt it starts does. Off until AUTO_FIX_ATTEMPTS is 1, 2 or 3.
# Guide: docs/AGENTS.md.
#
# The attempts are kept in one comment on the pull request. An attempt is
# counted before the agent starts, so an error can never lead to an extra one.
#
# Pure commands (stdin in, stdout out; covered by test-auto-fix.sh):
#   limit VALUE     the setting -> 0 to 3
#   decide          the facts -> {action: none|passed|ask|start, reason}
#   guard           GitHub's comparison of two commits -> what weakens the tests
#
# Commands that call GitHub:
#   run ID          a run of CI or of the Fix Agent ended: decide and act
#   failure ID      the end of the log of a failed check, for the Fix Agent
#
# Environment: GH_TOKEN, GITHUB_REPOSITORY, DEFAULT_BRANCH, AUTO_FIX_ATTEMPTS.
set -euo pipefail
shopt -s inherit_errexit   # an error inside $( ) stops the script too

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO=${GITHUB_REPOSITORY:-}
export MARK="<!-- auto-fix -->"

cmd_limit() {
  case ${1:-} in
    1 | 2 | 3) echo "$1" ;;
    "" | 0) echo 0 ;;
    *) echo "AUTO_FIX_ATTEMPTS must be 0, 1, 2 or 3, not \"${1//[^[:print:]]/?}\": automatic fixing is off." >&2; echo 0 ;;
  esac
}

cmd_decide() {
  jq -c '
    def act($a; $r): {action: $a, reason: $r};
    (.state.attempts | last) as $last
    | if .limit == 0 then act("none"; "off")
      elif .pr.state != "open" or .pr.fork or (.pr.bot | not) or .pr.author == "dependabot[bot]"
        or (.pr.labels | index("agent-generated") | not) then act("none"; "pr")
      # A run of the Fix Agent counts only for the attempt that started it. The
      # clocks of GitHub and the runner may differ a little.
      elif .kind == "agent" and ($last == null or (.run_at | fromdate) < ($last.at | fromdate) - 60) then act("none"; "old")
      elif .kind == "check" and .sha != .pr.head then act("none"; "old")
      elif .state.asked then act("none"; "asked")
      elif (.guard // []) != [] then act("ask"; "guard")
      elif .kind == "agent" then (if $last.sha == .pr.head then act("ask"; "nothing") else act("none"; "pushed") end)
      elif .conclusion == "success" and $last != null then act("passed"; "")
      elif .conclusion | IN("failure", "cancelled", "timed_out") | not then act("none"; "result")
      elif $last.sha == .pr.head then act("none"; "running")
      elif .conclusion != "failure" then act("ask"; .conclusion)
      elif .step == "" then act("ask"; "unknown")
      elif .step == "install" then act("ask"; "install")
      elif .main_fails then act("ask"; "main")
      elif (.state.attempts | length) >= .limit then act("ask"; "limit")
      else act("start"; "") end'
}

# Reads the changed lines, not the agent's explanation of them.
cmd_guard() {
  jq -c '
    # For code: it is shown between backticks, where nothing pings or is HTML.
    def code: gsub("[`\\p{Cc}]"; " ") | gsub("^\\s+|\\s+$"; "") | .[0:120];
    def quiet: code | gsub("[<>|]"; " ") | gsub("@(?<n>[A-Za-z0-9])"; "@\u2060" + .n);
    def runs: test("[.](test|spec)[.][cm]?[jt]sx?$");
    def kind: [capture("[.](?<k>test|spec)[.][cm]?[jt]sx?$").k][0];
    def in_tests: test("(^|/)(tests?|__tests__)/");
    def is_test: runs or in_tests;
    def lines($sign): [(.patch // "") | split("\n")[] | select(startswith($sign)) | .[1:]];
    def one_test: test("(^|[^.\\w])(it|test)([.](each|for|concurrent|sequential|only|skip|skipIf|runIf|todo|fixme|fails|fail))*\\s*[(`]");
    def switched_off: test("(^|[^.\\w])(it|test|describe|suite)([.]\\w+)*[.](skip|skipIf|runIf|only|todo|fixme|fails|fail)\\b")
      or test("(^|[^.\\w])(xit|xtest|xdescribe|fit|ftest|fdescribe)\\s*[(.]")
      or test("\\b(skip|only|todo|fails)\\s*:\\s*(true|[\"\u0027])");
    def rule_off: test("eslint-disable|@ts-(ignore|nocheck|expect-error)|biome-ignore|oxlint-disable");
    def rules_file: test("(^|/)(package[.]json|tsconfig[^/]*[.]json|biome[.]jsonc?|[.]eslint[^/]*|(eslint|vitest|vite|jest|playwright)[.]config[.][^/]+)$");
    if .status != "ahead" and .status != "identical" then ["The history of the branch was rewritten, so the change could not be checked"]
    else (.files // []) as $files
      | [ (if ($files | length) >= 300 then "Too many files changed, so they could not be checked" else empty end),
          ($files[] | (.filename | quiet) as $name | (.previous_filename // .filename) as $old
            | (if .status == "removed" then (if (.filename | is_test) then "\($name): the test file was deleted" else empty end)
               elif .status == "renamed" and (($old | in_tests) and (.filename | in_tests | not) or ($old | kind) != (.filename | kind) and ($old | runs))
                 then "\($old | quiet): the test file was moved to \($name), where it may not run"
               else empty end),
              (if (.filename | rules_file) then "\($name): the rules of the checks were changed" else empty end),
              (if .patch == null and (.status == "modified" or .status == "added") and (.filename | test("[.][cm]?[jt]sx?$"))
                 then "\($name): the change is too large and could not be checked" else empty end),
              (if .filename | startswith("specs/") then empty else
                 (lines("-") | map(gsub("^\\s+|\\s+$"; ""))) as $before
                 | lines("+")[] | gsub("^\\s+|\\s+$"; "") | . as $line
                 | select((rule_off or switched_off) and ($before | index($line) | not))
                 | "\($name): `\(code)`" end)),
          ([$files[] | select((.previous_filename // .filename) | is_test) | lines("-")[] | select(one_test)] | length) as $gone
          | ([$files[] | select(.filename | is_test) | lines("+")[] | select(one_test)] | length) as $new
          | if $gone > $new then "The change removes \($gone) test\(if $gone == 1 then "" else "s" end) and adds \($new)" else empty end ]
    end'
}

# ---------------------------------------------------------------- GitHub ----

test_job() { gh api "repos/$REPO/actions/runs/$1/jobs?per_page=100" --jq '[.jobs[] | select(.name == "test") | {id, conclusion}][0] // empty'; }

# app-checks.sh names the step that failed in the title of an error.
failed_step() {
  gh api "repos/$REPO/check-runs/$1/annotations?per_page=100" \
    --jq '[.[].title // "" | capture("^(?<s>install|lint|typecheck|test|build) failed$").s][0] // ""'
}

main_fails() {  # true only if the newest finished check of the default branch failed
  local id job
  id=$(gh api "repos/$REPO/actions/workflows/ci.yml/runs?branch=${DEFAULT_BRANCH:-main}&event=push&status=completed&per_page=1" --jq '.workflow_runs[0].id // empty')
  [[ -n $id ]] || { echo false; return; }
  job=$(test_job "$id")
  jq -n --argjson j "${job:-null}" '$j.conclusion == "failure"'
}

approver() {  # who approved the item this pull request builds, or nothing
  local item
  item=$(jq -c '[.]' <<<"$pull" | bash "$HERE/roadmap.sh" normalize-prs | jq -r '.[0].build[0] // empty')
  [[ -z $item ]] || bash "$HERE/roadmap.sh" approver "$item"
}

load_state() {  # -> $state, $comment (its id, or nothing)
  local found
  found=$(gh api --paginate "repos/$REPO/issues/$number/comments?per_page=100" --jq '.[] | select(.user.login == "github-actions[bot]"
    and (.body // "" | startswith($ENV.MARK) and (contains("<!-- gh-aw") | not))) | {id, body} | @json' | tail -n1)
  comment="" state='{"attempts":[],"asked":false,"passed":false}'
  [[ -n $found ]] || return 0
  comment=$(jq -r .id <<<"$found")
  state=$(jq -ce '.body | capture("<!-- auto-fix-data (?<d>[^\n]*) -->").d | fromjson | select(.attempts | type == "array")' <<<"$found") || {
    echo "The comment with the number of attempts can't be read, so nothing is started. Delete it to start again: #$number." >&2; return 1; }
}

render() {  # [QUESTION] -> the comment
  jq -r --arg q "${1:-}" '
    (.attempts | length) as $n
    | "\($ENV.MARK)\n### Automatic fixes\n\n"
      + (if $n == 0 then "" else "| Attempt | Failed step | Commit | Result |\n|---|---|---|---|\n"
          + ([.attempts | to_entries[] | .key as $i | .value
              | "| \($i + 1) of \(.of) | \(.step) | \(.sha[0:7]) | \(.result // "running") |\n"] | join("")) + "\n" end)
      + (if $q != "" then $q
         elif .passed then "✅ The check passed after \($n) attempt\(if $n == 1 then "" else "s" end). Please review the change as usual."
         else "The Fix Agent works on it. You don'"'"'t need to do anything." end)
      + "\n\n<!-- auto-fix-data \(tojson) -->"' <<<"$state"
}

save() {
  if [[ -n $comment ]]; then render | jq -Rs '{body: .}' | gh api -X PATCH "repos/$REPO/issues/comments/$comment" --input - >/dev/null
  else comment=$(render | jq -Rs '{body: .}' | gh api -X POST "repos/$REPO/issues/$number/comments" --input - --jq .id); fi
}

result() { state=$(jq -c --arg r "$1" 'if .attempts == [] then . else .attempts[-1].result = $r end' <<<"$state"); }

ask() {  # TEXT [DETAILS]: once per pull request
  local who old=$comment new
  who=$(approver)
  state=$(jq -c '.asked = true' <<<"$state")
  # GitHub tells nobody about a changed comment, so this is a new one.
  new=$(render "**This needs a person${who:+, @$who}.** $1${2:+$'\n\n'$2}" | jq -Rs '{body: .}' |
    gh api -X POST "repos/$REPO/issues/$number/comments" --input - --jq '{id, html_url}')
  comment=$(jq -r .id <<<"$new")
  { echo "asked=true"; echo "number=$number"; echo "who=$who"; echo "url=$(jq -r .html_url <<<"$new")"; echo "summary=${1//\`/}"; } >>"${GITHUB_OUTPUT:-/dev/stdout}"
  [[ -z $old ]] || gh api -X DELETE "repos/$REPO/issues/comments/$old" >/dev/null
  echo "#$number: asked a person."
}

check_change() {  # what the last attempt changed -> $guard, and the status fix-guard
  local from text
  from=$(jq -r '.attempts[-1].sha' <<<"$state")
  guard=$(gh api "repos/$REPO/compare/$from...$head" | cmd_guard)
  text=$(jq -r 'if . == [] then "No test or rule was weakened." else join("; ") | gsub("`"; "") end | if length > 140 then .[0:137] + "..." else . end' <<<"$guard")
  jq -n --arg s "$(jq -r 'if . == [] then "success" else "failure" end' <<<"$guard")" --arg d "$text" \
    --arg u "${GITHUB_SERVER_URL:-https://github.com}/$REPO/actions/runs/${GITHUB_RUN_ID:-}" \
    '{state: $s, context: "fix-guard", description: $d, target_url: $u}' | gh api -X POST "repos/$REPO/statuses/$head" --input - >/dev/null
  jq -r '.[]' <<<"$guard"
  state=$(jq -c --argjson g "$guard" '.attempts[-1] |= (.guard = (if $g == [] then "ok" else "red" end) | .result = (if $g == [] then "pushed a fix" else "weakened the checks" end))' <<<"$state")
  save
}

start() {
  local who at
  who=$(approver)
  if [[ -z $who ]]; then
    ask "The step \`$step\` failed. No attempt was started: it must be on behalf of the person who approved the spec, and there is none who is an admin or maintainer now."
    return
  fi
  at=$(jq -nr 'now | todate')
  state=$(jq -c --arg s "$head" --arg step "$step" --arg at "$at" --argjson of "$limit" '.passed = false | .attempts += [{sha: $s, step: $step, at: $at, of: $of}]' <<<"$state")
  save
  # gh-aw checks the role of `actor`, and refuses if the branch has a newer
  # commit than pr_head_sha.
  if ! gh workflow run agent-fix.lock.yml --repo "$REPO" --ref "${DEFAULT_BRANCH:-main}" -f item_number="$number" -f run_id="$run_id" \
    -f aw_context="$(jq -nc --arg a "$who" --arg n "$number" --arg s "$head" '{trigger_label: "auto-fix", actor: $a, item_type: "pull_request", item_number: $n, pr_head_sha: $s}')"; then
    result "did not start"
    ask "The step \`$step\` failed, and the Fix Agent could not be started."
    return 1
  fi
  echo "#$number: attempt $(jq '.attempts | length' <<<"$state") of $limit started for $who."
}

cmd_run() {
  local run_id=$1 limit run kind owner number="" pull head job step="" conclusion="" fails=false guard=null state comment decision last
  [[ $run_id =~ ^[0-9]+$ ]] || { echo "Not a run: $run_id" >&2; return 1; }
  limit=$(cmd_limit "${AUTO_FIX_ATTEMPTS:-}")
  ((limit > 0)) || { echo "Automatic fixing is off."; return; }
  if grep -qE '^ +staged: *true' "${FIX_AGENT_FILE:-$HERE/../workflows/agent-fix.md}"; then
    echo "The Fix Agent is still in preview (staged: true in agent-fix.md) and can't push, so nothing is started."; return
  fi

  run=$(gh api "repos/$REPO/actions/runs/$run_id")
  case $(jq -r '"\(.path | split("@")[0] | split("/") | last) \(.event)"' <<<"$run") in
    "ci.yml pull_request")
      kind=check owner=${REPO%%/*}
      number=$(gh api -X GET "repos/$REPO/pulls?state=open&per_page=100&head=$(jq -rn --arg h "$owner:$(jq -r .head_branch <<<"$run")" '$h | @uri | gsub("%3A"; ":")')" \
        --jq "[.[] | select(.head.sha == \"$(jq -r .head_sha <<<"$run")\")][0].number // empty") ;;
    "agent-fix.lock.yml workflow_dispatch")
      kind=agent
      number=$(jq -r '.display_title | capture("^Fix Agent for #(?<n>[0-9]+)$").n // empty' <<<"$run") ;;
  esac
  [[ -n $number ]] || { echo "Not about the newest commit of an open pull request: nothing to do."; return; }

  pull=$(gh api "repos/$REPO/pulls/$number")
  head=$(jq -r .head.sha <<<"$pull")
  facts() {
    jq -nc --argjson limit "$limit" --arg kind "$kind" --arg c "$conclusion" --arg step "$step" --argjson run "$run" --argjson pull "$pull" \
      --argjson fails "$fails" --argjson guard "$guard" --argjson state "$state" '
      {limit: $limit, kind: $kind, conclusion: $c, step: $step, sha: $run.head_sha, run_at: $run.created_at, main_fails: $fails, guard: $guard, state: $state,
       pr: ($pull | {state, head: .head.sha, author: .user.login, bot: (.user.type == "Bot"), labels: [.labels[].name], fork: (.head.repo.full_name != .base.repo.full_name)})}'
  }
  # Is this pull request ours at all? Asked before anything else is read.
  state='{"attempts":[],"asked":false}'
  if [[ $(facts | cmd_decide | jq -r .reason) == pr ]]; then echo "#$number is not an open pull request of an agent: nothing to do."; return; fi
  load_state

  if [[ $kind == check ]]; then
    job=$(test_job "$run_id")
    conclusion=$(jq -rn --argjson j "${job:-null}" '$j.conclusion // "skipped"')
    if [[ $conclusion == failure ]]; then
      step=$(failed_step "$(jq -r .id <<<"$job")")
      fails=$(main_fails)
    fi
  fi
  last=$(jq -r '.attempts[-1] // {} | if .guard then "" else .sha // "" end' <<<"$state")
  if [[ -n $last && $last != "$head" && $(jq -r .asked <<<"$state") != true ]]; then check_change; fi

  decision=$(facts | cmd_decide)
  echo "#$number: $(jq -r '"\(.action) \(.reason)"' <<<"$decision")"
  case $(jq -r .action <<<"$decision") in
    start) start ;;
    passed) if [[ $(jq -r .passed <<<"$state") != true ]]; then state=$(jq -c '.passed = true' <<<"$state"); save; fi ;;
    ask)
      case $(jq -r .reason <<<"$decision") in
        guard) ask "The automatic fix weakened the checks, so a green check proves nothing here. Undo these changes, or accept them in your review." "$(jq -r '.[:20][] | "- " + .' <<<"$guard")" ;;
        nothing) result "no new commit"; ask "The Fix Agent ended with no new commit. Its run says why: $(jq -r .html_url <<<"$run")" ;;
        limit) ask "The step \`$step\` fails, and all automatic attempts are used." ;;
        install) ask "The packages could not be installed, which the Fix Agent can't repair. The lock file may be out of date." ;;
        main) ask "The step \`$step\` failed, but the same check also fails on \`${DEFAULT_BRANCH:-main}\`. Repair that first." ;;
        unknown) ask "The check failed before or outside its steps. Read its log: $(jq -r .html_url <<<"$run")" ;;
        *) ask "The check was cancelled or ran out of time: $(jq -r .html_url <<<"$run")" ;;
      esac ;;
  esac
}

cmd_failure() {
  local job log
  [[ $1 =~ ^[0-9]+$ ]] || { echo "Not a run: $1" >&2; return 1; }
  job=$(test_job "$1")
  [[ -n $job ]] || { echo "Run $1 has no job called test." >&2; return 1; }
  job=$(jq -r .id <<<"$job")
  log=$(mktemp)
  gh api "repos/$REPO/actions/jobs/$job/logs" >"$log"
  echo "Failed step: $(failed_step "$job")"
  echo "The end of the log of the check:"
  echo
  # Up to the error that ended the step: what follows is only cleaning up.
  awk '{ line[NR] = $0 } /##\[error\]Process completed/ { last = NR } END { for (i = 1; i <= (last ? last : NR); i++) print line[i] }' "$log" |
    sed -E $'s/^\xEF\xBB\xBF//; s/^[0-9T:.-]+Z //; s/\x1B\\[[0-9;]*[A-Za-z]//g' | tr -d '\000-\010\013-\037' | cut -c1-300 | tail -n 200 | tail -c 40000
  rm -f "$log"
}

"cmd_${1:?limit, decide, guard, run or failure}" "${@:2}"
