#!/usr/bin/env bash
# Tests for issue-fields.sh: the pure parser, then `apply` against a fake `gh`.
# No network, no tokens, only made-up issues.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
S="$here/issue-fields.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export GITHUB_REPOSITORY=o/r
check() { jq -e "$2" <<<"$1" >/dev/null || { echo "FAIL: $3"; echo "$1"; exit 1; }; echo "ok: $3"; }
same() { [[ $1 == "$2" ]] || { echo "FAIL: $3"; echo "  got:  $1"; echo "  want: $2"; exit 1; }; echo "ok: $3"; }

# The text GitHub writes for a submitted Feature request form.
form() {  # SCREEN RESEARCH SECURITY WHO PRIORITY
  printf '### What'"'"'s needed\n\nA promo code field\n\n### Why now\n\n_No response_\n\n### Does it change what people see?\n\n%s\n\n### Research first?\n\n%s\n\n### Does it touch security?\n\n%s\n\n### Who does it?\n\n%s\n\n### Priority\n\n%s\n\n### Roadmap\n\n**Needs first:**\n**Order:**\n**Question for you:**\n' "$@"
}
labels() { bash "$S" labels; }

out=$(form "No" "No" "No" "The agents" "normal" | labels)
check "$out" '.form and .labels == [] and .priority == "priority: normal"' "the defaults add only the priority"
out=$(form "Yes: show me designs to choose from before the spec" "Yes: compare the options with sources before the spec" \
  "Yes: sign-in, permissions, payments, personal data, secrets or uploads" "A person. Agents: leave this alone." "high" | labels)
check "$out" '.labels == ["needs-design", "needs-research", "security-review", "for-a-person"] and .priority == "priority: high"' "every routing answer becomes its label"
out=$(form "Yes: the UX Agent designs it after the spec" "No" "No" "The agents" "low" | labels)
check "$out" '.labels == [] and .priority == "priority: low"' "a design by the UX Agent needs no label: the Research Agent decides ux-required"
out=$(form "No" "No" "No" "The agents" "normal" | sed 's/$/\r/' | labels)
check "$out" '.form and .priority == "priority: normal"' "Windows line endings are read too"
out=$(printf 'Just some text\n\n### Who does it?\n\nA person\n' | labels)
check "$out" '(.form | not)' "an issue not made with the form is no form"
out=$(form "No" "No" "No" "_No response_" "_No response_" | labels)
check "$out" '.labels == [] and .priority == ""' "unanswered fields add nothing"
out=$(printf '### What'"'"'s needed\n\nx\n\n### Research first?\n\nYes, please\n### Priority\n\nurgent!\n' | labels)
check "$out" '.labels == ["needs-research"] and .priority == ""' "an unknown priority adds none"

# ---- apply, against a fake gh ------------------------------------------------
mkdir -p "$work/bin"
cat >"$work/bin/gh" <<'EOF'
#!/usr/bin/env bash
# Fake gh: answers from $FAKE, records label additions in $FAKE/added.
args="$*"
case "$args" in
  "api repos/o/r/issues/5/labels --input -") cat >"$FAKE/added" ;;
  "api repos/o/r/issues/5") cat "$FAKE/issue.json" ;;
  "api repos/o/r/collaborators/"*"/permission --jq .role_name // .permission") cat "$FAKE/role" ;;
  *) echo "unexpected gh $args" >&2; exit 1 ;;
esac
EOF
chmod +x "$work/bin/gh"
export FAKE=$work PATH="$work/bin:$PATH"
issue() {  # BODY LABELS_JSON
  jq -nc --arg b "$1" --argjson l "$2" '{number: 5, user: {login: "ann"}, body: $b, labels: ($l | map({name: .}))}' >"$work/issue.json"
  rm -f "$work/added"
}
body=$(form "Yes: show me designs to choose from before the spec" "No" "No" "The agents" "high")

issue "$body" '["idea"]'; echo write >"$work/role"
out=$(bash "$S" apply 5)
same "$(jq -c .labels "$work/added")" '["needs-design","priority: high"]' "apply adds the labels the answers ask for"
same "$out" "#5: added needs-design, priority: high" "and says what it added"

issue "$body" '["idea"]'; echo read >"$work/role"
bash "$S" apply 5 >/dev/null
same "$(jq -c .labels "$work/added")" '["needs-design"]' "a priority from someone without write access is left out"

issue "$body" '["idea","needs-design","priority: high"]'; echo admin >"$work/role"
out=$(bash "$S" apply 5)
[[ ! -e $work/added ]] || { echo "FAIL: labels that are there are not added again"; exit 1; }
same "$out" "#5: no labels to add." "labels that are there are not added again"

issue "Made by hand" '["idea"]'
out=$(bash "$S" apply 5)
[[ ! -e $work/added ]] || { echo "FAIL: an issue without the form gets no labels"; exit 1; }
same "$out" "#5 was not opened with the Feature request form; nothing to do." "an issue without the form gets no labels"

echo "all tests passed"
