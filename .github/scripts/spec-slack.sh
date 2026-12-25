#!/usr/bin/env bash
# One Slack channel per spec: the Research Agent's questions go to Slack,
# answers come back to the issue, and the agent is restarted.
#
# Used by spec-slack.yml, spec-slack-sync.yml and agent-notify.yml. Plain
# bash + jq + curl + gh, no agent and no AI credits. The GitHub issue stays the
# source of truth: Slack is only where people read and answer.
#
# Pure commands (stdin/env in, stdout out; covered by test-spec-slack.sh):
#   channel-name PREFIX ISSUE TITLE   Slack-safe channel name
#   parse-questions                   agent comment (stdin) -> questions JSON
#   collect-answers                   Slack data JSON (stdin) -> answers JSON
#   answers-comment                   answers JSON (stdin) -> issue comment
#   clean-slack-text                  Slack mrkdwn (stdin) -> plain text
#   pr-issue                          $PR_BODY -> linked issue number
#
# Commands that call Slack and GitHub:
#   route                  print channel=<id> for $ISSUE or $PR_BODY
#   open-round ISSUE       create/reuse the channel, post the questions
#   resumed ISSUE          someone re-added ready-for-spec on GitHub
#   sync                   copy finished answers back, restart the agent
#   sync-one ISSUE         the same for one issue (sync runs it per issue)
#   close ISSUE            say goodbye and archive the channel
#
# Shared mode: with SLACK_SPEC_THREADS=true and SLACK_CHANNEL_SPECS set, no
# channel is created per spec. Each round is posted to SLACK_CHANNEL_SPECS
# instead, "done" is read from the round's own thread, and the channel is
# never archived.
#
# Environment: SLACK_BOT_TOKEN, SLACK_HOME_CHANNEL, SLACK_APP_PREFIX,
# SLACK_SPEC_CHANNEL_PRIVATE, SLACK_SPEC_THREADS, SLACK_CHANNEL_SPECS,
# SLACK_USER_MAP, SLACK_APPROVERS, GH_TOKEN,
# GITHUB_REPOSITORY. Untrusted text (issue titles, questions, Slack replies)
# only ever travels through jq --arg and curl --data-urlencode.
set -euo pipefail

STATE_MARK='<!-- spec-slack-state'
QUESTIONS_HEADING='### Questions from the Research Agent'
ANSWERS_HEADING='### Answers from Slack'
SYNC_WORKFLOW='spec-slack-sync.yml'
RESEARCH_WORKFLOW='agent-research.lock.yml'

# ---------------------------------------------------------------- pure jq ---

JQ_LIB='
def esc: gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;");
def trim: gsub("^\\s+|\\s+$"; "");
# Slack ID -> GitHub login, people only (U.../W...), from SLACK_USER_MAP.
def reverse_map: to_entries
  | map(select((.key | startswith("team:") | not) and (.value | type == "string") and (.value | test("^[UW][A-Z0-9]+$"))))
  | map({key: .value, value: .key}) | from_entries;
# Slack mrkdwn -> plain text that cannot @mention anyone on GitHub.
def clean($rev):
  gsub("<@(?<u>[UW][A-Z0-9]+)(\\|[^>]*)?>"; "@" + ($rev[.u] // "someone"))
  | gsub("<#C[A-Z0-9]+\\|(?<c>[^>]*)>"; "#" + .c)
  | gsub("<!subteam\\^[A-Z0-9]+(\\|(?<g>[^>]*))?>"; (.g // "@group"))
  | gsub("<!(?<x>[a-z]+)[^>]*>"; "@" + .x)
  | gsub("<(?<url>(https?|mailto):[^|>]+)\\|(?<t>[^>]+)>"; .t + " (" + .url + ")")
  | gsub("<(?<url>(https?|mailto):[^>]+)>"; .url)
  | gsub("&lt;"; "<") | gsub("&gt;"; ">") | gsub("&amp;"; "&")
  | gsub("@(?<n>[A-Za-z0-9])"; "@⁠" + .n)
  | trim;
'

cmd_channel_name() {
  local prefix=${1:?prefix} issue=${2:?issue} title=${3:-}
  jq -rn --arg p "$prefix" --arg i "$issue" --arg t "$title" '
    def slug: ascii_downcase | gsub("[^a-z0-9]+"; "-") | gsub("^-+|-+$"; "");
    ("\($p | slug)-spec-\($i)") as $head
    | ($t | slug) as $s
    | if $s == "" then $head
      else "\($head)-\($s)"[0:80] | gsub("-+$"; "") end'
}

# Agent comment -> [{id, text, options: [{key, text, recommended}]}]
# Expected shape (see agent-research.md):
#   **Q1. Question text?**
#   - A: option one (recommended)
#   - B: option two
# Anything after "<details" (the saved draft spec) is ignored.
cmd_parse_questions() {
  jq -Rs "$JQ_LIB"'
    split("<details")[0] | split("\n")
    | reduce .[] as $l ([];
        if ($l | test("^\\s*([-*]\\s+)?(\\*\\*)?Q[0-9]+[.:)]")) then
          ($l | capture("Q(?<n>[0-9]+)[.:)]\\s*(?<t>.*)$")) as $c
          | . + [{id: "Q\($c.n)", text: ($c.t | gsub("\\*\\*"; "") | trim), options: []}]
        elif length > 0 and ($l | test("^\\s*[-*]\\s+(\\*\\*)?[A-Z](\\*\\*)?[:.)](\\*\\*)?\\s")) then
          ($l | capture("^\\s*[-*]\\s+(\\*\\*)?(?<k>[A-Z])(\\*\\*)?[:.)](\\*\\*)?\\s*(?<t>.*)$")) as $o
          | .[-1].options += [{
              key: $o.k,
              text: ($o.t | gsub("\\s*[(_*]*recommended[)_*]*"; ""; "i") | gsub("\\*\\*"; "") | trim),
              recommended: ($o.t | test("recommended"; "i"))
            }]
        else . end)
    | map(select(.text != ""))[0:10]'
}

# Input: {questions: [{id, text, ts}], replies: {ts: [msg]}, reactions: [{name, users}],
#         history: [msg], user_map: {...}}
# Output: {done, done_by, answers: [{id, text, replies: [{login, text}]}]}
# Only people in SLACK_USER_MAP count, both as answerers and for "done".
cmd_collect_answers() {
  jq "$JQ_LIB"'
    (.user_map | reverse_map) as $rev
    | def human: select((.bot_id // null) == null and ((.subtype // "") == "" or .subtype == "thread_broadcast") and ($rev[.user // ""] != null));
      ([(.reactions // [])[] | select(.name | test("^(white_check_mark|heavy_check_mark|ballot_box_with_check)$")) | .users[]] | map(select($rev[.] != null))) as $ticks
    | ([(.history // [])[] | human | select(.text | ascii_downcase | test("^\\s*(done|ready|send it)[.!]*\\s*$")) | .user]) as $dones
    | (.replies // {}) as $r
    | {
        done: (($ticks + $dones) | length > 0),
        done_by: (($ticks + $dones)[0] // null | if . == null then null else $rev[.] end),
        answers: [ .questions[] | . as $q | {
          id, text,
          replies: [ ($r[$q.ts] // [])[] | select(.ts != $q.ts) | human
                     | {login: $rev[.user], text: (.text | clean($rev))} | select(.text != "") ]
        }]
      }'
}

# Input: collect-answers output + {issue, channel_name}. Output: Markdown.
cmd_answers_comment() {
  jq -r --arg h "$ANSWERS_HEADING" '
    def quote: split("\n") | map("> " + .) | join("\n");
    [ $h,
      "",
      "Copied from Slack channel `#\(.channel_name)`\(if .done_by then ", marked done by @\(.done_by)" else "" end). The Research Agent has been restarted.",
      "",
      ( .answers[] |
        "**\(.id). \(.text)**",
        "",
        ( if (.replies | length) == 0 then "_No answer in Slack. Use the recommended option, or keep it as an open question._"
          else (.replies[] | "\(.text[0:3000] | quote)\n— @\(.login)\n") end ),
        "" )
    ] | join("\n") | .[0:60000]'
}

cmd_clean_slack_text() {
  jq -Rsr --argjson map "$(user_map)" "$JQ_LIB"'clean($map | reverse_map)'
}

cmd_pr_issue() {
  { grep -oiE '(close[sd]?|fix(e[sd])?|resolve[sd]?|spec for|refs?)[: ]+#[0-9]+' <<<"${PR_BODY:-}" || true; } \
    | head -n1 | grep -oE '[0-9]+$' || true
}

# ----------------------------------------------------------------- Slack ---

slack() {  # slack METHOD key=value...   prints the JSON response, fails on ok:false
  local method=$1 resp kv
  shift
  local args=()
  for kv in "$@"; do args+=(--data-urlencode "$kv"); done
  resp=$(curl -sS --retry 3 --max-time 30 -X POST "${SLACK_API_URL:-https://slack.com/api}/$method" \
    -H "Authorization: Bearer $SLACK_BOT_TOKEN" "${args[@]}")
  if [[ $(jq -r '.ok // false' <<<"$resp" 2>/dev/null) != true ]]; then
    echo "::warning::Slack $method failed: $(jq -r '.error // "no response"' <<<"$resp" 2>/dev/null || echo "$resp")" >&2
    printf '%s' "$resp"
    return 1
  fi
  printf '%s' "$resp"
}

user_map() { jq -c 'if type == "object" then . else {} end' <<<"${SLACK_USER_MAP:-}" 2>/dev/null || echo '{}'; }

# GitHub logins / team:slugs / raw IDs -> Slack user IDs (groups expanded).
slack_people() {
  local map name id
  map=$(user_map)
  for name in "$@"; do
    [[ -z $name ]] && continue
    id=$(jq -r --arg n "$name" '.[$n] // $n' <<<"$map")
    if [[ $id =~ ^[UW][A-Z0-9]+$ ]]; then echo "$id"
    elif [[ $id =~ ^S[A-Z0-9]+$ ]]; then
      slack usergroups.users.list "usergroup=$id" 2>/dev/null | jq -r '.users[]?' || true
    fi
  done | sort -u
}

# ---------------------------------------------------------------- GitHub ---

repo() { echo "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is not set}"; }

state_comment() {  # ISSUE -> {"id":..,"state":{..}} or nothing
  gh api --paginate "repos/$(repo)/issues/$1/comments?per_page=100" \
    --jq ".[] | select(.user.type == \"Bot\" and (.body | contains(\"$STATE_MARK\"))) | {id, body} | @json" \
    | tail -n1 \
    | jq -c 'select(. != null) | {id, state: (.body | capture("<!-- spec-slack-state (?<j>\\{.*?\\}) -->").j | fromjson)}' 2>/dev/null || true
}

save_state() {  # ISSUE STATE_JSON [COMMENT_ID]
  local issue=$1 state=$2 id=${3:-} body
  body=$(jq -r --arg mark "$STATE_MARK" '
    "Clarifying questions for this issue are mirrored to Slack: **#\(.name)**. Answers given there are copied back here before the agent restarts.\n\n\($mark) \(tojson | gsub("-->"; "--\\u003e")) -->"' <<<"$state")
  if [[ -n $id ]]; then
    gh api -X PATCH "repos/$(repo)/issues/comments/$id" -f body="$body" >/dev/null
  else
    gh api "repos/$(repo)/issues/$issue/comments" -f body="$body" >/dev/null
  fi
}

issue_json() { gh api "repos/$(repo)/issues/$1" --jq '{number, title, html_url, author: .user.login, state, labels: [.labels[].name]}'; }

latest_questions_comment() {
  gh api --paginate "repos/$(repo)/issues/$1/comments?per_page=100" \
    --jq ".[] | select(.user.type == \"Bot\" and (.body | contains(\"$QUESTIONS_HEADING\"))) | {id, html_url, body} | @json" \
    | tail -n1
}

workflow_toggle() {  # enable|disable WORKFLOW
  gh workflow "$1" "$2" --repo "$(repo)" >/dev/null 2>&1 \
    && echo "Workflow $2: $1d" || echo "::notice::Could not $1 $2 (needs actions: write)."
}

# --------------------------------------------------------------- commands ---

cmd_route() {  # channel=<spec channel or home channel>
  local issue=${ISSUE:-} st ch=""
  [[ -z $issue && -n ${PR_BODY:-} ]] && issue=$(cmd_pr_issue)
  if [[ -n $issue && -n ${SLACK_BOT_TOKEN:-} ]]; then
    st=$(state_comment "$issue")
    ch=$(jq -r '.state.channel // empty' <<<"${st:-null}" 2>/dev/null || true)
  fi
  echo "channel=${ch:-${SLACK_HOME_CHANNEL:-}}"
}

shared_mode() { [[ ${SLACK_SPEC_THREADS:-false} == true && -n ${SLACK_CHANNEL_SPECS:-} ]]; }

# Post into a round's thread in shared mode, at the channel's top level otherwise.
post_round() {  # STATE_JSON TEXT
  local state=$1 text=$2 args=()
  args=("channel=$(jq -r .channel <<<"$state")" "text=$text" unfurl_links=false)
  [[ $(jq -r '.shared // false' <<<"$state") == true ]] && args+=("thread_ts=$(jq -r .header_ts <<<"$state")")
  slack chat.postMessage "${args[@]}"
}

ensure_channel() {  # ISSUE ISSUE_JSON STATE_JSON -> prints {channel, name, shared}
  local issue=$1 info=$2 state=$3 ch name base n resp private
  if shared_mode; then
    ch=$SLACK_CHANNEL_SPECS
    name=$(slack conversations.info "channel=$ch" 2>/dev/null | jq -r '.channel.name // empty') || true
    jq -nc --arg c "$ch" --arg n "${name:-$ch}" '{channel: $c, name: $n, shared: true}'
    return
  fi
  ch=$(jq -r '.channel // empty' <<<"$state")
  name=$(jq -r '.name // empty' <<<"$state")
  if [[ -n $ch ]]; then
    if resp=$(slack conversations.info "channel=$ch" 2>/dev/null) && [[ $(jq -r '.channel.is_archived' <<<"$resp") == false ]]; then
      jq -nc --arg c "$ch" --arg n "$name" '{channel: $c, name: $n, shared: false}'
      return
    fi
    echo "Channel $ch is archived or gone; creating a new one." >&2
  fi
  base=$(cmd_channel_name "${SLACK_APP_PREFIX:-${GITHUB_REPOSITORY#*/}}" "$issue" "$(jq -r .title <<<"$info")")
  private=$([[ ${SLACK_SPEC_CHANNEL_PRIVATE:-false} == true ]] && echo true || echo false)
  for n in "" 2 3 4 5 6 7 8 9; do
    name=$base
    [[ -n $n ]] && name="${base:0:$((80 - ${#n} - 1))}" && name="${name%-}-$n"
    if resp=$(slack conversations.create "name=$name" "is_private=$private" 2>/dev/null); then
      ch=$(jq -r .channel.id <<<"$resp")
      slack conversations.setPurpose "channel=$ch" \
        "purpose=repo: $(repo) · issue: #$issue · $(jq -r .html_url <<<"$info")" >/dev/null 2>&1 || true
      jq -nc --arg c "$ch" --arg n "$name" '{channel: $c, name: $n, shared: false}'
      return
    fi
    [[ $(jq -r .error <<<"$resp") == name_taken ]] || { echo "Could not create #$name: $(jq -r .error <<<"$resp")" >&2; return 1; }
  done
  echo "Could not find a free channel name for #$base" >&2
  return 1
}

cmd_open_round() {
  local issue=${1:?issue} info st state comment_id qc qs count people ch name shared pings header resp header_ts posted q qts i
  info=$(issue_json "$issue")
  st=$(state_comment "$issue")
  state=$(jq -c '.state // {}' <<<"${st:-null}")
  comment_id=$(jq -r '.id // empty' <<<"${st:-null}")

  qc=$(latest_questions_comment "$issue")
  if [[ -z $qc ]]; then
    echo "::warning::No '$QUESTIONS_HEADING' comment on #$issue; nothing to post."
    return 0
  fi
  # waiting-for-you is also used for other questions, which are on the issue.
  if [[ ${REPOST:-false} != true && $(jq .id <<<"$qc") == "$(jq '.questions_comment // 0' <<<"$state")" ]]; then
    echo "The agent has no new questions on #$issue; nothing to post."
    return 0
  fi
  qs=$(jq -r .body <<<"$qc" | cmd_parse_questions)
  count=$(jq length <<<"$qs")

  resp=$(ensure_channel "$issue" "$info" "$state")
  ch=$(jq -r .channel <<<"$resp")
  name=$(jq -r .name <<<"$resp")
  shared=$(jq -r .shared <<<"$resp")

  mapfile -t people < <(slack_people "$(jq -r .author <<<"$info")" ${SLACK_APPROVERS:-})
  if ((${#people[@]})); then
    slack conversations.invite "channel=$ch" "users=$(IFS=,; echo "${people[*]}")" force=true >/dev/null 2>&1 || true
  fi
  pings=""
  ((${#people[@]})) && pings=$(printf '<@%s> ' "${people[@]}")

  header=$(jq -rn --argjson i "$info" --argjson n "$count" --arg url "$(jq -r .html_url <<<"$qc")" --arg pings "$pings" --argjson shared "$shared" "$JQ_LIB"'
    "*Issue #\($i.number): \($i.title | esc)*\n"
    + (if $n > 0 then "The Research Agent has \($n) question\(if $n == 1 then "" else "s" end). Reply in the thread under each question with a letter or your own words."
       else "The Research Agent has questions it could not list one by one. Read them on GitHub and reply in this thread." end)
    + "\nWhen you are finished, reply `done` \(if $shared then "in this message'"'"'s thread" else "in the channel" end) or react :white_check_mark: to this message. Answers are copied to the issue within about 10 minutes and the agent restarts."
    + "\n<\($url)|Read the questions on GitHub>"
    + (if $pings != "" then "\n" + $pings else "" end)')
  header_ts=$(slack chat.postMessage "channel=$ch" "text=$header" unfurl_links=false | jq -r .ts)

  posted='[]'
  if ((count == 0)); then
    posted=$(jq -nc --arg ts "$header_ts" '[{id: "Questions", text: "See the comment on GitHub", ts: $ts}]')
  fi
  for ((i = 0; i < count; i++)); do
    q=$(jq -c ".[$i]" <<<"$qs")
    qts=$(slack chat.postMessage "channel=$ch" unfurl_links=false "text=$(jq -r --arg tag "$([[ $shared == true ]] && echo "#$issue " || true)" "$JQ_LIB"'
      "*\($tag)\(.id).* \(.text | esc)"
      + (if (.options | length) > 0 then "\n" + (.options | map("• *\(.key)* \(.text | esc)\(if .recommended then " _(recommended)_" else "" end)") | join("\n")) else "" end)
      + "\n_Reply in this thread._"' <<<"$q")" | jq -r .ts)
    posted=$(jq -c --argjson q "$q" --arg ts "$qts" '. + [{id: $q.id, text: $q.text, ts: $ts}]' <<<"$posted")
  done

  state=$(jq -c --arg ch "$ch" --arg name "$name" --argjson shared "$shared" --arg ts "$header_ts" --argjson qs "$posted" --argjson cid "$(jq .id <<<"$qc")" '
    {channel: $ch, name: $name, shared: $shared, round: ((.round // 0) + 1), status: "waiting", header_ts: $ts, questions_comment: $cid, questions: $qs}' <<<"$state")
  save_state "$issue" "$state" "$comment_id"
  workflow_toggle enable "$SYNC_WORKFLOW"
  echo "Posted $count question(s) for #$issue to #$name ($ch)."
}

cmd_resumed() {  # ready-for-spec re-added on GitHub: stop waiting for Slack
  local issue=${1:?issue} st state id
  st=$(state_comment "$issue")
  [[ -z $st ]] && return 0
  state=$(jq -c .state <<<"$st"); id=$(jq -r .id <<<"$st")
  [[ $(jq -r .status <<<"$state") == waiting ]] || return 0
  save_state "$issue" "$(jq -c '.status = "resumed_on_github"' <<<"$state")" "$id"
  gh api -X DELETE "repos/$(repo)/issues/$issue/labels/waiting-for-you" >/dev/null 2>&1 || true
  post_round "$state" \
    "Restarted from GitHub (ready-for-spec was added again). Answers from the issue are used; replies here are no longer collected for this round." >/dev/null || true
}

cmd_sync() {
  if [[ -z ${SLACK_BOT_TOKEN:-} ]]; then
    echo "SLACK_BOT_TOKEN is not set; turning this workflow off."
    workflow_toggle disable "$SYNC_WORKFLOW"
    return 0
  fi
  local issues issue out waiting=0 failed=0
  issues=$(gh api "repos/$(repo)/issues?state=open&labels=waiting-for-you&per_page=100" --jq '.[] | select(.pull_request == null) | .number')
  for issue in $issues; do
    # A separate process per issue: one broken issue does not stop the rest.
    if out=$(bash "$0" sync-one "$issue"); then
      echo "$out"
      [[ ${out##*$'\n'} == "#$issue: waiting" ]] && waiting=$((waiting + 1))
    else
      echo "$out"
      echo "::error::Could not sync #$issue."
      failed=1
      waiting=$((waiting + 1))
    fi
  done
  if ((waiting == 0)); then
    echo "Nothing left to wait for; turning this workflow off until the next questions arrive."
    workflow_toggle disable "$SYNC_WORKFLOW"
  fi
  return "$failed"
}

cmd_sync_one() {
  local issue=${1:?issue} st state id ch input result login run_url comment qts
  st=$(state_comment "$issue")
  [[ -z $st ]] && { echo "#$issue: no Slack channel"; return 0; }
  state=$(jq -c .state <<<"$st"); id=$(jq -r .id <<<"$st")
  [[ $(jq -r .status <<<"$state") == waiting ]] || { echo "#$issue: not waiting"; return 0; }
  ch=$(jq -r .channel <<<"$state")

  local reactions history
  reactions=$(slack reactions.get "channel=$ch" "timestamp=$(jq -r .header_ts <<<"$state")" full=true | jq -c '.message.reactions // []')
  if [[ $(jq -r '.shared // false' <<<"$state") == true ]]; then
    # Shared channel: only the round's own thread counts, not other specs' "done".
    history=$(slack conversations.replies "channel=$ch" "ts=$(jq -r .header_ts <<<"$state")" limit=200 | jq -c '.messages // []')
  else
    history=$(slack conversations.history "channel=$ch" "oldest=$(jq -r .header_ts <<<"$state")" limit=200 | jq -c '.messages // []')
  fi
  input=$(jq -nc --argjson s "$state" --argjson map "$(user_map)" --argjson reactions "$reactions" --argjson history "$history" \
    '{questions: $s.questions, reactions: $reactions, history: $history, user_map: $map, replies: {}}')
  while read -r qts; do
    local msgs
    msgs=$(slack conversations.replies "channel=$ch" "ts=$qts" limit=200 | jq -c '.messages // []')
    input=$(jq -c --arg ts "$qts" --argjson m "$msgs" '.replies[$ts] = $m' <<<"$input")
  done < <(jq -r '.questions[].ts' <<<"$state" | sort -u)

  result=$(cmd_collect_answers <<<"$input")
  if [[ $(jq -r .done <<<"$result") != true ]]; then
    echo "#$issue: waiting"
    return 0
  fi

  login=$(jq -r .done_by <<<"$result")
  comment=$(jq --arg n "$(jq -r .name <<<"$state")" --argjson i "$issue" '. + {channel_name: $n, issue: $i}' <<<"$result" | cmd_answers_comment)
  gh api "repos/$(repo)/issues/$issue/comments" -f body="$comment" >/dev/null
  gh api -X DELETE "repos/$(repo)/issues/$issue/labels/waiting-for-you" >/dev/null 2>&1 || true
  save_state "$issue" "$(jq -c --arg by "$login" '.status = "answered" | .answered_by = $by' <<<"$state")" "$id"

  # A dispatch made with GITHUB_TOKEN does start workflows. gh-aw then checks
  # the repository role of aw_context.actor (the person who said "done"),
  # not of the bot, so only people with write access can restart the agent.
  run_url="${GITHUB_SERVER_URL:-https://github.com}/$(repo)/actions/workflows/$RESEARCH_WORKFLOW"
  if gh workflow run "$RESEARCH_WORKFLOW" --repo "$(repo)" -f item_number="$issue" \
      -f aw_context="$(jq -nc --arg a "$login" --arg n "$issue" '{trigger_label: "ready-for-spec", actor: $a, item_type: "issue", item_number: $n}')"; then
    post_round "$state" \
      "Thanks <@$(jq -r --arg l "$login" '.[$l] // empty' <<<"$(user_map)")>. Answers are on the issue and the Research Agent has restarted. <$run_url|Follow the run>" >/dev/null || true
  else
    post_round "$state" \
      "Answers are on the issue, but the agent could not be restarted automatically. Add the ready-for-spec label to the issue to restart it." >/dev/null || true
  fi
  echo "#$issue: answers copied, agent restarted for $login"
}

cmd_close() {
  local issue=${1:?issue} st ch
  st=$(state_comment "$issue")
  ch=$(jq -r '.state.channel // empty' <<<"${st:-null}")
  [[ -z $ch ]] && return 0
  if [[ $(jq -r '.state.shared // false' <<<"$st") == true ]]; then
    post_round "$(jq -c .state <<<"$st")" "Issue #$issue is closed." >/dev/null || true
    return 0
  fi
  slack chat.postMessage "channel=$ch" "text=Issue #$issue is closed. Archiving this channel; its history stays searchable." >/dev/null || true
  slack conversations.archive "channel=$ch" >/dev/null || true
}

main() {
  local cmd=${1:-}
  shift || true
  case $cmd in
    channel-name) cmd_channel_name "$@" ;;
    parse-questions) cmd_parse_questions ;;
    collect-answers) cmd_collect_answers ;;
    answers-comment) cmd_answers_comment ;;
    clean-slack-text) cmd_clean_slack_text ;;
    pr-issue) cmd_pr_issue ;;
    route) cmd_route ;;
    open-round) cmd_open_round "$@" ;;
    resumed) cmd_resumed "$@" ;;
    sync) cmd_sync ;;
    sync-one) cmd_sync_one "$@" ;;
    close) cmd_close "$@" ;;
    *) sed -n '2,30p' "$0"; exit 2 ;;
  esac
}

main "$@"
