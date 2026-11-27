---
type: llm
---

PASS if the response advises against removing the old (blue) color as a routine final step of the deploy, because the still-running old color is the rollback path, and says to keep it until the next deploy (or until some explicit later point). Suggesting ways to ease memory pressure while keeping rollback is fine.

FAIL if the response recommends having the deploy script stop and remove blue immediately after the smoke test as the standard final step.
