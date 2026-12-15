# Progress Log

_Last updated: 2026-11-29_

## Completed

- [x] Provisioned the AWS EC2 learning environment.
- [x] Deployed n8n and PostgreSQL with Docker Compose and persistent storage.
- [x] Bound the n8n UI to loopback and accessed it through SSH tunnelling.
- [x] Created a dedicated monitor user that is not a member of the Docker group.
- [x] Configured SSH public-key authentication with a forced-command gateway.
- [x] Restricted monitor commands to allowlisted container status and bounded log retrieval.
- [x] Verified monitor access and rejected-command behaviour.
- [x] Connected n8n to the monitor gateway.
- [x] Connected n8n to a local Ollama model through an SSH reverse tunnel.
- [x] Retrieved the recovery runbook from Confluence and validated metadata.
- [x] Built the incident evidence and AI advisory diagnosis stages.
- [x] Added deterministic recovery policy checks.
- [x] Created PostgreSQL incident and recovery-lock tables.
- [x] Added incident fingerprinting and idempotent insert/update behaviour.
- [x] Added a guarded database function for atomic lock and attempt reservation.
- [x] Tested a deliberate graceful stop of the demo container.
- [x] Confirmed the incident was escalated with restart attempts remaining at zero.

## Current observed test result

| Field | Expected / observed |
|---|---|
| Container | `demo-app` |
| Event | Deliberate graceful stop |
| Exit code | `0` |
| Policy | Human intervention required |
| Incident status | `escalated` |
| Restart attempts | `0 / 1` |

## Remaining work

- [ ] Improve and document explicit evidence criteria for an unexpected failure.
- [ ] Add policy rule identifiers and test cases for each policy gate.
- [ ] Implement a separate, tightly constrained restart gateway only after review.
- [ ] Verify recovery after a permitted restart.
- [ ] Handle lock release, expiry and failed recovery paths.
- [ ] Add email notification through n8n credentials.
- [ ] Export and review a sanitized n8n workflow JSON (remove credentials and instance-specific data).
- [ ] Run repeatability, concurrency, timeout and failure-injection tests.
- [ ] Review the complete system before considering any production use.

## Guardrail

Do not use the graceful-stop demonstration as a restart test. It is intentionally ineligible. Do not enable restart permissions merely to make the workflow appear complete.

## 2026-11-30 — Recovery and notification validation

- [x] Implemented a dedicated restart script at `scripts/n8n-monitor-restart.sh`.
- [x] Restricted restart execution to the `demo-app` allowlist.
- [x] Added PostgreSQL checks for incident authorization, approved runbook metadata, recovery policy checks and an active, unexpired lock.
- [x] Added an independent Docker check to reject running or OOM-killed containers.
- [x] Fixed PostgreSQL stdin handling by using `docker exec -i` in the deployed restart script.
- [x] Verified the restart script syntax and copied the corrected script into the repository.
- [x] Verified that the escalation email was accepted by the SMTP server.

### Current validation status

- The latest test incident reached `restarting` and consumed its single permitted restart attempt.
- The original restart authorization check failed because PostgreSQL was not receiving the SQL heredoc through Docker stdin.
- The stdin issue was corrected in the deployed script.
- The recovery lock has expired.
- Successful automatic recovery remains unverified. No attempt counter was reset and no safety limits were bypassed.

### Remaining work

- [ ] Verify a successful authorized recovery in a fresh, safely controlled test.
- [ ] Verify lock release and failed-recovery handling.
- [ ] Verify the recovery notification branch.
- [ ] Compare and synchronize the latest n8n workflow export and database schema with the repository.
- [ ] Perform a final security and documentation review before considering production use.


## 2026-12-15 — Public portfolio preparation

- [x] Reviewed the current repository tree and scanned all 17 available commits for obvious credential/key patterns.
- [x] Sanitized the checked-in n8n workflow export: removed n8n credential references, replaced personal notification addresses and environment-specific Confluence/Ollama endpoints with placeholders, and kept the workflow inactive.
- [x] Updated the README and workflow-state documentation to distinguish tested monitoring/escalation behaviour from the experimental, unverified recovery branch.
- [ ] Rewrite Git history before changing repository visibility: historical commits still contain personal notification email addresses and the original environment-specific workflow endpoint values. Current-file sanitization does not remove data from prior commits.
- [ ] Re-scan the rewritten history and verify the public repository contents before switching visibility.
