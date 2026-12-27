#!/usr/bin/env bash
# Tests for pr-pictures.sh with made-up browser results, a fake `gh` and a local
# git repo as GitHub. No network, no tokens.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
S="$here/pr-pictures.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fail() { echo "FAIL: $1"; [[ -z ${2:-} ]] || echo "$2"; exit 1; }
has() { [[ $1 == *"$2"* ]] || fail "$3" "$1"; echo "ok: $3"; }
hasnt() { [[ $1 != *"$2"* ]] || fail "$3" "$1"; echo "ok: $3"; }
same() { [[ $1 == "$2" ]] || fail "$3" " got: $1"$'\n'"want: $2"; echo "ok: $3"; }

mkdir -p "$work/bin"
cat >"$work/bin/gh" <<'PY'
#!/usr/bin/env python3
import fcntl, json, os, re, subprocess, sys
w = os.environ["FAKE_DIR"]; a = sys.argv[1:]; assert a[0] == "api", a
lock = open(f"{w}/lock", "w"); fcntl.flock(lock, fcntl.LOCK_EX)  # two runs at once share this file
db = json.load(open(f"{w}/db.json"))
method = a[a.index("-X") + 1] if "-X" in a else "GET"
body = json.load(sys.stdin) if "--input" in a else None
path = next(x for x in a if x.startswith("repos/o/r/"))[10:].split("?")[0]
if os.environ.get("BREAK") and re.search(os.environ["BREAK"], path): sys.exit("gh: HTTP 502")
bot = {"login": "github-actions[bot]"}
if m := re.fullmatch(r"pulls/(\d+)", path):
    if m[1] not in db["pulls"]: sys.exit("gh: Not Found (HTTP 404)")
    out = db["pulls"][m[1]]
elif m := re.fullmatch(r"issues/(\d+)/comments", path):
    c = db["comments"].setdefault(m[1], [])
    if method == "POST": c.append({"id": 100 + len(c), "user": bot, "body": body["body"]}); db["writes"] += 1
    out = c
elif m := re.fullmatch(r"issues/comments/(\d+)", path):
    db["writes"] += 1; out = {}
    for l in db["comments"].values():
        for c in l:
            if c["id"] == int(m[1]): c["body"] = body["body"]
else: sys.exit(f"fake gh: unhandled {path}")
json.dump(db, open(f"{w}/db.json", "w"))
if "--jq" in a: sys.stdout.write(subprocess.run(["jq", "-rc", a[a.index("--jq") + 1]], input=json.dumps(out), capture_output=True, text=True, check=True).stdout)
else: print(json.dumps(out))
PY
chmod +x "$work/bin/gh"
SHA=1111111111111111111111111111111111111111
export PATH="$work/bin:$PATH" FAKE_DIR=$work GH_TOKEN=x GITHUB_REPOSITORY=o/r GITHUB_SERVER_URL=https://github.com
export PICTURES_REMOTE="$work/remote.git" PR=7 HEAD_SHA=$SHA RUN_ID=55 RUN_ATTEMPT=1
reset() {
  rm -rf "$work/remote.git"; git init -q --bare "$work/remote.git"
  jq -n --arg sha "$SHA" '{writes: 0, comments: {}, pulls: {"7": {state: "open", head: {sha: $sha}}, "8": {state: "open", head: {sha: $sha}}, "9": {state: "closed", head: {sha: $sha}}}}' >"$work/db.json"
}
results() { rm -rf "$work/r"; mkdir -p "$work/r/files"; TESTS=$1 python3 - "$work/r" <<'PY'
# A test: "name|phone|computer", each "status:picture kind"
import json, os, struct, sys, zlib
r = sys.argv[1]; specs = []
def png(extra=0):
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 0, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(b"\0\0")) + b"x" * extra + chunk(b"IEND", b"")
for i, line in enumerate(filter(None, os.environ["TESTS"].split("\n"))):
    title, *cells = line.rsplit("|", 2); tests = []
    for project, cell in zip(["phone, 320 px", "computer, 1280 px"], cells):
        status, kind = cell.split(":"); at = []
        d = f"files/t{i}-{project[:5]}"; os.makedirs(f"{r}/{d}", exist_ok=True); f = f"{d}/test-finished-1.png"
        if kind == "outside": f = "files/../../secret.png"; open(f"{r}/../secret.png", "wb").write(png())
        elif kind == "strange": f = f"{d}/a$(id).png"; open(f"{r}/{f}", "wb").write(png())
        elif kind == "link": open(f"{r}/../secret.png", "wb").write(png()); os.symlink(f"{r}/../secret.png", f"{r}/{f}")
        elif kind != "none": open(f"{r}/{f}", "wb").write({"ok": png(), "big": png(1100000), "fake": b"<svg onload=x>"}[kind])
        if kind != "none": at.append({"name": "screenshot", "contentType": "image/png", "path": f"/home/runner/work/r/r/browser-results/{f}"})
        tests.append({"projectName": project, "status": status, "results": [{"attachments": [{"name": "video", "contentType": "video/webm", "path": "/x/browser-results/v.webm"}] + at}]})
    specs.append({"title": title, "tests": tests})
json.dump({"suites": [{"title": "pages.spec.ts", "specs": specs[:1], "suites": [{"title": "group", "specs": specs[1:]}]}]}, open(f"{r}/results.json", "w"))
PY
}
publish() { bash "$S" publish "$work/r"; }
comment() { jq -r --arg n "${1:-7}" '.comments[$n] // [] | map(select(.user.login == "github-actions[bot]" and (.body | contains("gh-aw") | not))) | "\(length)", .[].body' "$work/db.json"; }
files() { git -C "$work/remote.git" ls-tree -r --name-only pr-pictures 2>/dev/null | xargs; }
commits() { git -C "$work/remote.git" rev-list --count pr-pictures; }

# ---- the comment -------------------------------------------------------------
reset; results 'US1-1 opens|expected:ok|expected:ok
US1-2 shows the error|expected:ok|unexpected:ok
US1-3 no picture|expected:none|skipped:none'
publish >/dev/null; c=$(comment)
has "$c" "| Test | phone, 320 px | computer, 1280 px |" "one column for each size"
has "$c" "US1-1 opens" "tests are listed by name"
has "$c" "US1-2 shows the error" "also those in a group"
has "$c" "1 of 3 tests failed" "a failure in one size is a failure"
[[ $(grep "US1-1" <<<"$c" | grep -o "✅" | wc -l) == 2 && $(grep "US1-2" <<<"$c" | grep -o "❌" | wc -l) == 1 ]] || fail "each size shows its result" "$c"
echo "ok: each size shows its result"
has "$(grep "US1-3" <<<"$c")" "not run" "a skipped test is named, not shown as passed"
has "$c" 'src="https://github.com/o/r/raw/pr-pictures/7/55-1/01.png"' "pictures come from the branch"
has "$c" '`1111111`' "the commit is named"
has "$c" "only what has a browser test" "it says what it does not show"
same "$(files)" "7/55-1/01.png 7/55-1/02.png 7/55-1/03.png 7/55-1/04.png README.md vercel.json" "only the pictures are on the branch"
same "$(git -C "$work/remote.git" show pr-pictures:vercel.json | jq -c .git)" '{"deploymentEnabled":false}' "Vercel does not deploy the branch"

RUN_ID=56 publish >/dev/null; c=$(comment)
same "$(head -1 <<<"$c")" 1 "the next run updates the same comment"
has "$c" "/7/56-1/01.png" "with its own pictures"
hasnt "$(files)" "55-1" "the old ones are gone"
same "$(commits)" 1 "the branch stays a single commit"
jq '.comments["7"] = [{id: 1, user: {login: "eve"}, body: "<!-- browser-checks -->\nx"}, {id: 2, user: {login: "github-actions[bot]"}, body: "<!-- browser-checks -->\n<!-- gh-aw-agentic-workflow: X -->"}]' "$work/db.json" >"$work/x" && mv "$work/x" "$work/db.json"
publish >/dev/null
same "$(jq -c '[.comments["7"][] | .body | length > 100]' "$work/db.json")" "[false,false,true]" "look-alikes by a person or an agent are left alone"

# ---- results are not trusted -------------------------------------------------
reset; results 'big|expected:big|expected:ok
fake|expected:fake|expected:ok
outside|expected:outside|expected:ok
link|expected:link|expected:ok
strange|expected:strange|expected:ok
@ann <img src=x> [a](b) | `x`|expected:ok|expected:ok'
publish >/dev/null; c=$(comment)
same "$(files | grep -o "[0-9]*.png" | xargs)" "01.png 02.png 03.png 04.png 05.png 06.png 07.png" "only real, small pictures inside the results are published"
has "$(grep "| big" <<<"$c")" "too large" "a large picture is named"
has "$(grep "| fake" <<<"$c")" "not a picture" "so is a false one"
[[ $(grep -c "not a picture" <<<"$c") == 4 ]] || fail "paths outside, links and strange names are refused" "$c"
echo "ok: paths outside, links and strange names are refused"
has "$c" "5 pictures were left out" "and counted"
hasnt "$c" "@ann" "a name pings nobody"; hasnt "$c" "<img src=x>" "or adds HTML"; hasnt "$c" "[a](b)" "or a link"
reset; results "$(for i in $(seq 1 12); do echo "test $i|expected:ok|expected:ok"; done)"; publish >/dev/null; c=$(comment)
same "$(grep -o '<img' <<<"$c" | wc -l | tr -d ' ')" 20 "at most 20 pictures are shown"
has "$c" "4 pictures were left out" "and the comment says how many are missing"
has "$c" "test 12" "their tests are still listed"
reset; results "$(for i in $(seq 1 150); do echo "test $i|expected:none|expected:none"; done)"; publish >/dev/null; c=$(comment)
has "$c" "50 more tests" "a very long list is cut and says so"
reset; rm -rf "$work/r"; mkdir "$work/r"; publish >/dev/null; c=$(comment)
has "$c" "could not run" "no results: the comment says so"
echo '{"suites": 5}' >"$work/r/results.json"; publish >/dev/null; has "$(comment)" "could not run" "broken results too"

# ---- timing ------------------------------------------------------------------
reset; results 'a|expected:ok|expected:ok'
HEAD_SHA=2222222222222222222222222222222222222222 publish >/dev/null
same "$(comment | head -1) $(files)" "0 " "an outdated commit changes nothing"
PR=9 publish >/dev/null; same "$(comment 9 | head -1)" 0 "nor does a closed pull request"
if PR='7; id' publish >/dev/null 2>&1; then fail "a number that is not a number"; fi
reset
for p in 7 8; do (PR=$p publish >/dev/null) & done; wait
same "$(files | grep -oE '[78]/55-1/0[12]' | sort | xargs)" "7/55-1/01 7/55-1/02 8/55-1/01 8/55-1/02" "two pull requests at once both keep their pictures"
if BREAK='pulls/7' publish >/dev/null 2>&1; then fail "a GitHub error must fail"; fi
if BREAK='comments' publish >/dev/null 2>&1; then fail "a comment that can't be written must fail"; fi
echo "ok: a GitHub error is not hidden"

# ---- clean-up ----------------------------------------------------------------
jq '.pulls["8"].state = "closed"' "$work/db.json" >"$work/x" && mv "$work/x" "$work/db.json"
if BREAK='pulls/8' bash "$S" clean >/dev/null 2>&1; then fail "clean-up must fail when GitHub does"; fi
has "$(files)" "8/55-1" "when unsure, pictures are kept"
bash "$S" clean >/dev/null
same "$(files)" "7/55-1/01.png 7/55-1/02.png README.md vercel.json" "pictures of closed pull requests are removed, others stay"
before=$(git -C "$work/remote.git" rev-parse pr-pictures); bash "$S" clean >/dev/null
same "$(git -C "$work/remote.git" rev-parse pr-pictures)" "$before" "nothing to remove changes nothing"
reset; bash "$S" clean >/dev/null; same "$(files)" "" "without the branch, it does nothing"

python3 - "$here/../workflows" <<'PY'
import sys, yaml
def check(ok, name):
    print(("ok: " if ok else "FAIL: ") + name)
    if not ok: sys.exit(1)
load = lambda f: yaml.load(open(f"{sys.argv[1]}/{f}"), Loader=yaml.BaseLoader)["jobs"]
a, b = load("ci.yml")["pictures"], load("pr-pictures-cleanup.yml")["clean"]
check(a["concurrency"] == b["concurrency"] and a["concurrency"]["cancel-in-progress"] == "false", "publishing and clean-up take turns")
check(all("'priority': 'P3'" in str(j) for j in (a, b)), "a failure of either files a P3 issue")
PY
echo "all picture tests passed"
