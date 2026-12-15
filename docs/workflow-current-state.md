# Current n8n Workflow — As Built

> **Public-template warning:** The exported workflow includes an experimental restart/verification branch. It is deliberately inactive, contains placeholders instead of live endpoints, and has no imported n8n credentials. The branch has not been proven end-to-end; do not enable it without reviewing and testing authorization, lock cleanup and failure handling.

_Last updated: 2026-11-29_

This is a record of the workflow as it currently exists. It is not an n8n workflow export and does not describe unfinished recovery functionality as completed.

## Current result

The test deliberately stopped `demo-app` using a normal Docker stop. Evidence included exit code `0` and graceful shutdown signals. The deterministic policy correctly rejected automatic recovery. PostgreSQL shows the incident as `escalated`, with `restart_attempts = 0` and `max_restart_attempts = 1`.

**This is the expected safe result. No Docker restart is currently executed.**

## Workflow diagram

```mermaid
flowchart TD
 A[Start Monitoring] --> B[Get Container Status]
 B --> C[Parse Container Status]
 C --> D{Is Container Running?}
 D -->|Running| END[End]
 D -->|Stopped| E[Collect Container Logs]
 E --> F[Combine Status + Logs]
 F --> G[Build Incident Record]
 G --> H[Retrieve Confluence Runbook]
 H --> I[Extract Runbook Content]
 I --> J[Combine Incident + Runbook]
 J --> K[Build Ollama Request]
 K --> L[Analyze Incident with Ollama]
 L --> M[Parse AI Diagnosis]
 M --> N[Combine Incident + AI Diagnosis]
 N --> O[Evaluate Recovery Policy]
 O --> P[Generate Incident Fingerprint]
 P --> Q[Find Existing Incident]
 Q --> R{Incident found?}
 R -->|Yes| S[Update Existing Incident]
 R -->|No| T[Create New Incident]
 S --> U[Acquire Recovery Lock]
 T --> U
 U --> V{Recovery Lock Acquired?}
 V -->|No| W[Escalate Incident]
 V -->|Yes| X[Experimental recovery branch - disabled / unverified]
```

## Node inventory

| # | Node | Responsibility |
|---:|---|---|
| 1 | Start Monitoring | Manual trigger. |
| 2 | Get Container Status | SSH status request for the allowlisted demo container. |
| 3 | Parse Container Status | Parses the status JSON. |
| 4 | Is Container Running? | IF node; only stopped containers enter investigation. |
| 5 | Collect Container Logs | Retrieves bounded recent logs over restricted SSH. |
| 6 | Combine Status + Logs | Merges status and log evidence. |
| 7 | Build Incident Record | Normalizes incident details and evidence. |
| 8 | Retrieve Confluence Runbook | Retrieves the configured runbook using an n8n credential. |
| 9 | Extract Runbook Content | Extracts content and validates document identity, version, page state and approval metadata. |
| 10 | Combine Incident + Runbook | Combines incident evidence and runbook data. |
| 11 | Build Ollama Request | Builds the structured advisory prompt. |
| 12 | Analyze Incident with Ollama | Calls local Qwen 2.5 3B through an SSH reverse tunnel. |
| 13 | Parse AI Diagnosis | Parses the model's structured response. |
| 14 | Combine Incident + AI Diagnosis | Combines incident, runbook and AI output. |
| 15 | Evaluate Recovery Policy | Applies deterministic gates; AI cannot override them. |
| 16 | Generate Incident Fingerprint | Creates stable incident identity and carries policy/diagnosis data. |
| 17 | Find Existing Incident | Looks up an active matching incident in PostgreSQL. |
| 18 | Create New Incident | Inserts a new incident with conflict handling for idempotency. |
| 19 | IF found true/false | Routes existing incidents to update and new incidents to insert. |
| 20 | Update Existing Incident | Refreshes timestamps and stores current diagnosis and policy JSONB. |
| 21 | Acquire Recovery Lock | Calls the guarded PostgreSQL function with container name and incident UUID. |
| 22 | Recovery Lock Acquired? | Tests the function's `acquired` result. |
| 23 | Escalate Incident | Marks the incident escalated when the recovery gate denies acquisition. |

The two incident branches may use separate instances of the lock node on the canvas; both must pass the same guarded database gate.

## Deterministic policy gates

The current policy evaluates:
- explicit container allowlist (`demo-app`);
- runbook availability, metadata validity and approval;
- container confirmed stopped and not running;
- not OOM-killed;
- eligible abnormal-failure evidence;
- no ambiguous graceful shutdown;
- AI diagnosis does not request human intervention;
- recovery lock and attempt-limit checks.

The current policy code initializes `recovery_lock_clear` and `restart_attempt_limit_ok` as false. The database recovery function is a separate gate intended to re-check stored policy and atomically reserve a lock and attempt. A positive AI diagnosis or a successful earlier IF node is not sufficient authorization.

### Current deliberate-stop test

| Field | Result |
|---|---|
| Container | `demo-app` |
| Exit code | `0` |
| Graceful shutdown | Detected |
| Policy outcome | Human intervention required |
| Database status | `escalated` |
| Attempts | `0 / 1` |

## Supporting components

### EC2, Docker and n8n
An AWS EC2 Linux host runs n8n and PostgreSQL with Docker Compose. n8n's web UI is bound to loopback and accessed through an SSH local-forward tunnel. PostgreSQL and n8n communicate over a private Docker network.

### Restricted monitor SSH account
A dedicated `monitor` operating-system user is not in the Docker group. Its SSH key uses restrictive options and a forced-command gateway. Only fixed status and bounded-log operations for the allowlisted demo container are exposed. A root-owned helper validates the action and container name. The current monitor interface is read-only.

### Local Ollama
Ollama runs on the workstation. n8n reaches it through an SSH reverse tunnel. The model (`qwen2.5:3b`) provides advisory diagnosis only; it cannot execute commands or authorize recovery.

### Confluence
The workflow retrieves a versioned runbook and validates its document identity, version and approval metadata. Runbook approval is one input to policy, not permission by itself.

### PostgreSQL
The database stores incident fingerprints, lifecycle status, attempt counters, timestamps, AI diagnosis JSONB, policy JSONB and recovery locks. Schema: [database/schema.sql](../database/schema.sql).

## Safety boundaries

- Explicit allowlist; current demo target is `demo-app`.
- AI output is advisory only.
- Missing, invalid or unapproved runbook data must fail closed.
- Graceful or ambiguous shutdowns are escalated.
- OOM-killed containers are not eligible under the current policy.
- Monitor SSH is read-only; no restart command is exposed.
- No volume/data deletion, host reboot, infrastructure changes or arbitrary AI-generated shell commands.
- Secrets, API tokens, private keys and environment files must never be committed.

## Experimental / not fully validated

These are future tasks, not completed workflow features:

1. End-to-end validation of the separate fixed-command restart gateway and its execution identity.
2. Confirmation that policy is revalidated immediately before restart.
3. Application-level post-restart health verification.
4. Complete lock release, expiry and failure handling.
5. Reconfiguration and validation of SMTP notifications using fresh n8n credentials.
6. Automated failure-injection, concurrency, timeout and attempt-limit tests.
7. Re-import and validation of the sanitized workflow template with environment-specific credentials.

Do not grant restart permissions or treat this as production-ready until these items are implemented and reviewed.

## Resume checklist

- [ ] Re-open the n8n canvas and verify connections against this document.
- [ ] Verify the installed `try_start_recovery` function definition and test denial/reservation paths.
- [ ] Define precise unexpected-failure evidence and policy rule IDs.
- [ ] Keep the graceful-stop test escalated.
- [ ] Design and review the restart gateway separately.
- [ ] Implement post-action verification and all lock cleanup paths.
- [ ] Add notifications using n8n credentials.
- [x] Add a sanitized workflow template with credential references removed and environment-specific endpoints replaced by placeholders.

**As-built status:** Monitoring, evidence collection, runbook retrieval, AI advisory diagnosis, deterministic policy evaluation, incident persistence and safe escalation have been implemented and exercised. A restart helper and experimental workflow branch are present, but successful automatic recovery and complete lock cleanup remain unverified.
