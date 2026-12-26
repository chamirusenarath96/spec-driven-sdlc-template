#!/usr/bin/env bash
# Tests for .github/dependabot.yml and no-lock-edits.sh. No network, no tokens.
# That Dependabot itself follows the file can only be seen on GitHub.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cd "$here/../.."
fails() { if out=$("${@:2}" 2>&1); then echo "FAIL: $1"; exit 1; fi; echo "ok: $1"; }
passes() { out=$("${@:2}" 2>&1) || { echo "FAIL: $1"; echo "$out"; exit 1; }; echo "ok: $1"; }

# ---- no-lock-edits.sh AUTHOR, changed files on stdin -------------------------
edits() { printf '%s\n' "${@:2}" | bash .github/scripts/no-lock-edits.sh "$1"; }
fails "Dependabot may not change a compiled agent workflow" edits 'dependabot[bot]' .github/workflows/ci.yml .github/workflows/agent-dev.lock.yml
[[ $out == *agent-dev.lock.yml* && $out == *"gh aw compile"* ]] || { echo "FAIL: the message names the file and the fix: $out"; exit 1; }
fails "nor the compiler's own list of actions" edits 'dependabot[bot]' .github/aw/actions-lock.json
passes "Dependabot may change our own workflows and packages" edits 'dependabot[bot]' .github/workflows/ci.yml package-lock.json
passes "we may commit compiled files" edits ann .github/workflows/agent-dev.lock.yml
fails "an empty list of files is an error, not a pass" edits 'dependabot[bot]'

# ---- dependabot.yml ----------------------------------------------------------
python3 - <<'PY'
import fnmatch, os, subprocess, sys, yaml
config = yaml.safe_load(open(".github/dependabot.yml"))
kinds = {u["package-ecosystem"]: u for u in config["updates"]}
files = subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], capture_output=True, text=True, check=True).stdout.split("\n")

def check(ok, name, detail=""):
    print(f"ok: {name}" if ok else f"FAIL: {name} {detail}")
    if not ok: sys.exit(1)

def missing(kind, names):
    """Folders holding one of these files that the configuration does not list."""
    found = {"/" + os.path.dirname(f) for f in files if os.path.basename(f) in names}
    return sorted(d for d in found if not any(fnmatch.fnmatch(d, p) and d.count("/") == p.count("/") for p in kinds[kind]["directories"]))

check(config["version"] == 2 and set(kinds) == {"github-actions", "npm"} and len(config["updates"]) == 2, "GitHub Actions and npm are covered")
check("/" in kinds["github-actions"]["directories"], "our workflows are covered")
check(not missing("github-actions", ["action.yml", "action.yaml"]), "every composite action is covered", missing("github-actions", ["action.yml", "action.yaml"]))
check(not missing("npm", ["package.json"]), "every package.json is covered", missing("npm", ["package.json"]))
check({"/", "/starters/*"} <= set(kinds["npm"]["directories"]), "an app in the root and the starters are covered before they exist")
for kind, u in kinds.items():
    check(u["schedule"]["interval"] == "weekly", f"{kind}: weekly")
    check(u["cooldown"] == {"default-days": 7}, f"{kind}: new versions wait 7 days")
    check(u["open-pull-requests-limit"] == 5, f"{kind}: at most 5 open pull requests")
    groups = list(u["groups"].values())
    check(len(groups) == 1 and groups[0] == {"patterns": ["*"], "update-types": ["minor", "patch"]}, f"{kind}: small updates in one group, major ones alone")
    # `feat: ` would start the paid Review Agent.
    check(u["commit-message"]["prefix"] == "chore", f"{kind}: titles start no agent")
actions = kinds["github-actions"]
check("**/*.lock.yml" in actions["exclude-paths"], "compiled agent workflows are left out")
check(any(i["dependency-name"] == "github/gh-aw-actions/*" for i in actions["ignore"]), "the actions of gh-aw are left out")
PY

# ---- nobody but a person merges ----------------------------------------------
if grep -rnE 'gh pr merge|pulls/[^ "]+/merge|enablePullRequestAutoMerge|--auto\b' .github/workflows .github/actions \
  --include='*.yml' --include='*.md' --exclude='*.lock.yml'; then echo "FAIL: a workflow merges pull requests"; exit 1; fi
echo "ok: no workflow of ours merges pull requests"
echo "all dependabot tests passed"
