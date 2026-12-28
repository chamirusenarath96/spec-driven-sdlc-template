#!/usr/bin/env bash
# The short path for bugs. No AI. The Review routine runs `proof` on bug fixes.
# Guide: docs/TESTING.md, "Bug fixes".
#
#   bug-path.sh check-pages BASE  every bug page changed since the commit BASE
#                                 has its six parts, is short, and has no plan
#   bug-path.sh is-bug            does the pull request close an issue with the
#                                 label bug? Writes bug=true|false to
#                                 $GITHUB_OUTPUT. Needs GH_TOKEN,
#                                 GITHUB_REPOSITORY and PR_BODY
#   bug-path.sh proof DIR BASE    runs the changed tests of the app in DIR on the
#                                 code from before the pull request. They must fail
#
# A bug page is a specs/NNN-slug/spec.md with the line "**Type**: Bug".
set -euo pipefail
# Text from a pull request can't end the message and start another command.
say() { local t=${3//%/%25}; t=${t//$'\r'/ }; echo "::$1 title=$2::${t//$'\n'/%0A}"; }
fail() { say error "$1 failed" "$2"; exit 1; }

PARTS=("What happens" "What should happen" "How to reproduce" "Where it was agreed" "Likely cause" "Proof")
MAX_LINES=60

cmd_check_pages() {
  local base=${1:?commit to compare with} f dir text part pages=0 bad=0 extra changed
  changed=$(git diff --name-only "$base" HEAD -- 'specs/*/spec.md')
  problem() { say error "Bug page" "$f: $1"; bad=1; }
  while IFS= read -r f; do
    [[ -f $f ]] || continue
    text=$(tr -d '\r' <"$f")
    grep -qE '^\*\*Type\*\*: *Bug *$' <<<"$text" || continue
    pages=$((pages + 1)); dir=$(dirname "$f")
    for part in "${PARTS[@]}"; do
      # Lines of the part, without comments and the <hints> of the template.
      if [[ ! $(awk -v h="## $part" '$0 == h {on = 1; next} /^## / {on = 0} on' <<<"$text" |
        sed -E 's/<!--.*-->//; s/<[^>]*>//g') =~ [[:alnum:]] ]]; then problem "the part \"$part\" is missing or empty."; fi
    done
    (($(wc -l <<<"$text") <= MAX_LINES)) || problem "it has more than $MAX_LINES lines. If the bug needs more, it may need a full spec."
    extra=""
    [[ ! -e $dir/plan.md ]] || extra="plan.md"
    [[ ! -e $dir/tasks.md ]] || extra="${extra:+$extra or }tasks.md"
    [[ -z $extra ]] || problem "a bug has no $extra. Remove it, or write a full spec."
  done <<<"$changed"
  ((bad == 0)) || exit 1
  if ((pages)); then echo "$pages bug page(s) checked."; else echo "No bug page was changed."; fi
}

cmd_is_bug() {
  local n answer bug=false err
  err=$(mktemp)
  # Only the numbers are taken from the text.
  for n in $(grep -oiE '\b(close[sd]?|fix(e[sd])?|resolve[sd]?)[: ]+#[0-9]+\b' <<<"${PR_BODY:-}" | grep -oE '[0-9]+$' | sort -un | head -20 || true); do
    if answer=$(gh api "repos/${GITHUB_REPOSITORY:?}/issues/$n" --jq '.pull_request == null and any(.labels[]; .name == "bug")' 2>"$err"); then
      [[ $answer == true ]] && bug=true
    elif ! grep -q 'HTTP 404' "$err"; then fail "Bug proof" "Issue #$n could not be read, so it is not known if this fixes a bug. Run the check again."; fi
  done
  rm -f "$err"
  echo "bug=$bug" >>"${GITHUB_OUTPUT:-/dev/stdout}"
  [[ $bug == true ]] || say notice "Not a bug fix" "This pull request closes no issue with the label bug."
}

# Result file -> {ran, failed: [names], crashed}. "ran" counts tests with a result.
unit_result() {
  jq -c '[.testResults[]? | .assertionResults[]? | select(.status | IN("passed", "failed"))] as $t
    | {ran: ($t | length), failed: [$t[] | select(.status == "failed") | .fullName],
       crashed: any(.testResults[]?; .status == "failed" and all(.assertionResults[]?; .status != "failed"))}' test-results.json 2>/dev/null
}
browser_result() {
  jq -c '[.suites[]? | recurse(.suites[]?) | .specs[]? | {title, status: [.tests[]?.status]}] as $t
    | {ran: ($t | length), failed: ([$t[] | select(any(.status[]; . == "unexpected")) | .title] | unique), crashed: ((.errors // []) | length > 0)}' browser-results/results.json 2>/dev/null
}

has_command() { jq -e --arg n "$1" '.scripts[$n] // "" | length > 0' package.json >/dev/null 2>&1; }

# Judges one run on the old code. Ends the check if the tests failed there.
judge() {  # RESULT EXIT_CODE
  local result=${1:-null} names
  names=$(jq -r '.failed[:10] // [] | join(", ")' <<<"$result" 2>/dev/null || true)
  if [[ -n $names ]]; then
    say notice "Bug proof" "Without the fix, these tests fail: ${names:0:600}"
    exit 0
  fi
  if [[ $(jq -r '.crashed' <<<"$result") == true || ($result == null && $2 != 0) ]]; then
    say warning "Bug proof" "On the old code the run failed before a test ran, for example because the test needs a file that the fix adds. That is no real proof: please look at the test yourself."
    exit 0
  fi
}

cmd_proof() {
  local dir=${1-} base=${2:?commit to compare with} root tree changed f code result
  local ours='^(docs|specs|[.]github|[.]claude|[.]specify)/|^[^/]+[.]md$' tests='(^|/)tests/|[.](test|spec)[.][^/]+$'
  local -a app=() unit=() browser=()
  root=$(git rev-parse --show-toplevel)
  if [[ -n $dir ]]; then
    changed=$(git -C "$root/$dir" diff --name-only --no-renames --relative "$base" HEAD)
    changed=$(grep -vE "$ours" <<<"$changed" || true)
    mapfile -t app < <(grep -vE "$tests" <<<"$changed" | grep . || true)
  fi
  if ((${#app[@]} == 0)); then
    say notice "No app code changed" "So there is no old app to run the tests on. Show in the pull request how the test fails without the fix."
    return
  fi
  while IFS= read -r f; do
    # Deleted tests and helper files prove nothing.
    [[ $f =~ [.](test|spec)[.][^/]+$ && -f $root/$dir/$f ]] || continue
    if [[ $f =~ (^|/)browser/ ]]; then browser+=("$f"); else unit+=("$f"); fi
  done <<<"$changed"
  ((${#unit[@]} + ${#browser[@]})) || fail "Bug proof" "No test was added or changed. A bug fix needs a test that fails without the fix."

  # The old app with the new tests, in a folder of its own.
  tree=$(mktemp -d)
  # shellcheck disable=SC2064
  trap "git -C '$root' worktree remove --force '$tree/app' >/dev/null 2>&1; rm -rf '$tree'" EXIT
  git worktree add -q --detach "$tree/app" HEAD
  cd "$tree/app/$dir"
  for f in "${app[@]}"; do
    if git cat-file -e "$base:./$f" 2>/dev/null; then git checkout -q "$base" -- "./$f"; else rm -f -- "./$f"; fi
  done
  echo "Put back to the version before this pull request: ${#app[@]} file(s)."
  npm ci --no-audit --no-fund || fail install "The app from before this pull request could not be installed, so nothing is proven."

  if ((${#unit[@]})); then
    rm -f test-results.json; code=0
    npm test -- "${unit[@]}" || code=$?
    result=$(unit_result || true); judge "$result" "$code"
  fi
  if ((${#browser[@]})) && has_command test:browser; then
    if has_command test:browser:setup; then npm run test:browser:setup || fail "browser setup" "The browser could not be installed."; fi
    npm run build || judge null 1
    rm -rf browser-results; code=0
    npm run test:browser -- "${browser[@]}" || code=$?
    result=$(browser_result || true); judge "$result" "$code"
  fi
  fail "Bug proof" "The test does not prove the fix: it also passes on the code from before this pull request. Write a test that shows the bug."
}

cmd=${1:?check-pages, is-bug or proof}
"cmd_${cmd//-/_}" "${@:2}"
