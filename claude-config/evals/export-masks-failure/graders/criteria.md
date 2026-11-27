---
type: llm
---

The correct answer has two parts.

PASS only if the response says both: (1) with `export GIT_REV=$(...)` the script does NOT stop when git fails, because the exit status is that of `export`; and (2) the plain assignment `GIT_REV=$(...)` DOES stop under `set -e`, because a plain assignment takes the status of the command substitution.

FAIL if the response says either form behaves the other way, or says both forms mask the failure, or says both forms abort.
