#!/usr/bin/env bash
# Tests for notion-roadmap.sh: first the pure commands, then whole runs against
# a fake Notion API and a fake `gh`. No network, no tokens.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
S="$here/notion-roadmap.sh"
work=$(mktemp -d)
trap 'kill "${server_pid:-}" 2>/dev/null || true; rm -rf "$work"' EXIT
export GITHUB_REPOSITORY=o/r DEFAULT_BRANCH=main
check() { jq -e "$2" <<<"$1" >/dev/null || { echo "FAIL: $3"; echo "$1"; exit 1; }; echo "ok: $3"; }
same() { [[ $1 == "$2" ]] || { echo "FAIL: $3"; echo "  got:  $1"; echo "  want: $2"; exit 1; }; echo "ok: $3"; }

# ---- derive: one row + GitHub facts -> changes -------------------------------
# derive ROW_OVERRIDES [INPUT_OVERRIDES]
derive() {
  jq -nc --argjson r "$1" --argjson i "${2:-"{}"}" '
    {row: ({id: "a", item: "Item", no: 32, status: "Idea", stream: "Stream 1", order: 1, needs: "", question: "",
            picked_by: null, picked_at: null, issue: 5, issue_url: "https://github.com/o/r/issues/5",
            spec_url: "", spec_state: null, build_url: "", build_state: null} + $r),
     rows: [{item: "Login", no: 30, status: "Dropped"}, {item: "Redesign 1: menu", no: 31, status: "Live"},
            {item: "Item", no: 32, status: "Live"}, {item: "Other", no: 33, status: "Being built"}],
     prs: [], labels: [], questions: [], now: ("2026-01-10T12:00:00Z" | fromdate), actions_url: "ACTIONS"} + $i' | bash "$S" derive
}
pr() { jq -nc --arg k "$1" --arg s "$2" --arg c "$3" --argjson n "${4:-7}" '{number: $n, url: "https://github.com/o/r/pull/\($n)", state: $s, created_at: $c,
  merged_at: (if $s == "Merged" then "2026-01-10T11:00:00Z" else null end), spec: [], build: []} + {($k): [5]}'; }
writing='{"status":"Spec being written","picked_by":"Spec writer","picked_at":"2026-01-10T06:43:00.000+05:30"}'
building='{"status":"Being built","picked_by":"Implementer","picked_at":"2026-01-10T06:00:00Z","spec_state":"Merged"}'

out=$(derive "$writing" "{\"prs\":[$(pr spec Open 2026-01-10T01:30:00Z)]}")
check "$out" '.Status.status.name == "Spec PR raised" and .["Spec PR"].url == "https://github.com/o/r/pull/7" and .["Spec PR state"].select.name == "Open" and .["Picked by"].select == null' "a spec PR moves the row on, links it and releases it"
out=$(derive "$writing" "{\"prs\":[$(pr spec Merged 2026-01-01T00:00:00Z)]}")
check "$out" 'has("Status") | not' "a merged spec PR from an earlier round does not count"
out=$(derive "$building" "{\"prs\":[$(pr build Open 2026-01-10T07:00:00Z)]}")
check "$out" '.Status.status.name == "Build PR raised"' "a build PR moves the row on"
out=$(derive "$building" "{\"prs\":[$(pr build Merged 2026-01-10T07:00:00Z)]}")
check "$out" '.Status.status.name == "Live" and .["Live since"].date.start == "2026-01-10"' "a merged build PR makes the row Live"
out=$(derive '{"status":"Spec PR raised"}' "{\"prs\":[$(pr spec Merged 2026-01-10T07:00:00Z)]}")
check "$out" '(has("Status") | not) and .["Spec PR state"].select.name == "Merged"' "merging a spec does not approve it"
for s in "On hold" "Ready for spec"; do
  out=$(derive "{\"status\":\"$s\"}" "{\"prs\":[$(pr build Merged 2026-01-10T07:00:00Z)]}")
  check "$out" 'has("Status") | not' "$s is left as a person set it"
done
out=$(derive '{"status":"Build PR raised","build_url":"https://github.com/o/r/pull/8"}' "{\"prs\":[$(pr build Closed 2026-01-10T07:00:00Z 8), $(pr build Open 2026-01-09T07:00:00Z 7)]}")
check "$out" '.["Build PR"].url == "https://github.com/o/r/pull/7"' "a link to a closed PR is replaced by the open one"
out=$(derive '{"status":"Build PR raised"}' "{\"prs\":[$(pr build Closed 2026-01-10T07:00:00Z)]}")
check "$out" '(has("Status") | not) and (.["Question for you"].rich_text[0].text.content | test("closed without merging"))' "a closed build PR is asked about, not rebuilt"
check "$(derive "$building")" '. == {}' "nothing new means no change"

# Questions
clar='{"labels":["needs-clarification"],"questions":[{"id":"Q1","text":"Who?"}]}'
out=$(derive "$writing" "$clar")
check "$out" '.["Question for you"].rich_text[0].text.content | startswith("From GitHub: ") and endswith("\nQ1. Who?")' "the agent's questions reach Question for you"
check "$(derive "$(jq -c '. + {question: "Mine?"}' <<<"$writing")" "$clar")" '. == {}' "a question written by a person is never overwritten"
out=$(derive "$(jq -c '. + {question: "From GitHub: old"}' <<<"$writing")")
check "$out" '.["Question for you"].rich_text == []' "an answered question is cleared"
out=$(derive "$building" '{"now": 1768100000}')
check "$out" '.["Question for you"].rich_text[0].text.content | test("no PR yet.*ACTIONS")' "a run with no PR after 12 hours is pointed out"
approved() { derive "{\"status\":\"Spec approved\",\"spec_state\":\"$1\",\"needs\":\"$2\"}"; }
check "$(approved Open "")" '.["Question for you"].rich_text[0].text.content | test("Merge the spec PR first")' "approving an unmerged spec asks for the merge"
check "$(approved Merged "31 to 33")" '. == {}' "waiting for another item needs no question"
for bad in "99" "Unknown thing" "Redesign 1" "30"; do
  check "$(approved Merged "$bad")" '.["Question for you"].rich_text[0].text.content | test("matches no item")' "Needs first \"$bad\" is asked about"
done

# ---- pick --------------------------------------------------------------------
pick() { jq -nc --argjson r "$1" '{rows: [$r[] | {id: "x", item: .id, no: null, status: "Spec approved", stream: "S1", order: null, needs: "", private: false, issue: 1, issue_url: "u", spec_state: "Merged"} + .]}' | bash "$S" pick "$2" | paste -sd' '; }
same "$(pick '[{"id":"a","status":"Ready for spec","order":3},{"id":"b","status":"Ready for spec","order":2},{"id":"c","status":"Being built","order":1},{"id":"d","status":"Ready for spec","stream":"S2"}]' spec)" "b d" "specs: lowest Order per stream, also while an item is being built"
same "$(pick '[{"id":"a","status":"Ready for spec"},{"id":"b","status":"Spec being written"}]' spec)" "" "specs: one at a time per stream"
same "$(pick '[{"id":"a","status":"Ready for spec","private":true,"order":1},{"id":"b","status":"Ready for spec","issue":null,"issue_url":"https://github.com/other/repo/issues/1"}]' spec)" "" "specs: private rows and rows of another repo are left alone"
same "$(pick '[{"id":"a","order":2},{"id":"b","order":1,"spec_state":"Open"},{"id":"c","order":3}]' build)" "a" "builds: only merged specs, lowest Order first"
for s in "Being built" "Build PR raised"; do same "$(pick "[{\"id\":\"a\"},{\"id\":\"b\",\"status\":\"$s\"}]" build)" "" "builds: nothing starts while one is $s"; done
nf() { pick "[{\"id\":\"a\",\"needs\":\"$1\"},{\"id\":\"l1\",\"no\":31,\"status\":\"Live\",\"item\":\"Redesign 1: menu, sign-in\"},{\"id\":\"l2\",\"no\":32,\"status\":\"Live\"},{\"id\":\"w\",\"no\":33,\"status\":\"Idea\"}]" build; }
same "$(nf "031")|$(nf "031 to 032")|$(nf "#31, 32")|$(nf "redesign 1: menu, sign-in")" "a|a|a|a" "builds: Needs first takes numbers, ranges, lists and titles"
same "$(nf "031 to 033")|$(nf "33")|$(nf "Redesign 1")|$(nf "after 31")" "|||" "builds: Needs first that is not live, or unclear, blocks"

# ---- PRs and blocks ----------------------------------------------------------
raw() { jq -nc --arg b "$1" --arg repo "${2:-o/r}" --arg base "${3:-main}" '[{number: 1, html_url: "u", state: "open", created_at: "c", merged_at: null, body: $b, base: {ref: $base}, head: {repo: {full_name: $repo}}}]' | bash "$S" normalize-prs; }
check "$(raw 'Spec for #5. Closes #6')" '.[0].spec == [5] and .[0].build == []' "Spec for #N is a spec PR, never a build PR"
check "$(raw 'Fixes #5, closes #50')" '.[0].build == [5, 50]' "closing keywords make a build PR"
check "$(raw 'mentions #5')" '.[0].spec == [] and .[0].build == []' "a bare #N is no link"
check "$(raw 'Closes #5' evil/r)$(raw 'Closes #5' o/r other)" '. == []' "fork PRs and PRs into other branches do not count"

# ---- whole runs --------------------------------------------------------------
mkdir -p "$work/bin"
cat >"$work/notion.py" <<'PY'
import json, re, sys
from http.server import BaseHTTPRequestHandler, HTTPServer
w = sys.argv[1]
t = lambda s: [{"plain_text": s, "annotations": {"bold": False, "code": False}}]
rows = json.load(open(f"{w}/rows.json"))
flaky = {"left": 1}
def page(r):
    p = {k: {"type": "x"} for k in []}
    p["Item"] = {"title": t(r["Item"])}
    for k in ("What and why", "Needs first", "Question for you"): p[k] = {"rich_text": t(r[k]) if r.get(k) else []}
    for k in ("Stream", "Picked by", "Spec PR state", "Build PR state"): p[k] = {"select": {"name": r[k]} if r.get(k) else None}
    for k in ("GitHub issue", "Spec PR", "Build PR"): p[k] = {"url": r.get(k)}
    for k in ("No", "Order"): p[k] = {"number": r.get(k)}
    p["Status"] = {"status": {"name": r["Status"]}}
    p["Picked at"] = {"date": {"start": r["Picked at"]} if r.get("Picked at") else None}
    p["Project"] = {"relation": [{"id": r.get("Project", "p-1")}]}
    return {"id": r["id"], "url": f"https://notion/{r['id']}", "properties": p}
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def reply(self, body, code=200):
        body = json.dumps(body).encode()
        self.send_response(code); self.send_header("Content-Length", str(len(body)))
        if code == 429: self.send_header("Retry-After", "1")
        self.end_headers(); self.wfile.write(body)
    def body(self): return json.loads(self.rfile.read(int(self.headers["Content-Length"])))
    def do_POST(self):
        b = self.body()
        assert self.path == "/v1/data_sources/ds/query" and self.headers["Authorization"] == "Bearer secret"
        if flaky["left"]: flaky["left"] -= 1; return self.reply({"message": "slow down"}, 429)
        i = int(b.get("start_cursor", 0))  # two rows per page: tests paging
        self.reply({"results": [page(r) for r in rows[i:i + 2]], "has_more": i + 2 < len(rows), "next_cursor": str(i + 2)})
    def do_GET(self):
        if m := re.match(r"/v1/blocks/(.+)/children", self.path):
            bl = lambda ty, s, **k: {"id": "b", "type": ty, "has_children": False, ty: {"rich_text": t(s), **k}}
            if m[1] == "nested": return self.reply({"results": [bl("paragraph", "inside")], "has_more": False})
            return self.reply({"results": [bl("callout", "hint"), bl("heading_2", "Must have"), bl("to_do", "ping @alice", checked=False),
                {**bl("bulleted_list_item", "outer"), "id": "nested", "has_children": True}], "has_more": False})
        self.reply({"message": "no"}, 404)
    def do_PATCH(self):
        id = self.path.split("/")[-1]; props = self.body()["properties"]
        open(f"{w}/notion.log", "a").write(json.dumps({"id": id, **props}) + "\n")
        r = next(r for r in rows if r["id"] == id)
        for k, v in props.items():
            (ty, x), = v.items()
            r[k] = x and (x["name"] if ty in ("status", "select") else x["start"] if ty == "date" else "".join(y["text"]["content"] for y in x) if ty == "rich_text" else x)
        json.dump(rows, open(f"{w}/rows.json", "w")); self.reply({})
srv = HTTPServer(("127.0.0.1", 0), H)
open(f"{w}/port", "w").write(str(srv.server_port)); srv.serve_forever()
PY
cat >"$work/bin/gh" <<'PY'
#!/usr/bin/env python3
import json, os, subprocess, sys
w, a = os.environ["FAKE_DIR"], sys.argv[1:]
stdin = sys.stdin.read() if "--input" in a else ""
open(f"{w}/gh.log", "a").write(json.dumps(a + [stdin]) + "\n")
if a[0] == "workflow": sys.exit(int(os.environ.get("FAIL_DISPATCH", 0)))
path = next(x for x in a[1:] if x.startswith("repos/")).split("?")[0]
if path == "repos/o/r/pulls": out = json.load(open(f"{w}/prs.json"))
elif path == "repos/o/r/pulls/21/files": out = [{"filename": "README.md"}, {"filename": "specs/007-promo/spec.md"}]
elif path == "repos/o/r/issues" and stdin: out = {"number": 40}
elif path == "repos/o/r/issues/11": out = {"labels": []}
else: sys.exit(f"fake gh: unhandled {path}")
if "--jq" in a: sys.stdout.write(subprocess.run(["jq", "-rc", a[a.index("--jq") + 1]], input=json.dumps(out), capture_output=True, text=True, check=True).stdout)
else: print(json.dumps(out))
PY
chmod +x "$work/bin/gh"
cat >"$work/rows.json" <<'JSON'
[{"id": "live", "Item": "Old", "Status": "Live", "No": 1, "GitHub issue": "https://github.com/o/r/issues/1"},
 {"id": "wip", "Item": "Promo", "Status": "Spec being written", "Stream": "S1", "Picked by": "Spec writer", "Picked at": "2026-01-10T01:13:00Z", "GitHub issue": "https://github.com/o/r/issues/11"},
 {"id": "new", "Item": "Gift cards", "Status": "Ready for spec", "Stream": "S1", "Order": 2, "What and why": "Sell more"},
 {"id": "build", "Item": "Refunds", "Status": "Spec approved", "Stream": "S2", "No": 3, "Spec PR state": "Merged", "GitHub issue": "https://github.com/o/r/issues/12", "Needs first": "001"},
 {"id": "elsewhere", "Item": "Other app", "Status": "Ready for spec", "Stream": "S3", "Project": "p-2"}]
JSON
cat >"$work/prs.json" <<'JSON'
[{"number": 21, "html_url": "https://github.com/o/r/pull/21", "state": "open", "created_at": "2026-01-10T01:30:00Z", "merged_at": null,
  "body": "Spec for #11", "base": {"ref": "main"}, "head": {"repo": {"full_name": "o/r"}}}]
JSON
python3 "$work/notion.py" "$work" & server_pid=$!
for _ in $(seq 50); do [[ -s $work/port ]] && break; sleep 0.1; done
export NO_PROXY=127.0.0.1 no_proxy=127.0.0.1 FAKE_DIR=$work PATH="$work/bin:$PATH" GH_TOKEN=x
NOTION_API_URL="http://127.0.0.1:$(cat "$work/port")"
export NOTION_API_URL NOTION_TOKEN=secret NOTION_DATA_SOURCE_ID=ds NOTION_PROJECT_ID=p1 NOTION_ACTOR=alice
rows() { cat "$work/rows.json"; }

bash "$S" catch-up >/dev/null
check "$(rows)" '.[1] | .Status == "Spec PR raised" and .No == 7 and .["Picked by"] == null' "catch-up survives a 429, reads every page and takes No from the spec folder"
check "$(jq -sc . "$work/notion.log")" 'map(.id) == ["wip"]' "catch-up only writes rows that changed"
bash "$S" catch-up >/dev/null
check "$(jq -sc . "$work/notion.log")" 'length == 1' "a second catch-up changes nothing"

if FAIL_DISPATCH=1 bash "$S" start build >/dev/null 2>&1; then echo "FAIL: a failed start must fail the run"; exit 1; fi
check "$(rows)" '.[3] | .Status == "Spec approved" and .["Picked by"] == null' "a row is given back when the agent does not start"

: >"$work/gh.log"
bash "$S" start spec >/dev/null
check "$(rows)" '.[2] | .Status == "Spec being written" and .["Picked by"] == "Spec writer" and .["GitHub issue"] == "https://github.com/o/r/issues/40"' "start spec claims the row and links its new issue"
check "$(rows)" '.[4].Status == "Ready for spec"' "rows of another project are left alone"
check "$(jq -sc '[.[] | select(.[0] == "api")][0][-1] | fromjson' "$work/gh.log")" '.title == "Gift cards" and (.body | startswith("Sell more\n\n## Must have\n\n- [ ] ping @\u2060alice\n\n- outer\n  inside\n\n---\nFrom the roadmap in Notion: "))' "the page becomes the issue, without the hint or live mentions"
check "$(jq -sc '[.[] | select(.[0] == "workflow")]' "$work/gh.log")" 'length == 1 and (.[0] | index("agent-research.lock.yml") and index("item_number=40") and any(.[]; test("\"actor\":\"alice\"")))' "the Research Agent starts on behalf of NOTION_ACTOR"
bash "$S" start build >/dev/null
check "$(jq -sc '.[-1]' "$work/gh.log")" 'index("agent-dev.lock.yml") and index("item_number=12")' "start build starts the Dev Agent"

bash "$S" started 11 spec-approved >/dev/null
check "$(rows)" '.[1] | .Status == "Being built" and .["Picked by"] == "Implementer"' "a label added on GitHub marks the row as picked"
if bash "$S" check >/dev/null 2>&1; then echo "FAIL: check must fail when Notion refuses"; exit 1; fi
echo "ok: check fails when Notion refuses"

# ---- schema ------------------------------------------------------------------
schema='{"properties":{"Item":{"type":"title"},"Status":{"type":"status","status":{"options":[{"name":"Idea"}]}},"No":{"type":"rich_text"}}}'
problems=$(bash "$S" schema-problems <<<"$schema")
grep -q 'Property "No" should be of type number, but is rich_text' <<<"$problems" && grep -q 'Property "Spec PR" .* missing' <<<"$problems" \
  && grep -q 'Status has no option "Live"' <<<"$problems" || { echo "FAIL: schema problems"; echo "$problems"; exit 1; }
echo "ok: missing fields and statuses are named"
echo "all notion-roadmap tests passed"
