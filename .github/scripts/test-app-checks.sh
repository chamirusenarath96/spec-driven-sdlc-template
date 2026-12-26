#!/usr/bin/env bash
# Tests for app-checks.sh, use-starter.sh and deploy-report.sh, with small fake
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

# ---- deploy-report.sh --------------------------------------------------------
report() { : >"$GITHUB_OUTPUT"; out=$(EVENT="$1" ENVIRONMENT="$2" URL="$3" SHA="${4:-0123456789abcdef0123456789abcdef01234567}" bash "$here/deploy-report.sh"); }
report vercel.deployment.success production https://my-app.vercel.app
is report true "a production deployment is reported"; is status success "as a success"; is url https://my-app.vercel.app "with its address"
for e in error failed; do report "vercel.deployment.$e" production ""; is status failure "$e is a failure"; done
report vercel.deployment.success preview https://x.vercel.app; is report false "a preview is not reported as a deployment"
report vercel.deployment.error preview ""; is report false "a failed preview files no issue"
report something.else production https://x.vercel.app; is report false "other events are ignored"
report vercel.deployment.success production 'javascript:alert(1)'; is url "" "an address that is not https:// is refused"
report vercel.deployment.success production $'https://x.app\nstatus=failure'; is url "" "an address with a line break is refused"; is status success "and can't change the result"
report vercel.deployment.success production https://x.app '$(id)'; is sha unknown "a commit that is not a commit is refused"

# ---- the workflows use them --------------------------------------------------
python3 - "$here/../workflows" <<'PY'
import sys, yaml
def check(ok, name):
    print(("ok: " if ok else "FAIL: ") + name)
    if not ok: sys.exit(1)
load = lambda f: yaml.load(open(f"{sys.argv[1]}/{f}"), Loader=yaml.BaseLoader)
ci, deploy = load("ci.yml"), load("deploy.yml")
runs = " ".join(s.get("run", "") for s in ci["jobs"]["test"]["steps"])
check("name" not in ci["jobs"]["test"] and "app-checks.sh find" in runs and "app-checks.sh run" in runs, "the check is still called test, and runs the app's checks")
check(ci["permissions"] == {"contents": "read"} and "secrets." not in str(ci["jobs"]["test"]), "the check has a read-only token and no secret")
check(list(deploy["on"]) == ["repository_dispatch"], "deploy.yml runs only when Vercel reports a deployment")
steps = str(deploy["jobs"])
check("client_payload" not in " ".join(s.get("run", "") for j in deploy["jobs"].values() for s in j["steps"]), "Vercel's text is never placed in a script")
check("'priority': 'P1'" in steps and "VERCEL" not in steps, "a failed deployment files a P1 issue, and no token is needed")
PY
echo "all app check tests passed"
