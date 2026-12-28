#!/usr/bin/env bash
# The roadmap: one GitHub issue per item, with labels as its status.
#
# Used by roadmap.yml. Plain bash + jq + gh, no agent and no AI credits. People
# decide (ready-for-spec, spec-approved, on-hold, dropped, merging); this
# script records what happened and starts the agents. See docs/ROADMAP.md.
#
# Every run looks at all items, so a missed event is repaired by the next run.
#
# Pure commands (stdin in, stdout out; covered by test-roadmap.sh):
#   normalize-prs       GitHub pull requests -> what each one is for
#   needs-first         issue text -> {refs: [numbers], bad: "unreadable text"}
#   set-question TEXT   issue text -> the same text with that question line
#   derive              one item and its GitHub facts -> labels, question, close
#   pick spec|build     items -> issue numbers to start, one per stream
#
# Commands that call GitHub:
#   sync                correct every item, then start what is ready
#   approver ISSUE      who approved its spec and is still admin or maintainer
#   spec-files ISSUE    copy an approved spec from its open PR into the checkout
#
# Environment: GH_TOKEN, GITHUB_REPOSITORY, DEFAULT_BRANCH.
set -euo pipefail

SELF=${BASH_SOURCE[0]}
REPO=${GITHUB_REPOSITORY:-}
SERVER=${GITHUB_SERVER_URL:-https://github.com}
STATUSES="idea ready-for-spec spec-being-written spec-pr-raised spec-approved being-built build-pr-raised live on-hold dropped"

# ---------------------------------------------------------------- pure jq ---

JQ_LIB='
def statuses: $ENV.STATUSES | split(" ");
def trim: gsub("^\\s+|\\s+$"; "");
def quiet: gsub("@(?<n>[A-Za-z0-9])"; "@\u2060" + .n);   # no @mention may ping anyone
# Question lines written by this script end with this. Any other text in that
# line belongs to a person and is never changed.
def mark: " <!-- roadmap -->";
# The text of a "Name: ..." line in an issue, however it is emphasised.
def line($name): [(. // "") | split("\n")[] | rtrimstr("\r")
  | capture("^[\\s>*_-]*" + $name + "[\\s*_]*:[\\s*_]*(?<v>.*)$"; "i").v][0] // "" | trim;
def no_comments: gsub("<!--.*?-->"; "") | trim;
def by_age($k): sort_by(.[$k]);
# The open PR of a kind for this issue, else the newest one.
def pr($prs; $kind; $n): [$prs[] | select(.[$kind] | index($n))] | by_age("created_at")
  | (map(select(.state == "Open")) | last) // last;
'
export STATUSES

# Only PRs from this repo into the default branch count: on a public repo,
# anyone can open a fork PR that says "Closes #5". Dependabot PRs never count:
# their text is release notes, where "Fixes #5" means another project's issue.
cmd_normalize_prs() {
  jq -c --arg repo "$REPO" --arg base "${DEFAULT_BRANCH:-main}" '
    def refs($words): [(.body // "") | scan("(?i)\\b(?:" + $words + ")[: ]+#([0-9]+)\\b") | .[0] | tonumber] | unique;
    [ .[] | select(.head.repo.full_name == $repo and .base.ref == $base and .user.login != "dependabot[bot]")
      | refs("spec for") as $spec | refs("ux for") as $ux | refs("design for") as $design
      | {number, url: .html_url, created_at, merged_at,
         state: (if .merged_at then "Merged" elif .state == "open" then "Open" else "Closed" end),
         spec: $spec, ux: $ux, design: $design,
         build: (if ($spec + $ux + $design | length) > 0 then [] else refs("close[sd]?|fix(?:e[sd])?|resolve[sd]?") end)} ]'
}

cmd_needs_first() {
  jq -Rsc "$JQ_LIB"'
    line("Needs first") | no_comments
    | if test("^(none|nothing|n/a|-|)[.]?$"; "i") then {refs: [], bad: ""}
      else . as $text
        | [gsub("\\s+and\\s+"; ",") | splits("[,;\\s]+") | select(. != "")] as $parts
        | if all($parts[]; test("^#?[0-9]+[.]?$")) then {refs: ($parts | map(gsub("[#.]"; "") | tonumber) | unique), bad: ""}
          else {refs: [], bad: $text[0:200]} end end'
}

cmd_set_question() {
  jq -Rsj --arg q "$1" "$JQ_LIB"'
    ("**Question for you:**" + (if $q == "" then "" else " " + $q + mark end)) as $new
    | split("\n") as $lines
    | ([$lines | to_entries[] | select(.value | test("^[\\s>*_-]*Question for you[\\s*_]*:"; "i")) | .key][0]) as $at
    | if $at != null then ($lines | .[$at] = $new | join("\n"))
      elif $q == "" then . else (. | sub("\\s+$"; "")) + "\n\n" + $new + "\n" end'
}

# {item, history, prs, needs, merged_by_ok, decider_ok, design, questions, now, actions_url}
# design, about the newest merged design PR: "ok", "role" (merged by someone who
# may not choose), "page" (no decision page) or "" (there is none)
#   -> {status, add, remove, question (null: leave it), close, waiting, startable}
cmd_derive() {
  jq -c "$JQ_LIB"'
    . as $in | .item as $i | $i.number as $n | [$i.labels[] | select(IN(statuses[]))] as $have
    | def last_label($l): [$in.history[] | select(.event == "labeled" and .label == $l)] | last;
      def at($e): ($e.at // "1970-01-01T00:00:00Z") | fromdate;
    # Two status labels: the one added last wins.
      ($have | sort_by([at(last_label(.)), (. as $l | statuses | index($l))]) | last) as $s
    | last_label($s) as $set | at($set) as $since
    | ($i.labels | index("waiting-for-you") != null) as $asked
    | at(last_label("waiting-for-you")) as $asked_at
    | ([$since, at([$in.history[] | select(.event == "unlabeled" and .label == "waiting-for-you")] | last)] | max) as $fresh
    | pr($in.prs; "spec"; $n) as $spec | pr($in.prs; "ux"; $n) as $ux | pr($in.prs; "build"; $n) as $build
    # A minute of slack: the agent may add the label just after opening its PR.
    | def merged_now: . != null and .state == "Merged" and (.merged_at | fromdate) >= $since - 60;
      def opened_now: . != null and .state == "Open" and (.created_at | fromdate) >= $since - 60;
      (if $i.state == "closed" then
         (if $s | IN("live", "dropped") then $s
          elif $i.state_reason | IN("not_planned", "duplicate") then "dropped" else "live" end)
       elif $s | IN("live", "dropped") then
         (if at([$in.history[] | select(.event == "reopened")] | last) > $since then "idea" else $s end)
       elif ($s | IN("spec-pr-raised", "spec-approved", "being-built", "build-pr-raised")) and ($build | merged_now) then "live"
       elif ($s | IN("spec-pr-raised", "spec-approved", "being-built")) and $build != null and $build.state == "Open" then "build-pr-raised"
       elif ($s | IN("spec-being-written", "spec-pr-raised")) and ($spec | merged_now) then
         (if $in.merged_by_ok then "spec-approved" else "spec-pr-raised" end)
       elif $s == "spec-being-written" and ($spec | opened_now) then "spec-pr-raised"
       else $s end) as $new
    | ($i.labels | index("ux-required") != null and ($ux == null or $ux.state != "Merged")) as $needs_ux
    | ([$in.prs[] | select((.spec | index($n)) and .state != "Closed")] == []) as $no_spec
    # Merging a design PR is the choice. One from before the label is an old one.
    | ($i.labels | index("needs-design") != null) as $needs_design
    | ([$in.prs[] | select(.state == "Merged" and (.design | index($n)))] | by_age("merged_at") | last) as $design
    | (if $needs_design and $design != null and ($design.merged_at | fromdate) >= at(last_label("needs-design")) - 60
       then $in.design // "" else "" end) as $choice
    | ([$in.prs[] | select(.state == "Open" and (.design | index($n)))] | last) as $designs
    # "A person. Agents: leave this alone." on the Feature request form.
    | ($i.labels | index("for-a-person") != null) as $person
    | (if $new | IN("live", "dropped", "idea") then ""
       elif $person and ($new | IN("ready-for-spec", "spec-approved")) then
         "This item is for a person (label for-a-person), so no agent starts. To hand it to the agents, remove that label."
       elif $new == "ready-for-spec" and $needs_design and $choice == "" and $designs != null then
         "The designs are ready to compare: \($designs.url). Tell the designer in your Claude Code session which one you want; merging its PR makes the choice."
       elif $new == "ready-for-spec" and $needs_design and $choice == "" then
         "This item waits for a design. In a Claude Code session, ask: \"Use the designer agent for #\($n)\". To go on without one, remove the label needs-design."
       elif $new == "ready-for-spec" and $choice == "role" then
         "The design PR was merged by someone who cannot choose a design. A maintainer or admin: remove the label needs-design if the design is right."
       elif $new == "ready-for-spec" and $choice == "page" then
         "The design PR was merged, but it has no decision page, so no design was chosen. Ask the designer to record your choice, or remove the label needs-design to go on without a design."
       elif $new == "spec-being-written" and $asked and $in.questions != null and ($in.questions.at | fromdate) >= $fresh - 60 then
         "The Research Agent has questions: \($in.questions.url)"
       elif $new == "on-hold" and $set.bot then
         "The Dev Agent stopped, and its comment says why. When that is solved, add the label spec-approved again."
       elif $new == "spec-pr-raised" and ($spec | merged_now) then
         "The spec PR was merged by someone who cannot approve specs. A maintainer or admin: add the label spec-approved if it is right."
       elif $new == "spec-pr-raised" and $spec != null and $spec.state == "Closed" then
         "The spec PR was closed without merging. Add the label ready-for-spec for a new one, or dropped."
       elif $new == "build-pr-raised" and $build != null and $build.state == "Closed" then
         "The build PR was closed without merging. Add the label spec-approved to build it again, or dropped."
       elif ($s | IN("ready-for-spec", "spec-approved")) and $new == $s and ($in.decider_ok | not) then
         "\($s) was not added by someone who may do that, so nothing was started. A maintainer or admin: remove the label and add it again."
       elif $new == "spec-approved" and $no_spec then
         "There is no spec to build yet, so nothing was started. To have one written, add the label ready-for-spec. If you wrote one yourself, put \"Spec for #\($n)\" in the text of its PR."
       elif $new == "spec-approved" and $needs_ux and $spec != null and $spec.state == "Open" then
         "This item needs a UI design, and the UX Agent works from a merged spec. Merge the spec PR first: \($spec.url)"
       elif $new == "spec-approved" and $in.needs.state == "unknown" then
         "Needs first says \"\($in.needs.text)\", which is not a list of items that can go live. Use issue numbers, such as #12, #14."
       elif ($new | IN("spec-being-written", "being-built")) and $new == $s and $in.now - $fresh > 12 * 3600 then
         "Started more than 12 hours ago, but there is no PR yet. The run may be in preview mode (staged), waiting for approval, or failed: \($in.actions_url). To try again, add the label \(if $new == "being-built" then "spec-approved" else "ready-for-spec" end)."
       else "" end | quiet) as $q
    | ($i.body | line("Question for you")) as $line
    | ($line | endswith(mark | trim)) as $ours
    | ($ours or $line == "") as $may_write
    # Adding ready-for-spec or spec-approved after a question answers it.
    | ($asked and $new == $s and ($s | IN("ready-for-spec", "spec-approved")) and ($set.bot | not) and $asked_at < $since) as $answered
    | (if $new | IN("live", "dropped") then false
       elif $q != "" and $may_write then true
       elif $ours or $answered then false else $asked end) as $waiting
    | {
        status: $new, since: $since,
        add: ((if $have | index($new) then [] else [$new] end) + (if $waiting and ($asked | not) then ["waiting-for-you"] else [] end)),
        remove: (($have - [$new]) + (if $asked and ($waiting | not) then ["waiting-for-you"] else [] end)
          + (if $choice == "ok" then ["needs-design"] else [] end)),
        question: (if $may_write and ($line | rtrimstr(mark | trim) | trim) != $q then $q else null end),
        close: (if $i.state != "open" then null elif $new == "live" then "completed" elif $new == "dropped" then "not_planned" else null end),
        waiting: $waiting,
        startable: (($waiting | not) and ($person | not) and
          (if $new == "ready-for-spec" then $in.decider_ok and (($needs_design | not) or $choice == "ok")
           elif $new == "spec-approved" then
             (if $s == $new then $in.decider_ok else $in.merged_by_ok end) and $in.needs.state == "met" and ($needs_ux | not) and ($no_spec | not)
           else false end))
      }'
}

# One item per stream: highest priority, then lowest Order, then oldest issue.
# A stream is busy while its spec is being written (spec), or while an item is
# being built or waits for its build PR (build). An item that waits for a
# person does not keep the others waiting, except when its build PR is open.
cmd_pick() {
  jq -r --arg kind "${1:?spec or build}" '
    (if $kind == "spec" then "ready-for-spec" else "spec-approved" end) as $from
    | group_by(.stream)[]
    | select(any(.[]; if $kind == "spec" then .status == "spec-being-written" and (.waiting | not)
        else .status == "build-pr-raised" or (.status == "being-built" and (.waiting | not)) end) | not)
    | map(select(.status == $from and .startable))
    | sort_by({high: 0, low: 2}[.priority] // 1, .order == null, .order, .number) | .[0] // empty | .number'
}

# ---------------------------------------------------------------- GitHub ----

load_items() {  # -> $ROADMAP_TMP/items.json: every issue whose status may need work
  local s state
  : >"$ROADMAP_TMP/items.jsonl"
  for s in $STATUSES; do
    # Closed items that already say live or dropped are finished.
    state=all; [[ $s == live || $s == dropped ]] && state=open
    gh api --paginate "repos/$REPO/issues?state=$state&labels=$s&per_page=100" \
      --jq '.[] | select(.pull_request == null) | {number, title, body, state, state_reason, labels: [.labels[].name]} | @json' >>"$ROADMAP_TMP/items.jsonl"
  done
  jq -sc 'unique_by(.number)' "$ROADMAP_TMP/items.jsonl" >"$ROADMAP_TMP/items.json"
}

load_prs() {  # the 300 most recently updated PRs -> $ROADMAP_TMP/prs.json
  local page
  : >"$ROADMAP_TMP/prs.jsonl"
  for page in 1 2 3; do
    gh api "repos/$REPO/pulls?state=all&sort=updated&direction=desc&per_page=100&page=$page" >"$ROADMAP_TMP/page.json"
    cat "$ROADMAP_TMP/page.json" >>"$ROADMAP_TMP/prs.jsonl"
    (($(jq length "$ROADMAP_TMP/page.json") < 100)) && break
  done
  jq -sc 'add // []' "$ROADMAP_TMP/prs.jsonl" | cmd_normalize_prs >"$ROADMAP_TMP/prs.json"
}

has_role() {  # LOGIN ROLE...
  local login=$1 role
  shift
  [[ -z $login ]] && return 1
  # Not a collaborator is an answer (404); the caller then treats it as "no".
  role=$(gh api "repos/$REPO/collaborators/$login/permission" --jq '.role_name // .permission' 2>/dev/null) || return 1
  [[ " $* " == *" $role "* ]]
}

merged_pr() {  # KIND ISSUE -> number of its newest merged PR of that kind
  jq -r --arg k "$1" --argjson i "$2" '[.[] | select(.state == "Merged" and (.[$k] | index($i)))] | sort_by(.merged_at) | last | .number // empty' "$ROADMAP_TMP/prs.json"
}

merger() {  # ISSUE [KIND] -> login of the person who merged that PR
  local n
  n=$(merged_pr "${2:-spec}" "$1")
  [[ -z $n ]] || gh api "repos/$REPO/pulls/$n" --jq '.merged_by.login // empty'
}

design_state() {  # ISSUE -> ok, role, page or nothing; see derive
  local n who files
  n=$(merged_pr design "$1")
  [[ -z $n ]] && return 0
  who=$(merger "$1" design)
  has_role "$who" admin maintain || { echo role; return 0; }
  files=$(gh api --paginate "repos/$REPO/pulls/$n/files?per_page=100" --jq '.[] | select(.status != "removed") | .filename')
  if grep -qE "^docs/design/$1-[^/]+/decision\.md\$" <<<"$files"; then echo ok; else echo page; fi
}

needs_state() {  # ISSUE_TEXT on stdin -> {state: met|waiting|unknown, text}
  local parsed ref facts state=met
  parsed=$(cmd_needs_first)
  if [[ $(jq -r .bad <<<"$parsed") != "" ]]; then jq -c '{state: "unknown", text: .bad}' <<<"$parsed"; return; fi
  for ref in $(jq -r '.refs[]' <<<"$parsed"); do
    facts=$(gh api "repos/$REPO/issues/$ref" --jq '
      [.labels[].name] as $l | if ($l | index("dropped")) or .state_reason == "not_planned" then "unknown"
      elif ($l | index("live")) or .state == "closed" then "met" else "waiting" end' 2>/dev/null) || facts=unknown
    [[ $facts == unknown ]] && { jq -nc --arg t "#$ref" '{state: "unknown", text: $t}'; return; }
    [[ $facts == waiting ]] && state=waiting
  done
  jq -nc --arg s "$state" '{state: $s, text: ""}'
}

label_history() {  # ISSUE
  gh api --paginate "repos/$REPO/issues/$1/events?per_page=100" --jq '
    .[] | select(.event | IN("labeled", "unlabeled", "reopened"))
    | {event, label: .label.name, actor: .actor.login, bot: (.actor.type != "User"), at: .created_at} | @json' | jq -sc .
}

# Who decided the current status: the last person who set a status label, as
# long as it is this one. This script also sets spec-approved after a merge,
# and then the person who merged the spec decided.
last_decision() {
  jq -c "$JQ_LIB"'[.[] | select(.event == "labeled" and (.bot | not) and (.label | IN(statuses[])))] | last // {}'
}

# For auto-fix.sh, which starts the Fix Agent on behalf of this person. Prints
# nothing if there is no such person.
cmd_approver() {
  local n=${1:?issue} decision who
  load_prs
  decision=$(label_history "$n" | last_decision)
  who=$(jq -r 'select(.label == "spec-approved") | .actor' <<<"$decision")
  if ! has_role "$who" admin maintain; then
    who=$(merger "$n")
    has_role "$who" admin maintain || return 0
  fi
  echo "$who"
}

cmd_sync_item() {  # one item, in its own process -> $ROADMAP_TMP/state/N.json
  local n=$1 item history='[]' labels decision decider="" merged_by="" merged_ok=false decider_ok=false needs='{"state":"met","text":""}' questions=null design="" change q l
  item=$(jq -c --argjson n "$n" '.[] | select(.number == $n)' "$ROADMAP_TMP/items.json")
  labels=" $(jq -r '.labels | join(" ")' <<<"$item") "

  history=$(label_history "$n")
  decision=$(last_decision <<<"$history")
  if [[ $labels == *" ready-for-spec "* && $(jq -r .label <<<"$decision") == ready-for-spec ]]; then
    decider=$(jq -r .actor <<<"$decision")
    has_role "$decider" admin maintain write && decider_ok=true
  fi
  if [[ $labels =~ \ (spec-being-written|spec-pr-raised|spec-approved)\  ]]; then
    merged_by=$(merger "$n")
    has_role "$merged_by" admin maintain && merged_ok=true
  fi
  [[ $labels == *" needs-design "* ]] && design=$(design_state "$n")
  if [[ $labels == *" spec-approved "* ]]; then
    [[ $(jq -r .label <<<"$decision") == spec-approved ]] && decider=$(jq -r .actor <<<"$decision")
    if has_role "$decider" admin maintain; then decider_ok=true
    elif [[ $merged_ok == true ]]; then decider=$merged_by decider_ok=true; fi
  fi
  [[ $labels =~ \ (spec-pr-raised|spec-approved|spec-being-written)\  ]] && needs=$(jq -r '.body // ""' <<<"$item" | needs_state)
  if [[ $labels == *" spec-being-written "* && $labels == *" waiting-for-you "* ]]; then
    questions=$(gh api --paginate "repos/$REPO/issues/$n/comments?per_page=100" --jq '
      .[] | select(.user.type == "Bot" and (.body | contains("### Questions from the Research Agent"))) | {url: .html_url, at: .created_at} | @json' | tail -n1)
  fi

  change=$(jq -nc --argjson item "$item" --argjson history "$history" --slurpfile prs "$ROADMAP_TMP/prs.json" --argjson needs "$needs" \
    --argjson m "$merged_ok" --argjson d "$decider_ok" --argjson q "${questions:-null}" --arg design "$design" --arg url "$SERVER/$REPO/actions" \
    '{item: $item, history: $history, prs: $prs[0], needs: $needs, merged_by_ok: $m, decider_ok: $d, design: $design, questions: $q, now: now, actions_url: $url}' | cmd_derive)

  # Add first, then remove: an item never loses its place if a call fails.
  if jq -e '.add | length > 0' <<<"$change" >/dev/null; then
    jq -c '{labels: .add}' <<<"$change" | gh api "repos/$REPO/issues/$n/labels" --input - >/dev/null
  fi
  while read -r l; do
    [[ -z $l ]] || gh api -X DELETE "repos/$REPO/issues/$n/labels/$l" >/dev/null
  done < <(jq -r '.remove[]' <<<"$change")
  if jq -e '.question != null' <<<"$change" >/dev/null; then
    q=$(jq -r .question <<<"$change")
    write_question "$n" "$(jq -r '.body // ""' <<<"$item")" "$q"
    # Editing an issue notifies nobody, a comment does. The agent's own
    # questions already are a comment.
    if [[ -n $q && $q != "The Research Agent has questions"* ]]; then
      gh api "repos/$REPO/issues/$n/comments" -f body="**Question for you:** $q" >/dev/null
    fi
  fi
  l=$(jq -r '.close // empty' <<<"$change")
  [[ -z $l ]] || gh api -X PATCH "repos/$REPO/issues/$n" -f state=closed -f state_reason="$l" >/dev/null
  jq -r --arg n "$n" 'select((.add + .remove | length) > 0 or .question != null or .close != null)
    | "#\($n): \(.status)\(if .waiting then ", waiting for you" else "" end)"' <<<"$change"

  [[ $(jq -r .status <<<"$change") == spec-approved && -z $decider ]] && decider=$merged_by
  jq -nc --argjson i "$item" --argjson c "$change" --arg by "$decider" "$JQ_LIB"'
    def named($p): [$i.labels[] | select(startswith($p)) | ltrimstr($p) | trim][0] // "";
    {number: $i.number, title: $i.title, status: $c.status, waiting: $c.waiting, startable: $c.startable, by: $by,
     stream: named("stream:"), priority: named("priority:"),
     order: (($i.body | line("Order") | no_comments | capture("^(?<n>[0-9]+)").n | tonumber) // null)}' >"$ROADMAP_TMP/state/$n.json"
}

write_question() {  # ISSUE CURRENT_TEXT QUESTION
  local body
  body=$(printf '%s' "$2" | cmd_set_question "$3"; echo x)
  jq -nc --arg b "${body%x}" '{body: ($b | rtrimstr("\n"))}' | gh api -X PATCH "repos/$REPO/issues/$1" --input - >/dev/null
}

cmd_start() {  # KIND ISSUE; runs in its own process
  local kind=$1 n=$2 workflow from to by
  by=$(jq -r .by "$ROADMAP_TMP/state/$n.json")
  if [[ $kind == spec ]]; then workflow=agent-research.lock.yml from=ready-for-spec to=spec-being-written
  else workflow=agent-dev.lock.yml from=spec-approved to=being-built; fi
  move() {
    jq -nc --arg l "$2" '{labels: [$l]}' | gh api "repos/$REPO/issues/$n/labels" --input - >/dev/null
    gh api -X DELETE "repos/$REPO/issues/$n/labels/$1" >/dev/null
  }
  # Moved first, so a run that dies half-way never starts the same item twice.
  move "$from" "$to"
  # A dispatch made with GITHUB_TOKEN does start workflows. gh-aw then checks
  # the repository role of aw_context.actor, the person who decided this.
  if ! gh workflow run "$workflow" --repo "$REPO" --ref "${DEFAULT_BRANCH:-main}" -f item_number="$n" \
    -f aw_context="$(jq -nc --arg a "$by" --arg n "$n" --arg l "$from" '{trigger_label: $l, actor: $a, item_type: "issue", item_number: $n}')"; then
    move "$to" "$from" || true
    return 1
  fi
  echo "#$n: started $workflow for $by"
}

cmd_sync() {
  local n kind picked failed=0
  mkdir -p "$ROADMAP_TMP/state"
  load_items
  load_prs
  for n in $(jq -r '.[].number' "$ROADMAP_TMP/items.json"); do
    # A separate process per item: one broken item does not stop the rest.
    bash "$SELF" sync-item "$n" || { echo "::error::Could not update #$n."; failed=1; }
  done
  # With an item missing, a busy stream could look free. Start nothing then.
  ((failed)) && { echo "Nothing is started until every item can be read."; return 1; }
  find "$ROADMAP_TMP/state" -name '*.json' -exec cat {} + | jq -sc . >"$ROADMAP_TMP/state.json"
  for kind in spec build; do
    picked=$(cmd_pick "$kind" <"$ROADMAP_TMP/state.json")
    [[ -z $picked ]] && echo "Nothing to start ($kind)."
    for n in $picked; do
      bash "$SELF" start "$kind" "$n" || { echo "::error::Could not start #$n."; failed=1; }
    done
  done
  return "$failed"
}

# spec-approved also approves a spec whose PR is still open. The Dev Agent then
# needs the files, which are not on the default branch yet. Only specs/ is taken.
cmd_spec_files() {
  local n=${1:?issue} pr files
  load_prs
  pr=$(jq -r --argjson n "$n" "$JQ_LIB"'pr(.; "spec"; $n) | select(.state == "Open") | .number' "$ROADMAP_TMP/prs.json")
  [[ -z $pr ]] && { echo "No open spec PR for #$n; using the merged spec."; return 0; }
  mapfile -t files < <(gh api --paginate "repos/$REPO/pulls/$pr/files?per_page=100" \
    --jq '.[] | select(.status != "removed" and (.filename | startswith("specs/"))) | .filename')
  ((${#files[@]})) || { echo "Spec PR #$pr has no files in specs/."; return 0; }
  git -c credential.helper= -c 'credential.helper=!gh auth git-credential' fetch -q --depth=1 "$SERVER/$REPO" "pull/$pr/head"
  git checkout FETCH_HEAD -- "${files[@]}"
  echo "Copied ${#files[@]} file(s) from the approved spec PR #$pr."
}

main() {
  local cmd=${1:-}
  shift || true
  case $cmd in
    sync | approver | spec-files)
      : "${REPO:?GITHUB_REPOSITORY is not set}"
      ROADMAP_TMP=$(mktemp -d)
      export ROADMAP_TMP
      trap 'rm -rf "$ROADMAP_TMP"' EXIT ;;
  esac
  case $cmd in
    normalize-prs) cmd_normalize_prs ;;
    needs-first) cmd_needs_first ;;
    set-question) cmd_set_question "${1-}" ;;
    derive) cmd_derive ;;
    pick) cmd_pick "$@" ;;
    sync) cmd_sync ;;
    sync-item) cmd_sync_item "$@" ;;
    start) cmd_start "$@" ;;
    approver) cmd_approver "$@" ;;
    spec-files) cmd_spec_files "$@" ;;
    *) sed -n '2,24p' "$SELF"; exit 2 ;;
  esac
}

main "$@"
