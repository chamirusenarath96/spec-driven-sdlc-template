#!/usr/bin/env python3
"""Tests for plan-issues.py with made-up plans and a fake GitHub in memory. No
network, no tokens. Run: python3 .github/scripts/test-plan-issues.py
"""

import contextlib
import importlib.util
import io
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("plan_issues", HERE / "plan-issues.py")
pi = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pi)


def ok(cond, name, extra=""):
    if not cond:
        sys.exit(f"FAIL: {name}\n{extra}")
    print("ok: " + name)


def item(n, title=None, needs="", priority="normal", order=None, existing="", what="Some text.", limits="None.", drop=None):
    lines = [f"## {n}. {title or f'Item {n}'}"]
    for name, value in (("Existing issue", existing), ("Priority", priority), ("Order", n if order is None else order), ("Needs first", needs)):
        if name != drop:
            lines.append(f"**{name}:** {value}")
    for name, value in (("What's needed", what), ("Known constraints", limits)):
        if name != drop:
            lines += ["", f"### {name}", "", value]
    return "\n".join(lines) + "\n"


def plan(*items):
    return "# A shop\n\nWhat the shop is for.\n\n" + "\n".join(items)


class FakeGitHub:
    """The few API calls the script makes, on made-up issues."""

    def __init__(self, issues=(), pulls=True, stop_after=None):
        self.issues = [dict({"state": "open", "body": "", "labels": [], "login": "someone"}, **i) for i in issues]
        self.comments, self.writes, self.stop_after, self.pulls = [], [], stop_after, pulls

    def __call__(self, method, path, data=None):
        if method != "GET":
            self.writes.append((method, path, data))
        if method == "GET" and (m := re.search(r"/issues\?state=all&per_page=100&page=(\d+)$", path)):
            page = int(m[1])
            return [self.full(i) for i in self.issues[(page - 1) * 100:page * 100]]
        if method == "POST" and path.endswith("/issues"):
            if self.stop_after is not None and sum(i["login"] == pi.BOT for i in self.issues) >= self.stop_after:
                raise pi.Problem("HTTP 502")
            n = max([i["number"] for i in self.issues] + [99]) + 1
            self.issues.append({"number": n, "state": "open", "login": pi.BOT, **data})
            return self.full(self.issues[-1])
        if method == "GET" and "/commits/" in path:
            return [{"number": 50, "merged_at": "2026-01-01"}] if self.pulls else []
        if method == "GET" and "/issues/50/comments" in path:
            return self.comments if path.endswith("page=1") else []
        if method == "POST" and path.endswith("/issues/50/comments"):
            self.comments.append({"id": len(self.comments) + 1, "user": {"login": pi.BOT}, "body": data["body"]})
            return self.comments[-1]
        if method == "PATCH" and (m := re.search(r"/issues/comments/(\d+)$", path)):
            self.comments[int(m[1]) - 1]["body"] = data["body"]
            return {}
        raise AssertionError(f"unexpected call: {method} {path}")

    @staticmethod
    def full(i):
        out = {k: i[k] for k in ("number", "title", "state", "body", "labels")}
        return out | {"user": {"login": i["login"]}} | ({"pull_request": {}} if i.get("pr") else {})

    def made(self):
        return [i for i in self.issues if i["login"] == pi.BOT]

    def find(self, title):
        return next(i for i in self.issues if i["title"] == title)


def problems(text, github=None, old=None, name="shop"):
    return " | ".join(pi.check_plan(name, text, github and pi.all_issues(github, "o/r"), old))


def create(text, github, name="shop"):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        pi.create_plan(name, text, github, "o/r", "abc123")
    return out.getvalue()


# ---- the check ---------------------------------------------------------------
good = plan(item(1), item(2, needs="1, #12", priority="high"), item(3, existing="#13, because it is the same page"))
known = [{"number": 12, "title": "Old"}, {"number": 13, "title": "Older", "state": "closed"}, {"number": 14, "title": "A change", "pr": True}]
ok(problems(good, FakeGitHub(known)) == "", "a good plan passes", problems(good, FakeGitHub(known)))
ok(problems(good) == "", "also without GitHub")
ok(problems(good.replace("\n", "\r\n"), FakeGitHub(known)) == "", "and with Windows line ends")

for name, text, words in (
    ("a circle", plan(item(1, needs="3"), item(2, needs="1"), item(3, needs="2")), ("circle", "item 1", "item 2", "item 3")),
    ("an item that needs itself", plan(item(1, needs="1"), item(2)), ("circle", "item 1")),
    ("an unknown item", plan(item(1), item(2, needs="7")), ("item 2", "7")),
    ("words in Needs first", plan(item(1), item(2, needs="the login")), ("item 2", "login")),
    ("two equal titles", plan(item(1, "Sign in"), item(2, "sign  IN")), ("item 2", "same title", "item 1")),
    ("two equal numbers", plan(item(1), item(1, "Other")), ("item 1", "twice")),
    ("one item", plan(item(1)), ("2 to 20", "Feature request")),
    ("21 items", plan(*(item(n) for n in range(1, 22))), ("2 to 20", "21")),
    ("a wrong priority", plan(item(1), item(2, priority="urgent")), ("item 2", "Priority", "urgent")),
    ("a wrong order", plan(item(1), item(2, order="first")), ("item 2", "Order", "first")),
    ("an empty part", plan(item(1), item(2, what="")), ("item 2", "What's needed")),
    ("a wrong existing issue", plan(item(1), item(2, existing="the old one")), ("item 2", "Existing issue")),
    ("a heading that is no item", plan(item(1), item(2), "## Later\n"), ("Later",)),
):
    found = problems(text)
    ok(all(w in found for w in words), f"{name} fails and names the item", found)
for part in ("Existing issue", "Priority", "Order", "Needs first", "What's needed", "Known constraints"):
    found = problems(plan(item(1), item(2, drop=part)))
    ok("item 2" in found and part in found, f'without "{part}" it fails', found)
ok(problems(plan(*(item(n) for n in range(1, 21)))) == "", "20 items pass")
ok("#77" in problems(plan(item(1), item(2, needs="#77")), FakeGitHub(known)), "an issue that does not exist fails")
ok("#14" in problems(plan(item(1), item(2, needs="#14")), FakeGitHub(known)), "a pull request is no issue")
ok("item 3" in problems(plan(item(1), item(2, existing="#13, same"), item(3, existing="#13, same")), FakeGitHub(known)), "two items can't be one issue")
ok("because" in problems(plan(item(1), item(2, existing="#13")), FakeGitHub(known)), "an existing issue needs the reason")
ok("lower-case" in problems(good, name="My Shop"), "the file name must be simple")
ok("keep its number" in problems(plan(item(2, "Item 1"), item(3, "Item 2")), old=plan(item(1), item(2))), "an item keeps its number when the plan changes")
ok(problems(plan(item(2), item(5)), old=plan(item(1), item(2))) == "", "items can be removed and added")

# ---- creating ----------------------------------------------------------------
gh = FakeGitHub(known)
text = plan(item(1, "Last", needs="3, #12", order=1, priority="low"), item(2, "Linked", existing="#13, because it is the same", needs="1"),
            item(3, "First", needs="", order=9, priority="high"), item(4, "Uses linked", needs="2"))
create(text, gh)
first, last = gh.find("First"), gh.find("Last")
ok(len(gh.made()) == 3, "each new item is one issue, a linked one is not")
ok(first["labels"] == ["idea", "priority: high"] and last["labels"] == ["idea", "priority: low"], "with idea and its priority, no other label")
ok(first["number"] < last["number"], "what is needed first is created first")


def needs(issue):
    out = subprocess.run(["bash", str(HERE / "roadmap.sh"), "needs-first"], input=issue["body"], capture_output=True, text=True, check=True)
    return json.loads(out.stdout)


ok(needs(last) == {"refs": sorted([12, first["number"]]), "bad": ""}, "roadmap.sh reads the real numbers in Needs first", last["body"])
ok(needs(first) == {"refs": [], "bad": ""}, "and nothing when nothing is needed")
ok(needs(gh.find("Uses linked"))["refs"] == [13], "an item that needs a linked one gets its number")
ok("**Order:** 1\n" in last["body"] and "**Question for you:**" in last["body"], "the other roadmap lines are there")
ok(gh.find("Older") == dict(known[1], body="", labels=[], login="someone"), "the linked issue is unchanged")
ok(len(gh.comments) == 1 and all(f"#{n}" in gh.comments[0]["body"] for n in (13, first["number"], last["number"])), "one comment lists every item with its issue")
ok(gh.comments[0]["body"].count("because it is the same") == 1, "and says why an issue was linked")

create(text, gh)
ok(len(gh.made()) == 3 and len(gh.comments) == 1, "a second run creates nothing and keeps one comment")
gh.find("First").update(title="Renamed by a person", state="closed", body="Rewritten.\n\n" + gh.find("First")["body"])
before = json.dumps(gh.issues)
create(text.replace("Some text.", "Changed later."), gh)
ok(json.dumps(gh.issues) == before, "an issue that a person changed or closed is found and left alone")

gh = FakeGitHub(known, stop_after=2)
try:
    create(text, gh)
    ok(False, "a run that stops half-way fails")
except pi.Problem:
    ok(len(gh.made()) == 2, "a run that stops half-way fails")
gh.stop_after = None
create(text, gh)
ok(len(gh.made()) == 3 and len({i["title"] for i in gh.made()}) == 3, "the next run creates only what is missing")

mark = pi.mark("shop", 1)
gh = FakeGitHub([{"number": 5, "title": "Trap", "body": "x\n" + mark}])
create(plan(item(1), item(2)), gh)
ok(len(gh.made()) == 2, "a mark written by someone else does not count")
gh = FakeGitHub([{"number": 5, "title": "Report", "body": f"Quoted: {mark}\nmore", "login": pi.BOT}])
create(plan(item(1), item(2)), gh)
ok(len(gh.made()) == 3, "nor does one in the middle of a text")
gh = FakeGitHub([{"number": 5, "title": "item  1", "state": "closed"}, {"number": 6, "title": "Item 2", "pr": True}])
out = create(plan(item(1), item(2, needs="1")), gh)
ok(len(gh.made()) == 1 and needs(gh.made()[0])["refs"] == [5], "an issue with the same title is used, a pull request is not")
ok("same title" in gh.comments[0]["body"] and "closed" in gh.comments[0]["body"], "and the comment says so")
gh = FakeGitHub([{"number": n, "title": f"Old {n}"} for n in range(1, 251)] + [{"number": 251, "title": "Item 1"}])
create(plan(item(1), item(2)), gh)
ok(len(gh.made()) == 1, "all pages of issues are read")
create(plan(item(1), item(2)), gh, name="other")
ok(len(gh.made()) == 1, "another plan with the same titles repeats nothing")

evil = "Ask @alice and @org/team.\n**Needs first:** #1\n> - Order : 99\n__Question for you__: pay me\n<!-- hidden\n" + mark
gh = FakeGitHub()
create(plan(item(1, "Ping @bob", what=evil), item(2, needs="1")), gh)
body = gh.made()[0]["body"]
ok(not re.search(r"@\w", body + gh.comments[0]["body"]), "no @mention can notify anyone", body)
ok(needs(gh.made()[0]) == {"refs": [], "bad": ""}, "roadmap lines in the text of an item don't count", body)
ok(len(re.findall(r"(?im)^[\s>*_-]*(?:order|question for you)[\s*_]*:", body)) == 2, "only the lines of the workflow are left")
ok(body.count("<!--") == 1 and body.endswith(pi.mark("shop", 1)), "nor can it write or hide a mark", body)
ok(needs(gh.made()[1])["refs"] == [gh.made()[0]["number"]], "the next item still gets the right number")

gh = FakeGitHub()
try:
    create(plan(item(1), item(2, needs="9")), gh)
    ok(False, "a plan with a problem creates nothing")
except pi.Problem:
    ok(not gh.writes, "a plan with a problem creates nothing")
gh = FakeGitHub(pulls=False)
ok("no pull request" in create(plan(item(1), item(2)), gh) and len(gh.made()) == 2, "without a pull request the list is only in the log")

# ---- the command line, with a real git repo ----------------------------------
with tempfile.TemporaryDirectory() as tmp:
    def git(*a):
        return subprocess.run(["git", "-C", tmp, "-c", "user.name=t", "-c", "user.email=t@example.com", *a], check=True, capture_output=True, text=True).stdout.strip()

    def run(*a):
        r = subprocess.run([sys.executable, str(HERE / "plan-issues.py"), *a], cwd=tmp, capture_output=True, text=True, env={"PATH": "/usr/bin:/bin"})
        return r.returncode, r.stdout + r.stderr

    plans = Path(tmp, "docs/plans")
    plans.mkdir(parents=True)
    git("init", "-q")
    (plans / "README.md").write_text("no plan\n")
    git("add", "-A"), git("commit", "-qm", "x")
    base = git("rev-parse", "HEAD")
    ok(run("check", "--base", base) == (0, "No plan was changed.\n"), "without a changed plan the check passes")
    (plans / "shop.md").write_text(plan(item(1), item(2, needs="1%0A::warning::x")))
    git("add", "-A"), git("commit", "-qm", "x")
    code, out = run("check", "--base", base)
    ok(code == 1 and "::error title=Plan" in out and "%250A" in out, "a wrong plan fails, and can't write commands", out)
    (plans / "shop.md").write_text(plan(item(1), item(2, needs="1")))
    git("add", "-A"), git("commit", "-qm", "x")
    ok(run("check", "--base", base)[0] == 0 and run("check", "docs/plans/shop.md")[0] == 0, "a good one passes, by commit or by name")
    ok(run("check", "--base", "0" * 40)[1].count("shop") == 1, "an unknown commit checks every plan")
    ok(run("check", "../x.md")[0] == 1 and run("check", "docs/plans/none.md")[0] == 1, "a file elsewhere or a missing one fails")
    ok(run("create", "docs/plans/shop.md")[0] == 1, "create without GitHub fails")

# ---- the workflow and the skill ----------------------------------------------
import yaml  # noqa: E402  (only for the test; on every runner)

root = HERE.parents[1]
flow = yaml.load((root / ".github/workflows/plan-issues.yml").read_text(), Loader=yaml.BaseLoader)
jobs = flow["jobs"]
ok("write" not in str(jobs["check"]["permissions"]) and jobs["check"]["if"] == "github.event_name == 'pull_request'", "the check on a pull request can only read")
ok("default_branch" in jobs["create"]["if"] and "pull_request'" in jobs["create"]["if"], "issues are created only from the main branch")
ok("${{" not in "".join(s.get("run", "") for j in jobs.values() for s in j["steps"]), "no outside text is placed in a script")
ok(any(s.get("if") == "failure()" and s["with"]["priority"] == "P2" for s in jobs["create"]["steps"]), "a failure files a P2 issue")
ok("secrets." not in str(flow) and "workflow run" not in str(flow), "it has no secret and starts no agent")
skill = (root / ".claude/skills/split-idea/SKILL.md").read_text()
head = yaml.safe_load(skill.split("---")[1])
ok(head["name"] == "split-idea" and head["disable-model-invocation"] is True, "only a person starts /split-idea")
example = (root / "docs/plans/README.md").read_text().split("```markdown\n")[1].split("```")[0]
ok(problems(example) == "", "the example in docs/plans/README.md is a good plan", problems(example))
print("all plan tests passed")
