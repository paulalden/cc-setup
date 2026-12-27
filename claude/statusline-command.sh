#!/usr/bin/env bash
# Claude Code's status line, in the style of my zsh prompt. Reads JSON on stdin
# and prints: folder · branch [changes] · model · how full things are.

# No jq -> no status line, quietly: it's nice to have, not a dependency.
command -v jq >/dev/null 2>&1 || exit 0

GREY=$'\e[2;37m'
BLUE=$'\e[34m'
MAGENTA=$'\e[35m'
GREEN=$'\e[32m'
ORANGE=$'\e[38;5;208m'
RED=$'\e[31m'
RESET=$'\e[0m'

# One field a line, empty when missing. The usage limits have come both as a
# list and as an object, so both are read.
fields() {
  jq -r '
    (.workspace.current_dir // .cwd // ""),
    (.model.display_name // ""),
    ((.context_window.used_percentage | numbers | round) // ""),
    ((.rate_limits
      | if type == "array" then .[0]
        elif type == "object" then .five_hour // .hour_5 // to_entries[0].value
        else null end
      | .used_percentage? | numbers | round) // "")' 2>/dev/null
}

# "main [+1 !2 ?3 ⇡4 ⇣5]": staged, modified, new, to push, to pull. Prints
# nothing outside a repo's top folder.
git_info() {
  local dir=$1 branch line counts=""
  local staged=0 modified=0 untracked=0 ahead=0 behind=0
  local repo=(git --no-optional-locks --git-dir="$dir/.git" --work-tree="$dir")

  branch=$("${repo[@]}" symbolic-ref --short HEAD 2>/dev/null ||
    "${repo[@]}" rev-parse --short HEAD 2>/dev/null) || return 0

  while IFS= read -r line; do
    case "$line" in
      "##"*)
        [[ $line =~ ahead\ ([0-9]+) ]] && ahead=${BASH_REMATCH[1]}
        [[ $line =~ behind\ ([0-9]+) ]] && behind=${BASH_REMATCH[1]}
        ;;
      "??"*) untracked=$((untracked + 1)) ;;
      *)
        [[ $line == [ADMRC]* ]] && staged=$((staged + 1))
        [[ $line == ?[MD]* ]] && modified=$((modified + 1))
        ;;
    esac
  done < <("${repo[@]}" status --porcelain=v1 --branch 2>/dev/null)

  ((staged > 0)) && counts+=" +$staged"
  ((modified > 0)) && counts+=" !$modified"
  ((untracked > 0)) && counts+=" ?$untracked"
  ((ahead > 0)) && counts+=" ⇡$ahead"
  ((behind > 0)) && counts+=" ⇣$behind"
  printf '%s' "$branch${counts:+ [${counts# }]}"
}

# "Context:12% · Usage:5h:30%", coloured by the higher of the two.
usage_info() {
  local context=$1 rate=$2 text="" colour=$GREY
  local higher=$((${context:-0} > ${rate:-0} ? ${context:-0} : ${rate:-0}))

  [[ -n $context ]] && text="Context:$context%"
  [[ -n $rate ]] && text+="${text:+ · }Usage:5h:$rate%"
  ((higher >= 70)) && colour=$ORANGE
  ((higher >= 90)) && colour=$RED
  [[ -n $text ]] && printf '%s' "$colour$text$RESET"
}

output=""
# Adds a part to the line, in a colour, or nothing if it's empty.
add() {
  [[ -n $2 ]] || return 0
  output+="${output:+ ${GREY}·${RESET} }$1$2$RESET"
}

{
  IFS= read -r cwd
  IFS= read -r model
  IFS= read -r context
  IFS= read -r rate
} < <(fields)

tilde="~" # bash would expand a bare one here
add "$GREY" "${cwd/#$HOME/$tilde}"
add "$BLUE" "$(git_info "$cwd")"
add "$MAGENTA" "$model"
# The JSON has no field for the advisor, so it's read from the settings.
advisor=$(jq -r '.advisorModel // empty' "$HOME/.claude/settings.json" 2>/dev/null)
add "$MAGENTA" "${advisor:+Advisor:$advisor}"
[[ -f "$HOME/.claude/.i-have-adhd-always" ]] && add "$GREEN" ADHD
add "" "$(usage_info "$context" "$rate")"

printf '%s\n' "$output"
