#!/usr/bin/env bash
# Keeps the Notion roadmap and GitHub in step, and starts the agents from it.
#
# Used by notion-roadmap.yml. Plain bash + jq + curl + gh, no agent and no AI
# credits. People decide in Notion (Ready for spec, Spec approved); this script
# records what happened on GitHub. See docs/NOTION_SETUP.md.
#
# Pure commands (stdin in, stdout out; covered by test-notion-roadmap.sh):
#   normalize            Notion query results -> simple rows
#   normalize-prs        GitHub pull requests -> what each one is for
#   derive               {row, rows, prs, labels, questions, ...} -> changes
#   pick spec|build      {rows, repo} -> IDs of the rows to start, one per stream
#   blocks               Notion blocks -> Markdown
#   schema-problems      Notion data source -> one line per missing piece
#
# Commands that call Notion and GitHub:
#   check                can we read the roadmap, and does it have every field?
#   catch-up [ISSUE]     correct PR links and statuses (all rows, or one issue)
#   started ISSUE LABEL  someone started an agent with a label on GitHub
#   start spec|build     pick rows and start the Research or Dev Agent
#
# Environment: NOTION_TOKEN, NOTION_DATA_SOURCE_ID, NOTION_PROJECT_ID (optional),
# NOTION_ACTOR, GH_TOKEN, GITHUB_REPOSITORY, DEFAULT_BRANCH.
set -euo pipefail

SELF=${BASH_SOURCE[0]}
HERE=$(cd "$(dirname "$SELF")" && pwd)
REPO=${GITHUB_REPOSITORY:-}
SERVER=${GITHUB_SERVER_URL:-https://github.com}

# ---------------------------------------------------------------- pure jq ---

JQ_LIB='
# Text this script wrote into "Question for you" starts with this. Anything
# else in that field belongs to a person and is never changed.
def auto: "From GitHub: ";
def trim: gsub("^\\s+|\\s+$"; "");
def epoch:
  if test("T") | not then .[0:10] + "T00:00:00Z" | fromdate
  else (.[0:19] + "Z" | fromdate) as $t
    | (capture("(?<s>[+-])(?<h>[0-9]{2}):(?<m>[0-9]{2})$") // null) as $o
    | if $o == null then $t
      else $t - (if $o.s == "-" then -1 else 1 end) * (($o.h | tonumber) * 3600 + ($o.m | tonumber) * 60) end
  end;
def text_value: {rich_text: (if . == "" then [] else [{text: {content: .[0:1900]}}] end)};
def option: if . == null then {select: null} else {select: {name: .}} end;

# "Needs first" -> met | waiting | unknown. It holds item numbers, ranges or
# exact titles: "031", "031 to 034", "12, 14", "Owner login". Anything that
# cannot be matched is unknown, never met.
def needs($rows):
  (.needs | trim) as $text
  | def state: if . == null or .status == "Dropped" then "unknown" elif .status == "Live" then "met" else "waiting" end;
    def by_title($t): [$rows[] | select((.item | ascii_downcase | trim) == ($t | ascii_downcase | trim))][0];
    def by_no($n): [$rows[] | select(.no == $n)][0] | state;
    if $text == "" then "met"
    elif by_title($text) != null then by_title($text) | state
    else
      [ $text | gsub("\\s+and\\s+"; ",") | splits("[,;\\n]") | trim | select(. != "")
        | . as $t
        | if test("^#?[0-9]+$") then by_no(ltrimstr("#") | tonumber)
          elif test("^#?[0-9]+\\s*(to|-|–)\\s*#?[0-9]+$") then
            [scan("[0-9]+") | tonumber] as [$a, $b]
            | if $b < $a or $b - $a > 200 then "unknown" else range($a; $b + 1) | by_no(.) end
          else by_title($t) | state end ]
      | if length == 0 or any(. == "unknown") then "unknown"
        elif any(. == "waiting") then "waiting" else "met" end
    end;
'

cmd_normalize() {  # {results: [...]} -> [row]; NOTION_PROJECT_ID keeps one project
  jq -c --arg repo "$REPO" --arg server "$SERVER" --arg project "${NOTION_PROJECT_ID:-}" '
    def plain: map(.plain_text) | join("");
    def id: gsub("-"; "");
    [ .results[] | .properties as $p
      | {
          id, url,
          item: ($p.Item.title // [] | plain),
          no: $p.No.number,
          status: ($p.Status.status.name // $p.Status.select.name // ""),
          stream: ($p.Stream.select.name // ""),
          order: $p.Order.number,
          what: ($p["What and why"].rich_text // [] | plain),
          needs: ($p["Needs first"].rich_text // [] | plain),
          question: ($p["Question for you"].rich_text // [] | plain),
          picked_by: $p["Picked by"].select.name,
          picked_at: $p["Picked at"].date.start,
          issue_url: ($p["GitHub issue"].url // ""),
          spec_url: ($p["Spec PR"].url // ""), spec_state: $p["Spec PR state"].select.name,
          build_url: ($p["Build PR"].url // ""), build_state: $p["Build PR state"].select.name,
          private: ($p.Private.checkbox // false),
          projects: [$p.Project.relation[]?.id | id]
        }
      | select($project == "" or (.projects | index($project | id)))
      | ($server + "/" + $repo + "/issues/") as $prefix
      | .issue = (if .issue_url | startswith($prefix) then .issue_url | ltrimstr($prefix) | capture("^(?<n>[0-9]+)").n | tonumber else null end)
    ]'
}

# Only PRs from this repo into the default branch count: on a public repo,
# anyone can open a fork PR that says "Closes #5".
cmd_normalize_prs() {
  jq -c --arg repo "$REPO" --arg base "${DEFAULT_BRANCH:-main}" '
    def refs($words): [(.body // "") | scan("(?i)\\b(?:" + $words + ")[: ]+#([0-9]+)\\b") | .[0] | tonumber] | unique;
    [ .[] | select(.head.repo.full_name == $repo and .base.ref == $base)
      | refs("spec for") as $spec
      | {number, url: .html_url, created_at, merged_at,
         state: (if .merged_at then "Merged" elif .state == "open" then "Open" else "Closed" end),
         spec: $spec,
         build: (if ($spec | length) > 0 then [] else refs("close[sd]?|fix(?:e[sd])?|resolve[sd]?") end)} ]'
}

# What should change in one row, as Notion property values. {} means nothing.
cmd_derive() {
  jq -c "$JQ_LIB"'
    . as $in | .row as $r | ($r.status) as $s
    | def pr($kind; $url):  # newest PR that is not closed, else the newest one
        [ $in.prs[] | select((.[$kind] | index($r.issue // -1)) or .url == $url) ] | sort_by(.created_at)
        | (map(select(.state != "Closed")) | last) // last;
      # A PR from before the row was last picked up belongs to an earlier round.
      def current: . != null and (.state == "Open" or $r.picked_at == null or (.created_at | epoch) >= ($r.picked_at | epoch) - 60);
      pr("spec"; $r.spec_url) as $spec | pr("build"; $r.build_url) as $build
    | (["Spec PR raised", "Spec approved", "Being built", "Build PR raised"] | index($s)) as $after_spec
    | (if $after_spec and $build != null and $build.state == "Merged" and ($s == "Build PR raised" or ($build | current)) then "Live"
       elif $after_spec and $build != null and $build.state == "Open" then "Build PR raised"
       elif ($s == "Ready for spec" and $spec != null and $spec.state == "Open")
         or ($s == "Spec being written" and $spec != null and $spec.state != "Closed" and ($spec | current)) then "Spec PR raised"
       else $s end) as $new
    | ($r.picked_at != null and $in.now - ($r.picked_at // "1970-01-01" | epoch) > 12 * 3600) as $late
    | ($r | needs($in.rows)) as $needs
    | ($spec.state // $r.spec_state) as $spec_state
    | (if $new == "Spec being written" and ($in.labels | index("needs-clarification")) then
         "The spec writer has questions. Answer on \($r.issue_url)" + ([$in.questions[]? | "\n\(.id). \(.text)"] | join(""))
       elif $new == "Being built" and ($in.labels | index("blocked")) then
         "The implementer is blocked. Its comment says why: \($r.issue_url)"
       elif $new == "Spec PR raised" and $spec_state == "Closed" then
         "The spec PR was closed without merging. Set Status to Ready for spec for a new one, or to Dropped."
       elif $new == "Build PR raised" and ($build.state // $r.build_state) == "Closed" then
         "The build PR was closed without merging. Set Status to Spec approved to build it again, or to Dropped."
       elif $new == "Spec approved" and $spec_state != "Merged" then
         "Merge the spec PR first. The implementer only builds merged specs."
       elif $new == "Spec approved" and $needs == "unknown" then
         "Needs first says \"\($r.needs)\", which matches no item that can go live. Use item numbers, such as 031 or 031 to 034, or exact titles."
       elif ($new == "Spec being written" or $new == "Being built") and $late then
         "Started more than 12 hours ago, but there is no PR yet. The run may be waiting for your approval, in preview mode (staged), or failed: \($in.actions_url)"
       else "" end | if . == "" then . else auto + . end | .[0:1900]) as $q
    | {}
    | if $spec != null and $spec.url != $r.spec_url then .["Spec PR"] = {url: $spec.url} else . end
    | if $spec != null and $spec.state != $r.spec_state then .["Spec PR state"] = ($spec.state | option) else . end
    | if $build != null and $build.url != $r.build_url then .["Build PR"] = {url: $build.url} else . end
    | if $build != null and $build.state != $r.build_state then .["Build PR state"] = ($build.state | option) else . end
    | if $new != $s then .Status = {status: {name: $new}} else . end
    | if $new != $s and $r.picked_by != null then .["Picked by"] = (null | option) else . end
    | if $new == "Live" then .["Live since"] = {date: {start: $build.merged_at[0:10]}} else . end
    | if $s != "On hold" and ($r.question == "" or ($r.question | startswith(auto))) and $r.question != $q
      then .["Question for you"] = ($q | text_value) else . end'
}

# One row per stream, lowest Order first.
#   spec:  Ready for spec, unless the stream already has a spec being written
#   build: Spec approved, spec merged, Needs first live, unless the stream
#          already has an item being built or waiting for its build PR
# Private rows are left alone: starting one would copy it to a GitHub issue.
cmd_pick() {
  jq -r --arg kind "${1:?spec or build}" "$JQ_LIB"'
    .rows as $rows
    | (if $kind == "spec" then {from: "Ready for spec", busy: ["Spec being written"]}
       else {from: "Spec approved", busy: ["Being built", "Build PR raised"]} end) as $k
    | $rows | group_by(.stream)[]
    | select(any(.[]; .status as $s | $k.busy | index($s)) | not)
    | map(select(.status == $k.from and (.private | not) and (.issue != null or .issue_url == "")
        and ($kind == "spec" or (.issue != null and .spec_state == "Merged" and needs($rows) == "met"))))
    | sort_by(.order == null, .order, .no == null, .no) | .[0] // empty | .id'
}

cmd_blocks() {  # {results: [block with optional .children_md]} -> Markdown
  jq -r '
    def md: map(
      (.plain_text) as $t
      | if .annotations.code then "`\($t)`" else $t end) | join("");
    [ .results[] | .type as $type | .[$type] as $b | ($b.rich_text // [] | md) as $t
      | (if $type == "paragraph" then $t
         elif $type == "heading_1" or $type == "heading_2" then "## " + $t
         elif $type == "heading_3" or $type == "heading_4" then "### " + $t
         elif $type == "bulleted_list_item" or $type == "toggle" then "- " + $t
         elif $type == "numbered_list_item" then "1. " + $t
         elif $type == "to_do" then "- [\(if $b.checked then "x" else " " end)] " + $t
         elif $type == "quote" then "> " + ($t | gsub("\n"; "\n> "))
         elif $type == "code" then "```\n" + ([$b.rich_text[].plain_text] | join("")) + "\n```"
         elif $type == "divider" then "---"
         elif $type == "callout" then ""   # the template hint, not content
         elif $type == "bookmark" or $type == "link_preview" or $type == "embed" then $b.url
         else "_(\($type | gsub("_"; " ")): see the Notion page)_" end)
        + (if (.children_md // "") == "" then "" else "\n" + (.children_md | split("\n") | map("  " + .) | join("\n")) end) ]
    | map(select(. != "")) | join("\n\n")
    # No @mention may ping anyone on GitHub.
    | gsub("@(?<n>[A-Za-z0-9])"; "@\u2060" + .n)'
}

cmd_schema_problems() {
  jq -r '
    {Item: "title", No: "number", Status: "status", Stream: "select", Order: "number",
     "What and why": "rich_text", "Needs first": "rich_text", "Question for you": "rich_text",
     "Picked by": "select", "Picked at": "date", "GitHub issue": "url",
     "Spec PR": "url", "Spec PR state": "select", "Build PR": "url", "Build PR state": "select",
     "Live since": "date"} as $want
    | ["Idea", "Ready for spec", "Spec being written", "Spec PR raised", "Spec approved",
       "Being built", "Build PR raised", "Live", "On hold", "Dropped"] as $statuses
    | .properties as $p
    | ($want | to_entries[] | select($p[.key].type != .value)
       | "Property \"\(.key)\" should be of type \(.value), but is \($p[.key].type // "missing").")
    , ($p.Status.status.options // [] | map(.name)) as $have
      | (select($p.Status.type == "status") | $statuses - $have | .[] | "Status has no option \"\(.)\".")'
}

# ---------------------------------------------------------------- Notion ----

notion() {  # notion METHOD PATH [JSON]
  local method=$1 path=$2 out code file="$NOTION_TMP/response.$BASHPID"
  local args=(-sS --retry 4 --max-time 30 -X "$method"
    -H "Authorization: Bearer $NOTION_TOKEN" -H "Notion-Version: 2025-09-03" -H "Content-Type: application/json")
  [[ $# -ge 3 ]] && args+=(--data-binary "$3")
  # Into a file: with --retry, stdout would also contain the failed attempts.
  code=$(curl "${args[@]}" -o "$file" -w '%{http_code}' "${NOTION_API_URL:-https://api.notion.com}/v1/$path") || return 1
  out=$(cat "$file")
  if [[ $code != 2* ]]; then
    echo "::error::Notion $method $path failed ($code): $(jq -r '.message // "no message"' <<<"$out" 2>/dev/null || echo "not JSON")" >&2
    return 1
  fi
  printf '%s' "$out"
}

set_properties() { notion PATCH "pages/$1" "$(jq -nc --argjson p "$2" '{properties: $p}')" >/dev/null; }

load_rows() {  # writes $NOTION_TMP/rows.json
  local cursor="" page
  : >"$NOTION_TMP/pages.jsonl"
  while :; do
    page=$(notion POST "data_sources/$NOTION_DATA_SOURCE_ID/query" \
      "$(jq -nc --arg c "$cursor" '{page_size: 100} + (if $c == "" then {} else {start_cursor: $c} end)')")
    printf '%s\n' "$page" >>"$NOTION_TMP/pages.jsonl"
    cursor=$(jq -r 'if .has_more then .next_cursor else "" end' <<<"$page")
    [[ -z $cursor ]] && break
  done
  jq -sc '{results: (map(.results) | add)}' "$NOTION_TMP/pages.jsonl" | cmd_normalize >"$NOTION_TMP/rows.json"
}

page_markdown() {  # BLOCK_ID [DEPTH]
  local id=$1 depth=${2:-0} cursor="" page child md
  while :; do
    page=$(notion GET "blocks/$id/children?page_size=100${cursor:+&start_cursor=$cursor}") || return 1
    if ((depth < 3)); then
      while read -r child; do
        [[ -z $child ]] && continue
        md=$(page_markdown "$child" $((depth + 1))) || return 1
        page=$(jq -c --arg id "$child" --arg md "$md" '(.results[] | select(.id == $id)).children_md = $md' <<<"$page")
      done < <(jq -r '.results[] | select(.has_children and .type != "callout" and .type != "child_page" and .type != "child_database") | .id' <<<"$page")
    fi
    cmd_blocks <<<"$page"
    cursor=$(jq -r 'if .has_more then .next_cursor else "" end' <<<"$page")
    [[ -z $cursor ]] && break
    echo
  done
}

# ---------------------------------------------------------------- GitHub ----

load_prs() {  # the 300 most recently updated PRs -> $NOTION_TMP/prs.json
  local page n
  : >"$NOTION_TMP/prs.jsonl"
  for page in 1 2 3; do
    gh api "repos/$REPO/pulls?state=all&sort=updated&direction=desc&per_page=100&page=$page" >"$NOTION_TMP/prs-page.json"
    cat "$NOTION_TMP/prs-page.json" >>"$NOTION_TMP/prs.jsonl"
    n=$(jq length "$NOTION_TMP/prs-page.json")
    ((n < 100)) && break
  done
  jq -sc 'add // []' "$NOTION_TMP/prs.jsonl" | cmd_normalize_prs >"$NOTION_TMP/prs.json"
}

row() { jq -c --arg id "$1" '.[] | select(.id == $id)' "$NOTION_TMP/rows.json"; }

open_questions() {  # ISSUE -> the Research Agent's latest questions as JSON
  gh api --paginate "repos/$REPO/issues/$1/comments?per_page=100" \
    --jq '.[] | select(.user.type == "Bot" and (.body | contains("### Questions from the Research Agent"))) | .body | @json' \
    | tail -n1 | jq -r . | bash "$HERE/spec-slack.sh" parse-questions
}

# --------------------------------------------------------------- commands ---

cmd_check() {
  local source problems
  source=$(notion GET "data_sources/$NOTION_DATA_SOURCE_ID")
  problems=$(cmd_schema_problems <<<"$source")
  if [[ -n $problems ]]; then
    echo "::error::The Notion roadmap is missing something. See docs/NOTION_SETUP.md."
    echo "$problems"
    return 1
  fi
  echo "Notion roadmap is readable and has every field."
}

cmd_catch_up_row() {  # one row; runs in its own process
  local r status issue labels='[]' questions='[]' patch spec_no no
  r=$(row "$1")
  status=$(jq -r .status <<<"$r")
  issue=$(jq -r '.issue // empty' <<<"$r")
  if [[ -n $issue && ($status == "Spec being written" || $status == "Being built") ]]; then
    labels=$(gh api "repos/$REPO/issues/$issue" --jq '[.labels[].name]')
    if jq -e 'index("needs-clarification")' <<<"$labels" >/dev/null; then questions=$(open_questions "$issue"); fi
  fi
  patch=$(jq -nc --argjson row "$r" --slurpfile rows "$NOTION_TMP/rows.json" --slurpfile prs "$NOTION_TMP/prs.json" \
    --argjson labels "$labels" --argjson questions "${questions:-[]}" --arg url "$SERVER/$REPO/actions" \
    '{row: $row, rows: $rows[0], prs: $prs[0], labels: $labels, questions: $questions, now: now, actions_url: $url}' | cmd_derive)

  # "No" is the number of the spec folder, so it comes from the spec PR.
  spec_no=$(jq -r --argjson p "$patch" 'if .no == null then ($p["Spec PR"].url // .spec_url) else "" end' <<<"$r")
  if [[ $spec_no == "$SERVER/$REPO/pull/"* ]]; then
    no=$(gh api "repos/$REPO/pulls/${spec_no##*/}/files?per_page=100" \
      --jq '[.[].filename | capture("^specs/(?<n>[0-9]+)-").n][0] // empty')
    [[ -n $no ]] && patch=$(jq -c --arg n "$no" '.No = {number: ($n | tonumber)}' <<<"$patch")
  fi

  [[ $patch == '{}' ]] && return 0
  set_properties "$1" "$patch"
  echo "Updated \"$(jq -r .item <<<"$r")\": $(jq -r 'keys | join(", ")' <<<"$patch")"
}

cmd_catch_up() {
  local only=${1:-} id failed=0
  load_rows
  load_prs
  while read -r id; do
    [[ -z $id ]] && continue
    # A separate process per row: one broken row does not stop the rest.
    bash "$SELF" catch-up-row "$id" || { echo "::error::Could not update row $id."; failed=1; }
  done < <(jq -r --arg only "$only" '.[]
    | select(.status | IN("Idea", "Live", "Dropped") | not)
    | select(.issue != null and ($only == "" or .issue == ($only | tonumber)) or ($only == "" and .issue_url == "" and .status != "Ready for spec")) | .id' "$NOTION_TMP/rows.json")
  return "$failed"
}

claim() {  # KIND ROW_JSON: mark it picked before anything else happens
  jq -nc --arg kind "$1" --argjson r "$2" "$JQ_LIB"'
    {Status: {status: {name: (if $kind == "spec" then "Spec being written" else "Being built" end)}},
     "Picked by": ((if $kind == "spec" then "Spec writer" else "Implementer" end) | option),
     "Picked at": {date: {start: (now | todate)}}}
    + (if $r.question | startswith(auto) then {"Question for you": ("" | text_value)} else {} end)'
}

cmd_started() {
  local issue=${1:?issue} label=${2:?label} kind r
  case $label in needs-spec) kind=spec ;; spec-approved) kind=build ;; *) return 0 ;; esac
  load_rows
  r=$(jq -c --argjson i "$issue" '[.[] | select(.issue == $i and (.status | IN("Live", "Dropped") | not))][0] // empty' "$NOTION_TMP/rows.json")
  [[ -z $r ]] && { echo "Issue #$issue has no open roadmap item."; return 0; }
  set_properties "$(jq -r .id <<<"$r")" "$(claim "$kind" "$r")"
  echo "Marked \"$(jq -r .item <<<"$r")\" as picked."
}

create_issue() {  # ROW_JSON -> issue number
  local r=$1 content
  content=$(page_markdown "$(jq -r .id <<<"$r")") || return 1
  jq -nc --argjson r "$r" --arg content "$content" '
    def quiet: gsub("@(?<n>[A-Za-z0-9])"; "@\u2060" + .n);
    {title: $r.item[0:250],
     body: ((if $r.what == "" then "" else ($r.what | quiet) + "\n\n" end) + $content
            + "\n\n---\nFrom the roadmap in Notion: \($r.url)")[0:60000]}' \
    | gh api "repos/$REPO/issues" --input - --jq .number
}

cmd_start_row() {  # KIND ROW_ID; runs in its own process
  local kind=$1 id=$2 r issue workflow label from
  r=$(row "$id")
  issue=$(jq -r '.issue // empty' <<<"$r")
  if [[ $kind == spec ]]; then workflow=agent-research.lock.yml label=needs-spec from="Ready for spec"
  else workflow=agent-dev.lock.yml label=spec-approved from="Spec approved"; fi

  give_back() {  # the agent did not start: put the row back for the next run
    set_properties "$id" "$(jq -nc --arg s "$from" "$JQ_LIB"'
      {Status: {status: {name: $s}}, "Picked by": (null | option)}')" || true
  }
  # Claimed first, so a run that dies half-way never starts the same row twice.
  set_properties "$id" "$(claim "$kind" "$r")"
  if [[ -z $issue ]]; then
    issue=$(create_issue "$r") || { give_back; return 1; }
    set_properties "$id" "$(jq -nc --arg u "$SERVER/$REPO/issues/$issue" '{"GitHub issue": {url: $u}}')" || return 1
  fi
  # As in spec-slack.sh: gh-aw checks the repository role of aw_context.actor.
  gh workflow run "$workflow" --repo "$REPO" --ref "${DEFAULT_BRANCH:-main}" -f item_number="$issue" \
    -f aw_context="$(jq -nc --arg a "${NOTION_ACTOR:?NOTION_ACTOR is not set}" --arg n "$issue" --arg l "$label" \
      '{trigger_label: $l, actor: $a, item_type: "issue", item_number: $n}')" || { give_back; return 1; }
  echo "Started $workflow for \"$(jq -r .item <<<"$r")\" (#$issue)."
}

cmd_start() {
  local kind=${1:?spec or build} id failed=0 ids
  [[ $kind == spec || $kind == build ]] || { echo "start needs spec or build" >&2; return 2; }
  load_rows
  ids=$(jq -c '{rows: .}' "$NOTION_TMP/rows.json" | cmd_pick "$kind")
  [[ -z $ids ]] && { echo "Nothing to start ($kind)."; return 0; }
  while read -r id; do
    bash "$SELF" start-row "$kind" "$id" || { echo "::error::Could not start row $id."; failed=1; }
  done <<<"$ids"
  return "$failed"
}

main() {
  local cmd=${1:-}
  shift || true
  case $cmd in
    check | catch-up | started | start)
      : "${NOTION_TOKEN:?}" "${NOTION_DATA_SOURCE_ID:?}" "${REPO:?GITHUB_REPOSITORY is not set}"
      NOTION_TMP=$(mktemp -d)
      export NOTION_TMP
      trap 'rm -rf "$NOTION_TMP"' EXIT ;;
  esac
  case $cmd in
    normalize) cmd_normalize ;;
    normalize-prs) cmd_normalize_prs ;;
    derive) cmd_derive ;;
    pick) cmd_pick "$@" ;;
    blocks) cmd_blocks ;;
    schema-problems) cmd_schema_problems ;;
    check) cmd_check ;;
    catch-up) cmd_catch_up "$@" ;;
    catch-up-row) cmd_catch_up_row "$@" ;;
    started) cmd_started "$@" ;;
    start) cmd_start "$@" ;;
    start-row) cmd_start_row "$@" ;;
    *) sed -n '2,29p' "$SELF"; exit 2 ;;
  esac
}

main "$@"
