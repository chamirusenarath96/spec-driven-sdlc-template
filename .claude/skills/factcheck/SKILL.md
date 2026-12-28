---
name: factcheck
description: Lists every claim in a text that can be checked - commands, paths, numbers, names, versions, limits, prices, quotes - and checks each against the code or its source. Use before publishing documentation, release notes or any text with facts in it.
---

# Factcheck: every claim, checked

Idea from Paul Breit's post "Claude skills for writing"; written here for
documentation.

## 1. List the claims

Go through the text and write down each statement that could be false:

- commands and their flags, file paths, script names, labels, field names
- numbers: limits, counts, times, sizes, prices, percentages
- names and versions of tools, models, plans and services
- what a piece of code does ("the routine stops when...")
- quotes and anything said to come from a source

## 2. Check each

| Kind | Check it against |
|---|---|
| Path, script, command | The repository: does the file exist, does the command run, does `--help` show that flag? |
| What code does | The code itself, not a comment or another document |
| A number of ours | Where it is set (a config, a constant, a measured run) |
| A product's limit or price | The vendor's own page. Note the date you read it |
| A quote | The source, word for word |

## 3. Mark and fix

Give each claim one mark: **confirmed**, **wrong** (fix it), **not found** (remove
it or say it is unverified) or **needs the author** (only they can know, such as a
plan they intend). Never leave a wrong claim in because it reads well.

Report the list to the person when you work in a chat; in a pull request, put the
claims that are not confirmed in its body.
