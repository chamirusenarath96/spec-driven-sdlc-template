#!/usr/bin/env bash
# Builds a Slack Block Kit payload on stdout from NOTIFY_* variables.
# title, summary and fields are escaped, so PR titles and commit messages
# cannot ping people or disguise links. Only mentions and details add markup.
set -euo pipefail

jq -n \
  --arg status "${NOTIFY_STATUS:-info}" \
  --arg title "${NOTIFY_TITLE:-}" \
  --arg summary "${NOTIFY_SUMMARY:-}" \
  --arg fields "${NOTIFY_FIELDS_JSON:-[]}" \
  --arg link "${NOTIFY_LINK:-}" \
  --arg linktext "${NOTIFY_LINK_TEXT:-View details}" \
  --arg details "${NOTIFY_DETAILS:-}" \
  --arg mention "${NOTIFY_MENTION:-}" \
  --arg fallback "${NOTIFY_MENTION_FALLBACK:-}" \
  --arg map "${NOTIFY_USER_MAP:-}" \
  --arg channel "${NOTIFY_CHANNEL:-}" '
  def esc: gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;");
  def section(t): {type: "section", text: {type: "mrkdwn", text: t[0:2900]}};
  # U.../W... are people, S... are user groups. Anything else is ignored.
  def ping:
    if test("^[UW][A-Z0-9]+$") then "<@\(.)>"
    elif test("^S[A-Z0-9]+$") then "<!subteam^\(.)>"
    else empty end;
  (($map | fromjson?) // {}) as $ids
  | def pings(names):
      [names | splits("[ ,]+") | select(. != "") | ($ids[.] // .) | strings | ping] | unique;
    (pings($mention) | if length == 0 then pings($fallback) else . end) as $who
  | ({success: ":white_check_mark:", failure: ":x:", warning: ":warning:"}[$status]
     // ":information_source:") as $emoji
  | [$fields | fromjson | .[] | {type: "mrkdwn", text: "*\(.label | esc)*\n\(.value | tostring | esc)"}] as $f
  | {
      text: ($title | esc),
      blocks: (
        [section("\($emoji) *\($title | esc)*\n\($summary | esc)")]
        + (if ($who | length) > 0 then [section("Attention: " + ($who | join(" ")))] else [] end)
        + (if ($f | length) > 0 then [{type: "section", fields: $f[0:10]}] else [] end)
        + (if $details != "" then [section($details)] else [] end)
        + (if $link != "" then [{type: "actions", elements: [{type: "button", text: {type: "plain_text", text: $linktext}, url: $link}]}] else [] end)
      )
    }
  # A channel is only set when posting with the bot token (chat.postMessage).
  | if $channel != "" then . + {channel: $channel} else . end'
