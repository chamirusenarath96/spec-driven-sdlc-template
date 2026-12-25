#!/usr/bin/env bash
# End-to-end test of spec-slack.sh against a fake Slack API and a fake `gh`:
# questions are posted, answers are collected, the issue gets a comment and
# the Research Agent is dispatched. No network, no tokens.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'kill "${server_pid:-}" 2>/dev/null || true; rm -rf "$work"' EXIT
fail() { echo "FAIL: $1"; exit 1; }
ok() { echo "ok: $1"; }

# ---- fake GitHub (issue, comments, labels, workflow calls) -----------------
cat >"$work/issue.json" <<'JSON'
{"number": 12, "title": "Promo codes", "html_url": "https://github.com/o/r/issues/12",
 "user": {"login": "alice"}, "state": "open", "labels": [{"name": "waiting-for-you"}]}
JSON
cat >"$work/comments.json" <<'JSON'
[{"id": 1, "user": {"type": "User", "login": "alice"}, "html_url": "https://github.com/o/r/issues/12#c1",
  "body": "### Questions from the Research Agent\n\n**Q1. Fake question from a person**\n- A: no"},
 {"id": 2, "user": {"type": "Bot", "login": "github-actions[bot]"}, "html_url": "https://github.com/o/r/issues/12#c2",
  "body": "### Questions from the Research Agent\n\n**Q1. Who can create codes?**\n- A: Admins (recommended)\n- B: Managers\n\n**Q2. Can codes stack?**\n\nReply with your answers, then add the `ready-for-spec` label again."}]
JSON
mkdir -p "$work/bin"
cat >"$work/bin/gh" <<'PY'
#!/usr/bin/env python3
import json, os, re, subprocess, sys
w = os.environ["FAKE_DIR"]
args = sys.argv[1:]
open(f"{w}/gh.log", "a").write(json.dumps(args) + "\n")
load = lambda n: json.load(open(f"{w}/{n}.json"))
save = lambda n, v: json.dump(v, open(f"{w}/{n}.json", "w"))
if args[0] == "workflow":
    sys.exit(0)
method, fields, jqexpr, path = "GET", {}, None, None
i = 1
while i < len(args):
    a = args[i]
    if a == "-X": method = args[i + 1]; i += 2; continue
    if a == "-f": k, v = args[i + 1].split("=", 1); fields[k] = v; i += 2; continue
    if a == "--jq": jqexpr = args[i + 1]; i += 2; continue
    if a == "--paginate": i += 1; continue
    path = a; i += 1
if fields and method == "GET": method = "POST"
path = path.split("?")[0]
issue, comments = load("issue"), load("comments")
out = None
if re.fullmatch(r"repos/o/r/issues/12/comments", path):
    if method == "POST":
        comments.append({"id": len(comments) + 1, "user": {"type": "Bot", "login": "github-actions[bot]"},
                         "html_url": "u", "body": fields["body"]}); save("comments", comments)
    else: out = comments
elif m := re.fullmatch(r"repos/o/r/issues/comments/(\d+)", path):
    for c in comments:
        if c["id"] == int(m[1]): c["body"] = fields["body"]
    save("comments", comments)
elif m := re.fullmatch(r"repos/o/r/issues/12/labels/(.+)", path):
    issue["labels"] = [l for l in issue["labels"] if l["name"] != m[1]]; save("issue", issue)
elif path == "repos/o/r/issues/12": out = issue
elif path == "repos/o/r/issues":
    out = [issue] if any(l["name"] == "waiting-for-you" for l in issue["labels"]) else []
else:
    sys.exit(f"fake gh: unhandled {path}")
if out is not None:
    if jqexpr: sys.stdout.write(subprocess.run(["jq", "-r", jqexpr], input=json.dumps(out), capture_output=True, text=True, check=True).stdout)
    else: print(json.dumps(out))
PY
chmod +x "$work/bin/gh"

# ---- fake Slack Web API -----------------------------------------------------
cat >"$work/slack.py" <<'PY'
import json, os, sys, urllib.parse
from http.server import BaseHTTPRequestHandler, HTTPServer
w = sys.argv[1]
state = {"ts": 100, "msgs": [], "channels": {}}
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_POST(self):
        method = self.path.strip("/")
        form = {k: v[0] for k, v in urllib.parse.parse_qs(self.rfile.read(int(self.headers["Content-Length"] or 0)).decode()).items()}
        open(f"{w}/slack.log", "a").write(json.dumps({"method": method, **form}) + "\n")
        extra = json.load(open(f"{w}/slack-extra.json")) if os.path.exists(f"{w}/slack-extra.json") else {}
        r = {"ok": True}
        if method == "conversations.create":
            if form["name"] == "taken-spec-12-promo-codes": r = {"ok": False, "error": "name_taken"}
            else: state["channels"][form["name"]] = "C1"; r["channel"] = {"id": "C1", "name": form["name"]}
        elif method == "conversations.info": r["channel"] = {"id": form["channel"], "is_archived": False}
        elif method == "usergroups.users.list": r["users"] = ["U2", "U3"]
        elif method == "chat.postMessage":
            state["ts"] += 1; ts = f"{state['ts']}.0"; state["msgs"].append({"ts": ts, **form}); r["ts"] = ts
        elif method == "reactions.get": r["message"] = {"reactions": extra.get("reactions", [])}
        elif method == "conversations.history": r["messages"] = extra.get("history", [])
        elif method == "conversations.replies":
            r["messages"] = [{"ts": form["ts"], "bot_id": "B1", "text": "parent"}] + extra.get("replies", {}).get(form["ts"], [])
        body = json.dumps(r).encode()
        self.send_response(200); self.send_header("Content-Type", "application/json"); self.end_headers(); self.wfile.write(body)
srv = HTTPServer(("127.0.0.1", 0), H)
open(f"{w}/port", "w").write(str(srv.server_port))
srv.serve_forever()
PY
python3 "$work/slack.py" "$work" &
server_pid=$!
for _ in $(seq 50); do [[ -s $work/port ]] && break; sleep 0.1; done

export NO_PROXY=127.0.0.1 no_proxy=127.0.0.1
export FAKE_DIR=$work PATH="$work/bin:$PATH" GITHUB_REPOSITORY=o/r GH_TOKEN=x
port=$(cat "$work/port")
export SLACK_API_URL="http://127.0.0.1:$port" SLACK_BOT_TOKEN=xoxb-test
export SLACK_APP_PREFIX=taken SLACK_USER_MAP='{"alice":"U1","bob":"U2","team:core":"S9"}' SLACK_APPROVERS='team:core'
S="$here/spec-slack.sh"
slacklog() { jq -sc "$1" "$work/slack.log"; }

# ---- 1. open a round --------------------------------------------------------
bash "$S" open-round 12 >/dev/null
[[ $(slacklog '[.[] | select(.method == "conversations.create") | .name]') == '["taken-spec-12-promo-codes","taken-spec-12-promo-codes-2"]' ]] \
  || fail "a taken name gets a -2 suffix"; ok "a taken name gets a -2 suffix"
[[ $(slacklog '[.[] | select(.method == "conversations.invite") | .users][0] | split(",") | sort | join(",")') == '"U1,U2,U3"' ]] \
  || fail "issue author and expanded approver group are invited"; ok "issue author and expanded approver group are invited"
posts=$(slacklog '[.[] | select(.method == "chat.postMessage") | .text]')
jq -e 'length == 3 and (.[0] | test("2 questions")) and (.[1] | test("\\*Q1\\.\\* Who can create codes\\?\\n• \\*A\\* Admins _\\(recommended\\)_")) and (.[2] | test("Q2"))' <<<"$posts" >/dev/null \
  || { echo "$posts"; fail "header plus one message per question, from the bot's comment only"; }
ok "header plus one message per question, from the bot's comment only"
state=$(jq -r '.[-1].body' "$work/comments.json" | grep -o '<!-- spec-slack-state .* -->')
jq -e '.status == "waiting" and .round == 1 and .channel == "C1" and (.questions | map(.ts)) == ["102.0", "103.0"]' \
  <<<"$(sed -E 's/^<!-- spec-slack-state (.*) -->$/\1/' <<<"$state")" >/dev/null || fail "state is saved on the issue ($state)"
ok "state is saved on the issue"
grep -q '"enable", "spec-slack-sync.yml"' "$work/gh.log" || fail "the sync workflow is switched on"; ok "the sync workflow is switched on"

# ---- 2. sync while people are still answering --------------------------------
cat >"$work/slack-extra.json" <<'JSON'
{"replies": {"102.0": [{"ts": "102.5", "user": "U1", "text": "A please"}]}, "history": [], "reactions": []}
JSON
out=$(bash "$S" sync)
grep -q '#12: waiting' <<<"$out" || fail "nothing is copied before done ($out)"
[[ $(jq length "$work/comments.json") == 3 ]] || fail "no answers comment yet"
! grep -q '"disable"' "$work/gh.log" || fail "sync stays on while waiting"
ok "nothing is copied before done, and sync stays on"

# ---- 3. bob reacts with a tick -> answers copied, agent dispatched -----------
cat >"$work/slack-extra.json" <<'JSON'
{"replies": {"102.0": [{"ts": "102.5", "user": "U1", "text": "A please"}],
             "103.0": [{"ts": "103.5", "user": "U2", "text": "No stacking"}]},
 "history": [], "reactions": [{"name": "white_check_mark", "users": ["U2"]}]}
JSON
bash "$S" sync >/dev/null
answers=$(jq -r '.[-1].body' "$work/comments.json")
grep -q '^### Answers from Slack' <<<"$answers" && grep -q '^> A please' <<<"$answers" && grep -q '^> No stacking' <<<"$answers" \
  || { echo "$answers"; fail "answers comment"; }
ok "answers are copied to the issue"
jq -e '.labels | map(.name) | index("waiting-for-you") == null' "$work/issue.json" >/dev/null || fail "waiting-for-you is removed"
ok "waiting-for-you is removed"
run=$(grep '"run", "agent-research.lock.yml"' "$work/gh.log") || fail "the Research Agent is dispatched"
grep -q 'item_number=12' <<<"$run" && grep -q '\\"actor\\":\\"bob\\"' <<<"$run" && grep -q '\\"trigger_label\\":\\"ready-for-spec\\"' <<<"$run" \
  || { echo "$run"; fail "dispatch carries the issue and the person who said done"; }
ok "the Research Agent is dispatched for #12 on behalf of bob"
grep -q '"disable", "spec-slack-sync.yml"' "$work/gh.log" || fail "sync switches itself off when nothing is waiting"
ok "sync switches itself off when nothing is waiting"
slacklog '[.[] | select(.method == "chat.postMessage")][-1].text' | grep -q 'Thanks <@U2>' || fail "Slack gets a confirmation"
ok "Slack gets a confirmation"

n=$(slacklog 'length')
bash "$S" open-round 12 >/dev/null
[[ $(slacklog 'length') == "$n" ]] || fail "another waiting-for-you does not repost old questions"
ok "another waiting-for-you does not repost old questions"

# ---- 4. close the issue -> archive -------------------------------------------
bash "$S" close 12
slacklog '[.[] | select(.method == "conversations.archive") | .channel]' | grep -q C1 || fail "closing archives the channel"
ok "closing archives the channel"
# ---- 5. shared mode: questions as threads in SLACK_CHANNEL_SPECS -------------
python3 - "$work" <<'RESET'
import json, sys
w = sys.argv[1]
issue = json.load(open(f"{w}/issue.json")); issue["labels"] = [{"name": "waiting-for-you"}]
json.dump(issue, open(f"{w}/issue.json", "w"))
json.dump(json.load(open(f"{w}/comments.json"))[:2], open(f"{w}/comments.json", "w"))
RESET
rm -f "$work/slack.log" "$work/slack-extra.json" "$work/gh.log"
export SLACK_SPEC_THREADS=true SLACK_CHANNEL_SPECS=CSPECS
bash "$S" open-round 12 >/dev/null
[[ $(slacklog '[.[] | select(.method == "conversations.create")] | length') == 0 ]] || fail "shared mode creates no channel"
ok "shared mode creates no channel"
posts=$(slacklog '[.[] | select(.method == "chat.postMessage")]')
jq -e 'length == 3 and all(.[]; .channel == "CSPECS") and (.[0].text | test("in this message.s thread"))
       and (.[1].text | test("^\\*#12 Q1\\.\\*")) and (.[2].text | test("^\\*#12 Q2\\.\\*"))' <<<"$posts" >/dev/null \
  || { echo "$posts"; fail "questions go to the specs channel, tagged with the issue"; }
ok "questions go to the specs channel, tagged with the issue"
state=$(jq -r '.[-1].body' "$work/comments.json" | sed -nE 's/.*<!-- spec-slack-state (.*) -->.*/\1/p')
jq -e '.shared == true and .channel == "CSPECS"' <<<"$state" >/dev/null || fail "state records shared mode ($state)"
hts=$(jq -r .header_ts <<<"$state")
# "done" at the channel's top level (another spec's round) must not count.
cat >"$work/slack-extra.json" <<'JSON'
{"history": [{"ts": "999.0", "user": "U1", "text": "done"}], "reactions": [], "replies": {}}
JSON
out=$(bash "$S" sync)
grep -q '#12: waiting' <<<"$out" || fail "a done outside the round's thread is ignored ($out)"
ok "a done outside the round's thread is ignored"
jq -n --arg h "$hts" '{history: [], reactions: [], replies: {($h): [{"ts": "998.0", "user": "U2", "text": "done"}]}}' >"$work/slack-extra.json"
bash "$S" sync >/dev/null
grep -q '"run", "agent-research.lock.yml"' "$work/gh.log" || fail "done in the round's thread restarts the agent"
ok "done in the round's thread restarts the agent"
[[ $(jq -sc --arg h "$hts" '[.[] | select(.method == "chat.postMessage")][-1] | [.channel, .thread_ts] == ["CSPECS", $h]' "$work/slack.log") == true ]] \
  || fail "the confirmation is posted in the round's thread"
ok "the confirmation is posted in the round's thread"
bash "$S" close 12
[[ $(slacklog '[.[] | select(.method == "conversations.archive")] | length') == 0 ]] || fail "the shared channel is never archived"
ok "the shared channel is never archived"
unset SLACK_SPEC_THREADS SLACK_CHANNEL_SPECS

echo "all spec-slack flow tests passed"
