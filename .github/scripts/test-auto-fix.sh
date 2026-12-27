#!/usr/bin/env bash
# Tests for auto-fix.sh: the decision and the guard on their own, then whole runs
# against a fake `gh`. No network, no tokens, no agent.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
S="$here/auto-fix.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fail() { echo "FAIL: $1"; [[ -z ${2:-} ]] || echo "$2"; exit 1; }
same() { [[ $1 == "$2" ]] || fail "$3" " got: $1"$'\n'"want: $2"; echo "ok: $3"; }
has() { [[ $1 == *"$2"* ]] || fail "$3" "$1"; echo "ok: $3"; }
hasnt() { [[ $1 != *"$2"* ]] || fail "$3" "$1"; echo "ok: $3"; }
A=$(printf 'a%.0s' {1..40}) B=$(printf 'b%.0s' {1..40}) C=$(printf 'c%.0s' {1..40}) D=$(printf 'd%.0s' {1..40})

# ---- the setting -------------------------------------------------------------
for v in "" 0; do same "$(bash "$S" limit "$v" 2>&1)" 0 "'$v' is off"; done
for v in 1 2 3; do same "$(bash "$S" limit $v)" $v "$v is allowed"; done
for v in 4 -1 02 2.5 yes "1 2" '3;id'; do
  same "$(bash "$S" limit "$v" 2>/dev/null)" 0 "'$v' counts as off"
  has "$(bash "$S" limit "$v" 2>&1 >/dev/null)" "$v" "  and is named in the log"
done

# ---- the order of the decision -----------------------------------------------
decide() {  # OVERRIDES -> "action reason"
  jq -nc --arg a "$A" --argjson o "$1" '{limit: 2, kind: "check", conclusion: "failure", step: "test", sha: $a, run_at: "2026-01-01T12:00:00Z",
    main_fails: false, guard: null, state: {attempts: [], asked: false},
    pr: {state: "open", fork: false, bot: true, author: "app[bot]", labels: ["agent-generated"], head: $a}} * $o' | bash "$S" decide | jq -r '"\(.action) \(.reason)"'
}
tried() { jq -nc --arg s "${1:-$B}" --argjson n "${2:-1}" '{state: {attempts: [range($n) | {sha: $s, step: "test", at: "2026-01-01T11:00:00Z", guard: "ok"}]}}'; }
with() { jq -nc --argjson a "$1" --argjson b "$2" '$a * $b'; }
same "$(decide '{}')" "start " "a failed check of an agent's pull request starts an attempt"
for s in lint typecheck test build; do same "$(decide "{\"step\":\"$s\"}")" "start " "  also when it was $s"; done
same "$(decide '{"limit":0}')" "none off" "off: nothing"
same "$(decide '{"pr":{"state":"closed"}}')" "none pr" "a closed pull request: nothing"
same "$(decide '{"pr":{"fork":true}}')" "none pr" "a fork: nothing"
same "$(decide '{"pr":{"bot":false}}')" "none pr" "a person's pull request: nothing, even with the label"
same "$(decide '{"pr":{"author":"dependabot[bot]"}}')" "none pr" "Dependabot: nothing"
same "$(decide '{"pr":{"labels":["x"]}}')" "none pr" "without the label: nothing"
same "$(decide "{\"pr\":{\"head\":\"$B\"}}")" "none old" "there is a newer commit: nothing"
same "$(decide '{"conclusion":"skipped"}')" "none result" "a skipped check: nothing"
same "$(decide '{"conclusion":"success"}')" "none result" "it passed without help: nothing"
same "$(decide "$(with "$(tried)" '{"conclusion":"success"}')")" "passed " "it passed after an attempt: that is noted"
same "$(decide '{"step":"install"}')" "ask install" "a failed install needs a person"
for c in cancelled timed_out; do same "$(decide "{\"conclusion\":\"$c\"}")" "ask $c" "$c needs a person"; done
same "$(decide '{"step":""}')" "ask unknown" "a failure without a known step needs a person"
same "$(decide '{"main_fails":true}')" "ask main" "so does one that main has too"
same "$(decide "$(tried)")" "start " "the second attempt of two starts"
same "$(decide "$(tried "$B" 2)")" "ask limit" "the third does not, a person is asked"
same "$(decide "$(with "$(tried "$B" 2)" '{"limit":3}')")" "start " "a limit of 3 allows three"
same "$(decide "$(with "$(tried "$B" 3)" '{"limit":1}')")" "ask limit" "a lowered limit counts at once"
same "$(decide "$(tried "$A")")" "none running" "the same commit never gets two attempts"
same "$(decide '{"state":{"asked":true}}')" "none asked" "a person is asked only once"
same "$(decide "$(with "$(tried)" '{"conclusion":"success","guard":["x"]}')")" "ask guard" "weakened tests need a person, even if the check is green"
same "$(decide "$(with "$(tried)" '{"guard":["x"]}')")" "ask guard" "and no other attempt starts"
agent() { decide "$(with "$(tried "$1")" "$(with '{"kind":"agent"}' "${2:-"{}"}")")"; }
same "$(agent "$A")" "ask nothing" "an attempt without a new commit: a person is asked"
same "$(agent "$B")" "none pushed" "with one: the check decides"
same "$(agent "$B" '{"guard":["x"]}')" "ask guard" "unless it weakened tests"
same "$(agent "$A" '{"run_at":"2026-01-01T10:30:00Z"}')" "none old" "the end of an earlier attempt says nothing about this one"
same "$(decide '{"kind":"agent"}')" "none old" "nor does a run nobody counted"

# ---- the guard ---------------------------------------------------------------
guard() { jq -c '{status: "ahead", files: .}' <<<"$1" | bash "$S" guard | jq -r '.[]'; }
file() { jq -nc --arg f "$1" --arg s "$2" --arg p "$3" --arg old "${4:-}" '[{filename: $f, status: $s, patch: $p} + if $old == "" then {} else {previous_filename: $old} end]'; }
edit() { file "${2:-tests/a.test.ts}" modified "@@ -1,3 +1,3 @@"$'\n'"$1"; }
good() { same "$(guard "$1")" "" "fine: $2"; }
bad() { local o; o=$(guard "$1"); [[ -n $o ]] || fail "caught: $2"; has "$o" "$3" "caught: $2"; }
good "$(edit $'-const a = 1\n+const a = 2' src/a.ts)" "a change of the code"
good "$(edit $'+it("new", () => {\n+  expect(1).toBe(1)\n+})')" "an added test"
good "$(edit $'-it("old name", () => {\n+it("new name", () => {')" "a renamed test"
good "$(file tests/b.test.ts added $'@@ -0,0 +1 @@\n+test("x", f)')" "a new test file"
good "$(file tests/pages/a.test.ts renamed "" tests/a.test.ts)" "a test file moved inside tests/"
good "$(edit $'+const ok = /x/.test(name)\n-if (re.test(a)) skip()' src/a.ts)" "code that only looks like a test"
good "$(edit $'+Never use it.skip( or eslint-disable' specs/001-x/tasks.md)" "a spec that talks about it"
good "$(edit $'-  it.skip("a", f)\n+    it.skip("a", f)')" "a line that was there and only moved"
bad "$(file tests/a.test.ts removed $'@@ -1 +0,0 @@\n-x')" "a deleted test file" "tests/a.test.ts"
bad "$(file src/a.ts renamed "" tests/a.test.ts)" "a test file moved out of the tests" "tests/a.test.ts"
bad "$(file tests/a.ts renamed "" tests/a.test.ts)" "a test file renamed so that it does not run" "tests/a.test.ts"
bad "$(edit $'-it("a", f)\n-test("b", f)\n+it("c", f)')" "fewer tests" "removes 2 tests and adds 1"
bad "$(edit $'-  test.each([1])("a %s", f)')" "a removed test.each" "removes 1"
for t in 'it.skip("a", f)' 'test.only("a", f)' 'it.todo("a")' 'describe.skip("a", f)' 'test.describe.only("a", f)' 'it.skipIf(true)("a", f)' 'test.fixme("a", f)' 'it.fails("a", f)' 'xit("a", f)' 'fdescribe("a", f)' 'it("a", { skip: true }, f)' 'test.concurrent.skip("a", f)'; do
  bad "$(edit "+  $t")" "$t" "$t"
done
for t in '// eslint-disable-next-line' '/* eslint-disable */' '// @ts-ignore' '// @ts-nocheck' '// @ts-expect-error' '// biome-ignore lint: x'; do
  bad "$(edit "+  $t" src/a.tsx)" "$t" "${t:3:9}"
done
for f in vitest.config.mts eslint.config.mjs tsconfig.json package.json src/tsconfig.app.json; do bad "$(edit '+x' $f)" "a changed $f" "$f"; done
bad "$(jq -c '[.[0] | del(.patch)]' <<<"$(edit x src/a.ts)")" "a change too large to read" "could not be checked"
bad "$(jq -nc '[range(300) | {filename: "src/\(.).ts", status: "added", patch: "@@\n+x"}]')" "more files than GitHub lists" "could not be checked"
has "$(jq -nc '{status: "diverged", files: []}' | bash "$S" guard)" "rewritten" "caught: a rewritten history"
same "$(guard "$(edit '+it.skip("@ann `x` <b>", f)')")" 'tests/a.test.ts: `it.skip("@ann  x  <b>", f)`' "a quoted line can't leave its quotes, where it could ping someone"
hasnt "$(guard "$(file 'tests/@ann.test.ts' removed x)")" "@ann" "nor can a file name"

# ---- whole runs --------------------------------------------------------------
mkdir -p "$work/bin"
cat >"$work/bin/gh" <<'PY'
#!/usr/bin/env python3
import json, os, re, subprocess, sys
w, a = os.environ["FAKE_DIR"], sys.argv[1:]
db = json.load(open(f"{w}/db.json"))
def save(): json.dump(db, open(f"{w}/db.json", "w"))
if a[0] == "workflow":
    db["starts"].append(a); save(); sys.exit(int(os.environ.get("FAIL_DISPATCH", 0)))
body = json.load(sys.stdin) if "--input" in a else None
method = a[a.index("-X") + 1] if "-X" in a else "POST" if body else "GET"
path, _, query = next(x for x in a[1:] if x.startswith("repos/o/r/"))[10:].partition("?")
if os.environ.get("BREAK") and re.search(os.environ["BREAK"], f"{method} {path}"): sys.exit("gh: HTTP 502")
db["calls"] += 1
bot = {"login": "github-actions[bot]"}
cs = db["comments"]
if m := re.fullmatch(r"actions/runs/(\d+)", path): out = db["runs"][m[1]]
elif m := re.fullmatch(r"actions/runs/(\d+)/jobs", path): out = {"jobs": [{"id": int(m[1]) * 10, "name": "test", "conclusion": db["runs"][m[1]]["job"]}, {"id": 1, "name": "browser", "conclusion": "failure"}]}
elif m := re.fullmatch(r"check-runs/(\d+)/annotations", path): out = [{"title": None, "message": "x"}] + [{"title": t} for t in db["runs"][str(int(m[1]) // 10)]["titles"]]
elif m := re.fullmatch(r"actions/jobs/(\d+)/logs", path): sys.stdout.write(db["log"]); sys.exit()
elif path == "actions/workflows/ci.yml/runs": out = {"workflow_runs": [db["runs"][str(r)] for r in db["main"]]}
elif path == "pulls": out = [db["pr"]] if "head=o:feat" in query or "state=all" in query else []
elif path == "pulls/7": out = db["pr"]
elif path == "pulls/3": out = {"merged_by": {"login": "ann"}}
elif re.fullmatch(r"issues/5/events", path): out = db["events"]
elif m := re.fullmatch(r"collaborators/(.+)/permission", path):
    if m[1] not in db["roles"]: sys.exit("gh: Not Found (HTTP 404)")
    out = {"role_name": db["roles"][m[1]]}
elif path == "issues/7/comments":
    if method == "POST": cs.append({"id": 100 + db["calls"], "html_url": f"URL{len(cs)}", "user": bot, "body": body["body"]}); db["posts"] += 1; out = cs[-1]
    else: out = cs
elif m := re.fullmatch(r"issues/comments/(\d+)", path):
    c = next(c for c in cs if c["id"] == int(m[1])); out = c
    if method == "DELETE": cs.remove(c)
    else: c["body"] = body["body"]
elif m := re.fullmatch(r"statuses/(\w+)", path): db["statuses"].append([m[1][0], body["context"], body["state"], body["description"]]); out = {}
elif path.startswith("compare/"): db["compared"].append(re.sub(r"(\w)\1+", r"\1", path[8:])); out = db["compare"]
else: sys.exit(f"fake gh: unhandled {method} {path}")
save()
if "--jq" in a: sys.stdout.write(subprocess.run(["jq", "-rc", a[a.index("--jq") + 1]], input=json.dumps(out), capture_output=True, text=True, check=True).stdout)
else: print(json.dumps(out))
PY
chmod +x "$work/bin/gh"
export PATH="$work/bin:$PATH" FAKE_DIR=$work GH_TOKEN=x GITHUB_REPOSITORY=o/r DEFAULT_BRANCH=main GITHUB_RUN_ID=99 GITHUB_OUTPUT="$work/output" AUTO_FIX_ATTEMPTS=2 FIX_AGENT_FILE="$work/agent-fix.md"
printf 'safe-outputs:\n  threat-detection: true\n' >"$FIX_AGENT_FILE"
reset() {
  : >"$GITHUB_OUTPUT"
  jq -n --arg a "$A" '{calls: 0, posts: 0, starts: [], comments: [], statuses: [], compared: [], runs: {}, main: [], roles: {ann: "admin", bob: "write"}, log: "",
    events: [{event: "labeled", label: {name: "spec-approved"}, actor: {login: "ann", type: "User"}, created_at: "2026-01-01T00:00:00Z"}],
    compare: {status: "ahead", files: [{filename: "src/a.ts", status: "modified", patch: "@@\n+x"}]},
    pr: {number: 7, html_url: "PR7", state: "open", created_at: "c", merged_at: null, body: "Closes #5", user: {login: "app[bot]", type: "Bot"}, labels: [{name: "agent-generated"}],
         base: {ref: "main", repo: {full_name: "o/r"}}, head: {ref: "feat", sha: $a, repo: {full_name: "o/r"}}}}' >"$work/db.json"
}
db() { jq -r "$@" "$work/db.json"; }
change() { jq "$@" "$work/db.json" >"$work/x" && mv "$work/x" "$work/db.json"; }
run() { out=$(bash "$S" run "$1" 2>&1) && code=0 || code=$?; }
ci() {  # ID SHA CONCLUSION [TITLE]: the check ended
  change --arg id "$1" --arg s "$2" --arg c "$3" --arg t "${4-test failed}" '.pr.head.sha = $s | .runs[$id] = {id: ($id | tonumber), path: ".github/workflows/ci.yml", event: "pull_request", head_branch: "feat", head_sha: $s,
    head_repository: {full_name: "o/r"}, conclusion: $c, job: $c, titles: [$t], run_attempt: 1, created_at: "2026-01-01T00:00:00Z", html_url: "RUN\($id)"}'
  run "$1"
}
fixed() {  # ID [SHA]: the Fix Agent ended, and pushed SHA
  change --arg id "$1" --arg s "${2:-}" 'if $s != "" then .pr.head.sha = $s else . end | .runs[$id] = {id: ($id | tonumber), path: ".github/workflows/agent-fix.lock.yml", event: "workflow_dispatch",
    display_title: "Fix Agent for #7", head_branch: "main", head_sha: "m", conclusion: "success", created_at: (now | todate), html_url: "RUN\($id)"}'
  run "$1"
}
starts() { db '.starts | length'; }
comment() { db '[.comments[] | select(.user.login == "github-actions[bot]")] | last | .body'; }

reset; ci 1 "$A" failure "lint failed"
[[ $code == 0 ]] || fail "the first run" "$out"
same "$(starts)" 1 "a failure starts the Fix Agent"
same "$(db '.starts[0] | join(" ")' | grep -o 'agent-fix.lock.yml.*run_id=1')" "agent-fix.lock.yml --repo o/r --ref main -f item_number=7 -f run_id=1" "for this pull request and this failure"
same "$(db '.starts[0][-1]' | sed 's/^aw_context=//' | jq -c '[.actor, .item_type, .item_number, .pr_head_sha[0:3], (.trigger_label | length > 0)]')" '["ann","pull_request","7","aaa",true]' "on behalf of the person who approved the spec, and for this commit only"
has "$(comment)" "| 1 of 2 | lint |" "the comment counts it"
same "$(cat "$GITHUB_OUTPUT")" "" "no one is asked yet"
run 1; same "$(starts)" 1 "the same failure twice starts one attempt"
fixed 2 "$B"
same "$(db '.statuses | tojson')" '[["b","fix-guard","success","No test or rule was weakened."]]' "the guard is green for a harmless fix"
same "$(db '.compared[0]')" "a...b" "it compared what the attempt changed"
ci 3 "$B" success
has "$(comment)" "passed after 1 attempt." "the pull request says after how many attempts it passed"
same "$(db .posts) $(starts) $(db '.statuses | length')" "1 1 1" "one comment, no other start, and the guard ran once"

reset; ci 1 "$A" failure; fixed 2 "$B"; ci 3 "$B" failure "build failed"; fixed 4 "$C"; ci 5 "$C" failure "lint failed"
same "$(starts)" 2 "never more starts than the limit"
c=$(comment)
has "$c" "needs a person" "then a person is asked"; has "$c" "@ann" "by name"; has "$c" "| 2 of 2 | build |" "with what was tried"; has "$c" "\`lint\`" "and the step that fails now"
same "$(db '.comments | length')" 1 "still one comment"
same "$(db .posts)" 2 "but a new one, because GitHub tells nobody about a changed comment"
has "$(cat "$GITHUB_OUTPUT")" "asked=true" "Slack is told"
: >"$GITHUB_OUTPUT"; ci 6 "$D" failure; fixed 7
same "$(starts) $(db .posts) $(cat "$GITHUB_OUTPUT")" "2 2 " "later failures start and ask nothing"

reset; ci 1 "$A" failure; fixed 2
has "$(comment)" "no new commit" "an attempt that pushed nothing: a person is asked"
same "$(starts)" 1 "the second attempt is not used"
reset; ci 1 "$A" failure; ci 3 "$B" failure "build failed"; same "$(starts)" 2 "the check may end before the agent's run does"
same "$(db '.statuses | map(.[0]) | join(",")')" b "the guard ran by then"
fixed 2; has "$(db '.comments | length')$(comment)" "no new commit" "the newest attempt is judged by its own run"
reset; ci 1 "$A" failure; change '.compare.files = [{filename: "tests/a.test.ts", status: "removed"}]'; ci 3 "$B" success
same "$(db '.statuses[0][0:3] | join(" ")')" "b fix-guard failure" "a deleted test makes the guard red"
has "$(db '.statuses[0][3]')" "tests/a.test.ts" "it names the file"; has "$(comment)" "tests/a.test.ts" "so does the question"
hasnt "$(comment)" "passed after" "and the green check is not praised"

for t in "install failed" "" "strange failed"; do reset; ci 1 "$A" failure "$t"; same "$(starts) $(db .posts)" "0 1" "'$t' asks a person and uses no attempt"; done
reset; ci 1 "$A" cancelled; same "$(starts) $(db .posts)" "0 1" "so does a cancelled check"
reset; change '.runs["50"] = {id: 50, job: "failure", titles: []} | .main = [50]'; ci 1 "$A" failure; has "$(comment)" "\`main\`" "and one that fails on main"
reset; change '.runs["50"] = {id: 50, job: "success", titles: []} | .main = [50]'; ci 1 "$A" failure; same "$(starts)" 1 "a healthy main does not stop it"

reset; change '.roles.ann = "write"'; ci 1 "$A" failure; same "$(starts)" 0 "the approver lost the role: nothing starts"; has "$(comment)" "approved" "and a person is asked"
reset; change '.pr.body = "no item"'; ci 1 "$A" failure; same "$(starts) $(db .posts)" "0 1" "no item, so no approver: a person is asked"
reset; change '.events[0].label.name = "ready-for-spec" | .pr.body = "Closes #5"'; ci 1 "$A" failure; same "$(starts)" 0 "a person who only asked for a spec approved nothing"

reset; for s in "" 0 7; do AUTO_FIX_ATTEMPTS=$s ci 1 "$A" failure; done; same "$(db .calls)" 0 "off: GitHub is not even asked"
printf 'safe-outputs:\n  staged: true   # preview\n' >"$FIX_AGENT_FILE"; run 1; same "$(db .calls)" 0 "nothing while the Fix Agent is in preview"; has "$out" "preview" "and the log says why"
printf 'safe-outputs:\n' >"$FIX_AGENT_FILE"
reset; change '.pr.user = {login: "ann", type: "User"}'; ci 1 "$A" failure; same "$(starts) $(db .posts)" "0 0" "a person's pull request is left alone"
reset; ci 1 "$A" failure; change '.runs["1"].event = "push"'; run 1; same "$(starts)" 1 "a run on main is not a pull request"
reset; ci 1 "$A" success; change --arg b "$B" '.runs["1"].job = "failure" | .pr.head.sha = $b'; run 1; same "$(starts) $(db .posts)" "0 0" "a failure of an older commit is ignored"
reset; change '.comments = [{id: 1, user: {login: "eve"}, body: "<!-- auto-fix -->\n<!-- auto-fix-data {\"attempts\":[],\"asked\":true} -->"}, {id: 2, user: {login: "github-actions[bot]"}, body: "<!-- auto-fix -->\n<!-- auto-fix-data {\"attempts\":[],\"asked\":true} -->\n<!-- gh-aw-x -->"}]'
ci 1 "$A" failure; same "$(starts)" 1 "a look-alike comment changes nothing"
reset; ci 1 "$A" failure; change '.comments[0].body = "<!-- auto-fix -->\nbroken"'; ci 3 "$B" failure
[[ $code != 0 ]] || fail "an unreadable count must stop it"; same "$(starts)" 1 "an unreadable count never gives new attempts"

reset; FAIL_DISPATCH=1 ci 1 "$A" failure
[[ $code != 0 ]] || fail "a failed start must be reported"
has "$(comment)" "| 1 of 2 |" "a start that failed still counts"; has "$(comment)" "could not be started" "and a person is asked"
reset; change . ; BREAK='POST issues/7' ci 1 "$A" failure; [[ $code != 0 ]] || fail "must fail"; same "$(starts)" 0 "what can't be counted does not start"
reset; BREAK='GET actions/runs/1/jobs' ci 1 "$A" failure; [[ $code != 0 ]] || fail "must fail"; same "$(starts) $(db .posts)" "0 0" "a GitHub error is not taken for an answer"

# ---- the log for the agent ---------------------------------------------------
reset; ci 1 "$A" failure
change --arg l "$(for i in $(seq 1 400); do echo "2026-01-01T00:00:00.0000000Z line $i"; done; printf '2026-01-01T00:00:00.0000000Z \033[31mred\033[0m\n2026-01-01T00:00:00.0000000Z ##[error]Process completed with exit code 1.\n2026-01-01T00:00:00.0000000Z Post job cleanup.\n')" '.log = $l'
l=$(bash "$S" failure 1)
has "$(head -1 <<<"$l")" "test" "the log starts with the failed step"
has "$l" "line 400"$'\n'"red" "it has the end of the log, without times and colours"
hasnt "$l" "Post job" "but not the cleaning up"; hasnt "$l" "line 200"$'\n' "nor its beginning"
(($(wc -l <<<"$l") <= 205)) || fail "at most 200 lines"
change '.log = ("x" * 3000000)'; (($(bash "$S" failure 1 | wc -c) < 45000)) || fail "a huge log is cut"; echo "ok: a huge log is cut"
if bash "$S" failure "1; id" 2>/dev/null; then fail "a run number is a number"; fi

# ---- the workflows -----------------------------------------------------------
python3 - "$here/../workflows" <<'PY'
import sys, yaml
def check(ok, name):
    print(("ok: " if ok else "FAIL: ") + name)
    if not ok: sys.exit(1)
load = lambda f: yaml.load(open(f"{sys.argv[1]}/{f}"), Loader=yaml.BaseLoader)
w, ci, fix = load("auto-fix.yml"), load("ci.yml"), load("agent-fix.lock.yml")
job = w["jobs"]["fix"]
check(w["on"]["workflow_run"]["workflows"] == [ci["name"], fix["name"]], "it wakes up after CI and the Fix Agent")
check(job["concurrency"]["cancel-in-progress"] == "false" and job["concurrency"]["queue"] == "max", "one at a time, and none is dropped")
check(job["steps"][0]["with"]["ref"] == "${{ github.event.repository.default_branch }}", "the script comes from the default branch")
check("${{" not in "".join(s.get("run", "") for s in job["steps"]), "no outside text is placed in a script")
check("'priority': 'P2'" in str(job), "a failure files a P2 issue")
check({"item_number", "run_id", "aw_context"} <= set(fix["on"]["workflow_dispatch"]["inputs"]) and "issue_comment" in fix["on"], "the Fix Agent can be started both ways")
check("Fix Agent for #" in fix["run-name"].replace("{0}", ""), "its run says which pull request it is for")
steps = fix["jobs"]["agent"]["steps"]; names = [s.get("name") for s in steps]
i = names.index("Get the log of the failed check")
check(i < names.index("Checkout PR branch") and "run_id" in steps[i]["if"], "the log is read by the script of the default branch")
PY
echo "all automatic fix tests passed"
