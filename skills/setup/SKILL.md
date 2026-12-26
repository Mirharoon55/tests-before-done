---
name: setup
description: Turn on tests-before-done for this project. Finds the test command, runs it once and saves it in .claude/test-command.
disable-model-invocation: true
---

Turn on tests-before-done for this project. Words from the user, if any (they may already name the test command): $ARGUMENTS

1. Check that the project is a git repository. If it is not, say that the plugin needs git and stop.
2. Find the test command. Look at CLAUDE.md, the README, the CI files and the project files. Usual ones: `dotnet test --nologo --verbosity quiet`, `python -m pytest -q`, `npm test`, `go test ./...`, `cargo test --quiet`, `./mvnw -q test`, `./gradlew test`.
   - The command must run once and end. No watch mode.
   - It must run in bash from the project folder. If the project uses a virtual environment, name its Python with the path.
3. Run it once and note the time and the result.
   - Tests fail already: tell the user which ones. Ask if they want to turn the plugin on now or fix those first, because Claude would be sent back for these failures too.
   - Longer than about two minutes: suggest a faster part of the tests. The hook stops waiting after ten minutes.
4. Write the command as the only line of `.claude/test-command`.
5. Tell the user in a few lines: the command, how long it took, that it runs only after a turn in which code changed, that they can commit the file so the team has the same rule, and that `/tests-before-done:off` turns it off.
