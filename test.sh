#!/usr/bin/env bash
# Self-check for snapshot.sh and index.py. Uses local bare repositories as remotes, never the network.
set -euo pipefail
here=$(cd "$(dirname "$0")/skills/park" && pwd)
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
failures=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; failures=$((failures + 1)); fi; }
snap() { if "$here/snapshot.sh" "$@" >"$root/out" 2>"$root/err"; then code=0; else code=$?; fi; }
tip() { git ls-remote origin "refs/heads/valet/$1" | cut -f1; }

git init -q --bare -b main "$root/remote.git"
git clone -q "$root/remote.git" "$root/work" 2>/dev/null
cd "$root/work"
printf 'one\n' >a.txt; printf 'b\n' >b.txt; printf 'c\n' >c.txt; printf 'd\n' >d.txt
git add . && git commit -q -m init && git push -q origin main
git switch -q -c feat
printf 'two\n' >>a.txt && git commit -q -am "local only"
printf 'task\n' >>b.txt; printf 'other\n' >>c.txt; printf 'new\n' >new.txt; printf 'junk\n' >junk.txt
printf 'staged\n' >>d.txt && git add d.txt
before_status=$(git status --porcelain); before_index=$(git diff --cached)

snap "$root/work" demo - b.txt new.txt
tip1=$(tip demo)
check "mixed changes: snapshot succeeds" '[ $code -eq 0 ] && grep -q "saved=.* valet/demo $tip1" "$root/out"'
check "keeps the unpushed commit" '[ "$(git rev-parse "$tip1^")" = "$(git rev-parse HEAD)" ]'
check "includes the task files" '[ "$(git show "$tip1:b.txt")" = "$(printf "b\ntask")" ] && git show "$tip1:new.txt" >/dev/null'
check "leaves out unrelated files" '[ "$(git show "$tip1:c.txt")" = c ] && ! git show "$tip1:junk.txt" >/dev/null 2>&1 && [ "$(git show "$tip1:d.txt")" = d ]'
check "checkout, index and working tree unchanged" '[ "$(git branch --show-current)" = feat ] && [ "$(git status --porcelain)" = "$before_status" ] && [ "$(git diff --cached)" = "$before_index" ]'

snap "$root/work" demo - b.txt
check "refuses a first park when the branch already exists" '[ $code -eq 71 ] && [ "$(tip demo)" = "$tip1" ]'
snap "$root/work" demo 0000000000000000000000000000000000000000 b.txt
check "refuses a park from a stale or foreign SHA" '[ $code -eq 71 ]'

printf 'more\n' >>b.txt
snap "$root/work" demo "$tip1" b.txt new.txt
tip2=$(tip demo)
check "second park fast-forwards" '[ $code -eq 0 ] && [ "$tip2" != "$tip1" ] && git merge-base --is-ancestor "$tip1" "$tip2"'

git stash -q && git reset -q --hard HEAD~1 && printf 'three\n' >>a.txt && git commit -q -am "rewritten history" && git stash pop -q
snap "$root/work" demo "$tip2" b.txt new.txt
tip3=$(tip demo)
check "park after rewritten history keeps the old tip without force" '[ $code -eq 0 ] && git merge-base --is-ancestor "$tip2" "$tip3" && git merge-base --is-ancestor HEAD "$tip3"'

git clone -q "$root/remote.git" "$root/clean" 2>/dev/null
snap "$root/clean" clean -
check "a clean checkout still saves HEAD" '[ $code -eq 0 ] && [ "$(tip clean)" = "$(git -C "$root/clean" rev-parse HEAD)" ]'

{ echo 'key = AKIAABCDEFGHIJKLMNOP'; seq 1 200000; } >leak.txt
snap "$root/work" demo "$tip3" leak.txt
check "refuses a secret at the top of a large file" '[ $code -eq 68 ] && [ "$(tip demo)" = "$tip3" ]'
rm leak.txt

printf 'X=1\n' >.env
snap "$root/work" demo "$tip3" .env
check "refuses a .env file" '[ $code -eq 67 ]'
git add .env && git commit -q -m "env in history" && git rm -q --cached .env && git commit -q -m "untrack env"
snap "$root/work" demo "$tip3" b.txt
check "refuses a .env file inside an unpushed commit" '[ $code -eq 67 ] && [ "$(tip demo)" = "$tip3" ]'
git reset -q --hard HEAD~2 && rm -f .env && printf 'task\nmore\n' >>b.txt

git init -q --bare "$root/locked.git"
printf '#!/bin/sh\necho "protected by test" >&2\nexit 1\n' >"$root/locked.git/hooks/pre-receive" && chmod +x "$root/locked.git/hooks/pre-receive"
git remote set-url origin "$root/locked.git"
snap "$root/work" demo - b.txt
check "rejected push keeps the snapshot locally" '[ $code -eq 70 ] && git rev-parse -q --verify refs/valet/demo >/dev/null && grep -q "retry:" "$root/err"'
check "rejected push leaves the working tree alone" '[ "$(git branch --show-current)" = feat ] && grep -q more b.txt'

git remote set-url origin "$root/missing.git"
snap "$root/work" demo - b.txt
check "unreachable remote fails clearly" '[ $code -eq 69 ]'

snap "$root/work" index - b.txt
check "refuses the ticket index" '[ $code -eq 64 ]'

mkdir "$root/valet"
printf -- '---\ntitle: Old idea\nstatus: parked\nproject: none\nupdated: 2026-01-02\nsummary: has a | pipe\n---\n# Old\n' >"$root/valet/old-idea.md"
printf -- '---\ntitle: New work\nstatus: resumed\nproject: pangea\nupdated: 2026-12-19\nsummary: newest\n---\n' >"$root/valet/new-work.md"
VALET_DIR="$root/valet" python3 "$here/index.py" >/dev/null
check "index lists newest first" '[ "$(grep -c "^| [pr]" "$root/valet/INDEX.md")" = 2 ] && grep "^| [pr]" "$root/valet/INDEX.md" | head -1 | grep -q "New work"'
check "index escapes pipes" 'grep -q "has a \\\\| pipe" "$root/valet/INDEX.md"'
chmod a-w "$root/valet"; rm -f "$root/valet/INDEX.md" 2>/dev/null || true
check "listing works in a read-only folder" 'VALET_DIR="$root/valet" python3 "$here/index.py" | grep -q "New work"'
chmod u+w "$root/valet"

echo "$failures failed"
[ "$failures" -eq 0 ]
