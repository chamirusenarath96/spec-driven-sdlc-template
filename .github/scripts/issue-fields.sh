#!/usr/bin/env bash
# The answers of the Feature request form become labels, so the right agents
# work on the item. Used by issue-fields.yml. Plain bash + jq + gh, no AI.
#
#   "Does it change what people see?"  designs before the spec -> needs-design
#   "Research first?"                  yes                     -> needs-research
#   "Does it touch security?"          yes                     -> security-review
#   "Who does it?"                     a person                -> for-a-person
#   "Priority"                         high, normal, low       -> priority: …
#
# All of these only hold an item back or ask for more care, so anybody's answer
# counts, except Priority: it changes the order, so it counts only when the
# author has write access or more.
#
# Pure command (stdin in, stdout out; covered by test-issue-fields.sh):
#   labels              issue text -> {form: true|false, labels: [...], priority: "..."}
# Command that calls GitHub:
#   apply ISSUE         add the labels the answers ask for; never removes one
#
# Environment: GH_TOKEN, GITHUB_REPOSITORY.
set -euo pipefail

SELF=${BASH_SOURCE[0]}
REPO=${GITHUB_REPOSITORY:-}

cmd_labels() {
  jq -Rsc '
    def trim: gsub("^\\s+|\\s+$"; "");
    (split("\n") | map(rtrimstr("\r"))) as $l
    # The first non-empty line under the heading "### <question>".
    | def answer($q): [range($l | length) as $i
        | select($l[$i] | test("^###\\s") and (sub("^###\\s+"; "") | trim) == $q)
        | $l[$i + 1:] | map(select(test("\\S"))) | (.[0] // "") | trim][0] // ""
        | if . == "_No response_" then "" else . end;
      {form: ([$l[] | select(trim == "### What'"'"'s needed")] | length > 0),
       labels: ([
         (if answer("Does it change what people see?") | startswith("Yes: show me designs") then "needs-design" else empty end),
         (if answer("Research first?") | startswith("Yes") then "needs-research" else empty end),
         (if answer("Does it touch security?") | startswith("Yes") then "security-review" else empty end),
         (if answer("Who does it?") | startswith("A person") then "for-a-person" else empty end)]),
       priority: (answer("Priority") | ascii_downcase | if IN("high", "normal", "low") then "priority: " + . else "" end)}'
}

has_role() {  # LOGIN ROLE...
  local login=$1 role
  shift
  [[ -z $login ]] && return 1
  role=$(gh api "repos/$REPO/collaborators/$login/permission" --jq '.role_name // .permission' 2>/dev/null) || return 1
  [[ " $* " == *" $role "* ]]
}

cmd_apply() {
  local n=${1:?issue} issue parsed author want
  : "${REPO:?GITHUB_REPOSITORY is not set}"
  issue=$(gh api "repos/$REPO/issues/$n")
  parsed=$(jq -r '.body // ""' <<<"$issue" | cmd_labels)
  if [[ $(jq -r .form <<<"$parsed") != true ]]; then
    echo "#$n was not opened with the Feature request form; nothing to do."
    return 0
  fi
  author=$(jq -r '.user.login // ""' <<<"$issue")
  want=$(jq -c '.labels' <<<"$parsed")
  if [[ -n $(jq -r .priority <<<"$parsed") ]] && has_role "$author" admin maintain write; then
    want=$(jq -c --arg p "$(jq -r .priority <<<"$parsed")" '. + [$p]' <<<"$want")
  fi
  # Only what is missing: a label someone removed on purpose is not added back,
  # because this runs once, when the issue is opened.
  want=$(jq -c --argjson have "$(jq -c '[.labels[].name]' <<<"$issue")" '. - $have' <<<"$want")
  if [[ $want == "[]" ]]; then
    echo "#$n: no labels to add."
    return 0
  fi
  jq -nc --argjson l "$want" '{labels: $l}' | gh api "repos/$REPO/issues/$n/labels" --input - >/dev/null
  echo "#$n: added $(jq -r 'join(", ")' <<<"$want")"
}

main() {
  local cmd=${1:-}
  shift || true
  case $cmd in
    labels) cmd_labels ;;
    apply) cmd_apply "$@" ;;
    *) sed -n '2,21p' "$SELF"; exit 2 ;;
  esac
}

main "$@"
