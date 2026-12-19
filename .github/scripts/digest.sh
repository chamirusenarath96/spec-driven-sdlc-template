#!/usr/bin/env bash
# Writes the daily digest to $GITHUB_OUTPUT and prints it:
#   fields, details        the general digest (everything)
#   pr_details             open PRs only, for SLACK_CHANNEL_PRS
#   spec_fields, spec_details  the spec pipeline only, for SLACK_CHANNEL_SPECS
# Needs GH_TOKEN and a checkout of the default branch.
set -euo pipefail

last_run() {
  gh run list --workflow "$1" --branch "${DEFAULT_BRANCH:-main}" --status completed --limit 1 \
    --json conclusion --jq '.[0].conclusion // "no runs"' 2>/dev/null || echo "unknown"
}
count() { gh issue list --label "$1" --state open --limit 200 --json number --jq length; }

prs=$(gh pr list --state open --limit 50 \
  --json number,title,url,createdAt,isDraft,author,reviewDecision,reviewRequests,statusCheckRollup)

pr_lines=$(jq -r '
  def esc: gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;") | gsub("\\|"; "/");
  def ci:
    [.statusCheckRollup[]? | (.conclusion // .state // "")] as $c
    | if ($c | length) == 0 then "no checks"
      elif any($c[]; . == "FAILURE" or . == "ERROR" or . == "TIMED_OUT") then "CI failing"
      elif any($c[]; . == "" or . == "PENDING" or . == "EXPECTED") then "CI running"
      else "CI ok" end;
  def waiting:
    if .isDraft then "draft, with \(.author.login)"
    elif .reviewDecision == "CHANGES_REQUESTED" then "changes needed from \(.author.login)"
    elif .reviewDecision == "APPROVED" then "ready to merge"
    elif (.reviewRequests | length) > 0 then "review from \([.reviewRequests[] | .login // .slug // .name] | join(", "))"
    else "needs a reviewer" end;
  sort_by(.createdAt) | .[0:10][]
  | "• <\(.url)|#\(.number)> \(.title[0:60] | esc) · \(((now - (.createdAt | fromdateiso8601)) / 86400) | floor)d · \(ci) · \(waiting | esc)"
' <<<"$prs")

task_lines=""
for f in specs/*/tasks.md; do
  [ -f "$f" ] || continue
  done_n=$(grep -ciE '^[[:space:]]*- \[x\]' "$f" || true)
  open_n=$(grep -cE '^[[:space:]]*- \[ \]' "$f" || true)
  name=$(basename "$(dirname "$f")" | tr -cd 'A-Za-z0-9._-')
  task_lines+="• ${name}: ${done_n}/$((done_n + open_n)) tasks done"$'\n'
done

details="*Open pull requests*
${pr_lines:-None}

*Feature progress*
${task_lines:-No specs with tasks yet}"

fields=$(jq -nc \
  --arg ci "$(last_run ci.yml)" --arg deploy "$(last_run deploy.yml)" \
  --arg spec "$(count needs-spec)" --arg q "$(count needs-clarification)" \
  --arg review "$(count spec-in-review)" --arg dev "$(count in-review)" \
  --arg blocked "$(count blocked)" --arg open "$(jq length <<<"$prs")" '
  [["CI on main", $ci], ["Last deploy", $deploy], ["Waiting for a spec", $spec],
   ["Questions to answer", $q], ["Specs in review", $review], ["Code in review", $dev],
   ["Blocked", $blocked], ["Open PRs", $open]] | map({label: .[0], value: .[1]})')

# Spec pipeline: what the Research Agent produced and what waits on people.
issues_with() {
  gh issue list --label "$1" --state open --limit 30 --json number,title,url,updatedAt \
    --jq 'sort_by(.updatedAt) | reverse | .[] | "• <\(.url)|#\(.number)> \(.title[0:70] | gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;") | gsub("\\|"; "/"))"'
}
since=$(date -u -d '24 hours ago' +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u +%Y-%m-%dT00:00:00Z)
new_specs=$(gh pr list --state all --limit 50 --search "spec: in:title created:>=$since" --json number,title,url,state \
  --jq '.[] | select(.title | startswith("spec: ")) | "• <\(.url)|#\(.number)> \(.title[0:70] | gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;") | gsub("\\|"; "/")) (\(.state | ascii_downcase))"' 2>/dev/null || true)
section() { printf '*%s*\n%s\n\n' "$1" "${2:-None}"; }
spec_details="$(section "Questions waiting for you" "$(issues_with needs-clarification || true)")

$(section "Specs ready for review" "$(issues_with spec-in-review || true)")

$(section "UX designs ready for review" "$(issues_with ux-in-review || true)")

$(section "Spec PRs from the last 24 hours" "$new_specs")

$(section "Feature progress" "${task_lines:-No specs with tasks yet}")"
spec_fields=$(jq -nc --arg spec "$(count needs-spec)" --arg q "$(count needs-clarification)" \
  --arg review "$(count spec-in-review)" --arg ux "$(count ux-in-review)" --arg approved "$(count spec-approved)" '
  [["Waiting for a spec", $spec], ["Questions to answer", $q], ["Specs in review", $review], ["UX in review", $ux], ["Approved for dev", $approved]]
  | map({label: .[0], value: .[1]})')
pr_details="*Open pull requests*
${pr_lines:-None}"

printf '%s\n%s\n\n%s\n' "$fields" "$details" "$spec_details"
delim="EOF_$(openssl rand -hex 12)"
{
  echo "fields=$fields"
  echo "details<<$delim"
  echo "$details"
  echo "$delim"
  echo "pr_details<<$delim"
  echo "$pr_details"
  echo "$delim"
  echo "spec_fields=$spec_fields"
  echo "spec_details<<$delim"
  echo "$spec_details"
  echo "$delim"
} >>"${GITHUB_OUTPUT:-/dev/null}"
