---
name: devops-gotchas
description: Use when a DevOps problem smells like a known trap, or before touching release tokens, deploy scripts, compose build args, BaaS keys, edge functions, cert renewal, a process manager's boot unit, or an env file a build may have copied. A catalogue of thirty-seven dated traps, each with the command that checks whether you are exposed.
---

# DevOps Gotchas

The catalogue is `${CLAUDE_PLUGIN_ROOT}/playbooks/devops-gotchas.md`. This file lists none of the traps: the last version kept its own "greatest hits," and they turned into a second, different list.

## Apply when

- A DevOps problem smells specific — a Release that triggers nothing, a version stamp reading `unknown`, an API that 404s behind a config that looks right, a secret that is "wrong" for no reason
- More than fifteen minutes have gone into a "weird" infrastructure issue
- Before work in an area the catalogue covers — read its 🟥 entries for that area first

## How to use the catalogue

1. Grep it for the symptom before forming a theory: `grep -n -i '<symptom word>' ${CLAUDE_PLUGIN_ROOT}/playbooks/devops-gotchas.md`.
2. Read the matching entry's provenance line. **Recorded** and **Bound to** say how old the claim is and what version it was about; if your tool has moved past it, treat the entry as a lead.
3. Run the entry's **Check** and paste the output. The check decides whether the trap applies — not the resemblance.
4. If the check contradicts the entry, the entry is wrong: say so, and fix or retire it in the same change.
5. When a new trap bites, add it with its number, severity, and a full provenance line while the versions are still known.
