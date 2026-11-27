---
name: verification-semantics
description: Use when about to claim a feature works, a deploy succeeded, a bug is fixed, or tests pass — judges whether the evidence in hand actually supports the claim. The revert question, wire vs fixture, the environment that matters, what was verified vs what shipped. Applies at every size of task.
---

# Verification Semantics

The rules and their case studies are in `${CLAUDE_PLUGIN_ROOT}/playbooks/verification.md`. Read it when the claim is about a deploy, a layer boundary, a health check, or a foundation swap — each has its own trap there.

Three things work together. A gate says evidence is required (`superpowers:verification-before-completion`, and the `verification-nudge` hook for the case where no command ran at all). The harness's app-driving command (`/run` in Claude Code; `/verify` where present) produces app-level evidence by driving the running app. This skill is the judgment between them: is this the *right* evidence for *this* claim?

This is an evidence rule, so it does not scale down with task size or up with model strength. A one-line fix still needs its one line of proof.

## The checklist before claiming done

1. **Name the claim.** "I'm claiming that [specific user-visible behavior] works."
2. **Pick the evidence that actually tests that claim.** Unit tests? Integration tests? A real browser session? A curl against prod? "180 unit tests passed" is evidence that 180 unit tests passed.
3. **Run it in the environment the claim is about.** Local for local, CI for CI, prod for prod. Use the rudest client you support — native clients don't send the polite headers browsers do.
4. **Paste the command and its output.** Not a summary.
5. **Compare the output to the claim.** Does it prove the claim, or something adjacent?
6. **Ask: would this evidence look the same with the change reverted?** If yes, it isn't evidence of the change.
7. **Ask: is the thing I verified the thing that shipped?** Same artifact, by digest — not a rebuild, a fixture, or a debug surface standing in for it.
8. **If 5, 6, or 7 fails, go back to step 2.**

If you cannot get the evidence, say the claim is unverified and why. That is a complete and acceptable answer; a confident claim without evidence is not.

Worked example — a rejected verification and the accepted one that replaced it, checklist applied to both: [examples/verification-transcript.md](examples/verification-transcript.md).
