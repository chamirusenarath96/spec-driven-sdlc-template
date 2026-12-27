#!/usr/bin/env bash
# Tests for bug-path.sh, with made-up bug pages, a small fake app without
# dependencies and a fake `gh`. No network, no tokens.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
S="$here/bug-path.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export GITHUB_OUTPUT="$work/output" GITHUB_REPOSITORY=o/r
die() { echo "FAIL: $1"; [[ -z ${2:-} ]] || echo "$2"; exit 1; }
has() { [[ $1 == *"$2"* ]] || die "$3" "$1"; echo "ok: $3"; }
hasnt() { [[ $1 != *"$2"* ]] || die "$3" "$1"; echo "ok: $3"; }
# Always names the folder: with a lost `cd` it would commit in the real repo.
commit() { git -C "$work/repo" add -A; git -C "$work/repo" -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m x; }
run() { : >"$GITHUB_OUTPUT"; if out=$(cd "$work/repo" && bash "$S" "$@" 2>&1); then code=0; else code=$?; fi; }
passes() { [[ $code == 0 ]] || die "$1" "$out"; has "$out" "$2" "$1"; }
refuses() { [[ $code != 0 ]] || die "$1" "$out"; has "$out" "$2" "$1"; }

# ---- the bug page ------------------------------------------------------------
PARTS=("What happens" "What should happen" "How to reproduce" "Where it was agreed" "Likely cause" "Proof")
page() {  # [PART TO LEAVE OUT] [PART TO LEAVE EMPTY] [TYPE LINE]
  local p
  printf '# Bug: total is wrong\n\n**Issue**: #5\n%s\n' "${3-**Type**: Bug}"
  for p in "${PARTS[@]}"; do
    [[ $p == "${1:-}" ]] && continue
    printf '\n## %s\n\n' "$p"
    if [[ $p == "${2:-}" ]]; then printf '<!-- the hint -->\n<fill this in>\n'; else echo "Some text."; fi
  done
}
spec() {  # a repo whose last commit adds this page (from stdin)
  rm -rf "$work/repo"; mkdir -p "$work/repo/specs/011-total"; git init -q "$work/repo"; commit
  cat >"$work/repo/specs/011-total/spec.md"
}
check() { commit; run check-pages "HEAD^1"; }

page | spec; check; passes "a complete bug page passes" "1 bug page"
for p in "${PARTS[@]}"; do page "$p" | spec; check; refuses "without \"$p\" it fails and names the part" "\"$p\""; done
page "" "Where it was agreed" | spec; check; refuses "a part with only the hint of the template is empty" '"Where it was agreed"'
{ page; seq 40; } | spec; check; refuses "a page over 60 lines fails" "60 lines"
page | spec; touch "$work/repo/specs/011-total/"{plan,tasks}.md; check; refuses "a plan or task list fails" "plan.md"
page "Proof" "" "" | spec; check; passes "a normal spec is left alone" "No bug page"
page "Proof" | spec; commit; echo x >"$work/repo/README.md"; check; passes "so are bug pages that this pull request does not change" "No bug page"
page | sed 's/$/\r/' | spec; check; passes "Windows line ends are fine" "1 bug page"
cp "$here/../../.specify/templates/bug-template.md" "$work/t.md"; spec <"$work/t.md"; check; refuses "the untouched template is no bug page" '"Proof"'
for p in "${PARTS[@]}"; do has "$(cat "$work/t.md")" "## $p" "the template has \"$p\""; done

run check-pages nonsense; refuses "a commit that can't be compared fails instead of passing" "nonsense"

# ---- is it a bug fix? --------------------------------------------------------
mkdir -p "$work/bin"
cat >"$work/bin/gh" <<'SH'
#!/usr/bin/env bash
case "$*" in
  *repos/o/r/issues/5\ *) echo true ;;
  *repos/o/r/issues/6\ *) echo false ;;
  *repos/o/r/issues/7\ *) echo "gh: Not Found (HTTP 404)" >&2; exit 1 ;;
  *) echo "gh: HTTP 502" >&2; exit 1 ;;
esac
SH
chmod +x "$work/bin/gh"; export PATH="$work/bin:$PATH"
bug() { export PR_BODY=$1; run is-bug; [[ $code == 0 && $(cat "$GITHUB_OUTPUT") == "bug=$2" ]] || die "$3" "$out $(cat "$GITHUB_OUTPUT")"; echo "ok: $3"; }
bug "Closes #5" true "a pull request that closes a bug issue is a bug fix"
bug $'text\r\nCloses #6, fixes: #5' true "one of several is enough"
bug "Closes #6" false "another issue is not"; has "$out" "::notice title=Not a bug fix" "and that is said"
bug "Spec for #5, see #5" false "nor is a pull request that only names it"
bug "Closes #7" false "an issue that does not exist is no bug"
bug "" false "an empty text is no bug"
bug 'Closes #$(touch /tmp/x) #5x' false "only a real number counts"
PR_BODY="Closes #8" run is-bug; refuses "when GitHub can't be asked, it fails instead of guessing" "could not be read"

# ---- the proof ---------------------------------------------------------------
# The fake test tool: a test file holds "expect WORD", which must be in
# src/page.txt, or "crash". It writes the JSON of Vitest.
mkdir "$work/tool"
cat >"$work/tool/run.js" <<'JS'
const fs = require("fs"), browser = process.argv[2] === "browser", files = process.argv.slice(3);
console.log("RAN " + (browser ? "browser " : "unit ") + files.join(" "));
if (!files.length) process.exit(9);
const page = fs.readFileSync("src/page.txt", "utf8"), suites = [];
for (const f of files) {
  const lines = fs.readFileSync(f, "utf8").trim().split("\n");
  if (lines[0] === "silent") process.exit(1);
  suites.push({ f, crash: lines[0] === "crash", tests: lines[0] === "crash" ? [] : lines.filter((l) => l.startsWith("expect ")).map((l) => ({ name: "shows " + l.slice(7), ok: page.includes(l.slice(7)) })) });
}
const all = suites.flatMap((s) => s.tests), bad = all.filter((t) => !t.ok).length;
if (browser) {
  fs.mkdirSync("browser-results", { recursive: true });
  fs.writeFileSync("browser-results/results.json", JSON.stringify({ errors: suites.some((s) => s.crash) ? [{ message: "x" }] : [], stats: { expected: all.length - bad, unexpected: bad, flaky: 0, skipped: 0 },
    suites: suites.map((s) => ({ title: s.f, specs: [], suites: [{ title: "group", specs: s.tests.map((t) => ({ title: t.name, tests: [{ status: t.ok ? "expected" : "unexpected" }] })) }] })) }));
} else fs.writeFileSync("test-results.json", JSON.stringify({ numPassedTests: all.length - bad, numFailedTests: bad, numTotalTests: all.length,
  testResults: suites.map((s) => ({ name: s.f, status: s.crash || s.tests.some((t) => !t.ok) ? "failed" : "passed", assertionResults: s.tests.map((t) => ({ fullName: t.name, status: t.ok ? "passed" : "failed" })) })) }));
process.exit(bad || suites.some((s) => s.crash) ? 1 : 0);
JS
app() {  # DIR: the old app shows "wrong", and one test expects "page"
  DIR=${1:-.}; rm -rf "$work/repo"; mkdir -p "$work/repo/$DIR/src" "$work/repo/$DIR/tests/browser"; git init -q "$work/repo"; cd "$work/repo"
  jq -n '{name: "fake", version: "1.0.0", scripts: {test: "node run.js unit", build: "echo BUILT", "test:browser": "node run.js browser", "test:browser:setup": "echo SETUP"}}' >"$DIR/package.json"
  jq -n '{name: "fake", version: "1.0.0", lockfileVersion: 3, packages: {"": {name: "fake", version: "1.0.0"}}}' >"$DIR/package-lock.json"
  cp "$work/tool/run.js" "$DIR/"; echo "page wrong" >"$DIR/src/page.txt"; echo "expect page" >"$DIR/tests/page.test.ts"
  printf 'test-results.json\nbrowser-results/\n' >.gitignore; commit
}
fix() { echo "page right" >"$DIR/src/page.txt"; }
proof() { commit; cd "$work"; run proof "$DIR" "HEAD^1"; }

app; fix; echo "expect right" >>tests/page.test.ts; proof
passes "a test that fails on the old code proves the fix" "::notice title=Bug proof"; has "$out" "shows right" "and is named"
hasnt "$out" "BUILT" "a unit test needs no build"
[[ $(cat "$work/repo/src/page.txt") == "page right" && -z $(git -C "$work/repo" status --porcelain) && $(git -C "$work/repo" worktree list | wc -l) == 1 ]] || die "the checkout is not touched"
echo "ok: the checkout is not touched"
app; fix; echo "expect page" >tests/new.test.ts; proof; refuses "a test that also passes on the old code fails" "does not prove the fix"
app; fix; proof; refuses "a fix without a test fails" "No test was added or changed"
app; fix; rm tests/page.test.ts; proof; refuses "a deleted test is no test" "No test was added or changed"
app; fix; echo x >tests/setup.ts; proof; refuses "nor is a helper file" "No test was added or changed"
app; fix; echo "expect right" >tests/new.test.ts; echo new >src/extra.txt; proof
passes "files the fix adds are taken away again" "shows right"; has "$out" "RAN unit tests/new.test.ts" "only the changed tests run"
app; fix; git mv src/page.txt src/other.txt; echo "page wrong" >src/page.txt; echo "expect right" >tests/new.test.ts; proof; passes "a renamed file is put back" "shows right"
app; fix; echo crash >tests/new.test.ts; proof
passes "a test that can't start on the old code passes" "::warning title=Bug proof"; has "$out" "before a test ran" "with a warning to look closer"
app; fix; echo silent >tests/new.test.ts; proof; passes "also when there is no result at all" "before a test ran"
app; fix; echo "nothing in here" >tests/new.test.ts; proof; refuses "a test file without tests proves nothing" "does not prove the fix"
app; fix; printf 'expect right%%0A::error::x\n' >tests/new.test.ts; proof; passes "a test's name can't write commands" "%250A"
app; echo "expect right" >tests/new.test.ts; echo doc >README.md; mkdir -p .github docs; echo x >.github/a.sh; echo x >docs/a.md; proof
passes "without changed app code there is nothing to prove" "::notice title=No app code changed"; hasnt "$out" "RAN" "and nothing runs"

app; fix; echo "expect right" >tests/browser/page.spec.ts; proof
passes "a bug only a browser shows is proven in the browser" "shows right"; has "$out" "RAN browser tests/browser/page.spec.ts" "with the browser tests"
[[ $out == *SETUP*BUILT*RAN* ]] || die "after installing it and building the old app" "$out"; echo "ok: after installing it and building the old app"
app; fix; echo "expect right" >tests/new.test.ts; echo "expect right" >tests/browser/page.spec.ts; proof
passes "with both, the unit test is enough" "shows right"; hasnt "$out" "SETUP" "and no browser starts"
app; fix; echo "expect page" >tests/new.test.ts; echo "expect right" >tests/browser/page.spec.ts; proof; passes "if the unit test proves nothing, the browser test counts" "RAN browser"
app; fix; echo "expect page" >tests/browser/page.spec.ts; proof; refuses "a browser test that passes on the old code fails" "does not prove the fix"
app; fix; echo crash >tests/browser/page.spec.ts; proof; passes "a browser test that can't start gives the warning" "before a test ran"

app starters/nextjs; fix; echo "expect right" >starters/nextjs/tests/new.test.ts; echo x >elsewhere.ts; proof; passes "an app in a folder works too" "RAN unit tests/new.test.ts"
app; fix; echo "expect right" >tests/new.test.ts; jq '.dependencies = {"left-pad": "1.0.0"}' package.json >p && mv p package.json; proof; passes "the old package.json comes back as well" "shows right"
app; jq '.dependencies = {"left-pad": "1.0.0"}' package.json >p && mv p package.json; commit; fix; echo "expect right" >tests/new.test.ts; proof; refuses "an app that can't be installed is no proof" "::error title=install failed"
cd "$work"; DIR=""; run proof "" "HEAD^1"; passes "without an app there is nothing to prove" "No app code changed"

# ---- the workflows and forms use it ------------------------------------------
python3 - "$here/../.." <<'PY'
import sys, yaml
root = sys.argv[1]
def check(ok, name):
    print(("ok: " if ok else "FAIL: ") + name)
    if not ok: sys.exit(1)
read = lambda f: open(f"{root}/{f}").read()
job = yaml.load(read(".github/workflows/ci.yml"), Loader=yaml.BaseLoader)["jobs"]["bug-proof"]
check(job["permissions"] == {"contents": "read", "issues": "read"} and "secrets." not in str(job), "bug-proof can only read, and has no secret")
check("pull_request" in job["if"] and "dependabot[bot]" in job["if"], "it runs on pull requests, not on Dependabot's")
tokens = [s for s in job["steps"] if "github.token" in str(s)]
check(len(tokens) == 1 and "is-bug" in tokens[0]["run"], "only the step that reads the issue gets the token")
check("${{" not in "".join(s.get("run", "") for s in job["steps"]), "no outside text is placed in a script")
form = yaml.safe_load(read(".github/ISSUE_TEMPLATE/bug.yml"))
check(form["labels"] == ["idea", "bug"], "the form starts as an idea with the label bug")
need = [b["attributes"]["label"] for b in form["body"] if b.get("validations", {}).get("required")]
check(need == ["What happens", "What should happen", "How to reproduce", "Where"], "it asks for the four facts")
check("security/advisories/new" in str(form), "and sends security problems elsewhere")
for f in ("agent-research.md", "agent-dev.md", "agent-review.md"): check("**Type**: Bug" in read(f".github/workflows/{f}"), f"{f} knows the short path")
PY
echo "all bug path tests passed"
