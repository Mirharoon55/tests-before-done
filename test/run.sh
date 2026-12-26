#!/usr/bin/env bash
# Tests of scripts/guard.sh with small throw-away git projects. Run: bash test/run.sh
guard="$(cd "$(dirname "$0")/.." && pwd)/scripts/guard.sh"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
export CLAUDE_PLUGIN_DATA="$work/data"
passed=0; failed=0
check() { # name, expected exit code, expected text ("-" = no output at all)
  local ok=1
  [ "$code" = "$2" ] || ok=0
  if [ "$3" = - ]; then [ -z "$out" ] || ok=0; else [[ "$out" == *"$3"* ]] || ok=0; fi
  if [ $ok = 1 ]; then passed=$((passed + 1)); echo "ok    $1"; else failed=$((failed + 1)); echo "FAIL  $1 (exit $code) $out"; fi
}
hook() { # start|stop
  out=$(printf '{"session_id":"%s","stop_hook_active":%s,"hook_event_name":"x"}' "$session" "${active:-false}" | bash "$guard" "$1" 2>&1); code=$?
}
project() { # name, test command
  export CLAUDE_PROJECT_DIR="$work/$1"; session="s-$1"
  mkdir -p "$CLAUDE_PROJECT_DIR/.claude"; cd "$CLAUDE_PROJECT_DIR" || exit 1
  git init -q .; git config user.name t; git config user.email t@example.invalid; git config core.autocrlf false
  echo good >code.txt; echo hello >README.md
  [ -n "$2" ] && printf '%s\n' "$2" >.claude/test-command
  git add .; git commit -q -m first
}
t='echo ran >>../ran; grep -q good code.txt || { echo "expected good"; false; }'
ran() { [ -f ../ran ] && wc -l <../ran | tr -d ' ' || echo 0; }

project off ""; echo bad >code.txt; hook stop; check "no test-command file: does nothing" 0 -
project same "$t"; hook start; hook stop; check "no change: may stop" 0 -
out=$(ran); code=0; check "no change: tests did not run" 0 0
project mine "$t"; echo bad >code.txt; hook start; hook stop; check "your own broken code from before the message: may stop" 0 -
project docs "$t"; hook start; echo more >>README.md; echo x >new.md; hook stop; check "only Markdown changed: may stop" 0 -
project pass "$t"; hook start; echo "good two" >code.txt; hook stop; check "changed, tests pass: may stop" 0 -
project fail "$t"; hook start; echo bad >code.txt; hook stop; check "changed, tests fail: sent back" 2 "expected good"
hook stop; check "second try fails: sent back" 2 "not done"
echo good >code.txt; hook stop; check "fixed: may stop" 0 -
project three "$t"; hook start; echo bad >code.txt; hook stop; hook stop; hook stop; check "third try: sent back" 2 "not done"
hook stop; check "fourth try: may stop, you get a warning" 0 "STILL FAIL"
hook start; hook stop; check "next message without a change: may stop" 0 -
hook start; echo worse >code.txt; hook stop; check "next message with a change: counts from one again" 2 "not done"
project newfile 'test ! -f broken.txt'; hook start; echo x >broken.txt; hook stop; check "a new file counts as a change" 2 "not done"
project committed "$t"; hook start; echo bad >code.txt; git commit -qam bad; hook stop; check "Claude committed the fault: sent back" 2 "not done"
project spaces "$t"; hook start; mkdir "a b"; echo "x" >"a b/c 'd.txt"; echo bad >code.txt; hook stop; check "file names with spaces and quotes" 2 "not done"
project missing 'no-such-program-here --x "y"'; hook start; echo bad >code.txt; hook stop; check "test command does not exist: you get a warning" 0 "did not start"
if command -v python3 >/dev/null && python3 -c 1 2>/dev/null; then py=python3; else py=python; fi
printf '%s' "$out" | $py -c 'import json,sys; json.load(sys.stdin)' 2>/dev/null; code=$?; out=""; check "the warning is valid JSON" 0 -
project comment $'# our tests\n\n'"$t"; hook start; echo bad >code.txt; hook stop; check "comment lines in test-command are skipped" 2 "expected good"
project crlf "$t"; printf 'false\r\n' >.claude/test-command; hook start; echo bad >code.txt; hook stop; check "Windows line ends in test-command" 2 "exit code 1"
mkdir -p "$work/nogit/.claude"; export CLAUDE_PROJECT_DIR="$work/nogit"; cd "$work/nogit"; echo false >.claude/test-command; hook stop; check "not a git project: you get a warning" 0 "not a git project"
project fresh "$t"; rm -rf .git; git init -q .; hook start; echo bad >code.txt; hook stop; check "git project without a commit" 2 "not done"
echo bad >"$work/file"; export CLAUDE_PLUGIN_DATA="$work/file"; project nostate "$t"; echo bad >code.txt; hook stop; check "state cannot be saved: blocks once" 2 "not done"
active=true; hook stop; check "state cannot be saved: does not go round for ever" 0 "still fail"
cd /; echo; echo "$passed passed, $failed failed"; [ $failed = 0 ]
