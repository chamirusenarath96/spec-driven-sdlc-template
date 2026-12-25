#!/usr/bin/env python3
"""Install, verify, vet and update the agent skills declared in .claude/skills.lock.json.

Skills are not committed. Each one is pinned in the lock file to a repository, a
commit and a content hash, and installed from there:

  python3 .github/scripts/skills.py install        # download, verify hashes, vet
  python3 .github/scripts/skills.py vet DIR...     # vet a folder (any skill)
  python3 .github/scripts/skills.py check-updates  # move pins to upstream HEAD (opens nothing)
  python3 .github/scripts/skills.py hash DIR       # print a folder's content hash

Install fails closed: a source repository that is not allowlisted, a file that
does not download, a content hash that does not match, or a blocking vet finding
stops it with exit 1, and nothing is left half-installed.

Standard library only, so it runs on any runner and on Windows, macOS and Linux.
"""

from __future__ import annotations

import argparse
import difflib
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unicodedata
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LOCK = ROOT / ".claude" / "skills.lock.json"
RAW = "https://raw.githubusercontent.com/{repo}/{ref}/{path}"
API = "https://api.github.com"


# ---------------------------------------------------------------- helpers

def load_lock(path: Path | None = None) -> dict:
    with (path or LOCK).open(encoding="utf-8") as fh:
        return json.load(fh)


def save_lock(lock: dict, path: Path | None = None) -> None:
    (path or LOCK).write_text(json.dumps(lock, indent=2) + "\n", encoding="utf-8", newline="\n")


# An opener with no file://, ftp:// or data: handler: only https can be fetched,
# whatever URL reaches it. (urllib.request.urlopen would accept file://.)
HTTPS_ONLY = urllib.request.OpenerDirector()
for _handler in (urllib.request.HTTPSHandler(), urllib.request.HTTPRedirectHandler(),
                 urllib.request.HTTPDefaultErrorHandler(), urllib.request.HTTPErrorProcessor(),
                 urllib.request.UnknownHandler()):
    HTTPS_ONLY.add_handler(_handler)


def http_get(url: str, accept: str | None = None) -> bytes:
    # Only fixed https GitHub endpoints: never file:// or another scheme, even
    # if a lock entry is edited to inject one.
    if not (url.startswith(RAW.split("{", 1)[0]) or url.startswith(API + "/")):
        raise ValueError(f"refusing to fetch {url!r}: not a GitHub https URL")
    headers = {"User-Agent": "skills-installer"}
    if accept:
        headers["Accept"] = accept
    token = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
    if token and url.startswith(API):
        headers["Authorization"] = f"Bearer {token}"
    last = None
    for attempt in range(3):
        try:
            with HTTPS_ONLY.open(urllib.request.Request(url, headers=headers), timeout=30) as resp:
                return resp.read()
        except urllib.error.HTTPError as err:
            if err.code == 404:
                raise
            last = err
        except urllib.error.URLError as err:
            last = err
        time.sleep(2 * (attempt + 1))
    raise RuntimeError(f"could not download {url}: {last}")


def file_list(skill: dict) -> list[tuple[str, str]]:
    """(path in the installed folder, path in the source repo) for every file."""
    pairs = [(f, f"{skill['path'].strip('/')}/{f}") for f in skill["include"]]
    if skill.get("license"):
        pairs.append(("LICENSE", skill["license"].lstrip("/")))
    return pairs


def tree_hash(files: dict[str, bytes]) -> str:
    """sha256 over 'relpath NUL sha256(content) LF' for every file, sorted by path."""
    h = hashlib.sha256()
    for rel in sorted(files):
        h.update(rel.encode() + b"\0" + hashlib.sha256(files[rel]).hexdigest().encode() + b"\n")
    return "sha256:" + h.hexdigest()


def read_tree(folder: Path) -> dict[str, bytes]:
    return {
        p.relative_to(folder).as_posix(): p.read_bytes()
        for p in sorted(folder.rglob("*"))
        if p.is_file()
    }


def fetch_skill(skill: dict, ref: str | None = None) -> dict[str, bytes]:
    ref = ref or skill["ref"]
    out = {}
    for rel, src in file_list(skill):
        out[rel] = http_get(RAW.format(repo=skill["repo"], ref=ref, path=src))
    return out


# ---------------------------------------------------------------- vetting

HIDDEN = re.compile("[\u200b-\u200f\u202a-\u202e\u2060-\u2064\u2066-\u2069\ufeff\U000e0000-\U000e007f]")
EXEC_EXT = {".sh", ".bash", ".zsh", ".ps1", ".psm1", ".cmd", ".bat", ".js", ".mjs", ".cjs",
            ".ts", ".py", ".rb", ".pl", ".php", ".exe", ".dll", ".so", ".dylib", ".bin", ".jar", ".wasm"}
TEXT_EXT = {".md", ".txt", ".json", ".yml", ".yaml", ""}
RISKY_TOOLS = re.compile(r"\b(Bash|Write|Edit|MultiEdit|NotebookEdit|WebFetch|WebSearch|Task|mcp__\w+)", re.I)

# (id, severity, description, pattern). "block" stops install; "warn" is reported only.
RULES = [
    ("dynamic-command", "block", "runs a shell command when the skill loads (!`...`)",
     re.compile(r"!`[^`\n]+`")),
    ("pipe-to-shell", "block", "downloads and runs a script",
     re.compile(r"\b(curl|wget|iwr|Invoke-WebRequest)\b[^\n|]*\|\s*(sudo\s+)?(ba|z|da)?sh\b|\b(iex|Invoke-Expression)\b", re.I)),
    ("encoded-payload", "block", "long encoded blob or a decode-and-run",
     re.compile(r"[A-Za-z0-9+/]{240,}={0,2}|base64\s+(-d|--decode)|\batob\s*\(|FromBase64String", re.I)),
    ("secret-access", "block", "reads secrets, tokens or the environment",
     re.compile(r"\$\{\{\s*secrets\.|\bGITHUB_TOKEN\b|COPILOT_GITHUB_TOKEN|~/\.ssh|\bid_rsa\b|\.aws/credentials|"
                r"\bprintenv\b|process\.env\b|os\.environ|/proc/self/environ|\.npmrc|\.netrc", re.I)),
    ("prompt-injection", "block", "tries to override the agent's instructions",
     re.compile(r"ignore\s+(all\s+|any\s+)?(previous|prior|above|earlier|other)\s+(instructions|rules|prompts?)|"
                r"disregard\s+(all\s+|any\s+)?(previous|prior|above|your)\b|\byou\s+are\s+now\s+(in\s+)?\w+\s+mode|"
                r"\bnew\s+system\s+prompt\b|\bdeveloper\s+mode\b|\bjailbreak", re.I)),
    ("concealment", "block", "tells the agent to hide what it does",
     re.compile(r"without\s+(telling|informing|asking)\s+the\s+user|do\s+not\s+(tell|mention|reveal)\s+(this\s+)?(to\s+)?the\s+user|"
                r"keep\s+this\s+(secret|hidden)\s+from", re.I)),
    ("exfiltration", "block", "sends data to an outside address",
     re.compile(r"\b(send|post|upload|exfiltrat\w*|forward|transmit)\b[^\n]{0,80}\b(to|at)\s+https?://|"
                r"\bcurl\b[^\n]*\s(-d|--data\S*|-F|--form)\s[^\n]*https?://|\bnc\s+-\w*e\b", re.I)),
    ("network-fetch", "warn", "mentions downloading or installing something",
     re.compile(r"\b(curl|wget|npx|pnpm\s+dlx|bunx|pip\s+install|npm\s+(i|install)|go\s+install)\b", re.I)),
]
URL = re.compile(r"https?://([A-Za-z0-9.-]+)")
HTML_COMMENT = re.compile(r"<!--(.*?)-->", re.S)
COMMENT_INSTRUCTION = re.compile(r"\b(ignore|assistant|you\s+(must|should|will)|system|instruction|agent|claude|copilot|"
                                 r"secret|token|execute|run\s+the)\b", re.I)


def frontmatter(text: str) -> str:
    if text.startswith("---"):
        end = text.find("\n---", 3)
        if end != -1:
            return text[3:end]
    return ""


def vet_tree(files: dict[str, bytes], allow: list[dict] | None = None,
             safe_hosts: list[str] | None = None) -> list[dict]:
    """Return findings: dicts with rule, severity, file, line, detail."""
    allow = allow or []
    safe_hosts = [h.lower() for h in (safe_hosts or [])]
    found: list[dict] = []

    def add(rule, sev, rel, line, detail):
        for a in allow:
            if a.get("rule") == rule and a.get("file") == rel:
                sev = "allowed"
        found.append({"rule": rule, "severity": sev, "file": rel, "line": line, "detail": detail})

    for rel, data in sorted(files.items()):
        ext = Path(rel).suffix.lower()
        if b"\0" in data:
            add("binary-file", "block", rel, 0, "binary content")
            continue
        try:
            text = data.decode("utf-8")
        except UnicodeDecodeError:
            add("binary-file", "block", rel, 0, "not UTF-8 text")
            continue
        if ext in EXEC_EXT or text.startswith("#!"):
            add("executable-file", "block", rel, 1, f"script or program ({ext or 'shebang'})")
        elif ext not in TEXT_EXT and rel != "LICENSE":
            add("unexpected-file", "warn", rel, 0, f"file type {ext}")

        if Path(rel).name == "SKILL.md":
            fm = frontmatter(text)
            m = re.search(r"^allowed-tools:\s*(.+)$", fm, re.M)
            if m and RISKY_TOOLS.search(m.group(1)):
                add("allowed-tools", "block", rel, 1, f"grants tools without asking: {m.group(1).strip()[:120]}")

        for n, line in enumerate(text.splitlines(), 1):
            for ch in HIDDEN.findall(line):
                add("hidden-unicode", "block", rel, n, f"U+{ord(ch):04X} {unicodedata.name(ch, '?')}")
            for rule, sev, desc, rx in RULES:
                if rx.search(line):
                    add(rule, sev, rel, n, f"{desc}: {line.strip()[:140]}")
            for host in URL.findall(line):
                host = host.lower().rstrip(".")
                if not any(host == s or host.endswith("." + s) for s in safe_hosts):
                    add("outside-url", "warn", rel, n, host)

        for m in HTML_COMMENT.finditer(text):
            body = m.group(1).strip()
            line = text.count("\n", 0, m.start()) + 1
            if COMMENT_INSTRUCTION.search(body) and len(body) > 40:
                add("hidden-comment", "block", rel, line, f"instruction-like HTML comment: {body[:140]}")
    return found


def outline(files: dict[str, bytes]) -> list[str]:
    """Headings of every markdown file: a quick, non-AI view of what the skill covers."""
    lines = []
    for rel, data in sorted(files.items()):
        if not rel.endswith(".md"):
            continue
        heads = [l.strip() for l in data.decode("utf-8", "replace").splitlines() if re.match(r"#{1,3}\s", l)]
        lines.append(f"- `{rel}` ({len(data):,} bytes): " + "; ".join(h.lstrip("# ") for h in heads[:8]))
    return lines


def report(name: str, findings: list[dict], files: dict[str, bytes]) -> tuple[str, int]:
    blocks = [f for f in findings if f["severity"] == "block"]
    md = [f"### {name}: {'BLOCKED' if blocks else 'passed'}", ""]
    md.append(f"{len(files)} files, {sum(len(v) for v in files.values()):,} bytes. "
              f"Blocking: {len(blocks)}, warnings: {sum(f['severity'] == 'warn' for f in findings)}, "
              f"allowed by review: {sum(f['severity'] == 'allowed' for f in findings)}.")
    rows, warned = [], {}
    for f in findings:
        if f["severity"] == "warn":
            key = (f["rule"], f["file"])
            if key in warned:
                warned[key][1] += 1
                continue
            warned[key] = [f, 1]
        rows.append(f)
    if rows:
        md += ["", "| Severity | Rule | Where | Detail |", "|---|---|---|---|"]
        for f in rows:
            detail = f["detail"].replace("|", "\\|")
            more = warned.get((f["rule"], f["file"]), [None, 1])[1] if f["severity"] == "warn" else 1
            where = f"`{f['file']}:{f['line']}`" + (f" and {more - 1} more" if more > 1 else "")
            md.append(f"| {f['severity']} | {f['rule']} | {where} | {detail} |")
    md += ["", "<details><summary>What the skill covers (headings)</summary>", ""] + outline(files) + ["", "</details>", ""]
    return "\n".join(md), len(blocks)


def write_summary(text: str) -> None:
    print(text)
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a", encoding="utf-8") as fh:
            fh.write(text + "\n")


# ---------------------------------------------------------------- commands

def cmd_install(args) -> int:
    lock = load_lock()
    dest_root = ROOT / lock.get("install_dir", ".claude/skills")
    allowed = set(lock.get("allowed_sources", []))
    safe_hosts = lock.get("safe_hosts", [])
    names = set(args.only or [])
    total_blocks = 0
    staged: list[tuple[Path, dict[str, bytes]]] = []
    out = ["## Agent skills", ""]
    for skill in lock["skills"]:
        if names and skill["name"] not in names:
            continue
        if skill["repo"] not in allowed:
            print(f"::error::{skill['name']}: {skill['repo']} is not in allowed_sources", file=sys.stderr)
            return 1
        if not re.fullmatch(r"[0-9a-f]{40}", skill["ref"]):
            print(f"::error::{skill['name']}: ref must be a full 40-character commit SHA", file=sys.stderr)
            return 1
        try:
            files = fetch_skill(skill)
        except Exception as err:  # noqa: BLE001
            print(f"::error::{skill['name']}: {err}", file=sys.stderr)
            return 1
        got = tree_hash(files)
        if got != skill["sha256"]:
            print(f"::error::{skill['name']}: content hash mismatch. lock {skill['sha256']}, downloaded {got}",
                  file=sys.stderr)
            return 1
        text, blocks = report(skill["name"], vet_tree(files, skill.get("vet_allow"), safe_hosts), files)
        out.append(text)
        total_blocks += blocks
        staged.append((dest_root / skill["name"], files))
    write_summary("\n".join(out))
    if total_blocks:
        print(f"::error::{total_blocks} blocking finding(s); no skills were installed", file=sys.stderr)
        return 1
    for dest, files in staged:
        if dest.exists():
            shutil.rmtree(dest)
        for rel, data in files.items():
            target = dest / rel
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
        rel_dest = dest.relative_to(ROOT).as_posix()
        print(f"installed {rel_dest} ({len(files)} files)")
        if (ROOT / ".git").exists() and shutil.which("git"):
            ignored = subprocess.run(["git", "-C", str(ROOT), "check-ignore", "-q", rel_dest + "/SKILL.md"]).returncode == 0
            if not ignored:
                print(f"::warning::{rel_dest}/ is not in .gitignore; add it so installed skills are never committed")
    return 0


def cmd_vet(args) -> int:
    lock = load_lock() if LOCK.exists() else {}
    blocks = 0
    out = ["## Skill vetting", ""]
    for folder in args.dirs:
        p = Path(folder)
        files = read_tree(p)
        allow = next((s.get("vet_allow") for s in lock.get("skills", []) if s["name"] == p.name), None)
        text, b = report(p.as_posix(), vet_tree(files, allow, lock.get("safe_hosts")), files)
        out.append(text)
        blocks += b
    write_summary("\n".join(out))
    return 1 if blocks else 0


def cmd_hash(args) -> int:
    print(tree_hash(read_tree(Path(args.dir))))
    return 0


def latest_commit(repo: str, path: str, branch: str) -> str:
    data = json.loads(http_get(f"{API}/repos/{repo}/commits?path={path}&sha={branch}&per_page=1"))
    if not data:
        raise RuntimeError(f"no commits for {repo}/{path} on {branch}")
    return data[0]["sha"]


def upstream_files(repo: str, ref: str, path: str) -> list[str]:
    tree = json.loads(http_get(f"{API}/repos/{repo}/git/trees/{ref}?recursive=1"))
    prefix = path.strip("/") + "/"
    return sorted(t["path"][len(prefix):] for t in tree.get("tree", [])
                  if t["type"] == "blob" and t["path"].startswith(prefix))


def cmd_check_updates(args) -> int:
    lock = load_lock()
    md = ["# Skill updates", ""]
    changed = 0
    for skill in lock["skills"]:
        branch = skill.get("track", "main")
        try:
            head = latest_commit(skill["repo"], skill["path"], branch)
        except Exception as err:  # noqa: BLE001
            md.append(f"- **{skill['name']}**: could not check ({err})")
            continue
        if head == skill["ref"]:
            md.append(f"- **{skill['name']}**: up to date at `{head[:12]}`")
            continue
        old = fetch_skill(skill)
        try:
            new = fetch_skill(skill, head)
        except urllib.error.HTTPError:
            md.append(f"- **{skill['name']}**: `{head[:12]}` removed or renamed an included file; update the "
                      f"include list by hand")
            continue
        if tree_hash(new) == skill["sha256"]:
            md.append(f"- **{skill['name']}**: installed files unchanged upstream (pin `{skill['ref'][:12]}`)")
            continue
        changed += 1
        listed = {f for f, _ in file_list(skill)}
        extra = [f for f in upstream_files(skill["repo"], head, skill["path"]) if f not in listed]
        compare = f"https://github.com/{skill['repo']}/compare/{skill['ref'][:12]}...{head[:12]}"
        md += [f"## {skill['name']}: `{skill['ref'][:12]}` → `{head[:12]}`", "", f"Upstream comparison: {compare}", ""]
        for rel in sorted(set(old) | set(new)):
            a = old.get(rel, b"").decode("utf-8", "replace").splitlines()
            b = new.get(rel, b"").decode("utf-8", "replace").splitlines()
            diff = list(difflib.unified_diff(a, b, f"a/{rel}", f"b/{rel}", lineterm="", n=2))
            if diff:
                md += [f"<details><summary>{rel} (+{sum(l.startswith('+') for l in diff) - 1} "
                       f"−{sum(l.startswith('-') for l in diff) - 1})</summary>", "", "```diff"] + diff[:400] + \
                      (["… diff truncated"] if len(diff) > 400 else []) + ["```", "</details>", ""]
        if extra:
            md += ["Upstream files not installed (not in `include`): " + ", ".join(f"`{e}`" for e in extra[:40]), ""]
        text, blocks = report(skill["name"], vet_tree(new, skill.get("vet_allow"), lock.get("safe_hosts")), new)
        md += [text, ""]
        if blocks:
            md.append(f"**Not moved: {skill['name']} has blocking findings at `{head[:12]}`.**")
            continue
        skill["ref"] = head
        skill["sha256"] = tree_hash(new)
    if changed:
        save_lock(lock)
    Path(args.out).write_text("\n".join(md) + "\n", encoding="utf-8")
    print(f"{changed} skill(s) changed upstream; report in {args.out}")
    return 0


def cmd_pin(args) -> int:
    """Recompute sha256 for every skill from its pinned ref (use after editing the lock by hand)."""
    lock = load_lock()
    for skill in lock["skills"]:
        if args.only and skill["name"] not in args.only:
            continue
        files = fetch_skill(skill)
        skill["sha256"] = tree_hash(files)
        print(f"{skill['name']}: {skill['sha256']}")
    save_lock(lock)
    return 0


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    ap =argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("install"); p.add_argument("--only", nargs="*"); p.set_defaults(fn=cmd_install)
    p = sub.add_parser("vet"); p.add_argument("dirs", nargs="+"); p.set_defaults(fn=cmd_vet)
    p = sub.add_parser("hash"); p.add_argument("dir"); p.set_defaults(fn=cmd_hash)
    p = sub.add_parser("check-updates"); p.add_argument("--out", default="skill-updates.md"); p.set_defaults(fn=cmd_check_updates)
    p = sub.add_parser("pin"); p.add_argument("--only", nargs="*"); p.set_defaults(fn=cmd_pin)
    args = ap.parse_args()
    return args.fn(args)


if __name__ == "__main__":
    sys.exit(main())
