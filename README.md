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
