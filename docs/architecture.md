# Architecture

## Components

| Component | Responsibility |
|---|---|
| AWS EC2 | Hosts the lab environment |
| Docker Compose | Runs n8n and PostgreSQL |
| n8n | Orchestrates monitoring and decision workflow |
| Restricted SSH monitor account | Exposes a narrow, forced-command inspection interface |
| Docker Engine | Runs the monitored application container |
| Confluence | Stores the approved recovery runbook |
| Ollama | Provides a local, advisory incident diagnosis |
| PostgreSQL | Stores incident history, policy decisions and recovery locks |

## Workflow sequence

1. **Trigger** — starts a monitoring execution.
2. **Inspect** — obtains container state through the restricted SSH gateway.
3. **Collect evidence** — obtains a bounded tail of recent logs.
4. **Build incident** — normalizes status, exit code, OOM flag and log evidence.
5. **Retrieve runbook** — reads the configured Confluence page and validates its identity, version and approval metadata.
6. **AI diagnosis** — sends only the required evidence and runbook context to the local Ollama endpoint. The model returns structured advisory data.
7. **Policy evaluation** — evaluates explicit deterministic conditions. Model output is never treated as permission to execute a command.
8. **Incident persistence** — creates or updates an incident using a stable fingerprint and an idempotent database operation.
9. **Recovery gate** — the database function checks stored policy state, allowlist, lock state, attempt budget and cooldown before reserving a recovery attempt.
10. **Escalation or recovery** — the current workflow escalates ineligible cases. A separate controlled recovery implementation remains future work.

## Network shape

The lab uses an EC2-hosted Docker network for n8n and PostgreSQL. A Windows-hosted Ollama service is made reachable to the lab through an SSH reverse tunnel. The n8n web interface is accessed through a separate local SSH tunnel.

Do not expose n8n, PostgreSQL, Docker API or Ollama directly to the public internet. Use security groups and host firewall rules to restrict access.

## Incident state

The incident ledger records:
- incident UUID and container name
- incident fingerprint
- failure reason and runbook version
- lifecycle status
- restart attempt count and maximum
- detection, update and restart timestamps
- cooldown and resolution timestamps
- AI diagnosis and deterministic policy decision as JSONB

The recovery lock is keyed by container name so concurrent workflow executions cannot independently reserve recovery for the same container.

## Current demonstration

The test container is intentionally stopped with a normal Docker stop. The evidence shows a graceful shutdown and exit code zero. The policy therefore refuses automatic recovery and the incident is persisted as escalated with zero restart attempts. This is the expected safe outcome.
