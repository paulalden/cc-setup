# cc-setup

My Claude Code setup, on its own so it can move to a new Mac without the rest
of my [dotfiles](https://github.com/paulalden/dotfiles). Their installer runs
this one, so you only need one of the two.

## Install

You need git, [Claude Code](https://code.claude.com/docs) and `jq`. One hook also
uses Node, and is skipped without it.

```bash
git clone https://github.com/paulalden/cc-setup.git ~/Personal/repos/cc-setup
~/Personal/repos/cc-setup/install
```

Then restart Claude Code and sign in. Type `/timestamps` to check it worked: you
should see a timeline of the session.

- **Another folder is fine:** the mods go next to it. Keep the name `cc-setup`,
  and avoid spaces and symbols in the path. If you move it, run `install` again.
- **Safe to run again:** it skips what's already done.
- **Your old files:** anything it replaces is moved to `~/.claude/backups/`.

## What's inside

| In `claude/` | What it does |
| --- | --- |
| `CLAUDE.md` | My rules for every project, and some for my job at ExamTrack |
| `settings.json` | Permissions, hooks, plugins, colours, and notes on ExamTrack's repos |
| `colours-standard.json` | Colours for a Mac without my Kitty setup |
| `keybindings.json` | `Ctrl+G` moves in and out of the panel above the prompt |
| `statusline-command.sh` | The status line |
| `hooks/` | Repairs the context-mode plugin's cache. Written by that plugin, not me |
| `plugins/timestamps/` | `/timestamps`: a timeline of the session |
| `skills/pr-summary/` | `/pr-summary`: a short list of the PRs just opened |

`install` links these into `~/.claude/`, so an edit in either place changes both.
Three are different:

- **`settings.json`:** a link on my Mac, and [a copy on any other](#without-my-dotfiles).
- **`plugins/timestamps/`:** used from here. `settings.json` says where it is.
- **`colours-standard.json`:** only `install` reads it.

## What it fetches

- **Two mods:** [cc-readable-transcript](https://github.com/paulalden/cc-readable-transcript)
  and [cc-code-map](https://github.com/paulalden/cc-code-map).
- **ExamTrack's skills:** copied from their private `claude-shared` repo, if
  it's next to this one, in `claude-shared/main`. Set `CLAUDE_SHARED` to use
  another folder. They are `diagnose`, `examtrack-code-style`, `grill-me`,
  `iterate`, `pr-merge` and `rate-project`.

It doesn't fetch [Impeccable](https://impeccable.style), a design checker for
web pages. `settings.json` has its hooks, which do nothing without it. To add it:
`npx impeccable install --providers=claude --scope=global --no-hooks`.

If a download fails, `install` sets up the rest and says so. Run it again to
finish.

## Updating

```bash
cd ~/Personal/repos
git -C cc-setup pull
git -C cc-readable-transcript pull
git -C cc-code-map pull
cc-setup/install
```

`install` doesn't touch an ExamTrack skill you already have. To update one,
delete it from `~/.claude/skills/` first.

## Undoing it

1. Remove what `install` put in `~/.claude/`:

   ```bash
   cd ~/.claude
   rm CLAUDE.md settings.json keybindings.json statusline-command.sh
   rm hooks/context-mode-cache-heal.mjs skills/pr-summary
   ```

2. Move your old files back from `~/.claude/backups/cc-setup-…/`. The name ends
   with the date and time.
3. Delete any ExamTrack skills you don't want from `~/.claude/skills/`.
4. Delete `cc-setup`, `cc-readable-transcript` and `cc-code-map` from
   `~/Personal/repos/`.

My dotfiles' `uninstall` does step 1 too.

## Without my dotfiles

- **tmux alerts:** they need scripts from my dotfiles, in
  `~/.config/tmux/scripts/`. Without them, those hooks do nothing.
- **My job's folders:** a few settings name ExamTrack folders. They do nothing on
  a Mac that doesn't have them.
- **Settings:** `~/.claude/settings.json` is a copy, not a link, unless the Mac
  has my username, my Kitty colours and this repo in `~/Personal/repos`. It has
  your folders in place of mine, and standard colours if Kitty lacks mine.
- **Updates:** `install` writes the copy again if it has changed. Your old one
  is moved to the backups.
- **tmux:** for exact colours, add `set -as terminal-overrides ',*:RGB'` to
  `tmux.conf`.

## Keep out of this repo

It's public, so never add logins or tokens.

- **Private settings:** put them in a project's own `.claude/settings.local.json`.
  Claude Code only reads that file in its own project.
- **Private variables:** set them in a shell file that isn't tracked.

## Tests

They run in a temporary home folder, so your own setup isn't touched. The hooks'
own scripts are tested too if `cc-code-map` and `dotfiles` are next to this repo.

```bash
bash tests/install.test.sh
bash tests/claude.test.sh
```

GitHub runs them on Linux and macOS, and checks the scripts with ShellCheck.

## Licence

[MIT](LICENSE)
