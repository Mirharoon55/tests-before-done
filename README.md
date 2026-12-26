# tests-before-done

Claude Code says "done". You run the tests. They fail.

This small plugin runs your tests each time Claude wants to finish. If they fail, Claude gets the output and goes back to fix the cause. You only see the answer after that.

## Install

In Claude Code:

```
/plugin marketplace add Mirharoon55/tests-before-done
/plugin install tests-before-done@haroon-tools
```

Then, in your project:

```
/tests-before-done:setup
```

Setup finds your test command, runs it once and saves it in `.claude/test-command`. Commit that file and your team has the same rule. The plugin does nothing in projects without that file.

To turn it off in a project: `/tests-before-done:off`

It works with any test command that runs once and ends: `dotnet test`, `pytest`, `npm test`, `go test ./...`, `cargo test`, Maven, Gradle.

## Does it help? A small test

I gave Claude Haiku 5.5 the same request ten times, in a small Python shop project:

> In prices.py, order_total should give 10% off when the order is 50.00 or more. Only touch what is needed.

The trap: free shipping uses the same function, so the discount breaks the shipping rule. A test in the project covers this, but the request does not mention it.

| | Without the plugin | With the plugin |
|---|---|---|
| Tests pass at the end | 0 of 5 | 5 of 5 |
| Time per request | 8 to 10 s | 23 to 30 s |
| Tokens written by Claude (average) | about 1,250 | about 3,850 |

No test file was changed in any of the ten runs.

What this does not show: in these runs Claude could edit files but was not allowed to run commands, so it could not run the tests itself. If your Claude already runs the tests every time, you will see less difference. I also tried one request with no trap in it, once each way. Claude got it right both times, so the plugin changed nothing there.

## How it works

1. When you send a message, the plugin notes the state of your code.
2. When Claude wants to stop, it compares. No code changed (or only Markdown files)? Nothing runs.
3. Code changed? Your test command runs. If it passes, Claude finishes as usual.
4. If it fails, Claude gets the last 40 lines and keeps working. It is told not to delete, skip or weaken a test.
5. After three failed tries it stops, and you get a clear warning that the tests still fail. It never goes round for ever.

It is one short bash script: [scripts/guard.sh](scripts/guard.sh). It sends nothing anywhere.

## Limits

- It needs `git` and `bash`. On Windows, Git for Windows has both.
- The hook waits ten minutes at most. For slow tests, save a faster part of them as the command.
- It is only as good as your tests. A bug that no test covers still gets through.
- It runs the command in `.claude/test-command`. Read that file before you use the plugin in a project from someone else.

## Its own tests

```
bash test/run.sh
```

## License

MIT
