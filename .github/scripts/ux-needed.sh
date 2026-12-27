#!/usr/bin/env bash
# Decides whether a merged spec needs the UX Agent. Used by agent-ux-trigger.yml.
#
#   ux-needed.sh LABELS <SPEC_TEXT    LABELS: the issue's labels, with commas
#
# Prints required=true|false, and clear=true when the label ux-required is left
# over although a design was already chosen (docs/design/): with that label the
# roadmap would wait for a UX PR that never comes.
set -euo pipefail
labels=",${1-}," text=$(cat) required=false clear=false
line() { grep -qiE "^UI/UX design: $1" <<<"$text"; }

if line required; then required=true
elif line "done"; then [[ $labels == *,ux-required,* ]] && clear=true
elif [[ $labels == *,ux-required,* ]]; then required=true; fi
if [[ $labels == *,needs-ux,* || $labels == *,ux-in-review,* ]]; then required=false; echo "The UX Agent has started already." >&2; fi
printf 'required=%s\nclear=%s\n' "$required" "$clear"
