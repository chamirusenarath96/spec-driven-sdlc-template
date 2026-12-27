#!/usr/bin/env bash
# Tests for ux-needed.sh, and that the agents use the line it reads.
# No network, no tokens.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
S="$here/ux-needed.sh"
same() { [[ $1 == "$2" ]] || { echo "FAIL: $3"; echo "  got:  $1"; echo "  want: $2"; exit 1; }; echo "ok: $3"; }
run() { printf '%s' "$2" | bash "$S" "$1" | paste -sd' '; }  # LABELS SPEC_TEXT

same "$(run idea $'# Spec\n\n## UI/UX\n\nUI/UX design: required, new screens. Login')" "required=true clear=false" "a spec with screens needs the UX Agent"
same "$(run idea $'UI/UX design: not required. An API only.')" "required=false clear=false" "a spec without screens does not"
same "$(run idea '')" "required=false clear=false" "nor does a spec without that section"
same "$(run ux-required 'UI/UX design: not required.')" "required=true clear=false" "the label ux-required counts as before"
same "$(run idea,priority: $'UI/UX design: done. The chosen design.\r\n')" "required=false clear=false" "a chosen design starts no UX Agent"
same "$(run idea,ux-required 'UI/UX design: done')" "required=false clear=true" "and an old ux-required is taken off, or the build would wait forever"
same "$(run idea $'UI/UX design: done\nUI/UX design: required, new screens')" "required=true clear=false" "with two specs in one PR, the one without a design wins"
for l in needs-ux ux-in-review; do same "$(run "ux-required,$l" 'UI/UX design: required')" "required=false clear=false" "with $l it has started already"; done
same "$(run not-ux-required 'We say UI/UX design: required elsewhere')" "required=false clear=false" "only the line itself and the exact label count"

w="$here/../workflows"
for f in agent-research.md agent-dev.md; do
  grep -qF 'UI/UX design: done' "$w/$f" || { echo "FAIL: $f does not know the line 'UI/UX design: done'"; exit 1; }
  echo "ok: $f knows a chosen design"
done
grep -qF 'bash .github/scripts/ux-needed.sh' "$w/agent-ux-trigger.yml" || { echo "FAIL: the trigger does not use the script"; exit 1; }
if grep -rlE 'designer(\.md| agent)' "$w" --include='*.yml'; then echo "FAIL: a workflow starts the designer"; exit 1; fi
# In these files " #" starts a comment: the rest of the description would be lost,
# and Claude Code decides by it when to use the agent.
if grep -nE '^description: [^"].* #' "$here"/../../.claude/agents/*.md; then echo "FAIL: this description is cut off at the #"; exit 1; fi
echo "ok: no agent's description is cut off"
echo "all ux-needed tests passed"
