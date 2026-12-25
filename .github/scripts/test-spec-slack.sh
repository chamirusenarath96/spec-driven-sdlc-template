#!/usr/bin/env bash
# Tests for spec-slack.sh's pure commands: no network, no tokens.
set -euo pipefail
cd "$(dirname "$0")"
S=./spec-slack.sh
check() { jq -e "$2" <<<"$1" >/dev/null || { echo "FAIL: $3"; echo "$1"; exit 1; }; echo "ok: $3"; }
same() { [[ $1 == "$2" ]] || { echo "FAIL: $3"; echo "  got:  $1"; echo "  want: $2"; exit 1; }; echo "ok: $3"; }

# --- channel names ---------------------------------------------------------
same "$(bash $S channel-name shop 12 'Add promo codes to the Cart!')" "shop-spec-12-add-promo-codes-to-the-cart" "channel name is a lowercase slug"
same "$(bash $S channel-name 'My App' 7 '日本語')" "my-app-spec-7" "a title with no usable letters keeps prefix and number"
long=$(bash $S channel-name shop 1234 "$(printf 'word %.0s' {1..40})")
((${#long} <= 80)) && [[ $long != *- ]] || { echo "FAIL: long names are cut to 80 without a trailing dash ($long)"; exit 1; }
echo "ok: long names are cut to 80 without a trailing dash"

# --- question parsing ------------------------------------------------------
comment='### Questions from the Research Agent

**Q1. Who can create promo codes?**
- A: Admins only (recommended)
- B: Admins and store managers
- Other: reply with your own answer

**Q2: Can codes be combined?**
- **A:** No
- **B:** Yes, up to two _(recommended)_

Q3) What happens to expired codes in open carts?

Reply with your answers, then add the `ready-for-spec` label again.

<details><summary>Draft spec so far</summary>

**Q9. Not a real question**
- A: ignored
</details>'
qs=$(bash $S parse-questions <<<"$comment")
check "$qs" 'length == 3' "three questions, the draft spec is ignored"
check "$qs" '.[0] == {id: "Q1", text: "Who can create promo codes?", options: [{key: "A", text: "Admins only", recommended: true}, {key: "B", text: "Admins and store managers", recommended: false}]}' "options and recommended are parsed"
check "$qs" '.[1].options[1] == {key: "B", text: "Yes, up to two", recommended: true}' "bold keys and italic recommended work"
check "$qs" '.[2] == {id: "Q3", text: "What happens to expired codes in open carts?", options: []}' "a question without options is kept"
check "$(bash $S parse-questions <<<'No structured questions here.')" 'length == 0' "free text gives no questions"

# --- answer collection -----------------------------------------------------
map='{"alice":"U1","bob":"U2","team:core":"S9"}'
input=$(jq -nc --argjson map "$map" '{
  user_map: $map,
  questions: [{id: "Q1", text: "Who?", ts: "1.1"}, {id: "Q2", text: "Combine?", ts: "1.2"}],
  replies: {
    "1.1": [{ts: "1.1", user: "UBOT", bot_id: "B1", text: "Q1 parent"},
            {ts: "1.3", user: "U1", text: "A, but <@U2> should confirm"},
            {ts: "1.4", user: "U666", text: "stranger answer"},
            {ts: "1.5", user: "U2", text: "confirmed <https://x.test|see doc> &amp; @everyone <!channel>"}],
    "1.2": [{ts: "1.2", user: "UBOT", bot_id: "B1", text: "Q2 parent"}]
  },
  reactions: [],
  history: [{ts: "1.6", user: "U666", text: "done"}]
}')
out=$(bash $S collect-answers <<<"$input")
check "$out" '.done == false' "done from someone outside the map is ignored"
check "$out" '.answers[0].replies | map(.login) == ["alice", "bob"]' "only mapped people's replies count, in order"
check "$out" '.answers[0].replies[0].text == "A, but @⁠bob should confirm"' "Slack user mentions become logins that cannot ping"
check "$out" '.answers[0].replies[1].text == "confirmed see doc (https://x.test) & @⁠everyone @⁠channel"' "links, entities and broadcasts are cleaned"
check "$out" '.answers[1].replies == []' "the bot's own question message is not an answer"

out=$(jq -c '.history += [{ts: "1.7", user: "U2", text: "Done!"}]' <<<"$input" | bash $S collect-answers)
check "$out" '.done == true and .done_by == "bob"' "done from a mapped person finishes the round"
out=$(jq -c '.reactions = [{name: "white_check_mark", users: ["U666", "U1"]}]' <<<"$input" | bash $S collect-answers)
check "$out" '.done == true and .done_by == "alice"' "a tick from a mapped person finishes the round"
out=$(jq -c '.history = [{ts: "1.8", user: "U1", text: "done with Q1, still thinking"}]' <<<"$input" | bash $S collect-answers)
check "$out" '.done == false' "done inside a sentence does not finish the round"

# --- issue comment ---------------------------------------------------------
md=$(jq -c '.history += [{ts: "1.7", user: "U2", text: "done"}]' <<<"$input" | bash $S collect-answers \
  | jq -c '. + {channel_name: "shop-spec-12-x", issue: 12}' | bash $S answers-comment)
grep -q '^### Answers from Slack$' <<<"$md" && grep -q 'marked done by @bob' <<<"$md" \
  && grep -q '^> A, but @.*bob should confirm$' <<<"$md" && grep -q '_No answer in Slack' <<<"$md" \
  || { echo "FAIL: answers comment"; echo "$md"; exit 1; }
echo "ok: answers comment quotes replies and flags unanswered questions"

# --- PR to issue -----------------------------------------------------------
same "$(PR_BODY=$'Implements the spec.\n\nCloses #42' bash $S pr-issue)" "42" "Closes #N links a PR to its issue"
same "$(PR_BODY='Spec for #7, see also #8' bash $S pr-issue)" "7" "Spec for #N links a spec PR"
same "$(PR_BODY='mentions #9 only' bash $S pr-issue)" "" "a bare #N is not a link"

# --- route without a bot token ----------------------------------------------
same "$(SLACK_BOT_TOKEN='' SLACK_HOME_CHANNEL=CHOME ISSUE=1 bash $S route)" "channel=CHOME" "without a bot token everything goes to the home channel"

echo "all spec-slack tests passed"
