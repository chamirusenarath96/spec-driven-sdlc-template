#!/usr/bin/env bash
# Starts your project with a starter app: moves starters/NAME to the repo root
# and removes starters/. Overwrites nothing: if a file is in the way, it changes
# nothing and names it.
#
# Usage: bash .github/scripts/use-starter.sh nextjs
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
name=${1:-}
from="starters/$name"
if [[ ! $name =~ ^[a-z0-9-]+$ || ! -f $from/package.json ]]; then
  echo "Usage: use-starter.sh NAME. Starters: $(ls starters 2>/dev/null | tr '\n' ' ')" >&2; exit 1
fi
if [[ -n $(git status --porcelain -- starters) ]]; then
  echo "starters/ has changes that are not committed. Commit them first, because this removes the folder." >&2; exit 1
fi

taken=""
while IFS= read -r -d '' file; do
  path=${file#"$from/"}
  [[ -e $path || -L $path ]] && { taken+="  $path"$'\n'; continue; }
  # A file where a folder is needed is in the way too.
  parent=$(dirname "$path")
  while [[ $parent != . ]]; do
    [[ -e $parent && ! -d $parent ]] && { taken+="  $parent"$'\n'; break; }
    parent=$(dirname "$parent")
  done
done < <(git ls-files -z -- "$from")
if [[ -n $taken ]]; then
  printf 'Nothing was changed, because these files already exist:\n%s' "$(sort -u <<<"$taken" | grep .)" >&2; echo >&2; exit 1
fi

while IFS= read -r -d '' file; do
  path=${file#"$from/"}
  mkdir -p "$(dirname "$path")"
  cp -p "$file" "$path"
done < <(git ls-files -z -- "$from")
rm -rf starters
echo "The $name app is in the repo root. Next: npm ci && npm run dev, then commit."
