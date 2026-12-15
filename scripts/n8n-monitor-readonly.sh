#!/usr/bin/env bash
# Reference read-only inspection helper.
# Install root-owned with restrictive write permissions.
set -euo pipefail

ACTION="${1:-}"
CONTAINER="${2:-}"

# Explicit allowlist: extend only through reviewed change control.
if [[ "$CONTAINER" != "demo-app" ]]; then
    echo "ERROR: Container not allowlisted"
    exit 1
fi

case "$ACTION" in
    status)
        exec docker inspect "$CONTAINER" \
          --format '{"name":"{{.Name}}","status":"{{.State.Status}}","running":{{.State.Running}},"exit_code":{{.State.ExitCode}},"oom_killed":{{.State.OOMKilled}},"health":"{{if .State.Health}}{{.State.Health.Status}}{{else}}not-configured{{end}}"}'
        ;;
    logs)
        exec docker logs --tail 50 "$CONTAINER" 2>&1
        ;;
    *)
        echo "ERROR: Action not permitted"
        exit 1
        ;;
esac
