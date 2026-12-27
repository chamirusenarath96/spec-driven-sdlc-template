# Designs chosen before the spec

One folder per roadmap issue, written by the [designer](../../.claude/agents/designer.md):

```text
docs/design/
  12-sign-in/
    decision.md      what was chosen, why, and what was not
    b.html           the chosen design; open it in a browser
    pictures/        b-phone-light.png, b-computer-dark.png, …
```

## When to use it

| The issue | Do this |
|---|---|
| New screen, or a screen that gets a new structure | Ask the designer before you add `ready-for-spec` |
| Small change inside an existing pattern | Your choice. The designer makes one design, or skip it: the UX Agent designs after the spec |
| No screen | Nothing |
| No `DESIGN.md` yet | Answer the **Choose a design guideline** issue first |

## How

1. In a Claude Code session on this repo: "Use the designer agent for #12". It adds
   `needs-design` to the issue, so no spec starts meanwhile.
2. Look at the draft pull request: two or three designs, with pictures and a
   recommendation. The HTML pages open in any browser.
3. Say in the session what you want: "Use B", "B with the header of A", or what to
   change.
4. Merge the pull request when it shows your choice. **The merge is the choice**: only
   a maintainer's or admin's counts. `needs-design` then goes away, and the spec starts
   if the issue has `ready-for-spec`.

The Research Agent builds the spec on the chosen design and writes its `ux.md`, so the
UX Agent does not run for it. Without a chosen design everything works as before.

To go on without a design, remove `needs-design` yourself. To choose again later, add it
again and ask for a new design.

## Cost and privacy

- No Copilot credits. It uses the Claude plan of the person who runs it.
- In a public repo the designs are public, also the ones you did not choose: they stay
  in the pull request's history. Designs use made-up data only.
