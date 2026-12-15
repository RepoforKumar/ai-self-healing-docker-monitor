#!/bin/bash
set -euo pipefail

CONTAINER="${1:-}"
INCIDENT_ID="${2:-}"

# Strict allowlist and UUID validation
if [[ "$CONTAINER" != "demo-app" ]]; then
    echo "ERROR: Container not allowlisted"
    exit 1
fi

if [[ ! "$INCIDENT_ID" =~ ^[0-9a-fA-F-]{36}$ ]]; then
    echo "ERROR: Invalid incident ID"
    exit 1
fi

# Verify authorization and active, unexpired lock in PostgreSQL
AUTHORIZED=$(docker exec -i n8n-postgres psql -X -qAt \
    -U n8n -d n8n \
    -v ON_ERROR_STOP=1 \
    -v incident_id="$INCIDENT_ID" \
    -v container="$CONTAINER" <<'SQL'
SELECT CASE WHEN
    i.status = 'restarting'
    AND i.restart_attempts = 1
    AND i.max_restart_attempts = 1
    AND i.policy_decision->>'restart_authorized' = 'true'
    AND (i.policy_decision->'checks') @>
        '{"container_allowlisted":true,
          "runbook_available":true,
          "runbook_metadata_valid":true,
          "runbook_approved":true,
          "container_confirmed_stopped":true,
          "not_oom_killed":true,
          "eligible_failure_reason":true,
          "no_ambiguous_graceful_shutdown":true,
          "ai_does_not_require_human":true}'::jsonb
    AND l.lock_status = 'active'
    AND l.expires_at > NOW()
THEN 'yes' ELSE 'no' END
FROM recovery_incidents i
JOIN recovery_locks l
  ON l.incident_id = i.incident_id
 AND l.container_name = i.container_name
WHERE i.incident_id = :'incident_id'::uuid
  AND i.container_name = :'container';
SQL
)

if [[ "$AUTHORIZED" != "yes" ]]; then
    echo "ERROR: Recovery authorization or lock validation failed"
    exit 1
fi

# Independently verify the container is stopped and not OOM-killed
STATE=$(docker inspect "$CONTAINER" \
    --format '{{.State.Running}} {{.State.OOMKilled}}')

if [[ "$STATE" != "false false" ]]; then
    echo "ERROR: Container is running or OOM-killed"
    exit 1
fi

# Execute only the fixed, allowlisted Docker action
docker restart "$CONTAINER"
