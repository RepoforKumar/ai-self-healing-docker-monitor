CREATE OR REPLACE FUNCTION public.try_start_recovery(p_container_name text, p_incident_id uuid)
 RETURNS TABLE(acquired boolean, reason text, restart_attempts integer)
 LANGUAGE plpgsql
AS $function$
DECLARE
    v_rows INTEGER;
    v_attempts INTEGER;
    v_policy JSONB;
    v_current_attempts INTEGER;
    v_max_attempts INTEGER;
    v_cooldown_until TIMESTAMPTZ;
    v_status TEXT;
BEGIN
    IF p_container_name <> 'demo-app' THEN
        RETURN QUERY SELECT false, 'container_not_allowlisted'::TEXT, 0;
        RETURN;
    END IF;

    SELECT
        ri.policy_decision,
        ri.restart_attempts,
        ri.max_restart_attempts,
        ri.cooldown_until,
        ri.status
    INTO
        v_policy,
        v_current_attempts,
        v_max_attempts,
        v_cooldown_until,
        v_status
    FROM recovery_incidents AS ri
    WHERE ri.incident_id = p_incident_id
      AND ri.container_name = p_container_name
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN QUERY SELECT false, 'incident_not_found'::TEXT, 0;
        RETURN;
    END IF;

    IF v_status IN ('escalated', 'recovered', 'failed', 'restarting') THEN
        RETURN QUERY SELECT false, 'incident_not_recoverable'::TEXT, v_current_attempts;
        RETURN;
    END IF;

    IF COALESCE((v_policy->>'restart_authorized')::BOOLEAN, false) IS NOT TRUE
       OR NOT COALESCE((v_policy->'checks'->>'container_allowlisted')::BOOLEAN, false)
       OR NOT COALESCE((v_policy->'checks'->>'runbook_available')::BOOLEAN, false)
       OR NOT COALESCE((v_policy->'checks'->>'runbook_metadata_valid')::BOOLEAN, false)
       OR NOT COALESCE((v_policy->'checks'->>'runbook_approved')::BOOLEAN, false)
       OR NOT COALESCE((v_policy->'checks'->>'container_confirmed_stopped')::BOOLEAN, false)
       OR NOT COALESCE((v_policy->'checks'->>'not_oom_killed')::BOOLEAN, false)
       OR NOT COALESCE((v_policy->'checks'->>'eligible_failure_reason')::BOOLEAN, false)
       OR NOT COALESCE((v_policy->'checks'->>'no_ambiguous_graceful_shutdown')::BOOLEAN, false)
       OR NOT COALESCE((v_policy->'checks'->>'ai_does_not_require_human')::BOOLEAN, false)
    THEN
        RETURN QUERY SELECT false, 'policy_not_authorized'::TEXT, v_current_attempts;
        RETURN;
    END IF;

    IF v_current_attempts >= v_max_attempts THEN
        RETURN QUERY SELECT false, 'restart_limit_reached'::TEXT, v_current_attempts;
        RETURN;
    END IF;

    IF v_cooldown_until IS NOT NULL AND v_cooldown_until > NOW() THEN
        RETURN QUERY SELECT false, 'cooldown_active'::TEXT, v_current_attempts;
        RETURN;
    END IF;

    INSERT INTO recovery_locks AS rl (
        container_name, incident_id, acquired_at, expires_at, lock_status
    )
    VALUES (
        p_container_name, p_incident_id, NOW(),
        NOW() + INTERVAL '5 minutes', 'active'
    )
    ON CONFLICT (container_name)
    DO UPDATE SET
        incident_id = EXCLUDED.incident_id,
        acquired_at = NOW(),
        expires_at = NOW() + INTERVAL '5 minutes',
        lock_status = 'active'
    WHERE rl.lock_status <> 'active'
       OR rl.expires_at <= NOW();

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    IF v_rows = 0 THEN
        RETURN QUERY SELECT false, 'recovery_lock_already_active'::TEXT, v_current_attempts;
        RETURN;
    END IF;

    UPDATE recovery_incidents AS ri
    SET
        restart_attempts = ri.restart_attempts + 1,
        last_restart_at = NOW(),
        cooldown_until = NOW() + INTERVAL '10 minutes',
        status = 'restarting',
        updated_at = NOW()
    WHERE ri.incident_id = p_incident_id
      AND ri.container_name = p_container_name
      AND ri.restart_attempts < ri.max_restart_attempts
    RETURNING ri.restart_attempts INTO v_attempts;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    IF v_rows = 0 THEN
        UPDATE recovery_locks AS rl
        SET lock_status = 'released'
        WHERE rl.container_name = p_container_name
          AND rl.incident_id = p_incident_id;

        RETURN QUERY SELECT false, 'attempt_reservation_failed'::TEXT, v_current_attempts;
        RETURN;
    END IF;

    RETURN QUERY SELECT true, 'lock_acquired'::TEXT, v_attempts;
END;
$function$

