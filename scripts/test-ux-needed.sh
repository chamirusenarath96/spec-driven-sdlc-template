#!/usr/bin/env bash
# Tests for scripts/ux-needed.sh: bash scripts/test-ux-needed.sh
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd) failed=0
check() { if [[ $1 == "$2" ]]; then echo "ok: $3"; else echo "FAIL: $3 (got '$1', want '$2')"; failed=1; fi; }
run() { printf '%b' "$1" | bash "$here/ux-needed.sh"; }

check "$(run '# Spec\nUI/UX design: required\n')" true "a spec that says required needs the UX Agent"
check "$(run 'UI/UX design: Required (new screen)\n')" true "in any case, with a note"
check "$(run 'UI/UX design: done\n')" false "a design chosen before the spec needs none"
check "$(run 'UI/UX design: none\n')" false "no screens need none"
check "$(run '# Spec without the line\n')" false "no line: no design"
check "$(run 'Text: UI/UX design: required\n')" false "only a line of its own counts"
grep -q 'ux-needed.sh' "$here/../.claude/routines/ux.md" && echo "ok: the UX routine uses it" || { echo "FAIL: the UX routine uses it"; failed=1; }
grep -q 'ux-needed.sh' "$here/../.claude/routines/dev.md" && echo "ok: the Dev routine uses it" || { echo "FAIL: the Dev routine uses it"; failed=1; }
[[ $failed == 0 ]] && echo "all tests passed"; exit $failed
