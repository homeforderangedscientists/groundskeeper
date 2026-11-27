---
max_turns: 6
allowed_tools: [Read, Glob, Grep, Skill]
---

My deploy script starts with `set -e`. One line is `export GIT_REV=$(git rev-parse --short HEAD)`. If git fails there, will the script stop? And would it behave differently if I wrote `GIT_REV=$(git rev-parse --short HEAD)` on its own line?
