#!/usr/bin/env bash
# Tests for production-errors.sh with made-up answers of Sentry, a fake `curl` and
# a fake `gh`. No network, no tokens.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
S="$here/production-errors.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/app/src/app/orders/[id]" "$work/app/src/app/(shop)/cart" "$work/app/src/app/api/pay"
touch "$work/app/package.json" "$work/app/src/app/page.tsx" "$work/app/src/app/orders/[id]/page.tsx" "$work/app/src/app/(shop)/cart/page.tsx" "$work/app/src/app/api/pay/route.ts"
export DB="$work/db.json" ANSWER="$work/answer.json" CALLS="$work/calls" GITHUB_STEP_SUMMARY="$work/summary"
export PATH="$work/bin:$PATH"
die() { echo "FAIL: $1"; [[ -z ${2:-} ]] || echo "$2"; exit 1; }
is() { [[ $1 == "$2" ]] || die "$3" "got: $1, want: $2"; echo "ok: $3"; }
has() { [[ $1 == *"$2"* ]] || die "$3" "$1"; echo "ok: $3"; }
hasnt() { [[ $1 != *"$2"* ]] || die "$3" "$1"; echo "ok: $3"; }

# Sentry: gives $ANSWER, or the page the cursor asks for. Fails with $HTTP.
cat >"$work/bin/curl" <<'SH'
#!/usr/bin/env bash
config=$(cat); echo "curl $* $config" >>"$CALLS"
[[ $config == *"Bearer key-123"* ]] || { echo "no key" >&2; exit 2; }
[[ -z ${UNREACHABLE:-} ]] || exit 6
while (($#)); do case $1 in -o) out=$2 ;; -D) head=$2 ;; esac; url=$1; shift; done
if [[ $url == *cursor=0:100:0* ]]; then cp "$ANSWER.2" "$out"; : >"$head"
else
  cp "$ANSWER" "$out"; : >"$head"
  [[ ! -f $ANSWER.2 ]] || printf 'link: <https://x>; rel="previous"; results="false"; cursor="0:0:1", <https://x>; rel="next"; results="true"; cursor="0:100:0"\r\n' >"$head"
fi
printf '%s' "${HTTP:-200}"
SH
# GitHub: issues in $DB.
cat >"$work/bin/gh" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
method=GET; args=("$@"); path=""
for i in "${!args[@]}"; do case ${args[i]} in -X) method=${args[i+1]} ;; repos/*) path=${args[i]} ;; esac; done
[[ $method == GET ]] || echo "gh $method $path" >>"$CALLS"
save() { jq "$@" "$DB" >"$DB.new" && mv "$DB.new" "$DB"; }
case "$method $path" in
  "GET repos/o/r/issues?"*) p=${path##*page=}; jq --argjson p "$p" '.issues[(($p - 1) * 100):($p * 100)]' "$DB" ;;
  "POST repos/o/r/issues") in=$(cat); save --argjson i "$in" '.issues += [$i + {number: ((.issues | map(.number) | max // 0) + 1), state: "open", closed_at: null, user: {login: "github-actions[bot]"}, labels: ($i.labels | map({name: .}))}]' ;;
  "PATCH repos/o/r/issues/"*) in=$(cat); save --argjson i "$in" --argjson n "${path##*/}" '.issues |= map(if .number == $n then . + $i + (if $i.labels then {labels: ($i.labels | map({name: .}))} else {} end) else . end)' ;;
  "POST repos/o/r/issues/"*/comments) in=$(cat); save --argjson i "$in" '.comments += [$i.body]' ;;
  *) echo "unexpected: $*" >&2; exit 1 ;;
esac
SH
chmod +x "$work/bin/curl" "$work/bin/gh"

reset() { echo '{"issues": [], "comments": []}' >"$DB"; rm -f "$ANSWER.2"; answer; }
error() {  # ID [JQ CHANGES]: one entry of Sentry's list, with the fields its API documents
  jq -nc --arg id "$1" '{id: $id, title: "TypeError: secret message", culprit: "/orders/[id]", permalink: "https://evil.test", level: "error",
    status: "unresolved", issueCategory: "error", count: "7", userCount: 0, firstSeen: "2026-12-01T10:00:00.123456Z", lastSeen: "2026-12-20T10:00:00Z",
    metadata: {type: "TypeError", value: "secret message", filename: "a.js"}, project: {id: "2", slug: "shop"}} | '"${2:-.}"
}
answer() { printf '%s\n' "$@" | jq -s . >"$ANSWER"; }
run() {
  : >"$CALLS"; : >"$GITHUB_STEP_SUMMARY"
  if out=$(cd "$work/app" && env GITHUB_REPOSITORY=o/r SENTRY_AUTH_TOKEN=key-123 SENTRY_ORG=acme SENTRY_PROJECT=shop "$@" bash "$S" 2>&1); then code=0; else code=$?; fi
}
good() { run "$@"; [[ $code == 0 ]] || die "a run that should pass failed" "$out"; }
db() { jq -r "$1" "$DB"; }
writes() { grep -c '^gh' "$CALLS" || true; }

# ---- one issue per error -----------------------------------------------------
reset; answer "$(error 11)"; good
is "$(db '.issues | length')" 1 "a new error opens one issue"
is "$(db '.issues[0].title')" "TypeError on /orders/[id]" "its title has the kind of error and the route"
is "$(db '[.issues[0].labels[].name] | sort | join(",")')" "bug,idea,production-error" "it is an idea with bug and production-error"
body=$(db '.issues[0].body')
for w in '| Kind of error | `TypeError` |' '| Where | `/orders/[id]` |' '| How often | 7 times |' '| First seen | 2026-12-01 10:00 UTC |' '| Last seen | 2026-12-20 10:00 UTC |' 'https://sentry.io/organizations/acme/issues/11/' '**Needs first:**' '**Question for you:**'; do has "$body" "$w" "the issue has: $w"; done
hasnt "$body" "secret message" "the message is not copied"
hasnt "$body" "evil.test" "the link is built here, not taken from the answer"
has "$(cat "$CALLS")" "environment=production" "only errors of the live app are asked for"
hasnt "$(grep -o '^curl .* https[^ ]*' "$CALLS")" "key-123" "the key is not on the command line"
hasnt "$out" "key-123" "nor in the log"

answer "$(error 11)"; good; is "$(writes)" 0 "when nothing changed, nothing is written"
answer "$(error 11 '.count = "9" | .lastSeen = "2026-12-21T08:30:00Z"')"
jq '.issues[0].body |= "My note.\n\n" + . + "\nMore."' "$DB" >"$DB.n" && mv "$DB.n" "$DB"; good
is "$(db '.issues | length') $(db '.comments | length')" "1 0" "a repeat adds no issue and no comment"
body=$(db '.issues[0].body'); has "$body" "9 times" "it changes the numbers"; has "$body" "2026-12-21 08:30 UTC" "and the date"
[[ $body == "My note."* && $body == *"More." ]] || die "text of a person stays" "$body"; echo "ok: text of a person stays"
jq '.issues[0].body = "All new, no block. <!-- production-error: 11 -->"' "$DB" >"$DB.n" && mv "$DB.n" "$DB"
good; is "$(writes)" 0 "an issue whose block was removed is left alone"

# ---- closed issues -----------------------------------------------------------
closed() { reset; answer "$(error 11)"; good; jq --arg l "$1" '.issues[0] |= (.state = "closed" | .closed_at = "2026-12-22T00:00:00Z" | .labels = [{name: $l}, {name: "bug"}, {name: "production-error"}, {name: "stream: app"}])' "$DB" >"$DB.n" && mv "$DB.n" "$DB"; }
closed live; good; is "$(writes)" 0 "a fixed error stays closed"
answer "$(error 11 '.lastSeen = "2026-12-22T00:30:00Z"')"; good; is "$(writes)" 0 "also if it still happened while the fix was going live"
answer "$(error 11 '.lastSeen = "2026-12-23T00:00:00Z" | .count = "12"')"; good
is "$(db '.issues[0] | .state + " " + ([.labels[].name] | sort | join(","))')" "open bug,idea,production-error,stream: app" "a fixed error that is back opens the same issue as an idea"
is "$(db '.comments | length')" 1 "with one comment"; has "$(db '.comments[0]')" "is back" "that says so"
has "$(db '.issues[0].body')" "12 times" "and new numbers"
good; is "$(writes)" 0 "only once"
closed dropped; answer "$(error 11 '.lastSeen = "2026-12-25T00:00:00Z"')"; good; is "$(writes)" 0 "a dropped one stays closed"

# ---- many errors -------------------------------------------------------------
reset; answer "$(error 1 '.count = "3"')" "$(error 2 '.count = "50"')" "$(error 3 '.count = "40"')" "$(error 4 '.count = "100"')" "$(error 5 '.count = "20"')" "$(error 6 '.count = "10"')" "$(error 7 '.count = "2" | .metadata.type = "@evil"')"
good; is "$(db '[.issues[].body | capture("How often \\| (?<n>[0-9]+)").n] | join(" ")')" "100 50 40 20 10" "the five most frequent errors come first"
has "$(cat "$GITHUB_STEP_SUMMARY")" "2 more" "the others are named in the summary"; hasnt "$(cat "$GITHUB_STEP_SUMMARY")" "@evil" "without their raw text"
good; is "$(db '.issues | length')" 7 "and follow in the next run"
reset; answer "$(error 1)"; error 2 | jq -s . >"$ANSWER.2"; good; is "$(db '.issues | length')" 2 "all pages of the answer are read"
reset; answer "$(error 1)"; good; jq '.issues = [range(100) | {number: (. + 10), title: "x", body: "", state: "open", labels: [], user: {login: "a"}}] + .issues' "$DB" >"$DB.n" && mv "$DB.n" "$DB"
good; is "$(writes)" 0 "all pages of issues are read"

# ---- what gets no issue ------------------------------------------------------
reset; answer "$(error 1 '.status = "ignored"')" "$(error 2 '.status = "resolved"')" "$(error 3 '.issueCategory = "performance"')" "$(error 4 '.project.slug = "other"')"
good; is "$(db '.issues | length')" 0 "archived, solved, slow and other projects' errors get no issue"
reset; answer "$(error 11)"
jq '.issues = [{number: 3, title: "t", state: "open", user: {login: "someone"}, labels: [], body: "<!-- production-error: 11 -->"}]' "$DB" >"$DB.n" && mv "$DB.n" "$DB"
good; is "$(db '.issues | length')" 2 "a mark written by someone else does not count"
reset; good; is "$code $(writes)" "0 0" "no errors is fine"

# ---- nothing private ---------------------------------------------------------
P='alice@example.com Alice sk_live_123 https://x.test/orders/Alice?card=4111'
reset; answer "$(error 11 '(.title, .culprit, .permalink, .metadata.type, .metadata.value, .metadata.filename, .shortId, .logger) = "'"$P"'" | .assignedTo = {name: "Alice", email: "alice@example.com"} | .annotations = ["'"$P"'"]')"; good
all="$(cat "$DB")$out$(cat "$GITHUB_STEP_SUMMARY")"
for w in alice@ Alice sk_live 4111 x.test; do hasnt "$all" "$w" "no \"$w\" in the issue, the log or the summary"; done
is "$(db '.issues[0].title')" "Unknown error on an unknown place" "what is not known is called unknown"
place() { reset; answer "$(error 11 ".culprit = \"$1\"")"; good; is "$(db '.issues[0].title')" "TypeError on $2" "$3"; }
place "GET /orders/[id]" "/orders/[id]" "the method is left out"
place "/cart" "/cart" "a folder in brackets is not part of the route"
place "/api/pay" "/api/pay" "an API route is known"
place "/" "/" "so is the start page"
place "/orders/alice" "an unknown place" "an address that is not a route of the app is not copied"
kind() { reset; answer "$(error 11 ".metadata.type = \"$1\"")"; good; is "$(db '.issues[0].title')" "$2 on /orders/[id]" "$3"; }
kind "ChunkLoadError" "ChunkLoadError" "a usual kind of error is named"
kind "Error" "Error" "so is a plain one"
kind "@octocat Error" "Unknown error" "a mention is not"
kind "alice" "Unknown error" "nor a word that is no kind of error"
for change in '.id = "11 --> @x"' '.id = null' '.count = "many"' '.lastSeen = "yesterday"' '.firstSeen = null'; do
  reset; answer "$(error 11 "$change")"; run; [[ $code != 0 && $(writes) == 0 ]] || die "a strange answer ($change) changes nothing" "$out"
  echo "ok: a strange answer ($change) changes nothing"
done

# ---- settings and failures ---------------------------------------------------
reset; answer "$(error 11)"
run SENTRY_AUTH_TOKEN= SENTRY_ORG= SENTRY_PROJECT=; is "$code $(wc -l <"$CALLS")" "0 0" "without settings nothing happens"; has "$out" "::notice title=Not set up" "and that is said"
run SENTRY_AUTH_TOKEN=; is "$code $(writes)" "1 0" "a missing setting fails"; has "$out" "SENTRY_AUTH_TOKEN" "and is named"
run SENTRY_ORG="a/../b"; is "$code $(wc -l <"$CALLS")" "1 0" "a strange setting is not used"
run SENTRY_URL="http://sentry.io"; is "$code $(wc -l <"$CALLS")" "1 0" "the key never goes over an open connection"
good SENTRY_URL=https://de.sentry.io; has "$(cat "$CALLS")" "https://de.sentry.io/api/0/organizations/acme/issues/" "the EU address works"
for h in 401 403; do run HTTP=$h; is "$code $(writes)" "1 0" "a wrong key ($h) fails and changes nothing"; has "$out" "event:read" "and says what to check"; done
run HTTP=404; is "$code" 1 "a wrong name fails"; has "$out" "SENTRY_ORG" "and says what to check"
run HTTP=500; is "$code $(writes)" "1 0" "an error of Sentry changes nothing"
run UNREACHABLE=1; is "$code $(writes)" "1 0" "neither does Sentry when it can't be reached"
echo '<html>' >"$ANSWER"; run; is "$code $(writes)" "1 0" "nor an answer that is no list"

# ---- the workflow ------------------------------------------------------------
python3 - "$here/../.." <<'PY'
import sys, yaml
root = sys.argv[1]
def check(ok, name):
    print(("ok: " if ok else "FAIL: ") + name)
    if not ok: sys.exit(1)
flow = yaml.load(open(f"{root}/.github/workflows/production-errors.yml"), Loader=yaml.BaseLoader)
job = flow["jobs"]["errors"]
check(set(flow["on"]) == {"schedule", "workflow_dispatch"} and "*/6" in flow["on"]["schedule"][0]["cron"], "it runs every 6 hours and by hand")
check(job["permissions"] == {"contents": "read", "issues": "write"}, "it can only write issues")
withkey = [s for s in job["steps"] if "SENTRY_AUTH_TOKEN" in str(s)]
check(len(withkey) == 1 and "production-errors.sh" in withkey[0]["run"], "only the script gets the key")
fail = [s for s in job["steps"] if s.get("if") == "failure()"][0]["with"]
check(fail["priority"] == "P2" and fail["dedupe"] == "true", "a failure files one P2 issue, not one per run")
check("production-error|" in open(f"{root}/.github/workflows/setup-labels.yml").read(), "Setup labels makes the label")
PY
echo "all production error tests passed"
