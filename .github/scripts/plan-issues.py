#!/usr/bin/env python3
"""Turn an accepted plan (docs/plans/<name>.md) into ordered roadmap issues. No AI.

  python3 .github/scripts/plan-issues.py check  [FILE...] [--base COMMIT]
  python3 .github/scripts/plan-issues.py create [FILE...] [--base COMMIT]

With --base, the plans changed since that commit are used; without a file or a
known commit, every plan. `create` runs in plan-issues.yml after a person merged the
plan. It needs GITHUB_REPOSITORY and GH_TOKEN; `check` uses them if they are there.
Guide: docs/plans/README.md. Standard library only.

The text of a plan is untrusted: it can't notify anyone, write a roadmap line or a
hidden mark, or start a workflow command.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path

PLANS = "docs/plans"
BOT = "github-actions[bot]"
MIN, MAX = 2, 20
LINES = ("Existing issue", "Priority", "Order", "Needs first")
PARTS = ("What's needed", "Known constraints")
JOINER = "\u2060"  # invisible: stops @mentions and look-alike lines


class Problem(Exception):
    """Something a person has to look at."""


def say(kind: str, title: str, text: str) -> None:
    text = text.replace("%", "%25").replace("\r", " ").replace("\n", "%0A")
    print(f"::{kind} title={title}::{text}")


# ---- reading a plan ----------------------------------------------------------

def parse(text: str) -> tuple[list[dict], list[str]]:
    """The items of a plan, and the headings that are none."""
    items, odd, now, part = [], [], None, None
    for line in text.replace("\r\n", "\n").split("\n"):
        if line.startswith("## "):
            now = part = None
            if m := re.fullmatch(r"## (\d{1,4})\. +(\S.*?) *", line):
                now = {"n": int(m[1]), "title": m[2], "lines": {}, "parts": {}}
                items.append(now)
            else:
                odd.append(line[3:].strip())
        elif now is None:
            continue
        elif (m := re.fullmatch(r"### (.+?) *", line)) and m[1].replace("\u2019", "'") in PARTS:
            part = m[1].replace("\u2019", "'")
            now["parts"].setdefault(part, "")
        elif part:
            now["parts"][part] += line + "\n"
        elif m := re.fullmatch(r"\*\*(.+?):\*\*(.*)", line):
            now["lines"][m[1]] = m[2].strip()
    return items, odd


def same(title: str) -> str:
    return " ".join(title.split()).casefold()


def needs(item: dict) -> list[str]:
    return [w for w in re.split(r"[,\s]+", item["lines"].get("Needs first", "")) if w]


def linked(item: dict) -> int | None:
    m = re.match(r"#(\d+)\b", item["lines"].get("Existing issue", ""))
    return int(m[1]) if m else None


def in_order(items: list[dict]) -> tuple[list[dict], list[dict]]:
    """Items so that what is needed comes first, and those in or behind a circle."""
    left, done, out = sorted(items, key=lambda i: (int(i["lines"].get("Order") or 0) if (i["lines"].get("Order") or "").isdecimal() else 0, i["n"])), set(), []
    while ready := next((i for i in left if all(int(w) in done for w in needs(i) if w.isdecimal())), None):
        left.remove(ready)
        done.add(ready["n"])
        out.append(ready)
    return out, left


def check_plan(name: str, text: str, issues: list[dict] | None, old: str | None = None) -> list[str]:
    """What is wrong with a plan. `issues` is None when GitHub can't be asked."""
    items, odd = parse(text)
    bad = [f'"## {o}" is no item. Write "## 1. Title", or use another kind of heading.' for o in odd]
    if not re.fullmatch(r"[a-z0-9][a-z0-9-]{0,60}", name):
        bad.append("the file name may only have lower-case letters, digits and hyphens.")
    if not MIN <= len(items) <= MAX:
        hint = " For one issue, open a Feature request." if len(items) < MIN else " Split it into several plans."
        bad.append(f"a plan has {MIN} to {MAX} items, this one has {len(items)}.{hint}")
    numbers, titles, links = set(), {}, {}
    real = None if issues is None else {i["number"] for i in issues}

    def exists(who: str, n: int) -> None:
        if real is not None and n not in real:
            bad.append(f"{who}: there is no issue #{n} in this repo.")

    for i in items:
        if i["n"] in numbers:
            bad.append(f"item {i['n']}: this number is there twice.")
        numbers.add(i["n"])
    for i in items:
        who, lines = f"item {i['n']}", i["lines"]
        if len(i["title"]) > 200:
            bad.append(f"{who}: the title is longer than 200 characters.")
        if same(i["title"]) in titles:
            bad.append(f"{who}: it has the same title as item {titles[same(i['title'])]}.")
        titles.setdefault(same(i["title"]), i["n"])
        bad += [f'{who}: the line "**{x}:**" is missing.' for x in LINES if x not in lines]
        for w in needs(i):
            if re.fullmatch(r"#\d+", w):
                exists(who, int(w[1:]))
            elif not w.isdecimal() or int(w) not in numbers:
                bad.append(f'{who}: "{w}" in Needs first is no item of this plan. Write item numbers, such as 1, or issues, such as #12.')
        if lines.get("Existing issue"):
            n = linked(i)
            if n is None or not re.search(r"\w", re.sub(r"^#\d+", "", lines["Existing issue"])):
                bad.append(f'{who}: write Existing issue as "#12, because ...".')
            else:
                exists(who, n)
                if n in links:
                    bad.append(f"{who}: item {links[n]} already points to #{n}.")
                links.setdefault(n, i["n"])
            continue  # nothing is created, so the rest is optional
        if "Priority" in lines and lines["Priority"] not in ("high", "normal", "low"):
            bad.append(f'{who}: Priority must be high, normal or low, not "{lines["Priority"]}".')
        if "Order" in lines and not re.fullmatch(r"[0-9]{1,6}", lines["Order"]):
            bad.append(f'{who}: Order must be a number, not "{lines["Order"]}".')
        bad += [f'{who}: the part "### {p}" is missing or empty.' for p in PARTS if not i["parts"].get(p, "").strip()]
    # Unknown references are reported above. Only real circles are left here.
    known = [dict(i, lines=dict(i["lines"], **{"Needs first": " ".join(w for w in needs(i) if w.isdecimal() and int(w) in numbers)})) for i in items]
    if circle := in_order(known)[1]:
        bad.append("these items wait for each other in a circle: " + ", ".join(f"item {i['n']}" for i in circle) + ".")
    if old is not None:
        before = {same(i["title"]): i["n"] for i in parse(old)[0]}
        bad += [f"item {i['n']}: it was item {before[same(i['title'])]} before. An item must keep its number, because its issue is found by it."
                for i in items if before.get(same(i["title"]), i["n"]) != i["n"]]
    return bad


# ---- GitHub ------------------------------------------------------------------

def gh(method: str, path: str, data: dict | None = None):
    cmd = ["gh", "api", "-X", method, path] + (["--input", "-"] if data is not None else [])
    r = subprocess.run(cmd, input=json.dumps(data) if data is not None else None, capture_output=True, text=True)
    if r.returncode:
        raise Problem(f"GitHub refused {method} {path}: {r.stderr.strip()[:300]}")
    return json.loads(r.stdout or "null")


def pages(api, path: str) -> list[dict]:
    out, page = [], 1
    while True:
        got = api("GET", f"{path}{'&' if '?' in path else '?'}per_page=100&page={page}")
        out += got
        if len(got) < 100:
            return out
        page += 1


def all_issues(api, repo: str) -> list[dict]:
    """Every issue, open or closed. Read as a list, because the search lags behind."""
    return [i for i in pages(api, f"repos/{repo}/issues?state=all") if "pull_request" not in i]


# ---- creating the issues -----------------------------------------------------

def mark(plan: str, n: int) -> str:
    return f"<!-- plan-item: {plan}/{n} -->"


def harmless(text: str) -> str:
    text = re.sub(r"@(?=\w)", "@" + JOINER, text)
    text = text.replace("<!--", f"<!{JOINER}--")
    # A line that roadmap.sh would read as its own, see line() there.
    return re.sub(r"(?im)^([\s>*_-]*(?:needs first|order|question for you)[\s*_]*):", rf"\1{JOINER}:", text)


def body(plan: str, item: dict, numbers: dict[int, int]) -> str:
    refs = [w if w.startswith("#") else f"#{numbers[int(w)]}" for w in needs(item)]
    parts = "\n\n".join(f"## {p}\n\n{harmless(item['parts'][p]).strip()}" for p in PARTS)
    return (f"{parts}\n\n## Roadmap\n\nItem {item['n']} of the plan `{PLANS}/{plan}.md`.\n\n"
            f"**Needs first:** {', '.join(dict.fromkeys(refs))}\n**Order:** {int(item['lines']['Order'])}\n**Question for you:**\n\n{mark(plan, item['n'])}")


def create_plan(name: str, text: str, api, repo: str, commit: str) -> None:
    issues = all_issues(api, repo)
    if bad := check_plan(name, text, issues):
        raise Problem(f"{name}: " + "\n".join(bad))
    # Only a mark at the end of an issue that this workflow opened counts.
    marked = {i["body"].rstrip().rsplit("\n", 1)[-1]: i for i in reversed(issues) if i["user"]["login"] == BOT and i.get("body")}
    by_number = {i["number"]: i for i in issues}
    titled: dict[str, dict] = {}
    for i in sorted(issues, key=lambda i: (i["state"] != "open", i["number"])):
        titled.setdefault(same(i["title"]), i)
    numbers, rows = {}, {}
    for item in in_order(parse(text)[0])[0]:
        n, title = item["n"], harmless(item["title"])
        if linked(item):
            issue, how = by_number[linked(item)], "Already there: " + re.sub(r"^#\d+[\s,:.]*", "", item["lines"]["Existing issue"])
        elif issue := marked.get(mark(name, n)):
            how = "Created from this plan"
        elif issue := titled.get(same(item["title"])) or titled.get(same(title)):
            how = "Used an issue with the same title, nothing was changed in it"
        else:
            issue = api("POST", f"repos/{repo}/issues", {"title": title, "body": body(name, item, numbers), "labels": ["idea", f"priority: {item['lines']['Priority']}"]})
            how = "Created from this plan"
        numbers[n] = issue["number"]
        if issue["state"] != "open":
            how += ". It is closed"
        rows[n] = f"| {n} | {harmless(title).replace('|', chr(92) + '|')} | #{issue['number']} | {harmless(how).replace('|', chr(92) + '|')} |"
        print(f"item {n}: #{issue['number']}")
    note = f"<!-- plan-issues: {name} -->"
    table = "\n".join(rows[n] for n in sorted(rows))
    comment = (f"{note}\n**The issues of this plan**\n\n| Item | Title | Issue | How |\n|---|---|---|---|\n{table}\n\n"
               "Each new issue is an `idea`, so nothing starts. Add `ready-for-spec` to the first one you want. "
               "From now on the issue counts, not the plan.")
    pulls = [p for p in api("GET", f"repos/{repo}/commits/{commit}/pulls") if p.get("merged_at")]
    if not pulls:
        say("notice", "Plan", f"{name}: no pull request was found for this plan, so the list is only in this log.")
        return
    thread = f"repos/{repo}/issues/{pulls[0]['number']}/comments"
    old = next((c for c in pages(api, thread) if c["user"]["login"] == BOT and c["body"].startswith(note)), None)
    if old is None:
        api("POST", thread, {"body": comment})
    elif old["body"] != comment:
        api("PATCH", f"repos/{repo}/issues/comments/{old['id']}", {"body": comment})


# ---- the command line --------------------------------------------------------

def git(*args: str) -> str | None:
    r = subprocess.run(["git", *args], capture_output=True, text=True)
    return r.stdout if r.returncode == 0 else None


def main() -> int:
    p = argparse.ArgumentParser(description="Turn an accepted plan into roadmap issues.")
    p.add_argument("command", choices=("check", "create"))
    p.add_argument("files", nargs="*")
    p.add_argument("--base", default="")
    args = p.parse_args()
    os.chdir((git("rev-parse", "--show-toplevel") or ".").strip())
    base = args.base if args.base and git("cat-file", "-e", f"{args.base}^{{commit}}") is not None else ""
    if args.files:
        files = args.files
    elif base:
        # Not hidden by quoting: a file name with other characters must fail too.
        files = (git("-c", "core.quotePath=false", "diff", "--name-only", "--no-renames", "--diff-filter=d", base, "HEAD", "--", PLANS) or "").splitlines()
    else:
        files = [str(f) for f in sorted(Path(PLANS).glob("*.md"))]
    files = [f for f in files if f != f"{PLANS}/README.md"]
    if not files:
        print("No plan was changed.")
        return 0
    repo = os.environ.get("GITHUB_REPOSITORY", "") if os.environ.get("GH_TOKEN") else ""
    failed = False
    try:
        if args.command == "create" and not repo:
            raise Problem("GITHUB_REPOSITORY and GH_TOKEN are needed to create issues.")
        issues = all_issues(gh, repo) if repo and args.command == "check" else None
    except Problem as e:
        say("error", "Plan", str(e))
        return 1
    for f in files:
        path = Path(f)
        try:
            if path.parent.as_posix() != PLANS or path.suffix != ".md" or not path.is_file():
                raise Problem(f"{f} is no plan. Plans are {PLANS}/<name>.md.")
            text = path.read_text(encoding="utf-8")
            if args.command == "create":
                commit = (git("log", "-1", "--format=%H", "--", f) or "").strip()
                create_plan(path.stem, text, gh, repo, commit)
            elif bad := check_plan(path.stem, text, issues, git("show", f"{base}:{f}") if base else None):
                raise Problem(f"{f}: " + "\n".join(bad))
            print(f"{f}: ok" + ("" if repo else " (issue numbers were not checked)"))
        except (Problem, UnicodeDecodeError) as e:
            say("error", "Plan", str(e))
            failed = True
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
