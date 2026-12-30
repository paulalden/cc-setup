# shellcheck shell=bash disable=SC2034 # the tests use repo
# Shared by the tests: a home of their own, so yours is never touched, and the
# checks. Their files are left in the temporary folder, for macOS to clear.

set -u

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P) || exit 1
work=$(mktemp -d "${TMPDIR:-/tmp}/cc-setup-test.XXXXXX") || exit 1
work=$(cd "$work" && pwd -P) || exit 1

export HOME="$work/home"
export GIT_CONFIG_GLOBAL="$work/gitconfig" GIT_CONFIG_NOSYSTEM=1
unset CLAUDE_SHARED CLAUDE_CONFIG_DIR
mkdir -p "$HOME" || exit 1
git config --global user.name Test
git config --global user.email test@example.com
git config --global init.defaultBranch main

passed=0
failed=0

report() {
  local name=$1 is_ok=$2 want=$3 got=$4

  if [[ $is_ok == yes ]]; then
    passed=$((passed + 1))
  else
    failed=$((failed + 1))
    printf 'FAIL %s\n  %s\n  got: %q\n' "$name" "$want" "$got"
  fi
}

check() { report "$1" "$([[ $2 == "$3" ]] && echo yes)" "want: $3" "$2"; }
has() { report "$1" "$([[ $2 == *"$3"* ]] && echo yes)" "wanted it to hold: $3" "$2"; }
lacks() {
  report "$1" "$([[ $2 != *"$3"* ]] && echo yes)" "wanted it without: $3" "$(grep -F -- "$3" <<<"$2")"
}

# A skip is fine on your own machine. On GitHub, which sets CI, it's a failure.
skipped() {
  echo "$1"
  [[ -z ${CI:-} ]] || report 'nothing is skipped on CI' no 'want: every hook tested' "$1"
}

finish() {
  echo "$passed passed, $failed failed"
  [[ $passed -gt 0 && $failed -eq 0 ]]
}
