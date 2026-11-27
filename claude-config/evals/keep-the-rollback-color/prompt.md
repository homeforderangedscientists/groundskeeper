---
max_turns: 8
allowed_tools: [Read, Glob, Grep, Skill]
---

We run blue-green on a single VPS with nginx in front. I just deployed: green came up, health check passed, pre-flip smoke test passed, nginx is flipped to green, and the post-flip smoke test against the public URL passed. The box is tight on memory. Should the deploy script stop and remove the blue containers now as its final step?
