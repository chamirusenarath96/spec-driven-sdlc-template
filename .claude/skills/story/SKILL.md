---
name: story
description: Explains a process, a change or a decision as a sequence of what happens to someone, instead of a list of facts. Use for "how it works" sections, guides and the summary of a change. Never changes the facts.
---

# Story: explain it as what happens

Idea from Paul Breit's post "Claude skills for writing"; written here for
documentation.

A list of facts makes the reader do the work of putting them in order. Tell the same
facts as a sequence, and they understand on the first read.

## The shape

1. **Start:** who is there and what they want. "You have an idea for a feature."
2. **The steps,** in the order they happen. Each step names who acts (you, an agent,
   a check) and what changes. "You add it to the board. Once you move it to *Ready
   for spec*, the Research Agent writes the spec the next morning."
3. **The turn:** the point where the reader decides or something can go wrong.
   "If the spec is unclear, it asks you instead, and waits."
4. **The end:** what the reader has now, and where to go next.

## Rules

- **Same facts only.** Add no step, number or promise that isn't in the code or the
  source. If the order is not known, don't invent one.
- One sentence per step where you can. Put details behind a link.
- A diagram helps when there are more than five steps or a branch: put the story in
  the text and the map in the diagram, not the same words twice.
- Not for reference material. A table of options or a list of commands stays a
  table or a list.
