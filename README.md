# AI-Assisted Self-Healing Docker Monitor

A hands-on DevOps automation lab that combines **n8n, Docker, PostgreSQL, Confluence and Ollama** to investigate container incidents, apply deterministic recovery policy and coordinate safe escalation.

The key design principle is:

> AI can help explain an incident. It cannot authorize an operational action.

This repository demonstrates incident evidence collection, runbook validation, advisory AI diagnosis, deterministic policy checks and persistent incident tracking. A controlled recovery path is included as an experimental workflow branch and helper script, but a successful end-to-end automatic recovery has **not** been verified. The exported workflow is inactive and must not be enabled as-is.

## Architecture

```mermaid
flowchart TD
    A[Manual n8n trigger] --> B[Restricted SSH status and logs]
    B --> C[Build incident evidence]
    C --> D[Retrieve approved Confluence runbook]
    D --> E[Ollama advisory diagnosis]
    E --> F[Deterministic policy checks]
    F --> G[(PostgreSQL incident ledger)]
    G --> H[Guarded recovery lock and attempt gate]
    H -->|Denied or ambiguous| I[Escalate for human review]
    H -->|Eligible| J[Experimental recovery branch]
    J --> K[Post-action verification]
```

## Workflow

1. Collect status and bounded logs from an allowlisted Docker container through a restricted SSH interface.
2. Retrieve a versioned recovery runbook from Confluence and validate its metadata and approval state.
3. Send bounded incident evidence to a locally hosted Ollama model for an advisory diagnosis.
4. Evaluate deterministic policy checks independently of the AI output.
5. Store incident state, fingerprints, policy decisions and recovery locks in PostgreSQL.
6. Escalate ineligible, ambiguous or denied incidents for human review.

## Technology

- AWS EC2 / Amazon Linux
- Docker Engine and Docker Compose
- n8n workflow automation
- PostgreSQL incident ledger and recovery locks
- Confluence runbook retrieval
- Ollama with Qwen 2.5 3B for local advisory diagnosis
- SSH forced-command gateway for restricted container inspection
- Bash scripts and SQL

## Current implementation status

**Implemented and exercised**
- n8n and PostgreSQL lab deployment using Docker Compose.
- Restricted SSH monitor interface for fixed status and bounded-log operations.
- Confluence runbook retrieval and metadata validation.
- Local Ollama integration for structured advisory diagnosis.
- Deterministic policy evaluation; AI output cannot grant permissions.
- Incident fingerprinting and idempotent PostgreSQL persistence.
- Guarded database function for recovery-lock and attempt reservation.
- Graceful-stop test correctly escalates with zero restart attempts.

**Present but experimental / not fully verified**
- Separate allowlisted restart helper and a corresponding branch in the exported n8n workflow.
- Post-restart status verification and recovery notification nodes.
- Successful authorized restart and complete lock cleanup/failure handling have not been demonstrated end-to-end.
- SMTP notification nodes require the user's own n8n credential and environment configuration.

The workflow export is **inactive**. Review every node and connection, assign fresh n8n credentials, and complete safe testing before considering activation. Do not grant the read-only monitor account broad Docker privileges.

## Repository layout

```text
.
├── database/
│   ├── schema.sql
│   └── try_start_recovery.sql
├── docs/
│   ├── architecture.md
│   ├── ec2-prerequisites.md
│   ├── progress-log.md
│   ├── project-working-guide.md
│   ├── security-design.md
│   ├── setup-guide.md
│   └── workflow-current-state.md
├── runbook/
│   └── recovery-runbook-template.md
├── scripts/
│   ├── n8n-monitor-gateway.sh
│   ├── n8n-monitor-readonly.sh
│   └── n8n-monitor-restart.sh
└── workflow/
    └── n8n-workflow.json
```

## Security boundaries

- Explicit container allowlist (the learning example uses `demo-app`).
- The monitor SSH account is read-only and is not a member of the Docker group.
- AI output is advisory only; deterministic policy and database checks are separate gates.
- Missing, invalid or unapproved runbook data must fail closed.
- Graceful or ambiguous shutdowns and OOM events require human review under the current policy.
- No Docker socket mount into n8n, arbitrary shell commands, volume deletion or host reboot.
- Keep n8n, PostgreSQL and Ollama private; use SSH tunnels where appropriate.
- Store credentials in n8n Credentials or a secrets manager, never in Git.
- The restart helper must run under a separate, narrowly scoped execution identity after an independent privilege review.

## Setup

Start with [EC2 prerequisites](docs/ec2-prerequisites.md), then follow the [complete project working guide](docs/project-working-guide.md) and [setup guide](docs/setup-guide.md).

The checked-in workflow is a **sanitized template**. Before importing it:
- replace the Confluence site and page placeholders;
- replace the Ollama reverse-tunnel endpoint;
- create and assign fresh SSH, PostgreSQL, Confluence and SMTP credentials in n8n;
- verify the container allowlist and all node connections;
- keep the workflow inactive until the recovery path has been safely tested.

## Limitations

This is a **learning lab**, not a production-ready self-healing platform or a security certification. Review the scripts, SQL, workflow and AWS security configuration before adapting it to real workloads. The automatic recovery branch is experimental and must remain disabled until the full authorization, verification, lock-release and failure-handling paths are tested.

## Step-by-step working method

The full rebuild procedure is maintained in [docs/project-working-guide.md](docs/project-working-guide.md). Use this condensed sequence as the project checklist:

1. Prepare an Amazon Linux EC2 host, install Docker Engine and the Compose plugin, and create the private deployment directory.
2. Create a protected `.env` file with newly generated PostgreSQL and n8n encryption secrets. Recreate the Compose deployment from the working guide; keep n8n bound to loopback.
3. Start PostgreSQL and n8n, confirm both containers are healthy, and access the n8n UI through an SSH local-forward tunnel.
4. Install and test the root-owned restricted SSH gateway and read-only monitor helper. Confirm only the allowlisted `demo-app` status/log actions work; arbitrary commands and other container names must be rejected.
5. Apply `database/schema.sql` and `database/try_start_recovery.sql`; verify the incident tables and guarded recovery function exist.
6. Configure the workstation's Ollama model and secured reverse SSH tunnel. Confirm the n8n container can reach the Ollama API without exposing it publicly.
7. Configure the approved Confluence runbook and create fresh SSH, Confluence and SMTP credentials inside n8n. Import the sanitized workflow JSON, update environment-specific values, inspect every node and keep the workflow inactive during setup.
8. Test evidence collection, runbook validation, advisory AI output, deterministic policy gates, incident idempotency, locks and escalation using safe negative tests first.
9. Treat the restart branch as experimental. A successful authorized automatic recovery has not been demonstrated end-to-end; do not enable it for production or bypass its database/authorization gates to force a test.
10. Back up workflow/data before teardown. Stop the Compose stack with `docker compose down`; do not use `docker compose down -v` unless intentionally deleting persistent n8n and PostgreSQL data.

The complete guide includes exact host setup commands, sample Compose configuration, restricted SSH setup, SQL verification, Ollama tunnelling, workflow import, operational checks and EC2 cleanup.

