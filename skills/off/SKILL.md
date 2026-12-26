---
name: off
description: Turn off tests-before-done for this project by removing .claude/test-command.
disable-model-invocation: true
---

Turn off tests-before-done for this project.

1. If `.claude/test-command` does not exist, say that the plugin is already off here and stop.
2. Show its content, then delete only that file.
3. Say that it is off, and that `/tests-before-done:setup` turns it on again.
