"""The GitHub Project is the roadmap: one item per idea, its Status field is its stage.

Every agent and person reads and moves items through this script, so the rules of
the board live in one place. It calls `gh`, which needs a token with the `project`
scope (`gh auth refresh -s project`). Guide: docs/PROJECT.md.

  python3 scripts/board.py setup --owner LOGIN [--title T]  create the board once
  python3 scripts/board.py check                 is the board set up as expected?
  python3 scripts/board.py items                 every item, as JSON
  python3 scripts/board.py pick STATUS           the next item an agent may take
  python3 scripts/board.py find NUMBER           the item of issue or PR #NUMBER
  python3 scripts/board.py set ITEM FIELD VALUE  set a field ("" clears it)
  python3 scripts/board.py to-issue ITEM         turn a draft item into an issue
  python3 scripts/board.py add URL               put an issue or PR on the board

`--from FILE` reads items from a file instead of GitHub (tests, dry runs).
The board's owner and number are in .claude/project.json, or in the environment
variables PROJECT_OWNER and PROJECT_NUMBER.
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONFIG = ROOT / ".claude" / "project.json"

# The stages, in order. Only a person moves an item to "Ready for spec", merges a
# spec (which moves it on) and merges a build. Agents move it everywhere else.
STATUSES = [
    ("Idea", "GRAY", "Written down, not decided. Agents leave it alone."),
    ("Ready for spec", "BLUE", "A person decided: write the spec."),
    ("Writing spec", "BLUE", "The Research Agent is writing the spec."),
    ("Spec in review", "YELLOW", "The spec pull request waits for a person."),
    ("Designing", "PURPLE", "The UX Agent designs the screens."),
    ("Ready to build", "GREEN", "Spec approved, design merged if it needs one."),
    ("Building", "GREEN", "The Dev Agent is building it."),
    ("In review", "YELLOW", "The build pull request waits for a person."),
    ("Live", "GREEN", "Merged. Done."),
    ("Dropped", "RED", "Not doing it."),
]
FIELDS = [
    # name, type, options
    ("Type", "SINGLE_SELECT", ["Feature", "Bug"]),
    ("Priority", "SINGLE_SELECT", ["High", "Normal", "Low"]),
    ("Who", "SINGLE_SELECT", ["Agents", "A person"]),
    ("Needs design", "SINGLE_SELECT", ["No", "Show me designs first"]),
    ("Research first", "SINGLE_SELECT", ["No", "Yes"]),
    ("Security", "SINGLE_SELECT", ["No", "Yes"]),
    ("Waiting", "SINGLE_SELECT", ["Waiting for you"]),
    ("Stream", "TEXT", None),
    ("Needs first", "TEXT", None),
    ("Spec", "TEXT", None),
]
LABELS = [
    ("spec", "0e8a16", "A spec pull request: merging it approves the spec"),
    ("ux", "5319e7", "A design pull request from the UX Agent"),
    ("agent-generated", "1d76db", "A build pull request from the Dev Agent"),
    ("needs-fix", "d93f0b", "Starts the Fix Agent on this pull request"),
    ("bug", "d73a4a", "Something is broken: a one-page spec and a test that proves the fix"),
    ("design-system", "c5def5", "The design guideline: DESIGN.md"),
    ("security", "b60205", "The weekly security report"),
]
PRIORITY = {"high": 0, "normal": 1, "": 1, "low": 2}


def norm(key: str) -> str:
    return re.sub(r"[\s_-]", "", key.lower())


def normalize(raw: dict) -> dict:
    """One item of `gh project item-list --format json`, with the fields we use."""
    f = {norm(k): v for k, v in raw.items()}
    content = raw.get("content") or {}
    text = lambda k: (f.get(k) if isinstance(f.get(k), str) else "") or ""
    return {
        "id": raw.get("id", ""),
        "title": raw.get("title") or content.get("title", ""),
        "status": text("status"),
        "kind": content.get("type", ""),  # DraftIssue, Issue or PullRequest
        "number": content.get("number"),
        "url": content.get("url", ""),
        "body": content.get("body", ""),
        "type": text("type") or "Feature",
        "priority": text("priority") or "Normal",
        "who": text("who") or "Agents",
        "needs_design": text("needsdesign") == "Show me designs first",
        "research_first": text("researchfirst") == "Yes",
        "security": text("security") == "Yes",
        "waiting": bool(text("waiting")),
        "stream": text("stream").strip().lower(),
        "needs_first": [int(n) for n in re.findall(r"#(\d+)", text("needsfirst"))],
        "spec": text("spec"),
    }


# Which status keeps a stream busy, for each status an agent picks from: one
# spec at a time per stream, one build at a time per stream.
BUSY = {"Ready for spec": "Writing spec", "Ready to build": "Building"}


def blockers(item: dict, items: list[dict]) -> list[str]:
    """Why an agent may not take this item now. Empty: it may."""
    why = []
    if item["who"] == "A person":
        why.append("it is for a person")
    if item["waiting"]:
        why.append("it waits for your answer")
    live = {i["number"] for i in items if i["number"] and i["status"] == "Live"}
    for n in item["needs_first"]:
        if n not in live:
            why.append(f"#{n} is not live yet")
    busy = BUSY.get(item["status"])
    if busy and item["stream"]:
        for other in items:
            if other is not item and other["stream"] == item["stream"] and other["status"] == busy:
                why.append(f"stream {item['stream']} is busy with: {other['title']}")
    return why


def pick(status: str, items: list[dict]) -> dict | None:
    ready = [(i, n) for n, i in enumerate(items) if i["status"] == status and not blockers(i, items)]
    if not ready:
        return None
    ready.sort(key=lambda p: (PRIORITY.get(p[0]["priority"].lower(), 1), p[1]))
    return ready[0][0]


# ---- GitHub -----------------------------------------------------------------

def run(args: list[str], stdin: str | None = None) -> str:
    out = subprocess.run(args, input=stdin, capture_output=True, text=True)
    if out.returncode != 0:
        sys.exit(f"{' '.join(args[:3])}: {out.stderr.strip() or 'failed'}")
    return out.stdout


def config() -> tuple[str, str]:
    owner, number = os.environ.get("PROJECT_OWNER", ""), os.environ.get("PROJECT_NUMBER", "")
    if not (owner and number) and CONFIG.exists():
        c = json.loads(CONFIG.read_text(encoding="utf-8"))
        owner, number = owner or c.get("owner", ""), number or str(c.get("number", ""))
    if not owner or not number or owner == "OWNER":
        sys.exit("No board yet. Run: python3 scripts/board.py setup --owner YOUR_LOGIN")
    return owner, number


def load(src: str | None) -> list[dict]:
    if src:
        data = json.loads(Path(src).read_text(encoding="utf-8"))
    else:
        owner, number = config()
        data = json.loads(run(["gh", "project", "item-list", number, "--owner", owner,
                               "--format", "json", "--limit", "1000"]))
    return [normalize(i) for i in data.get("items", [])]


def project_id() -> str:
    owner, number = config()
    return json.loads(run(["gh", "project", "view", number, "--owner", owner, "--format", "json"]))["id"]


def fields() -> list[dict]:
    owner, number = config()
    return json.loads(run(["gh", "project", "field-list", number, "--owner", owner,
                           "--format", "json", "--limit", "100"]))["fields"]


def set_field(item: str, name: str, value: str) -> str:
    field = next((f for f in fields() if norm(f["name"]) == norm(name)), None)
    if not field:
        sys.exit(f"The board has no field {name!r}. Run: python3 scripts/board.py check")
    args = ["gh", "project", "item-edit", "--id", item, "--project-id", project_id(), "--field-id", field["id"]]
    if value == "":
        run(args + ["--clear"])
    elif field.get("options"):
        option = next((o for o in field["options"] if o["name"].lower() == value.lower()), None)
        if not option:
            names = ", ".join(o["name"] for o in field["options"])
            sys.exit(f"{name} has no option {value!r}. Options: {names}")
        run(args + ["--single-select-option-id", option["id"]])
    else:
        run(args + ["--text", value])
    return f"{name}: {value or '(cleared)'}"


def to_issue(item: str) -> str:
    repo = json.loads(run(["gh", "repo", "view", "--json", "id"]))["id"]
    q = ("mutation($item:ID!,$repo:ID!){convertProjectV2DraftIssueItemToIssue("
         "input:{itemId:$item,repositoryId:$repo}){item{content{... on Issue{number url}}}}}")
    out = json.loads(run(["gh", "api", "graphql", "-f", f"query={q}", "-f", f"item={item}", "-f", f"repo={repo}"]))
    return out["data"]["convertProjectV2DraftIssueItemToIssue"]["item"]["content"]["url"]


def check() -> list[str]:
    """What is missing on the board. Empty: all set."""
    have = {norm(f["name"]): f for f in fields()}
    missing = []
    status = have.get("status", {})
    names = {o["name"] for o in status.get("options", [])}
    missing += [f"Status option {s}" for s, _, _ in STATUSES if s not in names]
    for name, kind, options in FIELDS:
        f = have.get(norm(name))
        if not f:
            missing.append(f"field {name}")
        elif options:
            got = {o["name"] for o in f.get("options", [])}
            missing += [f"{name} option {o}" for o in options if o not in got]
    return missing


def setup(owner: str, title: str) -> None:
    if CONFIG.exists() and json.loads(CONFIG.read_text(encoding="utf-8")).get("owner") not in ("", "OWNER"):
        print(f"Using the board in {CONFIG.relative_to(ROOT)}.")
    else:
        made = json.loads(run(["gh", "project", "create", "--owner", owner, "--title", title, "--format", "json"]))
        CONFIG.write_text(json.dumps({"owner": owner, "number": made["number"], "url": made["url"]}, indent=2) + "\n",
                          encoding="utf-8")
        print(f"Created the board: {made['url']}")
    owner, number = config()
    repo = json.loads(run(["gh", "repo", "view", "--json", "nameWithOwner"]))["nameWithOwner"]
    subprocess.run(["gh", "project", "link", number, "--owner", owner, "--repo", repo], capture_output=True)
    have = {norm(f["name"]): f for f in fields()}
    for name, kind, options in FIELDS:
        if norm(name) not in have:
            args = ["gh", "project", "field-create", number, "--owner", owner, "--name", name, "--data-type", kind]
            if options:
                args += ["--single-select-options", ",".join(options)]
            run(args)
            print(f"Added the field {name}.")
    status = have["status"]
    q = ("mutation($id:ID!,$opts:[ProjectV2SingleSelectFieldOptionInput!]){updateProjectV2Field("
         "input:{fieldId:$id,singleSelectOptions:$opts}){projectV2Field{... on ProjectV2SingleSelectField{id}}}}")
    opts = [{"name": n, "color": c, "description": d} for n, c, d in STATUSES]
    run(["gh", "api", "graphql", "--input", "-"],
        stdin=json.dumps({"query": q, "variables": {"id": status["id"], "opts": opts}}))
    print("Set the Status options.")
    for name, color, description in LABELS:
        run(["gh", "label", "create", name, "--color", color, "--description", description, "--force"])
    print("Created the labels.")
    left = check()
    print("The board is ready." if not left else "Still missing: " + ", ".join(left))


def main(argv: list[str]) -> None:
    src = None
    if "--from" in argv:
        i = argv.index("--from")
        src, argv = argv[i + 1], argv[:i] + argv[i + 2:]
    cmd, args = (argv[0], argv[1:]) if argv else ("help", [])
    if cmd == "items":
        print(json.dumps(load(src), indent=2))
    elif cmd == "pick" and len(args) == 1:
        items = load(src)
        found = pick(args[0], items)
        if found:
            print(json.dumps(found, indent=2))
        else:
            waiting = [f"{i['title']}: {', '.join(blockers(i, items))}" for i in items if i["status"] == args[0]]
            print(f"Nothing to take in {args[0]}." + ("".join(f"\n  {w}" for w in waiting) if waiting else ""),
                  file=sys.stderr)
    elif cmd == "find" and len(args) == 1:
        found = next((i for i in load(src) if str(i["number"]) == args[0].lstrip("#")), None)
        if not found:
            sys.exit(f"#{args[0]} is not on the board.")
        print(json.dumps(found, indent=2))
    elif cmd == "set" and len(args) == 3:
        print(set_field(*args))
    elif cmd == "to-issue" and len(args) == 1:
        print(to_issue(args[0]))
    elif cmd == "add" and len(args) == 1:
        owner, number = config()
        print(json.loads(run(["gh", "project", "item-add", number, "--owner", owner, "--url", args[0],
                              "--format", "json"]))["id"])
    elif cmd == "check":
        left = check()
        print("The board is ready." if not left else "Missing: " + ", ".join(left))
        sys.exit(1 if left else 0)
    elif cmd == "setup" and "--owner" in args:
        owner = args[args.index("--owner") + 1]
        title = args[args.index("--title") + 1] if "--title" in args else ROOT.name
        setup(owner, title)
    else:
        print(__doc__)
        sys.exit(0 if cmd in ("help", "-h", "--help") else 2)


if __name__ == "__main__":
    main(sys.argv[1:])
