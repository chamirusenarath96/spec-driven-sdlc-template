#!/usr/bin/env bash
# Does a merged spec need the UX Agent? Used by the UX and Dev routines.
#
#   ux-needed.sh <specs/NNN-slug/spec.md
#
# Prints true when the spec's line "UI/UX design:" says required, else false
# ("done": a design was chosen before the spec; "none": no screens).
set -euo pipefail
if grep -qiE '^UI/UX design: required' ; then echo true; else echo false; fi
