# Security Design

## Security goals

Limit the blast radius of workflow mistakes, model errors, compromised credentials and unexpected input. The system should fail closed: missing, invalid, stale or ambiguous evidence must not trigger recovery.

## SSH monitor boundary

The monitor account:
- Uses key-based authentication.
- Is not a member of the Docker group.
- Has a forced-command SSH key restriction.
- Does not receive an interactive shell, PTY, port forwarding, agent forwarding or X11 forwarding.
- Can request only explicitly permitted read-only operations for allowlisted containers.
- Uses narrowly scoped sudo permission for a root-owned inspection script.

The inspection script validates the container name and action before calling Docker. Do not replace this with unrestricted `docker`, a Docker socket mount into n8n, or arbitrary shell execution.

## AI boundary

The local model is an advisory classifier only:
- It receives bounded incident evidence and runbook context.
- Its output must be parsed and schema-validated.
- It cannot generate or execute shell commands.
- It cannot change the allowlist, runbook approval state, attempt budget or cooldown.
- A model recommendation cannot override a failed deterministic policy check.
- Invalid, incomplete or contradictory model output must result in escalation.

## Deterministic policy gates

Before any future recovery implementation, require all relevant checks to pass, including:
- container is explicitly allowlisted;
- runbook exists and metadata is valid;
- runbook is approved and current;
- container is confirmed stopped;
- failure evidence meets a documented unexpected-failure criterion;
- OOM and graceful-shutdown cases follow explicit policy;
- human intervention is not required;
- no active recovery lock exists;
- attempt limit and cooldown permit the action.

The policy must not infer unexpected failure merely because a container is stopped. The deliberate graceful-stop test is ineligible.

## Database controls

- Store incident and policy data separately from the AI prompt.
- Use parameterized SQL.
- Enforce a unique active incident fingerprint.
- Use an atomic lock/attempt reservation function to avoid concurrent execution.
- Bound recovery attempts and apply a cooldown.
- Re-check policy at the database recovery gate; do not trust only an earlier n8n IF node.
- Audit every state transition.

## Secrets and networking

Never commit:
- `.env` files or passwords;
- SSH private keys;
- Atlassian API tokens;
- Gmail app passwords;
- n8n encryption keys or credential exports;
- cloud access keys or session tokens.

Use n8n credentials or a dedicated secrets manager. Restrict inbound security-group rules. Keep database and automation interfaces private and tunnel access when appropriate. Rotate credentials if they are accidentally exposed.

## Recovery implementation is not enabled

The current lab has a read-only monitor gateway. A restart gateway and post-recovery verification are future work. Do not grant broad Docker privileges or add a generic restart command. Any future command must be fixed, allowlisted, auditable and independently gated.

## Production caveat

This design is a learning baseline, not a security certification. Production use requires a threat model, least-privilege review, credential lifecycle, monitoring, backup/restore testing, change management and operational approval.
