#!/usr/bin/env bash
# Saves HEAD plus the given working-tree paths as one commit on the branch valet/<ticket> on origin.
# The checked-out branch, the index and the working tree stay as they are. It never force-pushes.
# Usage: snapshot.sh <repo-dir> <ticket> <previous> [path ...]
# <previous> is the snapshot SHA recorded at the last park of this ticket, or - for a first park.
set -euo pipefail

[ $# -ge 3 ] || { echo "usage: snapshot.sh <repo-dir> <ticket> <previous> [path ...]" >&2; exit 64; }
repo=$1 ticket=$2 expected=$3
shift 3
case "$ticket" in '' | index | *[!a-z0-9-]*) echo "a ticket holds only lowercase letters, digits and dashes, and is not index: $ticket" >&2; exit 64 ;; esac
cd "$repo"
branch="valet/$ticket"

# shortcut: a repository without any commit cannot be saved. Commit once by hand first.
head=$(git rev-parse -q --verify HEAD) || { echo "the repository has no commit yet" >&2; exit 65; }
remote=$(git remote get-url --push origin 2>/dev/null) || { echo "the repository has no remote named origin" >&2; exit 66; }
shown=$(printf '%s' "$remote" | sed -E 's#//[^/@]*@#//#')

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export GIT_INDEX_FILE="$tmp/index"
git read-tree "$head"
[ $# -eq 0 ] || git add -A -- "$@"
tree=$(git write-tree)
unset GIT_INDEX_FILE

previous=
if listing=$(git ls-remote --exit-code "$remote" "refs/heads/$branch"); then
  previous=${listing%%[[:space:]]*}
elif [ $? -ne 2 ]; then
  echo "cannot reach origin ($shown)" >&2; exit 69
fi
# A branch with the same name that this ticket did not make, for example someone else's, is never built on.
[ "${previous:--}" = "$expected" ] || { echo "$branch on origin is at ${previous:-nothing}, not $expected. Choose another ticket or check who owns that branch." >&2; exit 71; }

# The previous snapshot stays an ancestor, so the push is always a fast-forward.
parents=(-p "$head")
if [ -n "$previous" ]; then
  git fetch -q "$remote" "refs/heads/$branch"
  git merge-base --is-ancestor "$previous" "$head" || parents+=(-p "$previous")
fi
if [ "$tree" = "$(git rev-parse "$head^{tree}")" ] && [ ${#parents[@]} -eq 2 ]; then
  commit=$head
else
  commit=$(git commit-tree "$tree" "${parents[@]}" -m "valet: $ticket")
fi

# shortcut: a short list of key patterns, not a full secret scanner. Commit messages and binary files are not checked.
secret='-----BEGIN [A-Z ]*PRIVATE KEY|AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{20,}|xox[abpr]-[A-Za-z0-9-]{10,}|AIza[0-9A-Za-z_-]{35}|(^|[^A-Za-z0-9])sk-(ant-|proj-)?[A-Za-z0-9_-]{20,}'
git log --format= --name-only --diff-merges=first-parent "$commit" --not --remotes=origin | sort -u >"$tmp/files"
while IFS= read -r file; do
  [ -n "$file" ] || continue
  case "$(basename "$file")" in
    .env.example | .env.sample | .env.template) ;;
    .env | .env.* | *.pem | *.key | *.p12 | id_rsa* | id_ed25519* | *credentials*.json)
      echo "nothing pushed: $file usually holds secrets" >&2; exit 67 ;;
  esac
  git log -p --format= --diff-merges=first-parent "$commit" --not --remotes=origin -- "$file" >"$tmp/diff"
  # Without -q the second grep reads to the end, so pipefail cannot turn a match into a failure.
  if grep '^+' "$tmp/diff" | grep -E -e "$secret" >/dev/null; then
    echo "nothing pushed: $file looks like it holds a secret" >&2; exit 68
  fi
done <"$tmp/files"

if ! git push -q "$remote" "$commit:refs/heads/$branch"; then
  git update-ref "refs/valet/$ticket" "$commit"
  printf 'push failed. The snapshot %s is kept in this repository as refs/valet/%s.\nretry: git -C %q push origin refs/valet/%s:refs/heads/%s\n' \
    "$commit" "$ticket" "$(git rev-parse --show-toplevel)" "$ticket" "$branch" >&2
  exit 70
fi
[ "$(git ls-remote "$remote" "refs/heads/$branch" | cut -f1)" = "$commit" ] || { echo "the push of $commit to $branch could not be verified on origin" >&2; exit 70; }

echo "repo=$(git rev-parse --show-toplevel)"
echo "branch=$(git branch --show-current)"
echo "head=$head"
echo "saved=$shown $branch $commit"
