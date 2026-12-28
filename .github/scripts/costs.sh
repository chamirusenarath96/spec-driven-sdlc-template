#!/usr/bin/env bash
# What the agents cost, per roadmap item and per month.
#
# Used by cost-report.yml. Plain bash + jq + gh, no agent and no AI credits.
# See docs/COSTS.md. Nothing is stored: every report is worked out from the runs
# and their logs, so making a report again repairs what was missed.
#
# Amounts are whole hundredths of a credit, so that parts add up exactly.
# null means "unknown" and is never shown or counted as 0.
#
# Pure commands (stdin in, stdout out; covered by test-costs.sh):
#   parse               log of the last job -> {agent, scan}
#   started-by          log of the first job -> number of the issue or PR
#   allowed PRIVATE SETTING   may costs be posted? (exit code)
#   comment ROWS        cost comment (or nothing) -> the comment with these rows
#   month-range MONTH   first moment of the month and of the next one
#   summary MONTH       {rows, items} -> the numbers of one month
#   section             those numbers -> text
#   report MONTH TEXT   report (or nothing) -> the report with this month
#
# Commands that call GitHub:
#   run ID              add a finished run to the cost comment of its item
#   month [MONTH]       write the monthly report and repair the cost comments
#
# Environment: GH_TOKEN, GITHUB_REPOSITORY, DEFAULT_BRANCH, COST_REPORT.
set -euo pipefail
shopt -s inherit_errexit   # an error inside $( ) stops the script too

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO=${GITHUB_REPOSITORY:-}
export RUNS_URL="${GITHUB_SERVER_URL:-https://github.com}/$REPO/actions/runs"
export COMMENT_MARK="<!-- agent-costs -->" REPORT_MARK="<!-- agent-cost-report -->"
export STATUSES="idea ready-for-spec spec-being-written spec-pr-raised spec-approved being-built build-pr-raised on-hold"

# ---------------------------------------------------------------- pure jq ---

JQ_LIB='
def digits: tostring | if length < 2 then "0" + . else . end;
def amount: if . == null then "unknown" else "\(. / 100 | floor).\(. % 100 | digits)" end;
def dollars: "$\((. / 100 | round) | amount)";
def total: if .a == null or .s == null then null else .a + .s end;
# What is known of a run. The rest is named, not guessed.
def known: (.a // 0) + (.s // 0);
def unknown_runs: map(select(total == null)) | length;
def plus_unknown: if . == 0 then "" else ", plus \(.) run\(if . == 1 then "" else "s" end) with an unknown cost" end;
# A title may not ping anyone, break a table or hide text.
def quiet: gsub("[|<>`\\[\\]\\r\\n]"; " ") | gsub("@(?<n>[A-Za-z0-9])"; "@\u2060" + .n);
'

# The step settings of a job, printed by GitHub as "TIME   NAME: value". Only
# whole lines of that shape count. Every value seen must be the same: text that
# imitates a line can at worst make a cost unknown, never change it.
JQ_ENV='
def values($names): [split("\n")[] | capture("^[0-9T:.-]+Z   (?<n>[A-Z0-9_]+): ?(?<v>[^\r]*)\r?$")
  | select(.n | IN($names[])) | .v];
'

cmd_parse() {
  jq -Rsc "$JQ_ENV"'
    def credits($n): values([$n]) | map(select(test("^([0-9]{1,6}([.][0-9]+)?)?$"))) | unique
      | if length == 1 and .[0] != "" then .[0] | tonumber * 100 | round else null end;
    {agent: credits("GH_AW_AIC"), scan: credits("GH_AW_THREAT_DETECTION_AIC")}'
}

# gh-aw names a setting after its expression. These hold github.event.issue.number
# and github.event.pull_request.number in every agent. test-costs.sh checks that.
cmd_started_by() {
  jq -Rsr "$JQ_ENV"'
    values(["GH_AW_EXPR_7C248226", "GH_AW_EXPR_76DF9333", "GH_AW_GITHUB_EVENT_INPUTS_ITEM_NUMBER"])
    | map(select(test("^[1-9][0-9]{0,8}$"))) | unique | if length == 1 then .[0] else empty end'
}

cmd_allowed() {
  local setting=${2,,}
  if [[ $1 == true ]]; then
    [[ $setting != off ]] || { echo "COST_REPORT is off: nothing is reported."; return 1; }
  else
    [[ $setting == on ]] || { echo "This repo is public, so costs are not posted. To allow it: gh variable set COST_REPORT --body on"; return 1; }
  fi
}

cmd_comment() {
  jq -Rsrj --argjson new "$1" "$JQ_LIB"'
    ([capture("<!-- agent-costs-data (?<d>\\[[^\n]*\\]) -->").d | fromjson][0] // []) as $old
    | [$old[], ($new[] | {run, attempt, at, agent, a, s})]
    # One row per attempt. A known cost wins over one whose log has expired.
    | group_by([.run, .attempt]) | map((map(select(total != null)) | last) // last) | sort_by(.at, .run, .attempt) as $rows
    | ($rows | map(known) | add // 0) as $sum
    | "\($ENV.COMMENT_MARK)\n### What the agents cost\n\n| Date | Agent | Agent credits | Safety scan | Total |\n|---|---|---|---|---|\n"
      + ([$rows[] | "| [\(.at[0:10])](\($ENV.RUNS_URL)/\(.run)/attempts/\(.attempt)) | \(.agent) | \(.a | amount) | \(.s | amount) | \(total | amount) |\n"] | join(""))
      + "\n**Total: \($sum | amount) credits (\($sum | dollars) at list price)**\($rows | unknown_runs | plus_unknown).\n"
      + "A Copilot plan may already include these credits.\n\n<!-- agent-costs-data \($rows | tojson) -->"'
}

cmd_month_range() {
  jq -nre --arg m "${1:-}" --arg now "${NOW:-}" '
    def next: (.[0:4] | tonumber) as $y | (.[5:7] | tonumber) as $m
      | if $m == 12 then "\($y + 1)-01" else "\($y)-\($m + 1 | tostring | if length < 2 then "0" + . else . end)" end;
    (if $now == "" then now | todate else $now end)[0:7] as $this
    | (if $m != "" then $m
       elif $this[5:7] == "01" then "\(($this[0:4] | tonumber) - 1)-12"
       else ($this[5:7] | tonumber - 1 | tostring) as $p | "\($this[0:4])-\(if ($p | length) < 2 then "0" + $p else $p end)" end)
    | if test("^20[0-9]{2}-(0[1-9]|1[0-2])$") and . <= $this then "\(.)-01T00:00:00Z \(next)-01T00:00:00Z"
      else "Not a month up to now, like 2026-12: \(.)\n" | halt_error end'
}

cmd_summary() {
  local from to
  read -r from to < <(cmd_month_range "$1")
  jq -c --arg month "$1" --arg from "$from" --arg to "$to" "$JQ_LIB"'
    def in_month: . != null and . >= $from and . < $to;
    def split_by(f): group_by(f) | map({key: (.[0] | f), total: (map(known) | add), runs: length, unknown: unknown_runs});
    .items as $items | [.rows[] | select(.at | in_month)] as $rows
    | {month: $month, total: ($rows | map(known) | add // 0), runs: ($rows | length), unknown: ($rows | unknown_runs),
       agents: ($rows | split_by(.agent) | map(.agent = .key | del(.key)) | sort_by(-.total)),
       per_item: ($rows | split_by(.item) | map(.key as $n | .item = $n | .title = ([$items[] | select(.number == $n).title][0] // "") | del(.key))
         | sort_by(.item == null, -.total)),
       live: [$items[] | select(.state == "closed" and (.labels | index("live")) and (.closed_at | in_month)) | {number, title}],
       open: [$ENV.STATUSES | split(" ")[] as $s | {status: $s, count: ([$items[] | select(.state == "open" and (.labels | index($s)))] | length)} | select(.count > 0)]}'
}

cmd_section() {
  jq -r "$JQ_LIB"'
    def cell: "\(.total | amount)\(if .unknown > 0 then " + \(.unknown) unknown" else "" end) | \(.runs)";
    def name: if .number // .item then "#\(.number // .item) \(.title | quiet)" else "Not linked to an item" end;
    (if .runs == 0 then "No agent ran."
     else "**\(.total | amount) credits (\(.total | dollars) at list price)** in \(.runs) run\(if .runs == 1 then "" else "s" end)"
       + (if .unknown == 0 then "." else ", plus \(.unknown) run\(if .unknown == 1 then "" else "s" end) with an unknown cost." end)
       + "\n\n| Agent | Credits | Runs |\n|---|---|---|\n" + ([.agents[] | "| \(.agent) | \(cell) |\n"] | join(""))
       + "\n| Item | Credits | Runs |\n|---|---|---|\n" + ([.per_item[] | "| \(name) | \(cell) |\n"] | join("")) end)
    + "\n\n" + (if .live == [] then "Went live: nothing." else "Went live:\n" + ([.live[] | "\n- \(name)"] | join("")) end)
    + "\n\nOpen when this was written: " + (if .open == [] then "nothing." else ([.open[] | "\(.count) `\(.status)`"] | join(", ")) + "." end)'
}

cmd_report() {
  jq -Rsrj --arg month "$1" --arg text "$2" '
    ([scan("(?s)<!-- month (20[0-9]{2}-[0-9]{2}) -->\n(.*?)\n<!-- end -->")
      | {key: .[0], value: .[1]}] | from_entries) + {($month): "## \($month)\n\n\($text)"}
    | to_entries | sort_by(.key) | reverse
    # GitHub allows 65,536 characters in an issue. The oldest months go first.
    | reduce .[] as $m ({text: "", full: false};
        (.text + "\n\n<!-- month \($m.key) -->\n\($m.value)\n<!-- end -->") as $more
        | if .full or (($more | length) > 64000 and .text != "") then .full = true else .text = $more end)
    | "\($ENV.REPORT_MARK)\nWhat the agents cost and what got done, in UTC months. Written by `cost-report.yml`. 1 credit is $0.01 at list price; a Copilot plan may already include it." + .text'
}

# ------------------------------------------------------------- GitHub ------

is_private() { gh api "repos/$REPO" --jq .private; }

pages() { gh api --paginate "$1" --jq "$2" | jq -sc .; }

# A log that GitHub has deleted is empty, so its cost is unknown. Any other
# error stops the report: guessing would hide a cost.
job_log() {
  local err="$TMP/err"
  if ! gh api "repos/$REPO/actions/jobs/$1/logs" 2>"$err"; then
    grep -qE 'HTTP (404|410)' "$err" || { cat "$err" >&2; return 1; }
  fi
}

# Issue number of the roadmap item, from the issue or PR that started a run.
# Empty when that is not certain.
item_of() {
  local n=$1 issue err="$TMP/err"
  [[ -n $n ]] || return 0
  if ! issue=$(gh api "repos/$REPO/issues/$n" --jq 'if .pull_request then "pr" else "issue" end' 2>"$err"); then
    grep -qE 'HTTP (404|410)' "$err" || { cat "$err" >&2; return 1; }
    return 0
  fi
  [[ $issue == pr ]] || { echo "$n"; return; }
  # The same rules as the roadmap: which PRs count, and which words link them.
  gh api "repos/$REPO/pulls/$n" | jq -c '[.]' | bash "$HERE/roadmap.sh" normalize-prs |
    jq -r '[.[] | .spec[], .ux[], .build[]] | unique | if length == 1 then .[0] else empty end'
}

# One run -> one row per attempt in which an agent began.
rows_of() {
  local run=$1 id attempts agent n at jobs id_of cost
  id=$(jq -r .id <<<"$run"); attempts=$(jq -r .run_attempt <<<"$run")
  agent=$(jq -r '.path | capture("/agent-(?<a>research|ux|ui|dev|review|fix|security)[.]lock[.]yml").a // ""
    | if length == 2 then ascii_upcase else (.[0:1] | ascii_upcase) + .[1:] end' <<<"$run")
  [[ -n $agent && $(jq -r .conclusion <<<"$run") != skipped ]] || return 0
  local item="" looked=""
  for ((n = 1; n <= attempts; n++)); do
    at=$(gh api "repos/$REPO/actions/runs/$id/attempts/$n" --jq .run_started_at)
    # A job that did not run again is listed with its old start time. It was
    # paid for in the attempt before.
    jobs=$(gh api "repos/$REPO/actions/runs/$id/attempts/$n/jobs?per_page=100" | jq -c --arg at "$at" '
      [.jobs[] | {name, id, began: (.conclusion != "skipped" and (.steps | length) > 0 and .started_at >= $at)}] | INDEX(.name)')
    jq -e '.agent.began or .detection.began' <<<"$jobs" >/dev/null || continue
    if [[ -z $looked ]]; then
      looked=1
      id_of=$(jq -r '.activation.id // empty' <<<"$jobs")
      [[ -z $id_of ]] || { job_log "$id_of" >"$TMP/log"; item=$(item_of "$(cmd_started_by <"$TMP/log")"); }
    fi
    : >"$TMP/log"
    id_of=$(jq -r '.conclusion.id // empty' <<<"$jobs")
    [[ -z $id_of ]] || job_log "$id_of" >"$TMP/log"
    cost=$(cmd_parse <"$TMP/log")
    jq -nc --argjson j "$jobs" --argjson c "$cost" --argjson run "$id" --argjson n "$n" --arg at "$at" --arg agent "$agent" --arg item "$item" '
      {run: $run, attempt: $n, at: $at, agent: $agent, item: (if $item == "" then null else $item | tonumber end),
       a: (if $j.agent.began then $c.agent else 0 end), s: (if $j.detection.began then $c.scan else 0 end)}'
  done
}

# The comment or issue this script wrote before. Agents post with the same
# account, but gh-aw marks everything they write.
MINE='select(.user.login == "github-actions[bot]" and (.body // "" | startswith($ENV.MARK) and (contains("<!-- gh-aw") | not)))'

update_comments() {  # ROWS
  local n old body
  for n in $(jq -r '[.[].item | numbers] | unique[]' <<<"$1"); do
    old=$(MARK=$COMMENT_MARK pages "repos/$REPO/issues/$n/comments?per_page=100" ".[] | $MINE | {id, body}" | jq -c 'first // {}')
    body=$(jq -r '.body // ""' <<<"$old" | cmd_comment "$(jq -c --argjson n "$n" '[.[] | select(.item == $n)]' <<<"$1")")
    if [[ $old == "{}" ]]; then
      jq -n --arg b "$body" '{body: $b}' | gh api -X POST "repos/$REPO/issues/$n/comments" --input - >/dev/null
    elif [[ $body != "$(jq -r .body <<<"$old")" ]]; then
      jq -n --arg b "$body" '{body: $b}' | gh api -X PATCH "repos/$REPO/issues/comments/$(jq -r .id <<<"$old")" --input - >/dev/null
    fi
    echo "#$n: cost comment is up to date."
  done
}

cmd_run() {
  [[ $1 =~ ^[0-9]+$ ]] || { echo "Not a run: $1" >&2; return 1; }
  local run rows private
  private=$(is_private)
  cmd_allowed "$private" "${COST_REPORT:-}" || return 0
  run=$(gh api "repos/$REPO/actions/runs/$1")
  rows=$(rows_of "$run" | jq -sc .)
  jq -r 'if . == [] then "No agent began: nothing to report." elif .[0].item == null then "Not linked to one item: only in the monthly report." else empty end' <<<"$rows"
  update_comments "$rows"
}

cmd_month() {
  local private range from to since month workflows workflow status run rows items section old body number
  range=$(cmd_month_range "${1:-}")
  private=$(is_private)
  cmd_allowed "$private" "${COST_REPORT:-}" || return 0
  read -r from to <<<"$range"
  month=${from:0:7}
  # A run can be started again for 30 days, so one from the month before may
  # have an attempt in this month.
  since=$(jq -nr --arg f "$from" '$f | fromdate - 31 * 86400 | todate')
  : >"$TMP/runs"
  workflows=$(gh api "repos/$REPO/actions/workflows?per_page=100" --jq '.workflows[] | select(.path | test("/agent-(research|ux|ui|dev|review|fix|security)[.]lock[.]yml$")).id')
  for workflow in $workflows; do
    # Not the skipped runs: the Review Agent has one for every push to a PR.
    for status in success failure cancelled timed_out; do
      gh api --paginate "repos/$REPO/actions/workflows/$workflow/runs?per_page=100&status=$status&created=$since..$to" \
        --jq '.workflow_runs[] | {id, path, conclusion, run_attempt, run_started_at}' | jq -c --arg f "$from" 'select(.run_started_at >= $f)' >>"$TMP/runs"
    done
  done
  while IFS= read -r run; do rows_of "$run" </dev/null; done <"$TMP/runs" >"$TMP/rows"
  rows=$(jq -sc . "$TMP/rows")
  items=$(pages "repos/$REPO/issues?state=all&per_page=100" '.[] | select(.pull_request | not) | {number, title, state, closed_at, labels: [.labels[].name]}')
  jq -nc --argjson r "$rows" --slurpfile i <(echo "$items") '{rows: $r, items: $i[0]}' | cmd_summary "$month" >"$TMP/summary"
  section=$(cmd_section <"$TMP/summary")

  update_comments "$rows"
  old=$(MARK=$REPORT_MARK pages "repos/$REPO/issues?creator=github-actions%5Bbot%5D&state=all&per_page=100" ".[] | select(.pull_request | not) | $MINE | {number, body}" | jq -c 'first // {}')
  body=$(jq -r '.body // ""' <<<"$old" | cmd_report "$month" "$section")
  number=$(jq -r '.number // empty' <<<"$old")
  if [[ -z $number ]]; then
    number=$(jq -n --arg b "$body" '{title: "Cost and progress report", body: $b}' | gh api -X POST "repos/$REPO/issues" --input - --jq .number)
  elif [[ $body != "$(jq -r .body <<<"$old")" ]]; then
    jq -n --arg b "$body" '{body: $b}' | gh api -X PATCH "repos/$REPO/issues/$number" --input - >/dev/null
  fi
  echo "#$number: the report for $month is up to date."
  jq -r --arg n "$number" "$JQ_LIB"'
    "month=\(.month)", "number=\($n)",
    "summary=\(.total | amount) credits (\(.total | dollars) at list price) in \(.runs) runs\(.unknown | plus_unknown). Went live: \(.live | length)."' \
    "$TMP/summary" >>"${GITHUB_OUTPUT:-/dev/null}"
}

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
command=${1:?see the top of this file}
"cmd_${command//-/_}" "${@:2}"
