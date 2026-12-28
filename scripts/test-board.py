"""Tests for scripts/board.py: python3 scripts/test-board.py. No network, no gh."""
import io
import json
import sys
import tempfile
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import board  # noqa: E402

failed = 0


def check(ok, name):
    global failed
    print(("ok: " if ok else "FAIL: ") + name)
    failed += 0 if ok else 1


def item(title, status, number=None, **fields):
    raw = {"id": f"PVTI_{title}", "title": title, "status": status,
           "content": {"type": "Issue" if number else "DraftIssue", "number": number, "body": ""}}
    raw.update(fields)
    return raw


def items(*raws):
    return [board.normalize(r) for r in raws]


# ---- reading gh's output --------------------------------------------------------
n = board.normalize(item("A", "Ready for spec", 3, **{"Needs first": "#1 and #2", "needs design": "Show me designs first",
                                                       "Research first": "Yes", "stream": " App ", "waiting": ""}))
check(n["needs_first"] == [1, 2], "Needs first lists issue numbers")
check(n["needs_design"] and n["research_first"] and not n["security"], "routing fields are read whatever their case")
check(n["stream"] == "app", "streams ignore case and spaces")
check(n["who"] == "Agents" and n["priority"] == "Normal" and n["type"] == "Feature", "empty fields have defaults")
check(board.normalize(item("B", "Idea", waiting="Waiting for you"))["waiting"], "Waiting is read")

# ---- picking --------------------------------------------------------------------
b = items(item("low", "Ready for spec", priority="Low"), item("first", "Ready for spec"),
          item("second", "Ready for spec"), item("high", "Ready for spec", priority="High"))
check(board.pick("Ready for spec", b)["title"] == "high", "high priority goes first")
check(board.pick("Ready for spec", b[:3])["title"] == "first", "then the order on the board")
check(board.pick("Ready for spec", b[:1])["title"] == "low", "low priority is still taken")
check(board.pick("Writing spec", b) is None, "nothing in a status: nothing picked")
check(board.pick("Idea", items(item("idea", "Idea"))) is not None, "pick takes any status it is asked for")

check(board.pick("Ready for spec", items(item("p", "Ready for spec", who="A person"))) is None,
      "an item for a person is never picked")
check(board.pick("Ready for spec", items(item("w", "Ready for spec", waiting="Waiting for you"))) is None,
      "an item waiting for an answer is not picked")

dep = items(item("base", "Building", 1), item("next", "Ready for spec", 2, **{"needs first": "#1"}))
check(board.pick("Ready for spec", dep) is None, "an item waits until Needs first is live")
check("#1 is not live yet" in board.blockers(dep[1], dep), "and says why")
dep[0]["status"] = "Live"
check(board.pick("Ready for spec", dep)["title"] == "next", "and is picked once it is live")
check(board.pick("Ready for spec", items(item("x", "Ready for spec", **{"needs first": "#9"}))) is None,
      "a Needs first that is not on the board is not live")

s = items(item("busy", "Building", stream="app"), item("app2", "Ready to build", stream="App"),
          item("web", "Ready to build", stream="web"))
check(board.pick("Ready to build", s)["title"] == "web", "one build at a time per stream")
s2 = items(item("busy", "Writing spec", stream="app"), item("app2", "Ready for spec", stream="app"))
check(board.pick("Ready for spec", s2) is None, "one spec at a time per stream")
s3 = items(item("a", "Building"), item("b", "Ready to build"))
check(board.pick("Ready to build", s3)["title"] == "b", "items without a stream never block each other")

# ---- the command line -------------------------------------------------------------
with tempfile.TemporaryDirectory() as d:
    f = Path(d) / "items.json"
    f.write_text(json.dumps({"items": [item("one", "Ready for spec", 4), item("two", "Ready for spec", who="A person")]}))
    out, err = io.StringIO(), io.StringIO()
    with redirect_stdout(out), redirect_stderr(err):
        board.main(["pick", "Ready for spec", "--from", str(f)])
    check(json.loads(out.getvalue())["number"] == 4, "pick prints the item as JSON")
    out, err = io.StringIO(), io.StringIO()
    with redirect_stdout(out), redirect_stderr(err):
        board.main(["--from", str(f), "pick", "Building"])
    check(out.getvalue() == "" and "Nothing to take in Building" in err.getvalue(), "nothing to take: empty output")
    out, err = io.StringIO(), io.StringIO()
    f.write_text(json.dumps({"items": [item("two", "Ready for spec", who="A person")]}))
    with redirect_stdout(out), redirect_stderr(err):
        board.main(["pick", "Ready for spec", "--from", str(f)])
    check("two: it is for a person" in err.getvalue(), "and says why each waiting item waits")
    f.write_text(json.dumps({"items": [item("one", "Live", 4)]}))
    out = io.StringIO()
    with redirect_stdout(out):
        board.main(["find", "#4", "--from", str(f)])
    check(json.loads(out.getvalue())["title"] == "one", "find gives the item of an issue number")

# ---- the board's definition ------------------------------------------------------------
names = [s for s, _, _ in board.STATUSES]
check(names[0] == "Idea" and names.index("Ready for spec") < names.index("Writing spec") < names.index("Live"),
      "the stages are in order")
check(all(s in names for s in board.BUSY) and all(v in names for v in board.BUSY.values()), "busy stages exist")
check({c for _, c, _ in board.STATUSES} <= {"GRAY", "BLUE", "GREEN", "YELLOW", "ORANGE", "RED", "PINK", "PURPLE"},
      "status colors are GitHub's")
labels = [l for l, _, _ in board.LABELS]
for needed in ("spec", "ux", "agent-generated", "needs-fix", "bug"):
    check(needed in labels, f"label {needed} is created")
root = Path(__file__).resolve().parent.parent
routines = "".join(p.read_text(encoding="utf-8") for p in (root / ".claude" / "routines").glob("*.md"))
for s in names:
    check(f'"{s}"' in routines or f"`{s}`" in routines or s in ("Idea", "Dropped"), f"a routine moves items to {s}")
for l in ("spec", "ux", "agent-generated", "needs-fix"):
    check(l in routines, f"the routines use the label {l}")

print("all tests passed" if not failed else f"{failed} failed")
sys.exit(1 if failed else 0)
