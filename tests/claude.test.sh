#!/usr/bin/env bash
# Tests for what's in claude/: the JSON files, the hooks in settings.json, the
# status line and the timestamps plugin.
#
#   bash tests/claude.test.sh

# shellcheck source=tests/helpers.sh
source "$(dirname "${BASH_SOURCE[0]}")/helpers.sh" || exit 1

cd "$repo/claude" || exit 1
plain() { sed $'s/\e\\[[0-9;]*m//g'; }

# --- JSON --------------------------------------------------------------------

while IFS= read -r file; do
  check "$file is JSON" "$(jq -r type "$file" 2>&1)" object
done < <(find . -name '*.json')

for file in skills/*/SKILL.md; do
  front=$(sed -n '2,/^---$/p' "$file")
  has "$file has its name" "$front" "name: $(basename "$(dirname "$file")")"
  has "$file says when to use it" "$front" 'description: '
done

for rule in 'rm -rf*' 'rm -r*' 'git push --force*' 'git push -f*' 'git reset*' 'sudo *' \
  'rm -fR*' 'rm -vr*' 'rm -f -R*' 'find * -delete*' 'find * -exec rm*' 'rails db:drop*' 'rake db:drop*'; do
  check "blocked: $rule" \
    "$(jq --arg r "Bash($rule)" '.permissions.deny | index($r) != null' settings.json)" true
done

# Each standard colour replaces one that settings.json has.
check 'the standard colours match an option' "$(jq -rn \
  --slurpfile all settings.json --slurpfile standard colours-standard.json '
  $standard[0].pluginConfigs | to_entries[] | .key as $mod | .value.options | keys[]
  | select($all[0].pluginConfigs[$mod].options[.] == null)')" ''

# --- Hooks in settings.json --------------------------------------------------

# README: without the dotfiles and the plugins, the hooks do nothing.
mkdir -p "$HOME/.claude"
count=0
while IFS= read -r hook; do
  hook=$(jq -r . <<<"$hook")
  count=$((count + 1))
  out=$("$BASH" -c "$hook" <<<'{"tool_input":{"command":"ls"}}' 2>&1)
  check "quiet on a new Mac: $hook" "$? $out" '0 '
done < <(jq -c '.hooks[][].hooks[].command' settings.json)
check 'the hooks were found' "$([ "$count" -gt 5 ] && echo yes)" yes

# With the helpers there, each hook runs its own.
helpers="$HOME/.config/tmux/scripts $HOME/Personal/repos/cc-code-map/claude-hooks"
for file in $helpers; do mkdir -p "$file"; done
for file in "$HOME/.config/tmux/scripts/"{claude-notify,claude-pane-style}.sh \
  "$HOME/Personal/repos/cc-code-map/claude-hooks/"{commit-per-turn,plan-length-guard,plan-decision-note}.sh; do
  # shellcheck disable=SC2016 # the helper expands it
  printf '#!/bin/sh\necho "$(basename "$0")${1:+ $1}"\n' >"$file"
  chmod +x "$file"
done
ran() {
  jq -r --arg event "$1" '.hooks[$event][].hooks[].command | @base64' settings.json |
    while IFS= read -r hook; do "$BASH" -c "$(base64 -d <<<"$hook")" <<<'{}' 2>&1; done |
    paste -sd, -
}
check 'hooks: a session starts' "$(ran SessionStart)" 'claude-notify.sh working,claude-pane-style.sh on'
check 'hooks: Claude needs you' "$(ran Notification)" 'claude-notify.sh urgent'
check 'hooks: a turn ends' "$(ran Stop)" 'commit-per-turn.sh,claude-notify.sh done'
check 'hooks: before a tool' "$(ran PreToolUse)" 'claude-notify.sh working,plan-length-guard.sh'
check 'hooks: after a tool' "$(ran PostToolUse)" 'plan-decision-note.sh,claude-notify.sh working'
check 'hooks: a session ends' "$(ran SessionEnd)" 'claude-notify.sh clear,claude-pane-style.sh off'

# The real helpers, if their repos are next to this one, as they are on GitHub.
stand_in_home=$HOME
export HOME="$work/real" TMPDIR="$work"
mkdir -p "$HOME/Personal/repos" "$HOME/.config"
run_hook() { # event, the helper's name, input
  local hook
  hook=$(jq -r --arg e "$1" --arg n "$2" \
    'first(.hooks[$e][].hooks[].command | select(contains($n)))' settings.json)
  "$BASH" -c "$hook" <<<"$3" 2>&1
}

if [ -d "$repo/../cc-code-map" ]; then
  ln -s "$repo/../cc-code-map" "$HOME/Personal/repos/cc-code-map"
  plan() { jq -n --arg p "$1" --arg d "$work" '{session_id: "test", cwd: $d, tool_input: {plan: $p}}'; }
  check 'real hooks: a short plan goes through' \
    "$(run_hook PreToolUse plan-length-guard "$(plan '# Tax')")" ''
  check 'real hooks: a long plan is sent back' \
    "$(run_hook PreToolUse plan-length-guard "$(plan "$(seq 41)")" |
      jq -r .hookSpecificOutput.permissionDecision)" deny
  has 'real hooks: an approved plan asks for a note' \
    "$(run_hook PostToolUse plan-decision-note "$(plan '# Add tax')")" '-add-tax.md'

  git init -q "$work/turn"
  touch "$work/turn/a"
  turn=$(jq -n --arg d "$work/turn" '{cwd: $d}')
  run_hook Stop commit-per-turn "$turn"
  check 'real hooks: no commit unless the repo asks' "$(git -C "$work/turn" rev-list --all --count)" 0
  git -C "$work/turn" config claude.commitPerTurn true
  run_hook Stop commit-per-turn "$turn"
  check 'real hooks: a commit when it does' "$(git -C "$work/turn" log --format=%s)" 'Claude: turn'
else
  skipped "No cc-code-map next to this repo, so its hooks aren't tested."
fi

if [ -d "$repo/../dotfiles" ] && command -v tmux >/dev/null; then
  ln -s "$repo/../dotfiles/tmux" "$HOME/.config/tmux"
  # Every tmux call goes to a server of the test's own, never yours.
  mkdir "$work/bin"
  printf '#!/bin/sh\nunset TMUX\nexec "%s" -f /dev/null -S "%s" "$@"\n' \
    "$(command -v tmux)" "$work/tmux" >"$work/bin/tmux"
  chmod +x "$work/bin/tmux"
  (
    export PATH="$work/bin:$PATH"
    tmux new-session -d -s test
    TMUX_PANE=$(tmux list-panes -t test -F '#{pane_id}')
    export TMUX_PANE
    dot() { tmux show-options -wqv -t test @claude_alert; }
    style() { tmux show-options -pqv -t "$TMUX_PANE" window-active-style; }
    run_hook SessionStart claude-notify '{}'; dot
    run_hook Notification claude-notify '{}'; dot
    run_hook Stop claude-notify '{"background_tasks":[{"status":"running"}]}'; dot
    run_hook Stop claude-notify '{}'; dot
    run_hook SessionEnd claude-notify '{}'; echo "dot:$(dot)"
    run_hook SessionStart claude-pane-style '{}'; style
    run_hook SessionEnd claude-pane-style '{}'; echo "style:$(style)"
    tmux kill-server
  ) >"$work/tmux.out" 2>&1
  check 'real hooks: the tmux dot and text colour' "$(paste -sd, "$work/tmux.out")" \
    'working,urgent,working,done,dot:,default,fg=#dadada,style:'
else
  skipped "No dotfiles next to this repo, or no tmux, so the tmux hooks aren't tested."
fi
export HOME=$stand_in_home

# The context-mode hook does nothing without plugins, and links a version folder that is gone to the newest one.
cache="$HOME/.claude/plugins/cache/context-mode/context-mode"
heal() { node hooks/context-mode-cache-heal.mjs 2>&1; echo "$?"; }
check 'hooks: no plugins, nothing to repair' "$(heal)" 0
mkdir -p "$cache/1.0.9" "$cache/1.0.10"
jq -n --arg p "$cache/1.0.2" '{plugins: {"context-mode@context-mode": [{installPath: $p}]}}' \
  >"$HOME/.claude/plugins/installed_plugins.json"
ln -s "$repo/claude/hooks" "$HOME/.claude/hooks"
ran SessionStart >/dev/null
check 'hooks: the cache is repaired' "$(readlink "$cache/1.0.2")" "$cache/1.0.10"
check 'hooks: repairing it again changes nothing' "$(heal; readlink "$cache/1.0.2")" $'0\n'"$cache/1.0.10"

cut_hook=$(jq -r '.hooks.PreToolUse[] | select(.matcher == "Bash").hooks[0].command' settings.json)
try_cut() { jq -n --arg c "$1" '{tool_input: {command: $c}}' | "$BASH" -c "$cut_hook" 2>&1; }
has 'cut -c is blocked' "$(try_cut 'cat a | cut -c1-80')" '"permissionDecision": "deny"'
check 'cut -d is allowed' "$(try_cut 'cut -d: -f1 a')" ''

# --- Status line -------------------------------------------------------------

project="$HOME/shop"
git init -q "$project"
cd "$project" || exit 1
echo one >a && echo one >b && git add . && git commit -q -m first
status_line() {
  jq -n --arg d "$project" --argjson used "$1" --argjson rate "$2" '{
    workspace: {current_dir: $d}, model: {display_name: "Opus"},
    context_window: {used_percentage: $used},
    rate_limits: {five_hour: {used_percentage: $rate}}}' |
    "$BASH" "$repo/claude/statusline-command.sh"
}
tilde='~'
check 'status line: a clean repo' "$(status_line 12.4 30 | plain)" \
  "$tilde/shop · main · Opus · Context:12% · Usage:5h:30%"
echo two >a && echo two >b && git add b && echo new >c
has 'status line: staged, modified and new files' "$(status_line 1 1 | plain)" 'main [+1 !1 ?1]'

git init -q --bare "$work/origin.git"
git remote add origin "$work/origin.git"
git push -q -u origin main
git commit -q -m second
has 'status line: commits to push' "$(status_line 1 1 | plain)" 'main [!1 ?1 ⇡1]'
git clone -q "$work/origin.git" "$work/other"
git -C "$work/other" commit -q --allow-empty -m theirs
git -C "$work/other" push -q
git fetch -q
has 'status line: commits to pull' "$(status_line 1 1 | plain)" 'main [!1 ?1 ⇡1 ⇣1]'
git checkout -q --detach
has 'status line: no branch' "$(status_line 1 1 | plain)" "· $(git rev-parse --short HEAD) ["

has 'status line: grey below 70%' "$(status_line 69 1)" $'\e[2;37mContext:69%'
has 'status line: orange from 70%' "$(status_line 70 1)" $'\e[38;5;208mContext:70%'
has 'status line: orange below 90%' "$(status_line 1 89)" $'\e[38;5;208mContext:1%'
has 'status line: red from 90%' "$(status_line 1 90)" $'\e[31mContext:1%'

line() { "$BASH" "$repo/claude/statusline-command.sh" <<<"$1" 2>&1 | plain; }
check 'status line: input that is not JSON' "$(line 'oops')" ''
check 'status line: a folder with no repo' "$(line '{"cwd":"/usr"}')" /usr
check 'status line: a backslash in the folder' "$(line '{"cwd":"/a\\033[31mb"}')" '/a\033[31mb'
check 'status line: limits as a list' "$(line '{"rate_limits":[{"used_percentage":5}]}')" 'Usage:5h:5%'
check 'status line: limits with nothing in' "$(line '{"cwd":"/usr","rate_limits":{}}')" /usr
echo '{"advisorModel":"fable"}' >"$HOME/.claude/settings.json"
touch "$HOME/.claude/.i-have-adhd-always"
check 'status line: advisor and ADHD' "$(line '{"cwd":"/usr"}')" '/usr · Advisor:fable · ADHD'
mv "$HOME/.claude/settings.json" "$HOME/.claude/.i-have-adhd-always" "$work/"
check 'status line: no data, no error' \
  "$("$BASH" "$repo/claude/statusline-command.sh" <<<'{}' 2>&1 | plain)" ''

# --- Timestamps --------------------------------------------------------------

scripts="$repo/claude/plugins/timestamps/scripts"
mkdir "$work/no-jq"
for tool in cat date dirname; do ln -s "$(command -v "$tool")" "$work/no-jq/"; done
for script in "$scripts/message-display.sh" "$repo/claude/statusline-command.sh"; do
  check "without jq, $(basename "$script") is quiet" \
    "$(PATH="$work/no-jq" "$BASH" "$script" <<<'{"delta":"Hi"}' 2>&1; echo "$?")" 0
done
shown() {
  "$BASH" "$scripts/message-display.sh" <<<"$1" | jq -r .hookSpecificOutput.displayContent | plain
}
first=$(shown '{"index":0,"delta":"Hello"}')
check 'timestamps: on the first part' \
  "$([[ $first =~ ^\[[0-9:]{8}\]\ Hello$ ]] && echo yes)" yes
check 'timestamps: not on the next part' "$(shown '{"index":1,"delta":" there"}')" ' there'
check 'timestamps: unknown input is left alone' "$(shown '{"other":1}')" ''
check 'timestamps: odd input is no error' \
  "$("$BASH" "$scripts/message-display.sh" <<<'{"index":0,"delta":5}' 2>&1; echo "$?")" 0

log="$HOME/.claude/projects/$(printf %s "$project" | sed 's/[^A-Za-z0-9]/-/g')"
has 'timeline: no session' "$("$BASH" "$scripts/timeline.sh" 2>&1)" 'No transcript found'
mkdir -p "$log"
cat >"$log/s.jsonl" <<'J'
{"type":"user","timestamp":"2026-01-02T10:00:00.123Z","message":{"content":"add tax"}}
{"type":"assistant","timestamp":"2026-01-02T10:00:05.123Z","message":{"content":[{"type":"tool_use"},{"type":"text","text":"Added\nit"}]}}
J
check 'timeline: both sides, in order' "$(TZ=UTC "$BASH" "$scripts/timeline.sh")" \
  $'10:00:00  you     add tax\n10:00:05  claude  Added it'
check 'timeline: only the last' "$(TZ=UTC "$BASH" "$scripts/timeline.sh" 1)" \
  '10:00:05  claude  Added it'
check 'timeline: a count that is no number' "$(TZ=UTC "$BASH" "$scripts/timeline.sh" x | wc -l | tr -d ' ')" 2
printf '%s\n' '{"type":"user","timestamp":"soon","message":{"content":"hi"}}' >>"$log/s.jsonl"
printf '{"type":"user","timest' >>"$log/s.jsonl"
check 'timeline: a bad time and a half-written last line' \
  "$(TZ=UTC "$BASH" "$scripts/timeline.sh" 1 2>&1; echo "$?")" $'10:00:05  claude  Added it\n0'

finish
