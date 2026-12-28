#!/usr/bin/env bash
# Tests for app-checks.sh and use-starter.sh, with small fake
# apps that have no dependencies. No network, no tokens.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
die() { echo "FAIL: $1"; [[ -z ${2:-} ]] || echo "$2"; exit 1; }
has() { [[ $1 == *"$2"* ]] || die "$3" "$1"; echo "ok: $3"; }
output() { sed -n "s/^$1=//p" "$GITHUB_OUTPUT" | tail -1; }
is() { [[ $(output "$1") == "$2" ]] || die "$3" "$1=$(output "$1"), want $2"; echo "ok: $3"; }
export GITHUB_OUTPUT="$work/output"

# ---- app-checks.sh -----------------------------------------------------------
results() { printf '{"numPassedTests":%s,"numFailedTests":%s,"numTotalTests":%s}' $1; }
GOOD="cp fake-results.json test-results.json && mkdir -p coverage && cp fake-coverage.json coverage/coverage-summary.json"
app() {  # DIR [JQ CHANGE TO package.json] ["PASSED FAILED TOTAL"]
  mkdir -p "$1"
  jq -n --arg test "$GOOD" '{name: "fake", version: "1.0.0",
    scripts: {lint: "echo LINTED", typecheck: "echo TYPED", test: $test, build: "echo BUILT"}}' | jq "${2:-.}" >"$1/package.json"
  results "${3:-7 0 8}" >"$1/fake-results.json"
  echo '{"total":{"lines":{"pct":91.5}}}' >"$1/fake-coverage.json"
  jq -n '{name: "fake", version: "1.0.0", lockfileVersion: 3, packages: {"": {name: "fake", version: "1.0.0"}}}' >"$1/package-lock.json"
}
run() { : >"$GITHUB_OUTPUT"; if out=$(bash "$here/app-checks.sh" run "$1" 2>&1); then code=0; else code=$?; fi; }
broken() {  # NAME JQ_CHANGE TEXT_IN_LOG [NUMBERS]
  rm -rf "$work/app"; app "$work/app" "$2" "${4:-}"; run "$work/app"
  [[ $code != 0 ]] || die "$1" "$out"
  has "$out" "$3" "$1"
}

app "$work/app"; run "$work/app"
[[ $code == 0 ]] || die "a good app passes" "$out"
[[ $out == *LINTED*TYPED*BUILT* ]] || die "all four commands ran" "$out"
echo "ok: a good app passes, and all four commands ran"
is passed 7 "tests passed come from the test tool"
is failed 0 "tests failed come from the test tool"
is total 8 "total comes from the test tool"
is coverage 91.5% "coverage comes from the test tool"
[[ $(output duration) =~ ^[0-9]+s$ ]] || die "duration is reported"
is summary "7 passed / 0 failed / 8 total" "the Slack line has the real numbers"

broken "broken lint fails and is named" '.scripts.lint = "exit 1"' "::error title=lint failed"
broken "broken types fail and are named" '.scripts.typecheck = "exit 1"' "::error title=typecheck failed"
broken "a broken build fails and is named" '.scripts.build = "exit 1"' "::error title=build failed"
broken "a broken test fails and is named" '.scripts.test += "; exit 1"' "::error title=test failed" "5 2 7"
is failed 2 "a failing run still reports its numbers"
broken "failed tests count even if the command says all is well" . "::error title=test failed" "5 2 7"
for c in lint typecheck test build; do broken "a missing $c command fails" "del(.scripts.$c)" "no \"$c\" command"; done
broken "zero tests fail" . "No tests ran" "0 0 0"
broken "only skipped tests fail" . "No tests ran" "0 0 4"
broken "no result file fails" '.scripts.test = "true"' "test-results.json"
rm -rf "$work/app"; app "$work/app" '.scripts.test = "true"'; results "9 0 9" >"$work/app/test-results.json"; run "$work/app"
[[ $code != 0 ]] || die "numbers of an earlier run are not used" "$out"
echo "ok: numbers of an earlier run are not used"
rm -rf "$work/app"; app "$work/app" '.dependencies = {"left-pad": "1.0.0"}'; run "$work/app"
[[ $code != 0 ]] || die "a lock file that does not match fails" "$out"
has "$out" "::error title=install failed" "a lock file that does not match fails"

find_app() { : >"$GITHUB_OUTPUT"; out=$(cd "$1" && bash "$here/app-checks.sh" find); }
mkdir -p "$work/repo"; find_app "$work/repo"
is dir "" "no app: nothing to test"
is summary "No app yet: nothing was tested" "no app: the Slack line says so"
has "$out" "::notice" "no app: a notice, not a failure"
app "$work/repo/starters/nextjs"; echo 24 >"$work/repo/starters/nextjs/.nvmrc"; find_app "$work/repo"
is dir starters/nextjs "the starter is tested when there is no app"
is node 24 "the Node version comes from .nvmrc"
app "$work/repo"; find_app "$work/repo"
is dir . "the app in the root wins over the starter"
is node 22 "without .nvmrc, Node 22"

# ---- app-checks.sh browser ---------------------------------------------------
RAN="mkdir -p browser-results && cp fake-browser.json browser-results/results.json"
browser_app() {  # JQ_CHANGE [PASSED FAILED SKIPPED] -> a git repo whose last commit changes the app
  rm -rf "$work/app"; app "$work/app" "$1"
  read -r p f s <<<"${2:-3 0 0}"
  jq -n --argjson p "$p" --argjson f "$f" --argjson s "$s" '{suites: [], stats: {expected: $p, unexpected: $f, skipped: $s, flaky: 0}}' >"$work/app/fake-browser.json"
  (cd "$work/app"; git init -q; git add -A; commit; mkdir -p src; echo 1 >src/page.tsx; git add -A; commit)
}
commit() { git -c user.name=t -c user.email=t@example.com commit -qm x; }
browser() { : >"$GITHUB_OUTPUT"; if out=$(cd "$work/app" && bash "$here/app-checks.sh" browser . "HEAD^1" 2>&1); then code=0; else code=$?; fi; }
WITH=".scripts[\"test:browser:setup\"] = \"echo SETUP\" | .scripts[\"test:browser\"] = \"$RAN && echo TRIED\""

browser_app "$WITH"; browser
[[ $code == 0 && $out == *SETUP*BUILT*TRIED* ]] || die "the browser is installed, the app built, then tried" "$out"
echo "ok: the browser is installed, the app built, then tried"
is ran true "and the result is announced"
hasnt() { [[ $1 != *"$2"* ]] || die "$3" "$1"; echo "ok: $3"; }
hasnt "$out" LINTED "the other checks are not repeated"
browser_app .; browser
[[ $code == 0 ]] || die "no browser tests is not a failure" "$out"
has "$out" "::notice title=No browser tests" "no browser tests gives a notice"; is ran false "and nothing is announced"
browser_app "$WITH"
(cd "$work/app"; mkdir -p docs specs/001-x .github/workflows; touch docs/a.png specs/001-x/spec.md .github/workflows/x.yml README.md; git add -A; commit); browser
[[ $code == 0 ]] || die "documents only" "$out"
has "$out" "::notice title=The app did not change" "documents, specs and workflows need no browser"; is ran false "and nothing is announced"
(cd "$work/app"; mkdir -p src/content; touch docs/b.md src/content/post.md; git add -A; commit); browser
has "$out" TRIED "a text inside the app counts as the app"
(cd "$work/app"; git mv src/page.tsx docs/page.tsx; commit); browser
has "$out" TRIED "a file moved out of the app counts too"
bad_browser() { browser_app "$2" "${4:-}"; browser; [[ $code != 0 ]] || die "$1" "$out"; has "$out" "$3" "$1"; is ran true "  and reported"; }
bad_browser "a failing browser test fails" "$WITH | .scripts[\"test:browser\"] += \"; exit 1\"" "::error title=browser failed::1 of 3" "2 1 0"
bad_browser "a failure the command hides fails" "$WITH" "::error title=browser failed::1 of 3" "2 1 0"
bad_browser "zero browser tests fail" "$WITH" "No browser test ran" "0 0 2"
bad_browser "an app that does not start fails and says so" "$WITH | .scripts[\"test:browser\"] = \"exit 1\"" "start within a minute"
bad_browser "a browser that can't be installed is named" "$WITH | .scripts[\"test:browser:setup\"] = \"exit 1\"" "::error title=browser setup failed"
bad_browser "a broken build is named" "$WITH | .scripts.build = \"exit 1\"" "::error title=build failed"
browser_app "$WITH | .scripts[\"test:browser\"] = \"true\""; mkdir "$work/app/browser-results"; cp "$work/app/fake-browser.json" "$work/app/browser-results/results.json"; browser
[[ $code != 0 ]] || die "results of an earlier run are not used" "$out"
echo "ok: results of an earlier run are not used"

# ---- use-starter.sh ----------------------------------------------------------
project() { rm -rf "$work/p"; mkdir -p "$work/p/starters/demo/src"; (cd "$work/p"; git init -q; printf 'node_modules/\n' >.gitignore; echo hi >README.md
  echo '{}' >starters/demo/package.json; echo page >starters/demo/src/page.tsx; echo 22 >starters/demo/.nvmrc
  git add -A; git -c user.name=t -c user.email=t@example.com commit -qm x; mkdir starters/demo/node_modules; echo x >starters/demo/node_modules/x); }
use() { if out=$(cd "$work/p" && bash "$here/use-starter.sh" "$@" 2>&1); then code=0; else code=$?; fi; }
refused() { [[ $code != 0 && -f $work/p/starters/demo/package.json ]] || die "$2" "$out"; has "$out" "$1" "$2"; }

project; use demo
[[ $code == 0 && -f $work/p/package.json && $(cat "$work/p/src/page.tsx") == page && -f $work/p/.nvmrc && ! -e $work/p/starters && ! -e $work/p/node_modules && $(cat "$work/p/README.md") == hi ]] || die "the starter moves to the root" "$out"
echo "ok: the starter moves to the root, installed packages stay behind"
project; echo mine >"$work/p/package.json"; use demo; refused package.json "an existing package.json stops it"
[[ $(cat "$work/p/package.json") == mine && ! -e $work/p/src ]] || die "nothing was changed"
project; mkdir "$work/p/src"; echo mine >"$work/p/src/page.tsx"; use demo; refused src/page.tsx "a file it would overwrite stops it and is named"
[[ $(cat "$work/p/src/page.tsx") == mine && ! -e $work/p/package.json ]] || die "nothing was changed"
echo "ok: when stopped, nothing changes"
project; echo mine >"$work/p/src"; use demo; refused src "a file where a folder is needed stops it"
project; echo edit >>"$work/p/starters/demo/src/page.tsx"; use demo; refused "not committed" "uncommitted work in starters/ stops it"
project; use nope; refused demo "an unknown name lists the starters"
project; use ../demo; refused demo "a path is not a name"

# ---- the routines use them ---------------------------------------------------
for r in dev review fix; do
  grep -q 'app-checks.sh run' "$here/../.claude/routines/$r.md" && echo "ok: the $r routine runs the app's checks" || { echo "FAIL: the $r routine runs the app's checks"; exit 1; }
done
echo "all app check tests passed"
