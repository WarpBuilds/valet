---
name: park
description: Park the current work so it can be picked up months later in a new chat. Writes a self-contained handoff document to ~/valet, saves the task's code to a valet/<ticket> branch without touching the checkout, and gives a ticket. Also `list` and `search <words>`. Use when the user asks to park, shelve or pause work.
argument-hint: "[reason] | list | search <words>"
---

# Valet: park

Valet takes work from the user, parks it under a ticket, and brings it back later with the pickup skill. The ticket is the document's file name without `.md`. `snapshot.sh` and `index.py` are in the same folder as this file. Call them by that folder's absolute path.

Arguments: `$ARGUMENTS`. In an agent that does not fill this in, use the text the user typed after the command.

- `list`: run `python3 <this folder>/index.py` and show the table. Stop.
- `search <words>`: run `grep -i -l -F -e <word> -e <word> ... "$DIR"/*.md`, skipping INDEX.md. For each match show the title, status, updated date and the best matching line. Stop.
- Anything else is the reason for parking, and no argument means no stated reason. Park the work as described below.

`DIR` is `$VALET_DIR`, an absolute path outside every repository, or `~/valet` when it is not set. Each item is one file, `<ticket>.md`. `INDEX.md` is generated from the front matter of those files. `sessions/` keeps copies of agent transcripts and is ignored by git.

The reader of the document is a capable agent three months from now, in a new chat, with no memory of this one. The original conversation may be gone. Optimise every line for that reader.

## 1. Find an existing document

1. If `$DIR/.git` does not exist, run `mkdir -p "$DIR/sessions" && git -C "$DIR" init -q && printf '\nsessions/\n' >> "$DIR/.gitignore"`.
2. If this conversation began with a pickup, update that document.
3. Otherwise search `$DIR/*.md` for this session ID, the branch names, PR numbers and the main keywords of the work. Update the one clear match. When two or more could be this work, ask which one. When nothing matches, make a new file. Choose a short, searchable ticket of lowercase letters, digits and dashes, never `index`.

## 2. Reconstruct the real state

Read back through the whole conversation. Collect the goal and why it matters, the decisions and their reasons, what was tried and why it failed, what the user said about priorities, and the open questions.

Then check that against reality. Do not trust the conversation alone.

- For every repository or worktree the work touched, run `git status --short --branch`, `git log --oneline @{upstream}..HEAD` (or against the default branch when there is no upstream), `git stash list` and `git worktree list`. Note the default branch and its SHA (`git rev-parse origin/<default branch>`).
- Open the files that the conversation says were changed, and confirm the change is there.
- For GitHub remotes, run `gh pr list --head <branch> --state all --json number,url,state,isDraft`.
- Sort every item into one of these groups: done and verified, partly done, agreed but not started, proposed but not agreed, abandoned, or undecided. Say how each "done" was verified.

## 3. Record where the work came from

Fill in only values you read from the runtime or from files. Never guess an ID or a command. Write "not available" when a value is missing.

**Claude Code**
- Session ID: `$CLAUDE_CODE_SESSION_ID`. Transcript: `ls ~/.claude/projects/*/"$CLAUDE_CODE_SESSION_ID".jsonl`.
- Session name, and older session IDs of the same process (for example from before `/clear`): `~/.claude/sessions/$CLAUDE_PID.json`, fields `name` and `formerNames[].sessionId`.
- Subagent transcripts: the `subagents/` folder next to the transcript, in a folder named after the session ID. List only those whose results the work used.
- Resume command: `cd <working directory> && claude --resume <session ID>`. Confirm that `claude --help` still lists `--resume`.
- Claude Code deletes transcripts after `cleanupPeriodDays` (30 days unless set in `~/.claude/settings.json`). Write this into the document.

**Codex**
- Thread ID: `$CODEX_THREAD_ID`. Transcript: `ls ~/.codex/sessions/*/*/*/*"$CODEX_THREAD_ID".jsonl`. Its first line holds `cwd`, and `parent_thread_id` for forked threads and subagents.
- Resume command: `cd <working directory> && codex resume <thread ID>`. Confirm with `codex resume --help`.

**Other agents**: use what the runtime exposes.

Keep earlier sessions listed in the document. Add the current one in date order with one line about what it contributed.

## 4. Save the code

Do this for every repository that holds work for this task. Skip it for ideas, research and discussions.

1. List the changed paths: modified, deleted, untracked, and those in unpushed commits. Decide for each path whether it belongs to this task, using what the conversation changed. Leave out unrelated work and never use "everything". When it is unclear whether a path belongs, and the wrong choice would lose work or publish someone else's changes, ask. When HEAD holds unpushed commits that are not this task's, do not run the script. Ask.
2. Run `<this folder>/snapshot.sh <repo dir> <ticket> <previous> <task paths...>`. `<previous>` is the snapshot SHA this document recorded at the last park, or `-` for a first park. The script builds one commit from HEAD plus those paths, pushes it to `valet/<ticket>` on `origin` and verifies that the remote has it. It leaves the checked-out branch, the index and the working tree alone, never force-pushes, and refuses files that look like secrets. A path with both staged and unstaged changes is saved as its working copy. When the script says the branch is somewhere else, the name belongs to other work. Choose another ticket.
3. Do not push the current branch or open a PR unless the user asks. A push to a PR branch starts CI and notifies reviewers. Existing PRs stay as they are. Record their numbers and links.
4. When the script fails, keep going and still write the document. Record what is only local (paths, branch, unpushed SHAs, `refs/valet/<ticket>` when the script made it), the error, and the exact retry command the script printed.
5. Stashes are not saved. When one belongs to the task, name it in the document as local only.

## 5. Write the document

Re-read the document just before writing, in case another session changed it. Use the template below. Leave out sections that do not apply. Keep the reasoning, not the transcript. Write exact names, paths, SHAs, links and commands. Never write "as discussed". Never write a secret.

When updating, keep earlier decisions. Do not delete a decision that changed. Mark it "(replaced on <date>: <new decision>)". Refresh the status, the remaining work and the artifacts. Add one line to the park history about what changed since the last park. Set `updated`. `status` is one of `parked`, `resumed`, `done` and `dropped`.

```markdown
---
title: <concise, searchable name>
status: parked
project: <repository or area, or none>
tags: [<tag>, <tag>]
created: <YYYY-MM-DD>
updated: <YYYY-MM-DD>
summary: <one line: what it is and where it stands>
---

# <title>

## Objective
<What we were trying to do and why it matters.>

## Background
<Only the context needed to understand the problem.>

## Current status
- Done and verified: <item> (verified by <how>)
- Partly done: <item>, <what is missing>
- Agreed, not started: <item>
- Proposed, not agreed: <item>
- Undecided: <question>

## Key decisions
- <decision>. Why: <reason>. Trade-off: <cost>.

## Approaches explored
- <approach>: <result>. Abandoned because <reason>.

## Remaining work
Only agreed actions, in the recommended order.
1. <specific action>

## Blockers and dependencies
- <blocker>. Revisit when <condition that makes this worth picking up>.

## Artifacts
| What | Where |
|---|---|
| Saved code | <remote url>, branch `valet/<ticket>` at `<snapshot sha>` (HEAD `<sha>` on `<branch>` plus uncommitted task files) |
| Default branch when parked | `<name>` at `<sha>` |
| Pull request | <url> (<state>) |
| Files | `<path>`: <role> |
| Documents | <link> |

## Verification
- Tested: <what, how, result>
- Known issues: <issue>
- Not verified: <assumption>

## Reason for parking
<The argument, or what the conversation said. Leave the section out when unknown.>

## How to resume
1. In a new chat, pick up Valet ticket `<ticket>` (for example `/valet:pickup <ticket>`).
2. Get the code from any clone of `<remote url>`, or a fresh one: `git fetch origin valet/<ticket>`, then `git worktree add <path> -b <branch> <snapshot sha>`.
3. See what changed since parking: `git log --oneline <default branch sha>..origin/<default branch> -- <paths>`, plus the PR and blocker checks.
4. First action: <exactly what to do first>.

## Sessions
| Date | Agent | Session ID | Working directory | Contribution |
|---|---|---|---|---|
| <date> | <agent and version> | `<id>` | `<path>` (worktree of `<repo>`, branch `<branch>`) | <what this session did> |

- Resume: `<resume command>`.
- Transcript copy: `<DIR>/sessions/<id>.jsonl`. If the original `<transcript path>` is gone, copy the file back to that path before resuming. The copy ends in the middle of the park turn, so the resumed session may think parking did not finish. It did, and this document is the result.
- Related: <parent, earlier or subagent session IDs and what each did>.

## Park history
- <YYYY-MM-DD>: parked by <agent> session `<id>`. <What changed since the last park.>
```

## 6. Index and commit

Run `python3 <this folder>/index.py >/dev/null`, then `git -C "$DIR" add .gitignore INDEX.md <ticket>.md && git -C "$DIR" commit -q -m "valet: park <ticket>" -- .gitignore INDEX.md <ticket>.md`. Name the files in the commit too, because other sessions may be parking into the same folder at the same time. When the folder has a remote, run `git -C "$DIR" push -q`. When the push fails, say so. The commit stays local and goes out with the next park. When a sandbox blocks git here, skip the commit and say so. The document is still saved.

Last, run `mkdir -p "$DIR/sessions"` and copy the transcript to `$DIR/sessions/<session ID>.jsonl`, replacing any older copy. Doing this last keeps as much of the park turn in the copy as possible. The copy stays on this machine. Never commit it or upload it, because transcripts can hold secrets.

## 7. Reply

Keep it short:
- What was parked, in one line.
- The ticket and the document's path.
- What GitHub now has: repository, branch and SHA, or "nothing, no code".
- Anything that could not be saved, why, and how to recover it.
- The recommended next step.
- How to resume: pick up the ticket, and the native resume command from the Sessions section.
