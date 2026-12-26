#!/usr/bin/env bash
# Shows the result of the browser tests on a pull request, with pictures.
#
#   pr-pictures.sh publish DIR   put the pictures in DIR on the branch
#                                pr-pictures and write one comment
#   pr-pictures.sh clean         remove the pictures of closed pull requests
#
# GitHub offers workflows no way to upload a picture into a comment, so they are
# kept on a branch of their own. It is never merged and always has one commit,
# so that removed pictures don't make the repo grow.
#
# DIR comes from a job that ran the pull request's code. Nothing in it is
# trusted: only small, real PNG files inside DIR are used, under new names.
#
# Environment: GH_TOKEN, GITHUB_REPOSITORY, GITHUB_SERVER_URL; for publish also
# PR, HEAD_SHA, RUN_ID, RUN_ATTEMPT.
set -euo pipefail
shopt -s inherit_errexit

REPO=${GITHUB_REPOSITORY:?}
SERVER=${GITHUB_SERVER_URL:-https://github.com}
REMOTE=${PICTURES_REMOTE:-$SERVER/$REPO.git}
BRANCH=pr-pictures
MAX_PICTURES=20 MAX_BYTES=1000000 MAX_TESTS=100
export MARK="<!-- browser-checks -->"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# The token goes to git through a helper, so it is in no address and no log.
remote() {
  # shellcheck disable=SC2016
  git -C "$TMP/git" -c credential.helper= -c credential.helper='!f() { echo username=x-access-token; echo "password=$GH_TOKEN"; }; f' "$@"
}

# Applies a change to the branch and pushes it as its only commit. If somebody
# else pushed meanwhile, it starts again from their version.
change_branch() {  # FUNCTION that edits the folder it runs in
  local try old new
  for try in 1 2 3 4 5; do
    rm -rf "$TMP/git"; git init -q "$TMP/git"
    old=$(remote ls-remote "$REMOTE" "refs/heads/$BRANCH" | cut -f1)
    if [[ -n $old ]]; then
      remote fetch -q --depth 1 "$REMOTE" "refs/heads/$BRANCH" || continue
      old=$(git -C "$TMP/git" rev-parse FETCH_HEAD)
      git -C "$TMP/git" checkout -q --detach FETCH_HEAD
    fi
    (cd "$TMP/git" && "$1")
    git -C "$TMP/git" add -A
    [[ -z $old ]] || ! git -C "$TMP/git" diff --cached --quiet || return 0
    new=$(git -C "$TMP/git" write-tree)
    [[ -n $old || -n $(git -C "$TMP/git" ls-files) ]] || return 0
    new=$(git -C "$TMP/git" -c user.name="github-actions[bot]" -c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
      commit-tree -m "Pictures of open pull requests" "$new")
    if remote push -q --force-with-lease="refs/heads/$BRANCH:$old" "$REMOTE" "$new:refs/heads/$BRANCH" 2>"$TMP/err"; then return 0; fi
    grep -qE 'stale info|rejected|cannot lock ref|failed to update ref' "$TMP/err" || break
    sleep "$((try - 1))"
  done
  cat "$TMP/err" >&2 2>/dev/null || true
  echo "The branch $BRANCH could not be updated." >&2
  return 1
}

# Results -> a list of tests, each with its cells. A name may not ping anyone,
# add HTML or a link, or break the table.
read_tests() {
  jq -c '
    def quiet: tostring | gsub("[|<>`\\[\\]\\\\\\p{Cc}]"; " ") | gsub("@(?<n>[A-Za-z0-9])"; "@\u2060" + .n) | .[0:150];
    [.suites[] | recurse(.suites[]?) | .specs[]?
      | {title: (.title | quiet), cells: [.tests[] | {project: (.projectName | quiet), status: (.status | tostring),
          # Playwright retries: the last try counts. Only the end of the path is used.
          file: ([.results[-1].attachments[]? | select(.name == "screenshot") | .path // "" | tostring
                  | capture("/browser-results/(?<f>.*)$").f][-1] // null)}]}]' "$1/results.json" 2>/dev/null
}

# Why a picture can't be shown, or nothing when it can.
problem_with() {  # DIR FILE
  local size
  [[ $2 =~ ^files/[A-Za-z0-9._\ -]+/[A-Za-z0-9._-]+[.]png$ && $2 != *..* && ! -L $1/$2 && ! -L $(dirname "$1/$2") && -f $1/$2 ]] || { echo "not a picture"; return; }
  size=$(wc -c <"$1/$2")
  # The first 16 bytes of every PNG file.
  [[ $(head -c 16 "$1/$2" | od -An -tx1 | tr -d ' \n') == 89504e470d0a1a0a0000000d49484452 ]] || { echo "not a picture"; return; }
  ((size <= MAX_BYTES)) || echo "too large"
}

cmd_publish() {
  local dir=$1 pull tests count=0 left_out=0 t c file why name url body old id
  [[ ${PR:?} =~ ^[0-9]+$ && ${HEAD_SHA:?} =~ ^[0-9a-f]{40}$ && ${RUN_ID:?} =~ ^[0-9]+$ && ${RUN_ATTEMPT:?} =~ ^[0-9]+$ ]] || { echo "Unexpected input." >&2; return 1; }
  pull=$(gh api "repos/$REPO/pulls/$PR" --jq '"\(.state) \(.head.sha)"')
  if [[ $pull != "open $HEAD_SHA" ]]; then echo "The pull request is closed or has a newer commit: nothing to do."; return; fi

  mkdir -p "$TMP/new"
  url="$SERVER/$REPO/raw/$BRANCH/$PR/$RUN_ID-$RUN_ATTEMPT"
  tests=$(read_tests "$dir") || tests="[]"
  tests=${tests:-[]}
  while IFS=$'\t' read -r t c file; do
    why=$(problem_with "$dir" "$file")
    [[ -n $why || $count -lt $MAX_PICTURES ]] || why="too many pictures"
    if [[ -n $why ]]; then
      left_out=$((left_out + 1)); name=""
    else
      count=$((count + 1)); name=$(printf '%02d.png' "$count")
      cp "$dir/$file" "$TMP/new/$name"
    fi
    jq -nc --argjson t "$t" --argjson c "$c" --arg name "$name" --arg why "$why" '{t: $t, c: $c, name: $name, why: $why}'
  done < <(jq -r --argjson max "$MAX_TESTS" 'to_entries[:$max][] | .key as $t | .value.cells | to_entries[] | select(.value.file) | "\($t)\t\(.key)\t\(.value.file)"' <<<"$tests") >"$TMP/shown"

  put_pictures() {
    rm -rf "./$PR"
    if ((count > 0)); then mkdir -p "$PR/$RUN_ID-$RUN_ATTEMPT"; cp "$TMP/new/"*.png "$PR/$RUN_ID-$RUN_ATTEMPT/"; fi
    echo '{"git": {"deploymentEnabled": false}}' >vercel.json
    echo "Pictures of open pull requests, written by \`.github/scripts/pr-pictures.sh\`. Never merge this branch." >README.md
  }
  change_branch put_pictures

  body=$(jq -r --slurpfile shown "$TMP/shown" --arg url "$url" --arg run "$SERVER/$REPO/actions/runs/$RUN_ID/attempts/$RUN_ATTEMPT" \
    --arg sha "${HEAD_SHA:0:7}" --argjson left "$left_out" --argjson max "$MAX_TESTS" '
    def plural($n; $w): "\($n) \($w)\(if $n == 1 then "" else "s" end)";
    def icon: {expected: "✅", flaky: "⚠️ passed on a second try", unexpected: "❌"}[.status] // "not run";
    . as $tests | ([$tests[].cells[].project] | reduce .[] as $p ([]; if index($p) then . else . + [$p] end) | .[:4]) as $sizes
    | ([$tests[] | select(any(.cells[]; .status == "unexpected"))] | length) as $bad
    | "\($ENV.MARK)\n### The app in a browser\n\n"
      + (if $tests == [] then "❌ The browser tests could not run for commit `\($sha)`. [Why?](\($run))"
         else (if $bad > 0 then "❌ **\($bad) of \(plural($tests | length; "test")) failed**" else "✅ **\(plural($tests | length; "test")), none failed**" end)
           + " for commit `\($sha)`. [Run, with videos of failures](\($run))\n\n| Test | \($sizes | join(" | ")) |\n|---\("|---" * ($sizes | length))|\n"
           + ([$tests | to_entries[:$max][] | .key as $t | .value as $test
               | "| \($test.title) | " + ([$sizes[] as $s
                   | ([$test.cells | to_entries[] | select(.value.project == $s)][0]) as $cell
                   | if $cell == null then "not run" else
                       ([$shown[] | select(.t == $t and .c == $cell.key)][0]) as $pic
                       | ($cell.value | icon)
                         + (if $pic == null then "" elif $pic.name == "" then "<br>Picture left out: \($pic.why)"
                            else "<br><a href=\"\($url)/\($pic.name)\"><img width=\"240\" alt=\"Picture after this test\" src=\"\($url)/\($pic.name)\"></a>" end) end]
                 | join(" | ")) + " |\n"] | join(""))
           + (if ($tests | length) > $max then "\n\($tests | length - $max) more tests are in the run.\n" else "" end)
           + (if $left > 0 then "\n\(plural($left; "picture")) \(if $left == 1 then "was" else "were" end) left out.\n" else "" end)
           + "\nThis shows only what has a browser test. Each picture is the screen at the end of its test. Pictures are removed after the pull request is closed." end)' <<<"$tests")

  old=$(gh api --paginate "repos/$REPO/issues/$PR/comments?per_page=100" --jq '.[] | select(.user.login == "github-actions[bot]"
    and (.body // "" | startswith($ENV.MARK) and (contains("<!-- gh-aw") | not))) | .id')
  id=$(head -n1 <<<"$old")
  if [[ -z $id ]]; then jq -n --arg b "$body" '{body: $b}' | gh api -X POST "repos/$REPO/issues/$PR/comments" --input - >/dev/null
  else jq -n --arg b "$body" '{body: $b}' | gh api -X PATCH "repos/$REPO/issues/comments/$id" --input - >/dev/null; fi
  echo "#$PR: $count pictures shown, $left_out left out."
}

cmd_clean() {
  remove_closed() {
    local n state
    for n in [0-9]*; do
      [[ $n =~ ^[0-9]+$ ]] || continue
      if ! state=$(gh api "repos/$REPO/pulls/$n" --jq .state 2>"$TMP/err"); then
        grep -q 'HTTP 404' "$TMP/err" || { cat "$TMP/err" >&2; return 1; }
        state=closed
      fi
      [[ $state == open ]] || { rm -rf "./$n"; echo "#$n: pictures removed."; }
    done
  }
  change_branch remove_closed
}

"cmd_${1:?publish or clean}" "${@:2}"
