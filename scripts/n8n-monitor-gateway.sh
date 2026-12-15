#!/usr/bin/env bash
# Reference forced-command gateway for the restricted monitor SSH account.
# Install as a root-owned executable; review paths and sudoers on the target host.
set -euo pipefail

case "${SSH_ORIGINAL_COMMAND:-}" in
  "cd / ; status demo-app"|"status demo-app")
    exec sudo -n /usr/local/sbin/n8n-monitor-readonly status demo-app
    ;;
  "cd / ; logs demo-app"|"logs demo-app")
    exec sudo -n /usr/local/sbin/n8n-monitor-readonly logs demo-app
    ;;
  *)
    printf 'Rejected SSH command\n' >&2
    echo "ERROR: Command not permitted"
    exit 1
    ;;
esac
