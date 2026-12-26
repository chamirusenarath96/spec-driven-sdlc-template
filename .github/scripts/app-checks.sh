#!/usr/bin/env bash
# The real work of the `test` check in ci.yml.
#
#   app-checks.sh find      which app to test: the one in the repo root, else
#                           the starter, else none (a notice, not a failure)
#   app-checks.sh run DIR   install, then lint, typecheck, test and build
#
# An app is a folder with a package.json that has those four commands. Its test
# command writes test-results.json (the JSON format of Vitest and Jest), and
# coverage/coverage-summary.json if it measures coverage. See docs/TESTING.md.
#
# Writes to $GITHUB_OUTPUT: dir, node (find); passed, failed, total, coverage,
# duration (run); summary (both), one line for people.
set -euo pipefail
put() { echo "$1=$2" >>"${GITHUB_OUTPUT:-/dev/stdout}"; }
fail() { echo "::error title=$1 failed::$2"; exit 1; }

cmd_find() {
  local dir=""
  if [[ -f package.json ]]; then dir=.; elif [[ -f starters/nextjs/package.json ]]; then dir=starters/nextjs; fi
  put dir "$dir"
  if [[ -z $dir ]]; then
    put summary "No app yet: nothing was tested"
    echo "::notice title=No app yet::Nothing was tested. Start with one: bash .github/scripts/use-starter.sh nextjs"
    return
  fi
  put node "$(cat "$dir/.nvmrc" 2>/dev/null | tr -cd '0-9.' | grep . || echo 22)"
  echo "Testing the app in: $dir"
}

cmd_run() {
  cd "${1:?folder of the app}"
  local start=$SECONDS name code=0 passed failed total coverage
  for name in lint typecheck test build; do
    jq -e --arg n "$name" '.scripts[$n] // "" | length > 0' package.json >/dev/null ||
      fail "$name" "package.json has no \"$name\" command. The check needs lint, typecheck, test and build."
  done
  step() { echo "::group::$1"; "${@:2}" || return 1; echo "::endgroup::"; }

  step install npm ci --no-audit --no-fund || fail install "Is package-lock.json up to date? Run npm install and commit it."
  step lint npm run lint || fail lint "See the log above."
  step typecheck npm run typecheck || fail typecheck "See the log above."

  rm -f test-results.json coverage/coverage-summary.json   # never report an earlier run
  step test npm test || code=1
  # Reported even when tests fail, so Slack and the issue show the numbers.
  read -r passed failed total < <(jq -r '[.numPassedTests, .numFailedTests, .numTotalTests] | map(numbers) | select(length == 3) | join(" ")' test-results.json 2>/dev/null || true) || true
  coverage=$(jq -r '.total.lines.pct | numbers | "\(.)%"' coverage/coverage-summary.json 2>/dev/null || true)
  put coverage "${coverage:-n/a}"
  put duration "$((SECONDS - start))s"
  if [[ -n ${total:-} ]]; then
    put passed "$passed"; put failed "$failed"; put total "$total"
    put summary "$passed passed / $failed failed / $total total"
  fi
  ((code == 0)) || fail test "See the log above."
  [[ -n ${total:-} ]] || fail test "The test command wrote no test-results.json, so nobody can tell if tests ran. See docs/TESTING.md."
  ((passed + failed > 0)) || fail test "No tests ran."
  ((failed == 0)) || fail test "$failed of $total tests failed."

  step build npm run build || fail build "See the log above."
}

"cmd_${1:?find or run}" "${@:2}"
