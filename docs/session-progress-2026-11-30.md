# Session Progress — 2026-11-30

## Summary

This session validated the existing-incident lookup and the denied-recovery/escalation path in the n8n self-healing Docker monitor.

## Verified workflow behaviour

- The PostgreSQL **Find Existing Incident** query returns the matching incident when executed with the resolved parameters:
  - container: `demo-app`
  - fingerprint: `demo-app|exited|1|false|2026-11-30T08:02:15.573368205Z`
  - incident ID: `083e00e8-9d2f-4f5d-a97c-410f901005e7`
- The **Create New Incident** upsert returned the existing incident rather than creating a duplicate.
- **Acquire Recovery Lock** correctly returned `acquired = false`, reason `incident_not_recoverable`, because the incident was already `escalated` and had used its one allowed restart attempt (`1 / 1`).
- The **Recovery Lock Acquired?** false branch routed to **Escalate Incident**.
- **Escalate Incident** retained status `escalated` and did not increase the restart counter.

## Database snapshot observed

Four `demo-app` incident records were present. All were `escalated`. The most recent record had one restart attempt; the other records had attempt counts of 1, 0 and 0 respectively. Existing incident/audit records were preserved.

## Test container state

The `demo-app` test container uses `alpine:3.20` and a startup script that fails on its first start only when `/tmp/recovery-test-failed-once` is absent; subsequent starts run `sleep 3600`. The marker file was observed to exist, so the first-start failure condition has already been consumed. The container was observed running after it was started.

The attempted `docker exec demo-app sh -c 'kill -9 1'` did not stop the container; subsequent inspection still showed it running. No successful recovery test was demonstrated in this session.

## Current milestone status

**Validated:** incident lookup, idempotent existing-incident reuse, recovery-lock denial for an exhausted/escalated incident, false-branch routing, and escalation update.

**Not yet demonstrated:** a fresh eligible incident acquiring the recovery lock, authorized restart execution, post-restart health verification, lock release/cleanup, and notification delivery.

## Safety and repository notes

- Do not reset or delete the existing incident history to manufacture a test.
- Do not claim automatic recovery is complete until the successful recovery path is exercised end to end.
- Keep credentials, private keys, tokens, passwords, and environment files out of Git.
- The n8n workflow export is maintained separately; this note records the runtime validation results from this session.
