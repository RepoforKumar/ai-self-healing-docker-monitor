-- PostgreSQL schema for the learning-lab incident ledger.
-- Review and apply in the intended database. No credentials belong here.

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE IF NOT EXISTS recovery_incidents (
    incident_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    container_name TEXT NOT NULL,
    incident_fingerprint TEXT NOT NULL,
    failure_reason TEXT,
    runbook_version TEXT,
    status TEXT NOT NULL DEFAULT 'detected'
        CHECK (status IN (
            'detected',
            'investigating',
            'restart_authorized',
            'restarting',
            'recovered',
            'escalated',
            'failed'
        )),
    restart_attempts INTEGER NOT NULL DEFAULT 0
        CHECK (restart_attempts >= 0),
    max_restart_attempts INTEGER NOT NULL DEFAULT 1
        CHECK (max_restart_attempts >= 0),
    first_detected_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_detected_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_restart_at TIMESTAMPTZ,
    cooldown_until TIMESTAMPTZ,
    resolved_at TIMESTAMPTZ,
    ai_diagnosis JSONB,
    policy_decision JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_recovery_incidents_container
    ON recovery_incidents (container_name);

CREATE INDEX IF NOT EXISTS idx_recovery_incidents_fingerprint
    ON recovery_incidents (incident_fingerprint);

CREATE INDEX IF NOT EXISTS idx_recovery_incidents_status
    ON recovery_incidents (status);

-- One active record per container/fingerprint. A later incident can be
-- created after the prior record is marked recovered or failed.
CREATE UNIQUE INDEX IF NOT EXISTS
    idx_one_active_incident_per_container_fingerprint
ON recovery_incidents (container_name, incident_fingerprint)
WHERE status NOT IN ('recovered', 'failed');

CREATE TABLE IF NOT EXISTS recovery_locks (
    container_name TEXT PRIMARY KEY,
    incident_id UUID NOT NULL,
    acquired_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL,
    lock_status TEXT NOT NULL DEFAULT 'active'
        CHECK (lock_status IN ('active', 'released', 'expired'))
);

CREATE INDEX IF NOT EXISTS idx_recovery_locks_expiry
    ON recovery_locks (expires_at);
