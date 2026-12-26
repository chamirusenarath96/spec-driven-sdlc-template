#!/usr/bin/env bash
# Tests for costs.sh: the pure parts with shortened logs of real runs, and the
# posting against a fake `gh`. No network, no tokens, no AI credits.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
S="$here/costs.sh" L="$here/fixtures/costs"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export GITHUB_REPOSITORY=o/r DEFAULT_BRANCH=main GITHUB_SERVER_URL=https://github.com
same() { [[ $1 == "$2" ]] || { printf 'FAIL: %s\n got: %s\nwant: %s\n' "$3" "$1" "$2"; exit 1; }; echo "ok: $3"; }
check() { jq -e "$2" <<<"$1" >/dev/null || { printf 'FAIL: %s\n%s\n' "$3" "$1"; exit 1; }; echo "ok: $3"; }
has() { [[ $1 == *"$2"* ]] || { printf 'FAIL: %s\n%s\n' "$3" "$1"; exit 1; }; echo "ok: $3"; }
hasnt() { [[ $1 != *"$2"* ]] || { printf 'FAIL: %s\n%s\n' "$3" "$1"; exit 1; }; echo "ok: $3"; }

# ---- reading a log -----------------------------------------------------------
parse() { bash "$S" parse <"$L/conclusion-$1.txt"; }
same "$(parse normal)" '{"agent":3896,"scan":2317}' "the credits come from the values the workflow records"
same "$(parse no-cost)" '{"agent":null,"scan":null}' "no value is unknown, not 0"
same "$(parse two-numbers)" '{"agent":null,"scan":2317}' "two different numbers are unknown"
same "$(parse imitated)" '{"agent":3896,"scan":2317}' "text that imitates a cost line is ignored"
same "$(bash "$S" parse </dev/null)" '{"agent":null,"scan":null}' "a log that is gone is unknown"
same "$(for f in first stopped normal; do parse $f; done | jq -c '(.agent + .scan) / 100 | round' | xargs)" "81 33 62" "the measured runs of docs/COSTS.md give the same totals"
item() { bash "$S" started-by <"$L/activation-$1.txt"; }
same "$(item issue)" 12 "the issue number comes from the first job"
same "$(item by-hand)" 12 "also for a run started by hand"
same "$(item pr)" 31 "and the pull request of /fix, /ui and reviews"
same "$(item imitated)" "" "two different numbers link to nothing"
same "$(bash "$S" started-by </dev/null)" "" "no log links to nothing"

# The names above are gh-aw's. If an update changes them, this fails here
# instead of reporting "unknown" for months.
for a in research ux ui dev review fix; do
  f="$here/../workflows/agent-$a.lock.yml"
  job() { awk -v j="  $1:" '/^  [a-z_]+:$/ {on = ($0 == j)} on' "$f"; }
  job conclusion >"$work/c"; job activation >"$work/a"
  # shellcheck disable=SC2016
  { grep -qF 'GH_AW_AIC: ${{ needs.agent.outputs.aic }}' "$work/c" && grep -qF 'GH_AW_THREAT_DETECTION_AIC: ${{ needs.detection.outputs.aic }}' "$work/c" &&
    grep -qF 'GH_AW_EXPR_7C248226: ${{ github.event.issue.number ||' "$work/a" && grep -qF 'GH_AW_EXPR_76DF9333: ${{ github.event.pull_request.number ||' "$work/a"; } ||
    { echo "FAIL: agent-$a.lock.yml no longer logs the values costs.sh reads"; exit 1; }
done
echo "ok: all six compiled agents log these values"

# ---- private unless I choose -------------------------------------------------
allowed() { bash "$S" allowed "$1" "$2" >/dev/null && echo yes || echo no; }
same "$(for v in true false; do for s in on off "" ON maybe; do allowed $v "$s"; done; done | xargs)" "yes no yes yes yes yes no no yes no" \
  "a private repo reports unless off, a public one only when on"

# ---- one run in the comment --------------------------------------------------
row() { jq -nc --argjson r "$1" --argjson t "$2" --argjson a "$3" --argjson s "$4" '{run: $r, attempt: $t, at: "2026-12-26T09:23:00Z", agent: "Research", a: $a, s: $s}'; }
body=$(bash "$S" comment "[$(row 100 1 3896 2317)]" </dev/null)
has "$body" "| [2026-12-26](https://github.com/o/r/actions/runs/100/attempts/1) | Research | 38.96 | 23.17 | 62.13 |" "the row has date, agent, both parts, total and link"
has "$body" "**Total: 62.13 credits (\$0.62 at list price)**" "the total is in credits and dollars"
same "$(bash "$S" comment "[$(row 100 1 3896 2317)]" <<<"$body")" "$body" "the same run twice is counted once"
more=$(bash "$S" comment "[$(row 100 2 1000 0)]" <<<"$body")
has "$more" "72.13 credits" "a second attempt is counted too"
more=$(bash "$S" comment "[$(row 101 1 null null)]" <<<"$body")
has "$more" "| unknown | unknown | unknown |" "an unreadable cost shows unknown"
has "$more" "62.13 credits (\$0.62 at list price)**, plus 1 run with an unknown cost" "and the total says it is missing"
same "$(bash "$S" comment "[$(row 100 1 null null)]" <<<"$body")" "$body" "an expired log never replaces a known cost"
part=$(bash "$S" comment "[$(row 102 1 500 null)]" </dev/null)
has "$part" "| 5.00 | unknown | unknown |" "half a cost is not shown as a total"
has "$part" "Total: 5.00 credits" "but the known half is in the sum"

# ---- the month ---------------------------------------------------------------
same "$(bash "$S" month-range 2026-12)" '2026-12-01T00:00:00Z 2027-01-01T00:00:00Z' "a month ends when the next one begins"
same "$(NOW=2027-01-01T00:07:00Z bash "$S" month-range "")" '2026-12-01T00:00:00Z 2027-01-01T00:00:00Z' "without a month, it is the one before"
same "$(NOW=2026-03-31T23:59:59Z bash "$S" month-range "")" '2026-02-01T00:00:00Z 2026-03-01T00:00:00Z' "also on the 31st"
for bad in 2026-13 2026-1 'x; id' 2027-02; do
  if NOW=2027-01-05T00:00:00Z bash "$S" month-range "$bad" >/dev/null 2>&1; then echo "FAIL: accepted month $bad"; exit 1; fi
done
echo "ok: a month that is wrong or in the future is refused"

rows=$(jq -nc '[{run: 1, attempt: 1, at: "2026-12-01T00:00:00Z", agent: "Research", a: 3896, s: 2317, item: 12},
  {run: 2, attempt: 1, at: "2026-12-31T23:59:59Z", agent: "Dev", a: 1519, s: 1799, item: 12},
  {run: 3, attempt: 1, at: "2026-12-05T00:00:00Z", agent: "Fix", a: 101, s: 0, item: null},
  {run: 4, attempt: 1, at: "2026-12-05T00:00:00Z", agent: "Fix", a: null, s: 5, item: 13},
  {run: 5, attempt: 1, at: "2027-01-01T00:00:00Z", agent: "Dev", a: 9999, s: 0, item: 12},
  {run: 6, attempt: 1, at: "2026-11-30T23:59:59Z", agent: "Dev", a: 9999, s: 0, item: 12}]')
items=$(jq -nc '[{number: 12, title: "Promo | codes @ann", labels: ["live"], state: "closed", closed_at: "2026-12-31T10:00:00Z"},
  {number: 13, title: "Login", labels: ["being-built"], state: "open", closed_at: null},
  {number: 14, title: "Old", labels: ["live"], state: "closed", closed_at: "2026-11-30T10:00:00Z"},
  {number: 15, title: "No", labels: ["dropped"], state: "closed", closed_at: "2026-12-30T10:00:00Z"},
  {number: 16, title: "Idea", labels: ["idea"], state: "open", closed_at: null}]')
month() { jq -nc --argjson r "$1" --argjson i "$2" '{rows: $r, items: $i}' | bash "$S" summary 2026-12; }
sum=$(month "$rows" "$items")
check "$sum" '.total == 9637 and .runs == 4 and .unknown == 1' "the first and last second belong to the month, the seconds around it do not"
check "$sum" '([.agents[].total] | add) == .total and ([.per_item[].total] | add) == .total' "the parts add up to the total"
check "$sum" '.per_item[-1] | .item == null and .total == 101' "runs without an item have their own line"
check "$sum" '[.live[].number] == [12]' "only items that went live this month are listed"
check "$sum" '.open == [{"status": "idea", "count": 1}, {"status": "being-built", "count": 1}]' "open items are counted by status"
section=$(bash "$S" section <<<"$sum")
has "$section" "**96.37 credits (\$0.96 at list price)** in 4 runs, plus 1 run with an unknown cost" "the section starts with the total"
has "$section" "Not linked to an item" "the line without an item has a name"
hasnt "$section" "@ann" "a title pings nobody"
hasnt "$section" "Promo | codes" "a title can't break the table"
has "$(month '[]' '[]' | bash "$S" section)" "No agent ran" "an empty month says so"
has "$(month '[]' '[]' | bash "$S" section)" "Went live: nothing" "and that nothing went live"

report() { bash "$S" report "$1" "$2"; }
r=$(report 2026-11 "NOV" </dev/null); r=$(report 2027-01 "JAN" <<<"$r"); r=$(report 2026-12 "DEC" <<<"$r")
same "$(grep -oE '^(NOV|DEC|JAN)$' <<<"$r" | xargs)" "JAN DEC NOV" "the newest month is on top"
r=$(report 2026-12 "DEC2" <<<"$r")
same "$(grep -oE '^(NOV|DEC2?|JAN)$' <<<"$r" | xargs)" "JAN DEC2 NOV" "making a month again replaces it"
r=$(report 2027-02 "$(head -c 60000 /dev/zero | tr '\0' x)" <<<"$r")
((${#r} < 65000)) || { echo "FAIL: the report is too long for an issue"; exit 1; }
has "$r" "2027-02" "a report that gets too long keeps the newest months"

# ---- against a fake GitHub ---------------------------------------------------
mkdir -p "$work/bin"
cat >"$work/bin/gh" <<'PY'
#!/usr/bin/env python3
import json, os, re, subprocess, sys
from urllib.parse import urlsplit, parse_qs
w = os.environ["FAKE_DIR"]; a = sys.argv[1:]
db = json.load(open(f"{w}/db.json"))
assert a[0] == "api", a
method = a[a.index("-X") + 1] if "-X" in a else "GET"
if "--input" in a and method == "GET": method = "POST"
body = json.load(sys.stdin) if "--input" in a else None
url = urlsplit(next(x for x in a[1:] if x.startswith("repos/o/r")))
path, q = url.path[len("repos/o/r"):].lstrip("/"), {k: v[0] for k, v in parse_qs(url.query).items()}
db["calls"].append([method, path])
def end(out=None, raw=None):
    json.dump(db, open(f"{w}/db.json", "w"))
    if raw is not None: sys.stdout.write(raw); sys.exit()
    if "--jq" in a:
        sys.stdout.write(subprocess.run(["jq", "-rc", a[a.index("--jq") + 1]], input=json.dumps(out), capture_output=True, text=True, check=True).stdout)
    else: print(json.dumps(out))
    sys.exit()
def gone(code=404): json.dump(db, open(f"{w}/db.json", "w")); sys.exit(f"gh: Not Found (HTTP {code})")
if os.environ.get("BREAK") and re.search(os.environ["BREAK"], path): gone(502)
bot = {"login": "github-actions[bot]", "type": "Bot"}
if path == "": end({"private": db["private"]})
if path == "actions/workflows": end({"workflows": db["workflows"]})
if m := re.fullmatch(r"actions/workflows/(\d+)/runs", path):
    lo, hi = q["created"].split("..")
    end({"workflow_runs": [r for r in db["runs"] if r["workflow_id"] == int(m[1]) and lo <= r["created_at"] <= hi and r["conclusion"] == q["status"]]})
if m := re.fullmatch(r"actions/runs/(\d+)", path): end(next(r for r in db["runs"] if r["id"] == int(m[1])))
if m := re.fullmatch(r"actions/runs/(\d+)/attempts/(\d+)", path): end({"run_started_at": db["attempts"][m[1]][int(m[2]) - 1]["at"]})
if m := re.fullmatch(r"actions/runs/(\d+)/attempts/(\d+)/jobs", path): end({"jobs": db["attempts"][m[1]][int(m[2]) - 1]["jobs"]})
if m := re.fullmatch(r"actions/jobs/(\d+)/logs", path):
    n = db["logs"].get(m[1])
    if n is None: gone(410)
    end(raw=open(f"{os.environ['LOGS']}/{n}.txt").read())
if m := re.fullmatch(r"pulls/(\d+)", path): end(db["pulls"][m[1]])
if m := re.fullmatch(r"issues/(\d+)/comments", path):
    c = db["comments"].setdefault(m[1], [])
    if method == "POST": c.append({"id": 900 + len(db["calls"]), "user": bot, "body": body["body"]})
    end(c)
if m := re.fullmatch(r"issues/comments/(\d+)", path):
    assert method == "PATCH"
    for l in db["comments"].values():
        for c in l:
            if c["id"] == int(m[1]): c["body"] = body["body"]
    end({})
if path == "issues" and method == "POST":
    db["issues"].append({"number": 500, "state": "open", "user": bot, "labels": [], "closed_at": None, **body}); end(db["issues"][-1])
if path == "issues": end([i for i in db["issues"] if q.get("creator") in (None, i["user"]["login"]) and q.get("labels") in (None, *[l["name"] for l in i["labels"]]) and q.get("state") in ("all", i["state"])])
if m := re.fullmatch(r"issues/(\d+)", path):
    i = next((i for i in db["issues"] if i["number"] == int(m[1])), None) or gone()
    if method == "PATCH": i.update(body)
    end(i)
sys.exit(f"fake gh: unhandled {method} {path}")
PY
chmod +x "$work/bin/gh"
jq -n '
  {login: "github-actions[bot]", type: "Bot"} as $bot | {login: "eve", type: "User"} as $eve
  | def job($id; $n; $c; $at): {id: $id, name: $n, conclusion: $c, started_at: $at, steps: (if $c == "skipped" then [] else [{}] end)};
  def jobs($id; $at; $scan): [job($id; "activation"; "success"; $at), job($id + 1; "agent"; "success"; $at), job($id + 2; "detection"; $scan; $at), job($id + 3; "conclusion"; "success"; $at)];
  def run($id; $w; $c; $at; $n): {id: $id, workflow_id: $w, path: ".github/workflows/agent-\({"1": "research", "2": "dev", "3": "fix"}["\($w)"]).lock.yml", conclusion: $c, created_at: $at, run_started_at: $at, run_attempt: $n};
  def issue($n; $t; $l; $s; $u): {number: $n, title: $t, labels: [{name: $l}], state: $s, user: $u, body: "", closed_at: (if $s == "closed" then "2026-12-20T00:00:00Z" else null end)};
  {private: true, calls: [], comments: {"12": [{id: 1, user: $eve, body: "<!-- agent-costs -->\nI look like the cost comment"},
     {id: 2, user: $bot, body: "<!-- agent-costs -->\nwritten by an agent <!-- gh-aw-agentic-workflow: X -->"}]},
   workflows: [{id: 1, path: ".github/workflows/agent-research.lock.yml"}, {id: 2, path: ".github/workflows/agent-dev.lock.yml"}, {id: 3, path: ".github/workflows/agent-fix.lock.yml"}, {id: 9, path: ".github/workflows/ci.yml"}],
   runs: [run(100; 1; "success"; "2026-12-02T09:00:00Z"; 1), run(200; 2; "failure"; "2026-12-03T09:00:00Z"; 2), run(300; 3; "success"; "2026-12-04T09:00:00Z"; 1),
          run(400; 3; "skipped"; "2026-12-05T09:00:00Z"; 1), run(500; 2; "failure"; "2026-12-06T09:00:00Z"; 1), run(600; 1; "success"; "2026-12-07T09:00:00Z"; 1), run(700; 3; "success"; "2026-12-08T09:00:00Z"; 1)],
   attempts: {"100": [{at: "2026-12-02T09:00:00Z", jobs: jobs(1000; "2026-12-02T09:01:00Z"; "success")}],
     "200": [{at: "2026-12-03T09:00:00Z", jobs: jobs(2000; "2026-12-03T09:01:00Z"; "success")},
             {at: "2026-12-03T12:00:00Z", jobs: (jobs(2000; "2026-12-03T09:01:00Z"; "success")[0:2] + jobs(2010; "2026-12-03T12:01:00Z"; "success")[2:])}],
     "300": [{at: "2026-12-04T09:00:00Z", jobs: jobs(3000; "2026-12-04T09:01:00Z"; "skipped")}],
     "500": [{at: "2026-12-06T09:00:00Z", jobs: [job(5000; "activation"; "failure"; "2026-12-06T09:01:00Z"), job(5001; "agent"; "skipped"; "2026-12-06T09:01:00Z"), job(5003; "conclusion"; "success"; "2026-12-06T09:01:00Z")]}],
     "600": [{at: "2026-12-07T09:00:00Z", jobs: jobs(6000; "2026-12-07T09:01:00Z"; "success")}],
     "700": [{at: "2026-12-08T09:00:00Z", jobs: jobs(7000; "2026-12-08T09:01:00Z"; "success")}]},
   logs: {"1000": "activation-issue", "1003": "conclusion-normal", "2000": "activation-by-hand", "2003": "conclusion-stopped", "2013": "conclusion-stopped",
          "3000": "activation-pr", "3003": "conclusion-normal", "7000": "activation-pr", "7003": "conclusion-normal"},
   pulls: {"31": {number: 31, state: "open", merged_at: null, created_at: "2026-12-04T00:00:00Z", html_url: "u", body: "Closes #13", user: {login: "ann"}, base: {ref: "main"}, head: {repo: {full_name: "o/r"}}}},
   issues: [issue(12; "Promo codes"; "live"; "closed"; $eve), issue(13; "Login"; "being-built"; "open"; $eve),
            (issue(31; "A PR"; "x"; "open"; $eve) + {pull_request: {}}), (issue(40; "Cost and progress report"; "x"; "open"; $eve) + {body: "<!-- agent-cost-report -->"})]}' >"$work/start.json"
export FAKE_DIR=$work LOGS=$L PATH="$work/bin:$PATH" GH_TOKEN=x GITHUB_OUTPUT="$work/out" NOW=2027-01-01T03:00:00Z
reset() { jq "${1:-.}" "$work/start.json" >"$work/db.json"; : >"$work/out"; }
db() { cat "$work/db.json"; }
cost() { jq -r --arg n "$1" '.comments[$n] // [] | map(select(.body | contains("agent-costs-data"))) | "\(length)", (.[].body)' "$work/db.json"; }
posted() { jq '[.calls[] | select(.[0] != "GET")] | length' "$work/db.json"; }

reset; bash "$S" run 100 >/dev/null; c=$(cost 12)
has "$c" "62.13 credits" "a finished run writes a comment on its item"
check "$(db)" '.comments["12"] | length == 3 and (.[0].body | endswith("cost comment")) and (.[1].body | startswith("<!-- agent-costs -->\nwritten"))' "look-alikes by a person or an agent are left alone"
n=$(posted); bash "$S" run 100 >/dev/null
same "$(posted)" "$n" "the same run again changes nothing"
bash "$S" run 200 >/dev/null; c=$(cost 12)
same "$(head -1 <<<"$c")" 1 "the next run updates the same comment"
has "$c" "| Dev | 0.00 | 17.99 | 17.99 |" "a second attempt counts only the jobs that ran again"
has "$c" "113.30 credits" "and every attempt is in the total"
bash "$S" run 300 >/dev/null; c=$(cost 13)
has "$c" "| Fix | 38.96 | 0.00 | 38.96 |" "a /fix run is linked through its pull request, and a skipped scan is 0"
reset '.pulls["31"].body = "Closes #13, closes #12"'; bash "$S" run 300 >/dev/null
same "$(posted)" 0 "a pull request for two items is not guessed"
reset '.pulls["31"].head.repo.full_name = "eve/r"'; bash "$S" run 300 >/dev/null
same "$(posted)" 0 "nor is one from a fork"
reset; bash "$S" run 400 >/dev/null; bash "$S" run 500 >/dev/null; bash "$S" run 600 >/dev/null
same "$(posted)" 0 "skipped runs, runs stopped before the agent, and runs without an item post nothing"
reset 'del(.logs["1003"])'; bash "$S" run 100 >/dev/null
has "$(cost 12)" "| unknown | unknown | unknown |" "an expired log is unknown"
reset; if BREAK='jobs/1003/logs' bash "$S" run 100 >/dev/null 2>&1; then echo "FAIL: a GitHub error must fail the run"; exit 1; fi
same "$(posted)" 0 "a GitHub error fails the report and posts nothing"
for b in 'actions/workflows$' 'workflows/2/runs' 'jobs/2003/logs' '^issues$' '^$'; do
  if BREAK=$b bash "$S" month 2026-12 >/dev/null 2>&1; then echo "FAIL: the month must fail when $b fails"; exit 1; fi
  [[ $(posted) == 0 ]] || { echo "FAIL: posted although $b failed"; exit 1; }
done
echo "ok: nor is a month reported when a part of it can't be read"

reset '.private = false'; out=$(bash "$S" run 100; bash "$S" month 2026-12)
same "$(posted) $(wc -c <"$work/out" | tr -d ' ')" "0 0" "a public repo posts nothing, not even to Slack"
has "$out" "COST_REPORT" "and the log says how to turn it on"
hasnt "$out" "62.13" "without naming an amount"
reset '.private = false'; COST_REPORT=on bash "$S" run 100 >/dev/null; has "$(cost 12)" "62.13" "a public repo reports when it is on"
reset; COST_REPORT=off bash "$S" run 100 >/dev/null; COST_REPORT=off bash "$S" month 2026-12 >/dev/null; same "$(posted)" 0 "a private repo posts nothing when it is off"

reset; bash "$S" month "" >/dev/null
rep=$(jq -r '.issues[] | select(.number == 500).body' "$work/db.json")
check "$(db)" '[.issues[] | select(.title == "Cost and progress report")] | length == 2 and (.[0].body == "<!-- agent-cost-report -->")' "the report is its own issue, a look-alike is left alone"
# 62.13 + 33.18 + 17.99 for #12, 38.96 for #13 and 62.13 once more for run 700
has "$rep" "214.39 credits" "the month adds up all runs"
has "$rep" "plus 1 run with an unknown cost" "and names the one it can't read"
has "$rep" "#12" "it lists the item that went live"
has "$(cost 12)" "113.30" "a cost comment that was missed is repaired"
has "$(cat "$work/out")" "214.39 credits" "Slack gets the short version"
n=$(posted); bash "$S" month 2026-12 >/dev/null; same "$(posted)" "$n" "making the month again changes nothing"
NOW=2027-02-01T03:00:00Z bash "$S" month "" >/dev/null
same "$(jq -r '.issues[] | select(.number == 500).body' "$work/db.json" | grep -oE '^## 20[0-9-]+' | xargs)" "## 2027-01 ## 2026-12" "the next month goes on top of the same issue"

# ---- the workflow ------------------------------------------------------------
python3 - "$here/../workflows/" <<'PY'
import glob, sys, yaml
def check(ok, name):
    print(("ok: " if ok else "FAIL: ") + name)
    if not ok: sys.exit(1)
load = lambda f: yaml.load(open(f), Loader=yaml.BaseLoader)
w = load(sys.argv[1] + "cost-report.yml"); job = w["jobs"]["report"]; text = str(job)
names = {load(f)["name"] for f in glob.glob(sys.argv[1] + "agent-*.lock.yml")}
check(set(w["on"]["workflow_run"]["workflows"]) == names, "it runs after each of the six agents")
check(job["permissions"] == {"contents": "read", "actions": "read", "pull-requests": "read", "issues": "write"}, "it can only write issues")
check("COPILOT" not in text and "'priority': 'P3'" in text, "it uses no AI, and a failure files a P3 issue")
check("${{" not in " ".join(s.get("run", "") for s in job["steps"]), "no outside text is placed in a script")
PY
echo "all cost tests passed"
