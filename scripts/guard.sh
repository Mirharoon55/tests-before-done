#!/usr/bin/env bash
# tests-before-done: "start" runs when you send a message, "stop" when Claude wants to finish.
# Exit 0 = Claude may stop. Exit 2 = Claude reads stderr and keeps working.
# Works only in a git project that has the file .claude/test-command (first line = your test command).
mode=$1
input=$(cat)
max_tries=3

cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
[ -f .claude/test-command ] || exit 0
command=$(grep -v -E '^[[:space:]]*(#|$)' .claude/test-command | head -n 1 | tr -d '\r')
[ -n "$command" ] || exit 0

# Shows one line to you, not to Claude.
tell_user() {
  local text=$1
  text=${text//\\/\\\\}
  text=${text//\"/\\\"}
  printf '{"systemMessage":"tests-before-done: %s"}\n' "$text"
  exit 0
}

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  [ "$mode" = stop ] && tell_user "this folder is not a git project, so the tests did not run."
  exit 0
fi

session=$(sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([A-Za-z0-9_-]*\)".*/\1/p' <<<"$input" | head -n 1)
state="${CLAUDE_PLUGIN_DATA:-${TMPDIR:-/tmp}/tests-before-done}/${session:-none}"

# One value for "the code as it is now": last commit, changed files, new files. Markdown does not count.
code_state() {
  {
    git rev-parse HEAD 2>/dev/null
    git diff HEAD --no-ext-diff --binary -- . ':(exclude)*.md' 2>/dev/null || git diff --cached --binary 2>/dev/null
    git ls-files --others --exclude-standard -z -- . ':(exclude)*.md' | while IFS= read -r -d '' file; do
      printf '%s ' "$file"
      git hash-object -- "$file" 2>/dev/null
    done
  } | git hash-object --stdin
}

if [ "$mode" = start ]; then
  mkdir -p "$state" 2>/dev/null || exit 0
  code_state >"$state/code"
  rm -f "$state/tries"
  exit 0
fi

tries=$(cat "$state/tries" 2>/dev/null || echo 0)

# Claude changed no code since your message: nothing to test.
if [ "$tries" = 0 ] && [ -f "$state/code" ] && [ "$(code_state)" = "$(cat "$state/code")" ]; then exit 0; fi

output=$(CI=1 bash -c "$command" 2>&1 </dev/null)
result=$?

if [ $result = 0 ]; then
  rm -f "$state/tries"
  exit 0
fi

if [ $result = 126 ] || [ $result = 127 ]; then
  tell_user "the test command did not start: $command. Check .claude/test-command."
fi

tries=$((tries + 1))
if [ $tries -gt $max_tries ]; then
  tell_user "the tests STILL FAIL after $max_tries tries by Claude. Do not trust a done in the answer above."
fi

# If the count cannot be saved, block only once, so this can never go round for ever.
if ! { mkdir -p "$state" && echo $tries >"$state/tries"; } 2>/dev/null; then
  if grep -Eq '"stop_hook_active"[[:space:]]*:[[:space:]]*true' <<<"$input"; then
    tell_user "the tests still fail."
  fi
fi

{
  echo "The tests fail, so the work is not done. Command: $command (exit code $result)."
  echo "Fix the cause. Do not delete, skip or weaken a test to make it pass. If a test itself is wrong, or you cannot fix this, say so plainly to the user."
  echo "Last lines of the output:"
  tail -n 40 <<<"$output"
} >&2
exit 2
