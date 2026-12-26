#!/usr/bin/env bash
# Reads what Vercel said about a deployment and decides what deploy.yml reports.
# Previews are not reported: the pull request already shows them.
#
# Environment: EVENT, ENVIRONMENT, URL, SHA (text from outside, so checked here).
# Writes to $GITHUB_OUTPUT: report (true|false), status, url, sha.
set -euo pipefail
put() { echo "$1=$2" >>"${GITHUB_OUTPUT:-/dev/stdout}"; }

case ${EVENT:-} in
  vercel.deployment.success) status=success ;;
  vercel.deployment.error | vercel.deployment.failed) status=failure ;;
  *) status="" ;;
esac
if [[ -z $status || ${ENVIRONMENT:-} != production ]]; then put report false; echo "Not a finished production deployment."; exit 0; fi

url=""; sha=unknown
[[ ${URL:-} =~ ^https://[A-Za-z0-9.-]+(/[A-Za-z0-9._/-]*)?$ ]] && url=$URL
[[ ${SHA:-} =~ ^[0-9a-f]{40}$ ]] && sha=$SHA
put report true; put status "$status"; put url "$url"; put sha "$sha"
echo "Production deployment of ${sha:0:7}: $status"
