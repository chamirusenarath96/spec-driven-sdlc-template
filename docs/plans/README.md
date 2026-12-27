# Plans: from one big idea to ordered issues

A plan splits an idea that is too big for one spec into 2 to 20 items. You accept it
by merging it. Then each item becomes a roadmap issue.

1. In a Claude Code session, run `/split-idea` with a description, such as
   `/split-idea an online shop for handmade soap`. Claude reads the existing issues,
   asks at most five questions and opens a pull request with one file.
2. Change, reorder or delete items in that file, or ask Claude to. The check `check`
   names every item that has a mistake.
3. **Merge it to accept it.** Close it and nothing happens.
4. [`plan-issues.yml`](../../.github/workflows/plan-issues.yml) creates one issue per
   new item, with the label `idea`, and lists them in a comment on the pull request.
5. Add `ready-for-spec` to the first one you want. Nothing starts before that.

Your Claude plan pays for the session. The workflow uses no AI.

## The format

You can also write a plan by hand. The file is `docs/plans/<name>.md`, with lower-case
letters, digits and hyphens in its name.

```markdown
# Online shop

Who it is for, and what it should do in the end.

## 1. Show the products
**Existing issue:**
**Priority:** high
**Order:** 1
**Needs first:**

### What's needed

A page that lists every product with its picture and price.

### Known constraints

Prices are in one currency.

## 2. Sign in with email
**Existing issue:** #12, because it asks for the same sign-in page
**Priority:** high
**Order:** 2
**Needs first:**

## 3. Order history
**Existing issue:**
**Priority:** normal
**Order:** 3
**Needs first:** 1, 2, #15

### What's needed

A page that shows a signed-in person what they ordered.

### Known constraints

None.
```

- **Needs first:** `1` is item 1 of this plan, `#15` is an issue that already exists.
- **Priority:** `high`, `normal` or `low`. **Order:** a number, lower goes first.
- **Existing issue:** if one already covers the item, its number and why. That issue is
  never changed, and the other parts of the item are optional.

## After the merge

- The issue counts, not the plan. Later changes to an item don't change its issue, and
  removing an item doesn't close it.
- Keep the number of an item when you change a plan: its issue is found by it. New
  items get a new number.
- If an issue with the same title exists by then, it is used, and the comment says so.
- If the run failed, there is a `plan-issues` issue. Start the workflow **Issues from
  a plan** again by hand: it creates only what is missing.
- **In a public repo everybody can read plans and issues.** Leave out budgets, personal
  data, secrets and security problems.
