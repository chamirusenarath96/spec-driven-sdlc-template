#!/usr/bin/env bash
# Installs what the routines need in a Claude Code cloud environment. Paste this
# file into the environment's setup script (claude.ai/code → Environments), or
# run it at the start of a session: bash scripts/cloud-setup.sh
#
# gh and jq for the board and pull requests, gitleaks and semgrep for the Security
# routine. Each tool is skipped when it is there already, and a tool that fails to
# install is named at the end instead of stopping the others. The token is not set
# here: add GH_TOKEN as a secret of the environment (docs/ROUTINES.md).
set -uo pipefail
missing=()
have() { command -v "$1" >/dev/null 2>&1; }
sudo_() { if [[ $(id -u) == 0 ]]; then "$@"; else sudo "$@"; fi; }

have jq || sudo_ apt-get install -y -qq jq >/dev/null 2>&1 || missing+=(jq)

if ! have gh; then
  { sudo_ apt-get install -y -qq gh >/dev/null 2>&1; } || {
    v=2.83.0
    curl -fsSL "https://github.com/cli/cli/releases/download/v$v/gh_${v}_linux_amd64.tar.gz" | tar -xz -C /tmp &&
      sudo_ install "/tmp/gh_${v}_linux_amd64/bin/gh" /usr/local/bin/gh
  } || missing+=(gh)
fi

if ! have gitleaks; then
  v=8.28.0
  { curl -fsSL "https://github.com/gitleaks/gitleaks/releases/download/v$v/gitleaks_${v}_linux_x64.tar.gz" |
      tar -xz -C /tmp gitleaks && sudo_ install /tmp/gitleaks /usr/local/bin/gitleaks; } || missing+=(gitleaks)
fi

have semgrep || pip install -q semgrep >/dev/null 2>&1 || pipx install semgrep >/dev/null 2>&1 || missing+=(semgrep)

if [[ ${#missing[@]} -gt 0 ]]; then
  echo "cloud-setup: could not install ${missing[*]}. Is the environment's network limited? See docs/ROUTINES.md." >&2
else
  echo "cloud-setup: gh, jq, gitleaks and semgrep are ready."
fi
