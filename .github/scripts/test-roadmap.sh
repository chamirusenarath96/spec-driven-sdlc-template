#!/usr/bin/env bash
# Tests for roadmap.sh: first the pure commands, then whole runs against a fake
# `gh`. No network, no tokens, only made-up issues.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
S="$here/roadmap.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export GITHUB_REPOSITORY=o/r DEFAULT_BRANCH=main
check() { jq -e "$2" <<<"$1" >/dev/null || { echo "FAIL: $3"; echo "$1"; exit 1; }; echo "ok: $3"; }
same() { [[ $1 == "$2" ]] || { echo "FAIL: $3"; echo "  got:  $1"; echo "  want: $2"; exit 1; }; echo "ok: $3"; }

# ---- derive ------------------------------------------------------------------
# derive STATUS [ITEM_OVERRIDES] [INPUT_OVERRIDES]; the status was set at 10:00
# by a person and it is 12:00 now.
ev() { jq -nc --arg l "$1" --arg at "2026-01-10T$2:00Z" --argjson bot "${3:-false}" --arg e "${4:-labeled}" '{event: $e, label: $l, actor: "ann", bot: $bot, at: $at}'; }
derive() {
  jq -nc --arg s "$1" --argjson i "${2:-"{}"}" --argjson o "${3:-"{}"}" --argjson e "$(ev "$1" 10:00)" '
    {item: ({number: 5, title: "Item", body: "Text", state: "open", state_reason: null, labels: [$s]} + $i),
     history: [$e], prs: [], needs: {state: "met", text: ""}, merged_by_ok: true, decider_ok: true, questions: null,
     now: ("2026-01-10T12:00:00Z" | fromdate), actions_url: "ACTIONS"} + $o' | bash "$S" derive
}
pr() { jq -nc --arg k "$1" --arg s "$2" --arg c "2026-01-10T$3:00Z" '{number: 7, url: "PR7", state: $s, created_at: $c,
  merged_at: (if $s == "Merged" then $c else null end), spec: [], ux: [], build: []} + {($k): [5]}'; }
prs() { printf '%s\n' "$@" | jq -sc '{prs: .}'; }

check "$(derive spec-being-written '{}' "$(prs "$(pr spec Open 10:30)")")" '.status == "spec-pr-raised" and .add == ["spec-pr-raised"] and .remove == ["spec-being-written"]' "a spec PR moves the item on"
check "$(derive spec-being-written '{}' "$(prs "$(pr spec Open 08:00)")")" '.status == "spec-being-written"' "an open spec PR from an earlier round does not count"
check "$(derive spec-pr-raised '{}' "$(prs "$(pr spec Merged 11:00)")")" '.status == "spec-approved" and .startable' "merging the spec PR approves the spec"
out=$(derive spec-pr-raised '{}' "$(jq -c '. + {merged_by_ok: false}' <<<"$(prs "$(pr spec Merged 11:00)")")")
check "$out" '.status == "spec-pr-raised" and .waiting and (.startable | not)' "a merge by someone without the role approves nothing"
check "$(derive spec-being-written '{}' "$(prs "$(pr spec Merged 08:00)")")" '.status == "spec-being-written" and (.startable | not)' "a spec merged in an earlier round approves nothing"
check "$(derive spec-approved '{}' "$(prs "$(pr spec Open 09:00)")")" '.startable and .question == null' "the label approves a spec whose PR is still open"
check "$(derive spec-approved '{}' "$(prs "$(pr spec Merged 08:00)")")" '.startable and .question == null' "the label builds a spec that was merged earlier"
check "$(derive spec-approved '{}' "$(prs "$(pr spec Merged 08:00)" "$(pr spec Closed 09:00)")")" '.startable and .question == null' "a closed second spec PR does not hide the merged spec"
for p in "" "$(pr spec Closed 09:00)"; do
  check "$(derive spec-approved '{}' "$(prs $p)")" '(.startable | not) and .waiting and .status == "spec-approved" and (.question | test("no spec to build.*ready-for-spec.*Spec for #5"))' "without a spec, spec-approved starts no build and asks"
done
out=$(derive spec-approved '{}' '{"decider_ok":false}')
check "$out" '(.startable | not) and .waiting and (.question | test("not added by someone"))' "spec-approved from someone without the role starts nothing"
check "$(derive ready-for-spec)" '.startable and .add == [] and .remove == []' "ready-for-spec can start"
check "$(derive being-built '{}' "$(prs "$(pr build Open 11:00)")")" '.status == "build-pr-raised" and .close == null' "a build PR moves the item on"
check "$(derive build-pr-raised '{}' "$(prs "$(pr build Merged 11:00)")")" '.status == "live" and .close == "completed"' "a merged build PR makes it live and closes it"
check "$(derive build-pr-raised '{"state":"closed","state_reason":"completed"}')" '.status == "live" and .close == null' "an issue closed by its PR is live"
check "$(derive idea '{"state":"closed","state_reason":"not_planned"}')" '.status == "dropped"' "closing as not planned drops the item"
check "$(derive dropped)" '.close == "not_planned" and .remove == []' "dropped closes the issue"
check "$(derive live '{}' "{\"history\":[$(ev live 10:00),$(ev "" 11:00 false reopened)]}")" '.status == "idea" and .close == null' "a reopened item is an idea again"
for s in on-hold idea ready-for-spec; do check "$(derive $s '{}' "$(prs "$(pr build Merged 11:00)")")" ".status == \"$s\"" "$s is left as a person set it"; done
two() { derive on-hold "{\"labels\":[\"$1\",\"$2\"]}" "{\"history\":[$(ev "$1" "$3"),$(ev "$2" "$4")]}"; }
check "$(two idea ready-for-spec 09:00 10:00)" '.status == "ready-for-spec" and .remove == ["idea"]' "the status added last wins"
check "$(two live idea 09:00 10:00)" '.status == "idea" and .remove == ["live"]' "also when it is an earlier one"

# UI features wait for their design
ux='{"labels":["spec-approved","ux-required"]}'
check "$(derive spec-approved "$ux" "$(prs "$(pr spec Merged 09:00)")")" '(.startable | not) and .question == null' "a UI feature waits for its design"
check "$(derive spec-approved "$ux" "$(prs "$(pr spec Merged 09:00)" "$(pr ux Merged 11:00)")")" '.startable' "and starts once the design is merged"
check "$(derive spec-approved "$ux" "$(prs "$(pr spec Open 09:00)")")" '.question | test("Merge the spec PR first")' "a UI feature needs its spec PR merged"

# A design is chosen before the spec is written
nd='{"labels":["ready-for-spec","needs-design"]}'
check "$(derive ready-for-spec "$nd")" '(.startable | not) and .waiting and (.question | test("Use the designer agent for #5")) and .remove == []' "an item that needs a design waits, and says how to ask the designer"
check "$(derive ready-for-spec "$nd" "$(prs "$(pr design Open 11:00)")")" '(.startable | not) and (.question | test("ready to compare: PR7")) and .remove == []' "an open design PR is no choice, and is linked"
check "$(derive ready-for-spec "$nd" "$(prs "$(pr design Closed 11:00)")")" '(.startable | not) and .remove == []' "nor is one closed without merging"
chosen() { jq -c --arg d "$1" --argjson h "[$(ev needs-design 09:00),$(ev "$2" 10:00)]" '. + {design: $d, history: $h}' <<<"$(prs "$(pr design Merged "$3")")"; }
check "$(derive ready-for-spec "$nd" "$(chosen ok ready-for-spec 11:00)")" '.startable and .remove == ["needs-design"] and .question == null' "merging the design PR lets the spec start"
check "$(derive idea '{"labels":["idea","needs-design"]}' "$(chosen ok idea 11:00)")" '.status == "idea" and .remove == ["needs-design"] and (.startable | not)' "an idea stays an idea when its design is chosen"
check "$(derive ready-for-spec "$nd" "$(chosen ok ready-for-spec 08:00)")" '(.startable | not) and .remove == []' "adding needs-design again asks for a new design"
check "$(derive ready-for-spec "$nd" "$(chosen role ready-for-spec 11:00)")" '(.startable | not) and .remove == [] and .waiting and (.question | test("cannot choose"))' "a design merged by someone without the role is no choice"
check "$(derive ready-for-spec "$nd" "$(chosen page ready-for-spec 11:00)")" '(.startable | not) and .remove == [] and (.question | test("no decision page"))' "nor is one merged before a design was chosen"

# Items for a person
fp='{"labels":["ready-for-spec","for-a-person"]}'
check "$(derive ready-for-spec "$fp")" '(.startable | not) and .waiting and (.question | test("for a person"))' "an item for a person never starts a spec"
check "$(derive spec-approved '{"labels":["spec-approved","for-a-person"]}' "$(prs "$(pr spec Merged 09:00)")")" '(.startable | not) and (.question | test("for a person"))' "nor a build"
check "$(derive idea '{"labels":["idea","for-a-person"]}')" '.question == null and (.waiting | not)' "an idea for a person needs no question"

# Questions
asked='{"labels":["spec-being-written","waiting-for-you"]}'
q="{\"questions\":{\"url\":\"URL\",\"at\":\"2026-01-10T10:30:00Z\"},\"history\":[$(ev spec-being-written 10:00 true),$(ev waiting-for-you 10:30 true)]}"
check "$(derive spec-being-written "$asked" "$q")" '.question == "The Research Agent has questions: URL" and .waiting and .add == []' "the agent's questions are linked in the issue"
own='"body":"x\n**Question for you:** Which colour?"'
check "$(derive spec-being-written "{\"labels\":[\"spec-being-written\",\"waiting-for-you\"],$own}" "$q")" '.question == null and .waiting' "a question written by a person is never changed"
check "$(derive spec-approved "{\"labels\":[\"spec-approved\",\"waiting-for-you\"],$own}" "{\"history\":[$(ev spec-approved 10:00),$(ev waiting-for-you 11:00)]}")" '(.startable | not) and .remove == []' "an open question stops the start"
auto='"body":"x\r\n**Question for you:** old <!-- roadmap -->\r\n"'
check "$(derive ready-for-spec "{\"labels\":[\"ready-for-spec\",\"waiting-for-you\"],$auto}" "{\"history\":[$(ev waiting-for-you 09:00 true),$(ev ready-for-spec 10:00)]}")" '.startable and .question == "" and .remove == ["waiting-for-you"]' "adding ready-for-spec again answers the question"
late='{"now": 1768100000}'
check "$(derive being-built '{}' "$late")" '.waiting and (.question | test("no PR yet.*ACTIONS.*add the label spec-approved"))' "a run with no PR after 12 hours is pointed out"
check "$(derive being-built '{}' "$(jq -c --argjson h "[$(ev being-built 10:00 true),$(ev waiting-for-you 23:00 false unlabeled | sed s/2026-01-10/2026-01-11/)]" '. + {history: $h}' <<<"$late")")" '.waiting | not' "removing waiting-for-you gives it 12 more hours"
check "$(derive spec-pr-raised '{}' "$(prs "$(pr spec Closed 11:00)")")" '.question | test("closed without merging")' "a closed spec PR is asked about"
check "$(derive build-pr-raised '{}' "$(prs "$(pr build Closed 11:00)")")" '.status == "build-pr-raised" and (.question | test("closed without merging"))' "a closed build PR is asked about, not rebuilt"
check "$(derive spec-approved '{}' "$(jq -c '. + {needs: {state: "unknown", text: "ping @bob"}}' <<<"$(prs "$(pr spec Merged 09:00)")")")" '.question | test("ping @\u2060bob")' "an unreadable Needs first is asked about, without pinging anyone"
check "$(derive spec-approved '{}' "$(jq -c '. + {needs: {state: "waiting", text: ""}}' <<<"$(prs "$(pr spec Merged 09:00)")")")" '(.startable | not) and .question == null' "waiting for another item needs no question"
check "$(derive on-hold '{}' "{\"history\":[$(ev on-hold 10:00 true)]}")" '.question | test("Dev Agent stopped")' "an agent that stops points to its comment"

# ---- issue text --------------------------------------------------------------
nf() { printf '%s' "$1" | bash "$S" needs-first | jq -c '[.refs, .bad]'; }
same "$(nf $'a\r\n**Needs first:** #12, 14 and #15\r\n')" '[[12,14,15],""]' "Needs first takes issue numbers"
same "$(nf 'Needs first: none')$(nf '**Needs first:** <!-- hint -->')$(nf 'no line')" '[[],""][[],""][[],""]' "Needs first may be empty"
same "$(nf '- Needs first: the login page')" '[[],"the login page"]' "other text is reported"
sq() { printf '%s' "$2" | bash "$S" set-question "$1"; }
same "$(sq New $'a\n**Question for you:** old\nb')" $'a\n**Question for you:** New <!-- roadmap -->\nb' "the question line is replaced in place"
same "$(sq New 'a')" $'a\n\n**Question for you:** New <!-- roadmap -->' "the question line is added when missing"
same "$(sq '' 'a')" 'a' "no line is added without a question"

# ---- pick --------------------------------------------------------------------
pick() { jq -nc --argjson r "$1" --arg k "$2" '[$r[] | {status: (if $k == "spec" then "ready-for-spec" else "spec-approved" end), waiting: false, startable: true, stream: "a", priority: "", order: null} + .]' | bash "$S" pick "$2" | paste -sd' '; }
same "$(pick '[{"number":1,"priority":"low"},{"number":2,"order":2},{"number":3,"order":1},{"number":4,"stream":"b"},{"number":5,"startable":false,"priority":"high"}]' build)" "3 4" "priority, then Order, one per stream"
same "$(pick '[{"number":1},{"number":2,"priority":"high","order":9}]' spec)" "2" "high priority goes first"
for s in being-built build-pr-raised; do same "$(pick "[{\"number\":1},{\"number\":2,\"status\":\"$s\"}]" build)" "" "no build starts while one is $s"; done
same "$(pick '[{"number":1},{"number":2,"status":"spec-being-written"}]' spec)" "" "one spec at a time per stream"
same "$(pick '[{"number":1},{"number":2,"status":"spec-being-written","waiting":true}]' spec)" "1" "a spec that waits for answers does not block the others"

# ---- PRs ---------------------------------------------------------------------
raw() { jq -nc --arg b "$1" --arg repo "${2:-o/r}" --arg base "${3:-main}" '[{number: 1, html_url: "u", state: "open", created_at: "c", merged_at: null, body: $b, base: {ref: $base}, head: {repo: {full_name: $repo}}}]' | bash "$S" normalize-prs; }
check "$(raw 'Spec for #5. Closes #6')$(raw 'UX for #5, closes #5')" '.[0].build == []' "spec and UX PRs are never build PRs"
check "$(raw 'Fixes #5, closes #50')" '.[0].build == [5, 50]' "closing keywords make a build PR"
check "$(raw 'Design for #5. Closes #5')" '.[0] | .design == [5] and .spec == [] and .ux == [] and .build == []' "a design PR is no spec and no build"
check "$(raw 'mentions #5')" '.[0] | .spec == [] and .ux == [] and .build == []' "a bare #N is no link"
by() { jq -nc --arg u "$1" '[{number: 1, html_url: "u", state: "open", created_at: "c", merged_at: null, user: {login: $u}, body: "Fixes #2. Closes #2. Spec for #2. UX for #2", base: {ref: "main"}, head: {repo: {full_name: "o/r"}}}]' | bash "$S" normalize-prs; }
same "$(by 'dependabot[bot]')" '[]' "release notes in a Dependabot PR never touch an item"
check "$(by ann)$(by 'github-actions[bot]')" 'length == 1 and .[0].spec == [2]' "PRs by people and by our agents still count"
same "$(raw 'Closes #5' evil/r)$(raw 'Closes #5' o/r other)" '[][]' "fork PRs and PRs into other branches do not count"

# ---- whole runs --------------------------------------------------------------
mkdir -p "$work/bin"
cat >"$work/bin/gh" <<'PY'
#!/usr/bin/env python3
import json, os, re, subprocess, sys, time
w, a = os.environ["FAKE_DIR"], sys.argv[1:]
db = json.load(open(f"{w}/db.json"))
stdin = json.loads(sys.stdin.read()) if "--input" in a else None
save = lambda: json.dump(db, open(f"{w}/db.json", "w"))
if a[0] == "workflow":
    db["runs"].append(a); save(); sys.exit(int(os.environ.get("FAIL_DISPATCH", 0)))
path, _, query = next(x for x in a[1:] if x.startswith("repos/o/r/"))[len("repos/o/r/"):].partition("?")
q = dict(p.split("=") for p in query.split("&") if p)
f = dict(a[i + 1].split("=", 1) for i, x in enumerate(a) if x == "-f")
method = a[a.index("-X") + 1] if "-X" in a else "POST" if stdin or f else "GET"
def event(n, kind, label):
    db["events"].setdefault(n, []).append({"event": kind, "label": {"name": label}, "actor": {"login": "github-actions[bot]", "type": "Bot"}, "created_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())})
def view(i): return {**i, "labels": [{"name": l} for l in i["labels"]]}
issue = lambda n: db["issues"].get(n) or sys.exit("gh: Not Found (HTTP 404)")
out = {}
if path == "issues": out = [view(i) for i in db["issues"].values() if q["labels"] in i["labels"] and q["state"] in ("all", i["state"])]
elif path == "pulls": out = db["prs"]
elif m := re.fullmatch(r"pulls/(\d+)", path): out = {"merged_by": {"login": db["mergers"][m[1]]}}
elif path == "pulls/23/files": out = [{"filename": "specs/007-x/spec.md", "status": "added"}, {"filename": "src/evil.sh", "status": "added"}]
elif path == "pulls/31/files": out = [{"filename": "docs/design/10-x/decision.md", "status": "added"}, {"filename": "docs/design/10-x/b.html", "status": "added"}]
elif path == "pulls/32/files": out = [{"filename": "docs/design/11-x/a.html", "status": "added"}, {"filename": "docs/design/110-x/decision.md", "status": "added"}]
elif m := re.fullmatch(r"collaborators/(.+)/permission", path):
    if m[1] not in db["roles"]: sys.exit("gh: Not Found (HTTP 404)")
    out = {"role_name": db["roles"][m[1]]}
elif m := re.fullmatch(r"issues/(\d+)/events", path):
    if os.environ.get("BREAK") == m[1]: sys.exit("gh: HTTP 502")
    out = db["events"].get(m[1], [])
elif m := re.fullmatch(r"issues/(\d+)/comments", path):
    if method == "POST": db["comments"].setdefault(m[1], []).append({"user": {"type": "Bot"}, "body": f["body"], "html_url": "c", "created_at": "2026-01-11T01:00:00Z"})
    out = db["comments"].get(m[1], [])
elif m := re.fullmatch(r"issues/(\d+)/labels", path):
    for l in stdin["labels"]:
        if l not in issue(m[1])["labels"]: issue(m[1])["labels"].append(l); event(m[1], "labeled", l)
elif m := re.fullmatch(r"issues/(\d+)/labels/(.+)", path):
    issue(m[1])["labels"].remove(m[2]); event(m[1], "unlabeled", m[2])
elif m := re.fullmatch(r"issues/(\d+)", path):
    if method == "PATCH": issue(m[1]).update(stdin or f)
    out = view(issue(m[1]))
else: sys.exit(f"fake gh: unhandled {path}")
if method != "GET": db["writes"] += 1; save()
if "--jq" in a: sys.stdout.write(subprocess.run(["jq", "-rc", a[a.index("--jq") + 1]], input=json.dumps(out), capture_output=True, text=True, check=True).stdout)
else: print(json.dumps(out))
PY
chmod +x "$work/bin/gh"
jq -n '
  def issue($n; $l; $b): {($n | tostring): {number: $n, title: "Item \($n)", body: $b, state: "open", state_reason: null, labels: $l}};
  def by($who; $l): {event: "labeled", label: {name: $l}, actor: {login: $who, type: "User"}, created_at: "2026-01-10T10:00:00Z"};
  def pull($n; $b; $merged): {number: $n, html_url: "PR\($n)", state: (if $merged then "closed" else "open" end), created_at: "2026-01-10T09:00:00Z",
    merged_at: (if $merged then "2026-01-10T11:00:00Z" else null end), body: $b, base: {ref: "main"}, head: {repo: {full_name: "o/r"}}};
  {writes: 0, runs: [], comments: {}, roles: {ann: "admin", tim: "triage", wes: "write"}, mergers: {"21": "ann", "22": "wes", "31": "ann", "32": "ann", "33": "wes"},
   issues: (issue(1; ["ready-for-spec", "stream: app"]; "Order: 2") + issue(2; ["ready-for-spec", "stream: app"]; "**Order:** 1")
     + issue(3; ["spec-pr-raised", "stream: api"]; "Needs first: #9") + issue(4; ["spec-pr-raised", "stream: web"]; null)
     + issue(5; ["spec-approved", "stream: cli"]; "") + issue(6; ["bug"]; "") + issue(7; ["spec-approved", "stream: ios"]; "")
     + issue(8; ["spec-approved", "stream: docs"]; "") + issue(9; ["live"]; "")
     + issue(10; ["ready-for-spec", "needs-design", "stream: d1"]; "") + issue(11; ["ready-for-spec", "needs-design", "stream: d2"]; "")
     + issue(12; ["ready-for-spec", "needs-design", "stream: d3"]; "") + issue(13; ["ready-for-spec", "needs-design", "stream: d4"]; "")),
   events: ({"1": [by("ann"; "ready-for-spec")], "2": [by("ann"; "ready-for-spec")], "3": [by("ann"; "ready-for-spec")],
            "5": [by("tim"; "spec-approved")], "8": [by("ann"; "spec-approved")], "7": [by("ann"; "spec-approved")], "9": [by("ann"; "live")]}
     + (["10", "11", "12", "13"] | map({(.): [by("ann"; "needs-design"), by("ann"; "ready-for-spec")]}) | add)),
   prs: [pull(21; "Spec for #3"; true), pull(22; "Spec for #4"; true), pull(23; "Spec for #7"; false),
         pull(31; "Design for #10"; true), pull(32; "Design for #11"; true), pull(33; "Design for #12"; true)]}' >"$work/db.json"
export FAKE_DIR=$work PATH="$work/bin:$PATH" GH_TOKEN=x
db() { cat "$work/db.json"; }

cp "$work/db.json" "$work/start.json"
if BREAK=2 bash "$S" sync >/dev/null 2>&1; then echo "FAIL: an unreadable item must fail the run"; exit 1; fi
check "$(db)" '.runs == []' "nothing starts while an item cannot be read"
cp "$work/start.json" "$work/db.json"

bash "$S" sync >/dev/null
check "$(db)" '.issues | (.["2"].labels | index("spec-being-written")) and (.["1"].labels | index("ready-for-spec"))' "the spec with the lowest Order starts, the other waits"
check "$(db)" '.issues["3"].labels | index("being-built") and (index("spec-pr-raised") or index("spec-approved") | not)' "merging a spec leads straight to its build"
check "$(db)" '.issues["4"] | (.labels | index("spec-pr-raised") and index("waiting-for-you")) and (.body | test("merged by someone who cannot approve"))' "a spec merged with write access only is asked about"
check "$(db)" '.issues["5"].labels | index("spec-approved") and index("waiting-for-you")' "a label from a triager starts nothing"
check "$(db)" '.comments["5"] | length == 1' "a question is also posted as a comment"
check "$(db)" '.issues["8"].labels | index("spec-approved") and index("waiting-for-you")' "an approved item without a spec waits for its owner"
check "$(db)" '.issues["9"].state == "closed" and .issues["9"].state_reason == "completed"' "a live item is closed"
check "$(db)" '.issues["6"].labels == ["bug"]' "issues without a status label are left alone"
check "$(db)" '[.runs[] | [.[2], (map(select(startswith("item_number")))[0])]] | sort == [["agent-dev.lock.yml","item_number=3"],["agent-dev.lock.yml","item_number=7"],["agent-research.lock.yml","item_number=10"],["agent-research.lock.yml","item_number=2"]]' "exactly the right agents start"
check "$(db)" 'all(.runs[]; any(.[]; test("aw_context=.*\"actor\":\"ann\"")))' "agents run on behalf of the person who decided"
check "$(db)" '.issues["10"].labels | index("needs-design") | not' "needs-design goes when a maintainer merged the choice"
check "$(db)" '[.issues["11", "12", "13"].labels | index("needs-design") != null] | all' "and stays without a decision page, without the role and without a design"
before=$(jq .writes "$work/db.json")
bash "$S" sync >/dev/null
same "$(jq .writes "$work/db.json")" "$before" "a second run changes nothing"

cp "$work/start.json" "$work/db.json"
if FAIL_DISPATCH=1 bash "$S" sync >/dev/null 2>&1; then echo "FAIL: a failed start must fail the run"; exit 1; fi
check "$(db)" '.issues["7"].labels | index("spec-approved") and (index("being-built") | not)' "an item is given back when its agent does not start"
bash "$S" sync >/dev/null
check "$(db)" '.issues["7"].labels | index("being-built")' "and starts on the next run"

# ---- an approved spec whose PR is still open ---------------------------------
g() { git -c user.name=t -c user.email=t@example.com -c init.defaultBranch=main "$@"; }
g init -q "$work/git/o/r"
cd "$work/git/o/r"
g commit -q --allow-empty -m start
g checkout -q -b spec
mkdir -p specs/007-x src && echo spec >specs/007-x/spec.md && echo bad >src/evil.sh
g add . && g commit -q -m spec && g update-ref refs/pull/23/head HEAD && g checkout -q main
g clone -q . "$work/checkout" && cd "$work/checkout"
GITHUB_SERVER_URL="$work/git" bash "$S" spec-files 7 >/dev/null
same "$(cat specs/007-x/spec.md)$(ls)" "specspecs" "the approved spec is copied from its PR, and nothing else"
same "$(GITHUB_SERVER_URL="$work/git" bash "$S" spec-files 3)" "No open spec PR for #3; using the merged spec." "a merged spec needs no copy"

# ---- the agents it starts write to the item they were started for ------------
# A dispatched run has no triggering issue: without a target, gh-aw rejects the
# agent's comments and labels.
here="$(dirname "$S")/../workflows"
for a in research dev; do
  same "$(grep -cF 'target: ${{ github.event.inputs.item_number }}' "$here/agent-$a.md")" 2 "the $a agent's comments and labels name their issue"
done

echo "all roadmap tests passed"
