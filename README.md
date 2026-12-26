# cc-setup

My Claude Code setup, on its own so it can move to a new Mac without the rest
of my [dotfiles](https://github.com/paulalden/dotfiles).

## Install

You need git, [Claude Code](https://code.claude.com/docs) and `jq`.

```bash
git clone https://github.com/paulalden/cc-setup.git ~/Personal/repos/cc-setup
~/Personal/repos/cc-setup/install
```

Then restart Claude Code and sign in. Keep the repo in that folder, because
`settings.json` names it.

- **Safe to run again:** it skips what's already done.
- **Your old files:** anything it replaces is moved to `~/.claude/backups/`.

## What's inside

| In `claude/` | What it does |
| --- | --- |
| `CLAUDE.md` | My rules for every project |
| `settings.json` | Permissions, hooks, plugins and colours |
| `colours-standard.json` | Colours for a Mac without my Kitty setup |
| `keybindings.json` | `Ctrl+G` moves in and out of the panel above the prompt |
| `statusline-command.sh` | The status line |
| `hooks/` | Repairs the context-mode plugin's cache |
| `plugins/timestamps/` | `/timestamps`: a timeline of the session |
| `skills/pr-summary/` | `/pr-summary`: a short list of the PRs just opened |

These are links, so an edit in either place changes both. The exception is
`settings.json` on a Mac without my Kitty setup, below.

## What it fetches

- **Two mods:** [cc-readable-transcript](https://github.com/paulalden/cc-readable-transcript)
  and [cc-code-map](https://github.com/paulalden/cc-code-map).
- **ExamTrack's skills:** copied from their private `claude-shared` repo, if
  it's at `~/Personal/repos/claude-shared/main`. Set `CLAUDE_SHARED` to use
  another folder. To update a skill, delete it from `~/.claude/skills/` and
  run `install` again.

## Without my dotfiles

- **tmux alerts:** those hooks do nothing.
- **Colours:** `install` writes `~/.claude/settings.json` as a copy, with
  standard colours in place of my Kitty ones. After a `git pull`, run
  `install` again to update it. Your old copy is moved to the backups.
- **tmux:** for exact colours, add `set -as terminal-overrides ',*:RGB'` to
  `tmux.conf`.

## Keep out of this repo

It's public. Logins, tokens and private settings go in
`~/.claude/settings.local.json`, which isn't tracked.
