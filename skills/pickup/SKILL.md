---
name: pickup
description: Bring back work parked with Valet. Finds the ticket's handoff document in ~/valet, checks what changed since, restores the code and continues where the work stopped. Use when the user asks to pick up, resume or unpark parked work. The built-in /resume is different. It reopens a whole session.
argument-hint: "<ticket or words>"
---

# Valet: pickup

Arguments: `$ARGUMENTS`, a ticket or search words. In an agent that does not fill this in, use the text the user typed after the command.

`DIR` is `$VALET_DIR`, or `~/valet` when it is not set. `index.py` is in the `park` folder next to this skill's folder.

## 1. Find the item

- When the argument is a ticket (lowercase letters, digits and dashes) and `$DIR/<ticket>.md` exists, use it.
- Otherwise search with `grep -i -l -F -e <word> -e <word> ... "$DIR"/*.md`, skipping INDEX.md. Prefer matches in the title, summary and tags. When one item clearly matches, use it. When several could match, show their title, project, status and updated date, and ask. When nothing matches, say so and show the output of `index.py`.
- With no argument, show the output of `index.py` and ask which item to resume.

## 2. Read it

Read the whole document. Then read the files, documents and PRs that the first remaining step depends on. When the document leaves a gap, search the transcript copy in `$DIR/sessions/<session ID>.jsonl` for the missing detail. Do not read the whole transcript.

## 3. Check what changed since it was parked

The document describes the world on its `updated` date. Check each fact the next steps depend on, and keep a short list of what differs.

- Repositories: `git fetch`. Does `valet/<ticket>` still exist at the recorded snapshot SHA? Does the original branch exist? Has the default branch moved in the files this work touches (`git log --oneline <recorded default branch sha>..origin/<default branch> -- <paths>`)?
- Original working directory or worktree: does it still exist, which branch is it on, and does it have uncommitted changes?
- PRs: `gh pr view <number> --json state,isDraft,reviewDecision,mergedAt,headRefOid` and new review comments.
- Blockers: check each "revisit when" condition that can be checked.
- Session: is the original transcript still at its recorded path? If not, is the copy in `sessions/` there?

## 4. Restore the code

Skip this for items without code.

- When the original worktree still exists, is on the recorded branch and holds the recorded changes, work there.
- Otherwise, in any clone of the recorded remote (or a fresh clone), run `git fetch origin valet/<ticket>` and `git worktree add <path> -b <branch> <recorded snapshot sha>`. Use the original branch name when it no longer exists locally, else `<ticket>`. The top commit "valet: <ticket>" holds the work that was uncommitted when parked. Leave it as a commit.
- Never discard local changes, never force-push, and never switch the branch of a checkout that has other changes in it. Ask instead.
- When the code cannot be restored, say what is missing and how the document says to recover it.

## 5. Update the document

Set `status: resumed` and `updated`. Add this session to the Sessions table. Add a park history line such as "resumed by <agent> session `<id>`. <What had changed.>". Correct any fact in the document that is now wrong, keeping the old one marked "(was <old fact> when parked)". Then run `python3 <index.py path> >/dev/null && git -C "$DIR" add INDEX.md <ticket>.md && git -C "$DIR" commit -q -m "valet: pickup <ticket>" -- INDEX.md <ticket>.md`. When the folder has a remote, also run `git -C "$DIR" push -q`, and say so if it fails.

## 6. Report, then continue

Report in a few lines:
- The objective, in one sentence.
- Where the work stands.
- What changed since it was parked.
- Where the code is now.
- The first action.

Then continue with the first step of Remaining work. Ask first when that step pushes, deploys or spends money, or when the changes found in step 3 make the plan doubtful.

When the work is parked again later, the park skill updates this same document, and the snapshot SHA recorded in it is the `<previous>` argument for `snapshot.sh`.
