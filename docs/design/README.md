# Designs chosen before the spec

One folder per board item, written by the [designer](../../.claude/agents/designer.md):

```text
docs/design/
  12-sign-in/
    decision.md      what was chosen, why, and what was not
    b.html           the chosen design; open it in a browser
    pictures/        b-phone-light.png, b-computer-dark.png, …
```

## When to use it

| The item | Do this |
|---|---|
| New screen, or a screen that gets a new structure | Set **Needs design: Show me designs first**, and ask the designer before you move it to `Ready for spec` |
| Small change inside an existing pattern | Your choice. The designer makes one design, or skip it: the UX Agent designs after the spec |
| No screen | Nothing |
| No `DESIGN.md` yet | Answer the **Choose a design guideline** issue first |

## How

1. In a Claude Code session on this repo: "Use the designer agent for #12". It sets
   **Needs design** on the item, if it isn't set, so no spec starts meanwhile.
2. Look at the draft pull request: two or three designs, with pictures and a
   recommendation. The HTML pages open in any browser.
3. Say in the session what you want: "Use B", "B with the header of A", or what to
   change.
4. Merge the pull request when it shows your choice. **The merge is the choice**: only
   a person's counts. Clear **Waiting** on the item if it is set; the Research Agent
   writes the spec on its next run, once the item is in `Ready for spec` or
   `Writing spec`.

The Research Agent builds the spec on the chosen design and writes its `ux.md`, so the
UX Agent does not run for it. Without a chosen design everything works as before.

To go on without a design, set **Needs design** back to `No`. To choose again later,
ask for a new design.

## Cost and privacy

- It uses the Claude plan of the person who runs it.
- In a public repo the designs are public, also the ones you did not choose: they stay
  in the pull request's history. Designs use made-up data only.
