# Valet

Valet parking for AI coding sessions. Hand over the work you have to pause, get a ticket, and get it back months later in a new chat, with its code, decisions and next step.

```
/valet:park Waiting for the new auth API
  → ticket: auth-refresh-tokens

three months later, in a new chat:

/valet:pickup auth-refresh-tokens
  → reads the handoff, checks what changed since, restores the code and carries on
```

## What a park saves

- **One Markdown handoff** in `~/valet/<ticket>.md`: the objective, what is done and verified, decisions and why, what was tried and failed, remaining work, blockers, how to resume, and the original session's ID and resume command. It is written for an agent with no memory of the conversation.
- **The code** on a branch `valet/<ticket>` on `origin`: HEAD plus only this task's files, as one commit. Your checkout, staged files, current branch and pull requests are not touched. It never force-pushes, never opens a PR, and refuses files that look like secrets.
- **An index** of everything parked, `~/valet/INDEX.md`. If `~/valet` has a git remote (a private repository is a good idea), each park pushes it.

Ideas and discussions without code work too.

## Install

Claude Code:

```
/plugin marketplace add satyamporwal04/valet
/plugin install valet@valet
```

Codex: copy or link `skills/park` and `skills/pickup` into `~/.agents/skills/`, then use `$park` and `$pickup`.

## Use

| Command | What it does |
|---|---|
| `/valet:park` | Parks the current work and gives a ticket |
| `/valet:park <reason>` | Same, with the reason for parking |
| `/valet:park list` | Lists everything parked |
| `/valet:park search <words>` | Finds parked work |
| `/valet:pickup <ticket or words>` | Brings the work back and continues |

Parking the same work again updates the same document and keeps earlier decisions. `VALET_DIR` moves the store away from `~/valet`.

## Limits

- Claude Code deletes session transcripts after 30 days by default. Valet keeps a local copy in `~/valet/sessions/` (never committed), so the original session can still be resumed later. The handoff document does not need it.
- The secret check is a short list of common key patterns, not a full scanner.
- A repository needs a remote named `origin` and at least one commit. Stashes are not saved.
- The built-in `/resume` reopens a whole session. Pickup restores the work from the document instead.

## Develop

`./test.sh` checks the scripts against local bare repositories. To try the plugin without installing it, run `claude --plugin-dir .`.

## License

MIT
