#!/usr/bin/env bash
# Keeps one roadmap issue per error of the live app, read from Sentry. No AI.
# Run by production-errors.yml every 6 hours. Guide: docs/SETUP.md.
#
#   a new error              one issue: idea, bug, production-error
#   it happens again         the numbers in the issue change, no comment
#   again after it was live  the same issue opens again as an idea
#   dropped                  stays closed
#
# Issues can be public. So nothing Sentry sends is copied as it is: the kind of
# error, numbers and dates must have a fixed form, and the route must be one of
# the app's own folders. The message is never read.
#
# Needs SENTRY_AUTH_TOKEN (event:read), SENTRY_ORG, SENTRY_PROJECT, GH_TOKEN and
# GITHUB_REPOSITORY. SENTRY_URL is https://sentry.io, or https://de.sentry.io for
# data kept in the EU.
set -euo pipefail
say() { local t=${3//%/%25}; echo "::$1 title=$2::${t//$'\n'/%0A}"; }
fail() { say error "Production errors" "$1"; exit 1; }

TOKEN=${SENTRY_AUTH_TOKEN:-} ORG=${SENTRY_ORG:-} PROJECT=${SENTRY_PROJECT:-} URL=${SENTRY_URL:-https://sentry.io}
REPO=${GITHUB_REPOSITORY:?}
MAX_NEW=5

if [[ -z $TOKEN$ORG$PROJECT ]]; then
  say notice "Not set up" "Errors of the live app don't open issues. To turn it on: docs/SETUP.md, \"Errors of the live app\"."
  exit 0
fi
[[ -n $TOKEN ]] || fail "The secret SENTRY_AUTH_TOKEN is missing."
[[ $TOKEN =~ ^[A-Za-z0-9_=./+-]+$ ]] || fail "The secret SENTRY_AUTH_TOKEN has characters that no key has. Paste it again."
[[ $ORG =~ ^[a-z0-9_-]+$ ]] || fail "The variable SENTRY_ORG must be the short name of the organization, as in its address in Sentry."
[[ $PROJECT =~ ^[a-z0-9_-]+$ ]] || fail "The variable SENTRY_PROJECT must be the short name of the project, as in its address in Sentry."
URL=${URL%/}
[[ $URL =~ ^https://[a-z0-9.-]+$ ]] || fail "The variable SENTRY_URL must look like https://de.sentry.io."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# ---- the routes of the app, from its folders ---------------------------------
# The same rules as starters/nextjs/src/lib/routes.ts.
routes() {
  local dir
  for dir in src/app app starters/nextjs/src/app; do
    [[ -d $dir ]] || continue
    (cd "$dir" && find . -type f \( -name 'page.[jt]s' -o -name 'page.[jt]sx' -o -name 'route.[jt]s' -o -name 'route.[jt]sx' \)) |
      grep -vE '/_|/\(\.+\)' | sed -E 's#^\.##; s#/[^/]*$##; s#/(\([^/]*\)|@[^/]*)##g; s#^$#/#' | sort -u
    return
  done
}
routes | jq -R . | jq -s . >"$tmp/routes.json"

# ---- what Sentry knows -------------------------------------------------------
cursor="" page=0
while :; do
  page=$((page + 1))
  # The key goes in through the input, so it is in no list of processes.
  code=$(curl -sS --max-time 30 --retry 2 -K - -o "$tmp/page.json" -D "$tmp/head" -w '%{http_code}' \
    "$URL/api/0/organizations/$ORG/issues/?project=$PROJECT&environment=production&query=&sort=freq&statsPeriod=14d&limit=100${cursor:+&cursor=$cursor}" \
    <<<"header = \"Authorization: Bearer $TOKEN\"") || fail "Sentry could not be reached. Nothing was changed; the next run tries again."
  case $code in
    200) ;;
    401 | 403) fail "Sentry refused the key ($code). Check that SENTRY_AUTH_TOKEN is still valid, has the permission event:read, and that your Sentry plan includes the API." ;;
    404) fail "Sentry doesn't know this organization or project (404). Check SENTRY_ORG, SENTRY_PROJECT, and SENTRY_URL: an organization in the EU needs https://de.sentry.io." ;;
    *) fail "Sentry answered with the error $code. Nothing was changed; the next run tries again." ;;
  esac
  jq -e 'type == "array"' "$tmp/page.json" >/dev/null 2>&1 || fail "Sentry's answer is no list of errors. Nothing was changed."
  cp "$tmp/page.json" "$tmp/sentry.$page"
  cursor=$(tr ',' '\n' <"$tmp/head" | grep 'rel="next"' | grep 'results="true"' | sed -nE 's/.*cursor="([0-9:]+)".*/\1/p' || true)
  [[ -n $cursor ]] && ((page < 10)) || break
done

# Only facts with a fixed form go on. A strange number or date stops the run.
jq -s --arg project "$PROJECT" --slurpfile routes "$tmp/routes.json" '
  def date: if type == "string" and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}([.][0-9]+)?(Z|[+]00:00)$") then .[0:19] + "Z" else error("date") end;
  def number: tostring | if test("^[0-9]{1,15}$") then tonumber else error("number") end;
  add // [] | map(select(.project.slug == $project and .issueCategory == "error")
    | {id: (.id | if type == "string" and test("^[0-9]{1,30}$") then . else error("id") end),
       new: (.status == "unresolved"), count: (.count | number), first: (.firstSeen | date), last: (.lastSeen | date),
       kind: ((.metadata.type // "") | if type == "string" and test("^([A-Z][A-Za-z]{0,40})?(Error|Exception)$") then . else "Unknown error" end),
       place: ((.culprit // "") | tostring | sub("^(GET|POST|PUT|PATCH|DELETE|HEAD|OPTIONS) "; "") | . as $c | if $routes[0] | index($c) then $c else null end)})
  | unique_by(.id) | sort_by(-.count, .id)' "$tmp"/sentry.* >"$tmp/errors.json" 2>/dev/null ||
  fail "Sentry's answer has a form this script doesn't know. Nothing was changed."

# ---- what GitHub knows -------------------------------------------------------
page=1
while :; do
  gh api "repos/$REPO/issues?state=all&per_page=100&page=$page" >"$tmp/gh.$page" || fail "The issues could not be read. Nothing was changed."
  (($(jq length "$tmp/gh.$page") == 100)) || break
  page=$((page + 1))
done

# ---- what to do --------------------------------------------------------------
jq -n --argjson max "$MAX_NEW" --arg details "$URL/organizations/$ORG/issues" --slurpfile errors "$tmp/errors.json" --slurpfile pages <(cat "$tmp"/gh.*) '
  def when: .[0:10] + " " + .[11:16] + " UTC";
  def head: "<!-- production-error: \(.id) -->";
  def foot: "<!-- production-error end -->";
  def block: [head, "| | |", "|---|---|",
    "| Kind of error | `\(.kind)` |", "| Where | \(if .place then "`\(.place)`" else "Unknown place" end) |",
    "| How often | \(.count) times |", "| First seen | \(.first | when) |", "| Last seen | \(.last | when) |",
    "| Details | [Sentry](\($details)/\(.id)/) |", foot] | join("\n");
  def title: "\(.kind) on \(.place // "an unknown place")";
  def body: "An error in the live app. This table is kept up to date; the rest of the text is yours.\n\n\(block)\n\n"
    + "The error message is only in Sentry, because it can hold personal data. Copy nothing private from there.\n\n"
    + "## Roadmap\n\n**Needs first:**\n**Order:**\n**Question for you:**";
  # Only marks in issues of the workflow itself count.
  ([$pages[][] | select(.user.login == "github-actions[bot]" and (.pull_request | not))
    | . as $i | (.body // "") | scan("<!-- production-error: ([0-9]+) -->") | {key: .[0], value: $i}] | reverse | from_entries) as $known
  | [$errors[0][] | . as $e | $known[.id] as $i
    | if $i == null then (if .new then {do: "open", title: title, send: {title: title, body: body, labels: ["idea", "bug", "production-error"]}} else empty end)
      else ($i.body | split($e | head)) as $a | ($a[1:] | join("") | split(foot)) as $b
        | (if ($b | length) > 1 then $a[0] + ($e | block) + ($b[1:] | join(foot)) else $i.body end) as $text
        | [$i.labels[].name] as $labels
        | if $i.state == "open" then (if $text != ($i.body) then {do: "update", number: $i.number, send: {body: $text}} else empty end)
          # An hour, because the old version is still live while a fix is deployed.
          elif ($labels | index("live")) and ($e.last | fromdate) > ($i.closed_at | fromdate) + 3600
          then {do: "again", number: $i.number, last: ($e.last | when), send: {state: "open", body: $text, labels: ($labels - ["live"] + ["idea"])}}
          else empty end end]
  | {now: (map(select(.do != "open")) + (map(select(.do == "open"))[:$max])), later: (map(select(.do == "open"))[$max:] | map(.title))}' >"$tmp/plan.json" ||
  fail "The issues could not be compared. Nothing was changed."

# ---- do it -------------------------------------------------------------------
opened=0 updated=0 again=0
while IFS= read -r step; do
  number=$(jq -r '.number // empty' <<<"$step")
  case $(jq -r .do <<<"$step") in
    open)
      jq .send <<<"$step" | gh api -X POST "repos/$REPO/issues" --input - >/dev/null || fail "An issue could not be opened. The next run tries again."
      opened=$((opened + 1)) ;;
    update)
      jq .send <<<"$step" | gh api -X PATCH "repos/$REPO/issues/$number" --input - >/dev/null || fail "Issue #$number could not be updated."
      updated=$((updated + 1)) ;;
    again)
      jq .send <<<"$step" | gh api -X PATCH "repos/$REPO/issues/$number" --input - >/dev/null || fail "Issue #$number could not be opened again."
      jq '{body: "This error is back. It was last seen on \(.last), after this issue was closed."}' <<<"$step" |
        gh api -X POST "repos/$REPO/issues/$number/comments" --input - >/dev/null || fail "The comment on #$number could not be written."
      again=$((again + 1)) ;;
  esac
done < <(jq -c '.now[]' "$tmp/plan.json")

{
  echo "Errors of the live app: $opened new, $updated updated, $again back."
  jq -r '.later | select(length > 0) | "\nAt most '"$MAX_NEW"' issues are opened in one run. \(length) more follow in the next runs:\n\n" + (map("- \(.)") | join("\n"))' "$tmp/plan.json"
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
