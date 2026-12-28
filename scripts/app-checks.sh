#!/usr/bin/env bash
# The app's checks. There is no CI: the Dev, Review and Fix routines run this,
# and so can you: bash scripts/app-checks.sh run starters/nextjs
#
#   app-checks.sh find      which app to test: the one in the repo root, else
#                           the starter, else none (a notice, not a failure)
#   app-checks.sh run DIR   install, then lint, typecheck, test and build
#   app-checks.sh browser DIR BASE
#                           build the app and try it in a browser, unless
#                           nothing in it changed since the commit BASE
#
# An app is a folder with a package.json that has those four commands. Its test
# command writes test-results.json (the JSON format of Vitest and Jest), and
# coverage/coverage-summary.json if it measures coverage. See docs/TESTING.md.
# Browser tests are optional: the command test:browser writes Playwright's JSON
# report to browser-results/results.json, and test:browser:setup, if there is
# one, installs the browser.
#
# Prints key=value lines (or appends them to $GITHUB_OUTPUT if set): dir, node (find); passed, failed, total, coverage,
# duration (run); ran (browser); summary (find, run), one line for people.
set -euo pipefail
put() { echo "$1=$2" >>"${GITHUB_OUTPUT:-/dev/stdout}"; }
fail() { echo "::error title=$1 failed::$2"; exit 1; }
step() { echo "::group::$1"; "${@:2}" || return 1; echo "::endgroup::"; }
install() { step install npm ci --no-audit --no-fund || fail install "Is package-lock.json up to date? Run npm install and commit it."; }
has_command() { jq -e --arg n "$1" '.scripts[$n] // "" | length > 0' package.json >/dev/null; }

cmd_find() {
  local dir=""
  if [[ -f package.json ]]; then dir=.; elif [[ -f starters/nextjs/package.json ]]; then dir=starters/nextjs; fi
  put dir "$dir"
  if [[ -z $dir ]]; then
    put summary "No app yet: nothing was tested"
    echo "::notice title=No app yet::Nothing was tested. Start with one: bash scripts/use-starter.sh nextjs"
    return
  fi
  put node "$(cat "$dir/.nvmrc" 2>/dev/null | tr -cd '0-9.' | grep . || echo 22)"
  echo "Testing the app in: $dir"
}

cmd_run() {
  cd "${1:?folder of the app}"
  local start=$SECONDS name code=0 passed failed total coverage
  for name in lint typecheck test build; do
    has_command "$name" ||
      fail "$name" "package.json has no \"$name\" command. The check needs lint, typecheck, test and build."
  done

  install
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

cmd_browser() {
  local changed code=0 good bad
  # --no-renames: a file moved out of the app is a change of the app.
  changed=$(git diff --name-only --no-renames "${2:?commit to compare with}" HEAD)
  cd "${1:?folder of the app}"
  if ! has_command test:browser; then
    put ran false
    echo "::notice title=No browser tests::This app has no test:browser command. See docs/TESTING.md."
    return
  fi
  if ! grep -qvE '^(docs|specs|[.]github|[.]claude|[.]specify)/|^[^/]+[.]md$' <<<"$changed"; then
    put ran false
    echo "::notice title=The app did not change::Only documents, specs or workflows did, so no browser was started."
    return
  fi
  put ran true

  install
  if has_command test:browser:setup; then
    step "browser setup" npm run test:browser:setup || fail "browser setup" "The browser could not be installed. See the log above."
  fi
  step build npm run build || fail build "See the log above."

  rm -rf browser-results   # never report an earlier run
  step browser npm run test:browser || code=1
  read -r good bad < <(jq -r '.stats | "\(.expected + .flaky) \(.unexpected)"' browser-results/results.json 2>/dev/null || true) || true
  [[ -n ${bad:-} ]] || fail browser "The browser tests could not run. Did the app start within a minute? See the log above."
  ((good + bad > 0)) || fail browser "No browser test ran."
  ((bad == 0)) || fail browser "$bad of $((good + bad)) browser tests failed. The run has a video of each for 7 days."
  ((code == 0)) || fail browser "See the log above."
}

"cmd_${1:?find, run or browser}" "${@:2}"
