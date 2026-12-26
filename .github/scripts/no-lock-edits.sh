#!/usr/bin/env bash
# Stops a Dependabot PR from changing files that `gh aw compile` writes, because
# the next compile would undo the change. dependabot.yml already leaves them
# out; this is the check that it worked.
#
# Usage: no-lock-edits.sh PR_AUTHOR < changed-files
set -euo pipefail
author=${1:?PR author}
files=$(cat)
[[ -n $files ]] || { echo "::error::No list of changed files."; exit 1; }
[[ $author == "dependabot[bot]" ]] || exit 0
compiled=$(grep -E '^\.github/(workflows/.*\.lock\.yml|aw/.*)$' <<<"$files" || true)
[[ -z $compiled ]] && exit 0
echo "::error::This update changes compiled files: ${compiled//$'\n'/, }. Close it, change the .md workflow or the gh-aw version instead, then run 'gh aw compile'."
exit 1
