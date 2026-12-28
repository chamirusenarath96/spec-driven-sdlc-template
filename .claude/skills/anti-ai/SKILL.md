---
name: anti-ai
description: Takes the marks of generated text out of documentation - filler openings, inflated words, "not X but Y" patterns, rule-of-three lists, long dashes, summaries that repeat. Use as the last pass on anything a person will read.
---

# Anti-AI: read it as a stranger

Idea from Paul Breit's post "Claude skills for writing"; written here for
documentation.

Readers stop trusting a page that sounds generated, even when it is right. Read the
text once as someone who has never seen the project, and take out:

| Pattern | Instead |
|---|---|
| Openings that announce: "In this guide, we will explore..." | Start with the first useful sentence |
| Inflated words: seamless, robust, leverage, powerful, effortless, comprehensive, delve | The plain word, or nothing |
| "Not just X, but Y" / "It's not X, it's Y" | Say Y |
| Lists of three where two items are filler | Keep the ones that carry information |
| Long dashes joining clauses | A full stop, a colon, or commas |
| A closing summary that repeats the page | Cut it, or end with what to do next |
| Hedges stacked on hedges: "can potentially help to" | "helps", or say when it doesn't |
| Bold on every other phrase | Bold only what the reader must not miss |
| Questions answered in the next line: "Why does this matter? Because..." | The answer alone |

## Then check

- Each paragraph says something the reader didn't know from its heading.
- The same idea is not written twice in different words.
- Nothing is praised: the reader decides whether it is good.

Don't change facts, commands or names while you do this.
