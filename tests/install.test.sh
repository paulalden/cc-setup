#!/usr/bin/env bash
# Tests for install: each runs a copy of this repo in a home of its own, and
# clones stand-in mods from this disk, not GitHub.
#
#   bash tests/install.test.sh

# shellcheck source=tests/helpers.sh
source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh" || exit 1

for mod in cc-readable-transcript cc-code-map cc-context-bar; do
  git init -q "$work/github/$mod"
  git -C "$work/github/$mod" commit -q --allow-empty -m first
done
git config --global "url.$work/github/.insteadOf" https://github.com/paulalden/

# An empty home that has only this repo in it, in the folder it expects.
new_home() {
  HOME=$(mktemp -d "$work/home.XXXXXX") || exit 1
  setup="$HOME/Personal/repos/cc-setup"
  settings="$HOME/.claude/settings.json"
  mkdir -p "$setup"
  cp -R "$repo/install" "$repo/claude" "$setup/"
}

# Sets only the highest colour that settings.json uses, the one install looks for.
highest=$(grep -o 'ansi256([0-9]*' "$repo/claude/settings.json" | sed 's/.*(//' | sort -n | tail -1)
add_kitty() {
  mkdir -p "$HOME/.config/kitty"
  echo "color$highest #44608a" >"$HOME/.config/kitty/kitty.conf"
}

# Makes the copy's settings.json name this home, as the real one names mine.
own_home() {
  sed "s#/Users/paul#$HOME#g" "$repo/claude/settings.json" >"$setup/claude/settings.json"
}

run() {
  out=$("$setup/install" 2>&1)
  rc=$?
}

backups() { find "$HOME/.claude/backups" -type f 2>/dev/null | wc -l | tr -d ' '; }
kind() { if [ -L "$1" ]; then echo link; elif [ -f "$1" ]; then echo file; else echo none; fi; }

# --- A new Mac, without my Kitty colours -------------------------------------

new_home
run
check 'new Mac: succeeds' "$rc" 0
for file in CLAUDE.md keybindings.json statusline-command.sh \
  hooks/context-mode-cache-heal.mjs skills/pr-summary; do
  check "new Mac: $file is a link to the repo" \
    "$(readlink "$HOME/.claude/$file")" "$setup/claude/$file"
  check "new Mac: $file is there" "$([ -e "$HOME/.claude/$file" ] && echo yes)" yes
done
check 'new Mac: settings.json is a copy' "$(kind "$settings")" file
check 'new Mac: settings.json is JSON' "$(jq -r type "$settings")" object
lacks 'new Mac: no Kitty colours' "$(cat "$settings")" 'ansi256('
check 'new Mac: the standard theme' "$(jq -r .theme "$settings")" custom:cc-readable-transcript:nord
lacks 'new Mac: no path in my home' "$(cat "$settings")" /Users/paul
check 'new Mac: paths are in this home' \
  "$(jq -r '.permissions.additionalDirectories[1]' "$settings")" "$HOME/.claude/decisions"
check 'new Mac: all the permissions are kept' \
  "$(jq -c '.permissions | .allow, .deny' "$settings")" \
  "$(jq -c '.permissions | .allow, .deny' "$repo/claude/settings.json")"
for mod in cc-readable-transcript cc-code-map cc-context-bar; do
  check "new Mac: $mod is cloned" "$([ -d "$HOME/Personal/repos/$mod/.git" ] && echo yes)" yes
done
has 'new Mac: says the ExamTrack skills are left out' "$out" 'No claude-shared'
check 'new Mac: the plugins are where settings.json says' \
  "$(jq -r .env.CLAUDE_CODE_PLUGIN_DIRS "$settings" | tr : '\n' | sed "s#^~#$HOME#" |
    while IFS= read -r folder; do [ -d "$folder" ] || echo "$folder"; done)" ''
check 'new Mac: nothing to back up' "$(backups)" 0

run
check 'again: succeeds' "$rc" 0
lacks 'again: links nothing' "$out" Linked
lacks 'again: writes nothing' "$out" Wrote
check 'again: backs nothing up' "$(backups)" 0

echo '{"theme":"mine"}' >"$settings"
run
check 'edited copy: written again' "$(jq -r .theme "$settings")" custom:cc-readable-transcript:nord
check 'edited copy: yours is backed up' \
  "$(cat "$HOME"/.claude/backups/*/settings.json)" '{"theme":"mine"}'

# --- Files of your own -------------------------------------------------------

new_home
mkdir -p "$HOME/.claude/skills/pr-summary"
echo 'my rules' >"$HOME/.claude/CLAUDE.md"
echo 'my skill' >"$HOME/.claude/skills/pr-summary/SKILL.md"
run
check 'own files: CLAUDE.md is backed up' "$(cat "$HOME"/.claude/backups/*/CLAUDE.md)" 'my rules'
check 'own files: a skill is backed up' \
  "$(cat "$HOME"/.claude/backups/*/skills/pr-summary/SKILL.md)" 'my skill'
check 'own files: replaced by links' "$(kind "$HOME/.claude/CLAUDE.md")" link

new_home
mkdir -p "$HOME/.claude" "$HOME/elsewhere"
echo 'my notes' >"$HOME/.claude/skills"
ln -s "$HOME/elsewhere" "$settings"
run
check 'own files: a file where a folder goes is no error' "$rc" 0
check 'own files: that file is backed up' "$(cat "$HOME"/.claude/backups/*/skills)" 'my notes'
check 'own files: a link to a folder is replaced' "$(kind "$settings")" file
check 'own files: nothing goes in that folder' "$(ls "$HOME/elsewhere")" ''

# --- Kitty colours -----------------------------------------------------------

new_home
add_kitty
run
check 'Kitty, another home: a copy' "$(kind "$settings")" file
has 'Kitty, another home: Kitty colours are kept' "$(cat "$settings")" 'ansi256('
lacks 'Kitty, another home: no path in my home' "$(cat "$settings")" /Users/paul

new_home
own_home
run
check 'my home, no Kitty: a copy' "$(kind "$settings")" file
add_kitty
run
check 'my home, Kitty: a link' "$(readlink "$settings")" "$setup/claude/settings.json"
check 'my home, Kitty: the copy is backed up' "$(backups)" 1
before=$(cksum <"$setup/claude/settings.json")
mv "$HOME/.config/kitty" "$HOME/kitty-gone"
run
check 'Kitty gone: a copy again' "$(kind "$settings")" file
check "Kitty gone: the repo's file is untouched" "$(cksum <"$setup/claude/settings.json")" "$before"

# --- ExamTrack's skills ------------------------------------------------------

new_home
shared="$HOME/Personal/repos/claude-shared/main/skills"
for skill in examtrack-code-style grill-me iterate pr-merge rate-project; do
  mkdir -p "$shared/$skill"
  echo theirs >"$shared/$skill/SKILL.md"
done
mkdir -p "$HOME/.claude/skills/iterate"
echo mine >"$HOME/.claude/skills/iterate/SKILL.md"
run
check 'skills: copied' "$(cat "$HOME/.claude/skills/rate-project/SKILL.md")" theirs
has 'skills: one that is gone is named' "$out" 'no skill called diagnose'
check 'skills: one that is gone is no error' "$rc" 0
check 'skills: one you have is kept' "$(cat "$HOME/.claude/skills/iterate/SKILL.md")" mine

new_home
mkdir -p "$HOME/elsewhere"
mv "$work"/home.*/Personal/repos/claude-shared "$HOME/elsewhere/"
export CLAUDE_SHARED="$HOME/elsewhere/claude-shared/main"
run
unset CLAUDE_SHARED
check 'skills: from the folder in CLAUDE_SHARED' \
  "$(cat "$HOME/.claude/skills/grill-me/SKILL.md")" theirs

# --- What the README and install say -----------------------------------------

undo=$(sed -n '/^## Undoing it/,/^## Without/p' "$repo/README.md")
for file in $(cd "$HOME/.claude" && find . -type l | sed 's#^\./##') settings.json; do
  has "README: undoing it removes $file" "$undo" " $file"
done

skills=$(sed -n 's/^SHARED_SKILLS=(\(.*\))$/\1/p' "$repo/install")
for skill in $skills; do
  has "README: names the skill $skill" "$(cat "$repo/README.md")" "\`$skill\`"
done

# --- When something is missing -----------------------------------------------

new_home
mv "$work/github/cc-code-map" "$work/github/away"
run
check 'clone fails: exits with an error' "$rc" 1
has 'clone fails: names the mod' "$out" "Couldn't clone cc-code-map"
lacks 'clone fails: not called done' "$out" 'Done.'
check 'clone fails: the rest is set up' "$(kind "$settings")" file
has 'clone fails: carries on to the skills' "$out" 'No claude-shared'
mv "$work/github/away" "$work/github/cc-code-map"
run
check 'clone fails: running it again finishes' "$rc" 0

for tool in jq git; do
  new_home
  mkdir -p "$work/without-$tool"
  for keep in bash dirname date jq git; do
    [ "$keep" = "$tool" ] || ln -s "$(command -v "$keep")" "$work/without-$tool/$keep"
  done
  out=$(PATH="$work/without-$tool" "$BASH" "$setup/install" 2>&1)
  check "no $tool: stops" "$?" 1
  has "no $tool: says what to install" "$out" "Install $tool first"
  check "no $tool: changes nothing" "$([ -e "$HOME/.claude" ] && echo changed)" ''
done

# --- This repo in another folder ---------------------------------------------

new_home
own_home
add_kitty
mkdir "$HOME/code"
mv "$setup" "$HOME/code/"
setup="$HOME/code/cc-setup"
run
check 'another folder: works' "$rc" 0
check 'another folder: a copy, even on my Mac' "$(kind "$settings")" file
lacks 'another folder: the usual one is not named' "$(jq '.env, .hooks' "$settings")" Personal/repos
check 'another folder: the plugins are where settings.json says' \
  "$(jq -r .env.CLAUDE_CODE_PLUGIN_DIRS "$settings")" \
  "$HOME/code/cc-readable-transcript:$HOME/code/cc-code-map:$HOME/code/cc-setup/claude/plugins/timestamps:$HOME/code/cc-context-bar"
check 'another folder: the mods are there' "$([ -d "$HOME/code/cc-code-map/.git" ] && echo yes)" yes

for folder in 'my code/cc-setup' code/setup; do
  new_home
  mkdir -p "$HOME/$(dirname "$folder")"
  mv "$setup" "$HOME/$folder"
  setup="$HOME/$folder"
  run
  check "$folder: refused" "$rc" 1
  check "$folder: changes nothing" "$([ -e "$HOME/.claude" ] && echo changed)" ''
done

finish
