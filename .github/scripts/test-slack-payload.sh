#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
check() { jq -e "$2" <<<"$1" >/dev/null || { echo "FAIL: $3"; echo "$1"; exit 1; }; echo "ok: $3"; }

out=$(NOTIFY_TITLE='<!channel> <@U1> a & b' NOTIFY_SUMMARY='<https://x|click>' \
  NOTIFY_FIELDS_JSON='[{"label":"l","value":"<!here>"}]' bash slack-payload.sh)
check "$out" '[.. | strings | select(test("<[!@h]"))] | length == 0' "untrusted text is escaped"

map='{"alice":"U111","team:core":"S222","bad":"<!channel>"}'
out=$(NOTIFY_MENTION='alice team:core bad nobody' NOTIFY_USER_MAP="$map" bash slack-payload.sh)
check "$out" '.blocks[1].text.text == "Attention: <!subteam^S222> <@U111>"' "mapped people and groups are pinged"

out=$(NOTIFY_MENTION='nobody' NOTIFY_MENTION_FALLBACK='S333' NOTIFY_USER_MAP="$map" bash slack-payload.sh)
check "$out" '.blocks[1].text.text == "Attention: <!subteam^S333>"' "fallback is used"

out=$(NOTIFY_MENTION='alice' NOTIFY_USER_MAP='not json' bash slack-payload.sh)
check "$out" '.blocks | length == 1' "bad or missing map means no ping"

out=$(NOTIFY_TITLE='t' NOTIFY_CHANNEL='C0HOME' bash slack-payload.sh)
check "$out" '.channel == "C0HOME"' "bot-token mode adds the channel"
out=$(NOTIFY_TITLE='t' bash slack-payload.sh)
check "$out" 'has("channel") | not' "webhook mode has no channel"
