# Complete Project Setup and Working Guide

_Last reviewed: 2026-11-30_

This guide rebuilds and operates the **AI-Assisted Self-Healing Docker Monitor** learning lab from a fresh EC2 instance. It follows the architecture in this repository: n8n and PostgreSQL on EC2, restricted SSH inspection of an allowlisted Docker container, Confluence runbook retrieval, local Ollama advisory analysis on Windows, deterministic policy checks, PostgreSQL incident/lock state and controlled recovery scripts.

> **Important status:** the workflow, database gate and restricted restart script are present in the project. The deployed restart script's PostgreSQL stdin issue was corrected with `docker exec -i`. However, a successful authorized automatic recovery has **not** yet been demonstrated end-to-end. Treat recovery as experimental and do not use this lab to manage production workloads.

## 1. Architecture at a glance

- **EC2 / Amazon Linux 2023:** Docker Engine, n8n and PostgreSQL.
- **n8n:** orchestrates monitoring, runbook retrieval, AI analysis, policy checks, incident state, notifications and the controlled recovery branch.
- **PostgreSQL:** stores `recovery_incidents`, `recovery_locks` and the `try_start_recovery(text, uuid)` function.
- **Restricted SSH monitor account:** exposes fixed status and bounded-log commands for `demo-app`; it is not a member of the Docker group.
- **Restart helper:** fixed allowlist, UUID, database authorization, active-lock and container-state checks before the fixed Docker restart command. Keep its execution identity separate from the read-only monitor identity and review its privileges carefully.
- **Confluence:** holds the versioned recovery runbook.
- **Windows + Ollama:** runs `qwen2.5:3b` for advisory incident diagnosis. n8n reaches it through an SSH reverse tunnel.
- **GitHub:** source of truth for scripts, SQL, workflow export and documentation.

## 2. Prepare the EC2 host

Follow [EC2 prerequisites](ec2-prerequisites.md) first. Connect from Windows Git Bash:

```bash
ssh -i "C:/path/to/your-key.pem" ec2-user@EC2_PUBLIC_IP
```

On Amazon Linux 2023, install and start Docker:

```bash
sudo dnf update -y
sudo dnf install -y docker git
sudo systemctl enable --now docker
sudo usermod -aG docker ec2-user
```

Log out and reconnect so the new Docker group membership takes effect. Verify:

```bash
docker version
docker compose version
```

If the Compose plugin is not available, install a compatible Docker Compose plugin using the current Docker instructions for Amazon Linux 2023. Do not continue until `docker compose version` works.

Create the deployment directory:

```bash
sudo mkdir -p /opt/self-healing-monitor
sudo chown ec2-user:ec2-user /opt/self-healing-monitor
cd /opt/self-healing-monitor
```

## 3. Create the private environment file and Compose deployment

The original deployment used n8n 2.49.8 and PostgreSQL 16-alpine. The original populated `docker-compose.yml` and `.env` are deployment files and are deliberately not stored in GitHub. Recreate them from this reference and keep the values private.

Generate strong values on the EC2 host:

```bash
openssl rand -hex 32
openssl rand -hex 32
```

Create `/opt/self-healing-monitor/.env` with the generated values:

```dotenv
POSTGRES_PASSWORD=REPLACE_WITH_FIRST_RANDOM_VALUE
N8N_ENCRYPTION_KEY=REPLACE_WITH_SECOND_RANDOM_VALUE
```

Protect it:

```bash
chmod 600 .env
```

Create `docker-compose.yml`:

```yaml
services:
  postgres:
    image: postgres:16-alpine
    container_name: n8n-postgres
    restart: unless-stopped
    environment:
      POSTGRES_USER: n8n
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}
      POSTGRES_DB: n8n
    volumes:
      - postgres_data:/var/lib/postgresql/data
    networks:
      - monitor-net
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U n8n -d n8n"]
      interval: 10s
      timeout: 5s
      retries: 10

  n8n:
    image: n8nio/n8n:2.49.8
    container_name: n8n
    restart: unless-stopped
    ports:
      - "127.0.0.1:5678:5678"
    environment:
      DB_TYPE: postgresdb
      DB_POSTGRESDB_HOST: postgres
      DB_POSTGRESDB_PORT: 5432
      DB_POSTGRESDB_DATABASE: n8n
      DB_POSTGRESDB_USER: n8n
      DB_POSTGRESDB_PASSWORD: ${POSTGRES_PASSWORD}
      N8N_ENCRYPTION_KEY: ${N8N_ENCRYPTION_KEY}
      N8N_HOST: localhost
      N8N_PORT: 5678
      N8N_PROTOCOL: http
      N8N_SECURE_COOKIE: "false"
      GENERIC_TIMEZONE: Asia/Kolkata
      TZ: Asia/Kolkata
    volumes:
      - n8n_data:/home/node/.n8n
    depends_on:
      postgres:
        condition: service_healthy
    networks:
      - monitor-net

volumes:
  postgres_data:
  n8n_data:

networks:
  monitor-net:
    driver: bridge
```

Validate and start:

```bash
docker compose config
docker compose up -d
docker compose ps
docker logs --tail 100 n8n
docker logs --tail 100 n8n-postgres
```

This is a rebuild reference, not a byte-for-byte backup of the previous Compose file. Compare it with the n8n version and settings you intend to run. Keep the port binding on `127.0.0.1`; do not expose n8n directly to the internet.

## 4. Open the n8n UI through SSH

From a separate Windows Git Bash terminal, create a local-forward tunnel:

```bash
ssh -i "C:/path/to/your-key.pem" -N -L 5678:127.0.0.1:5678 ec2-user@EC2_PUBLIC_IP
```

Keep the terminal open and browse to:

```text
http://localhost:5678
```

Complete the n8n owner setup. Create credentials in n8n itself; never paste secrets into workflow Code nodes or repository files.

## 5. Install the project files on EC2

On Windows, clone or update the repository:

```bash
git clone https://github.com/RepoforKumar/ai-self-healing-docker-monitor.git
cd ai-self-healing-docker-monitor
```

Copy the project files to EC2 using SCP, or clone the repository on EC2. The repository contains reference scripts and SQL; review them before installation.

Install the root-owned helper scripts on EC2 from the repository directory:

```bash
sudo install -o root -g root -m 0755 scripts/n8n-monitor-readonly.sh /usr/local/sbin/n8n-monitor-readonly
sudo install -o root -g root -m 0755 scripts/n8n-monitor-gateway.sh /usr/local/sbin/n8n-monitor-gateway
sudo install -o root -g root -m 0755 scripts/n8n-monitor-restart.sh /usr/local/sbin/n8n-monitor-restart
```

The restart script is a separate privileged operation. Do not make the read-only monitor user a member of the Docker group just to run it. Configure a separate, narrowly scoped execution identity and SSH credential for the restart node only after reviewing the command path, sudoers rules, ownership and authorization checks. Do not grant arbitrary shell or unrestricted Docker access to an n8n credential.

### Restricted monitor account

Create a dedicated `monitor` OS user with no interactive shell if compatible with the chosen forced-command setup, and do **not** add it to the Docker group. Configure its SSH public key with a forced command and forwarding/PTY restrictions. The authorized-key entry should follow this pattern, replacing the public key with the actual public key:

```text
command="/usr/local/sbin/n8n-monitor-gateway",no-port-forwarding,no-agent-forwarding,no-X11-forwarding,no-pty ssh-ed25519 REPLACE_WITH_PUBLIC_KEY n8n-monitor
```

Allow only the two fixed helper commands through sudo. Edit a dedicated sudoers file with `visudo`, validate it with `visudo -cf`, and test both permitted and rejected requests. The exact account setup and sudoers syntax must be reviewed on the target AMI before use.

The gateway in this repository permits only:
- `status demo-app`
- `logs demo-app`

The read-only helper enforces the `demo-app` allowlist and limits logs to the last 50 lines. Do not replace this boundary with a Docker socket mount or a general-purpose shell.

## 6. Configure PostgreSQL

Apply the schema and recovery function from the repository. First inspect the files and confirm the target database:

```bash
docker exec -i n8n-postgres psql -X -v ON_ERROR_STOP=1 -U n8n -d n8n < database/schema.sql
docker exec -i n8n-postgres psql -X -v ON_ERROR_STOP=1 -U n8n -d n8n < database/try_start_recovery.sql
```

Verify the expected objects:

```bash
docker exec n8n-postgres psql -U n8n -d n8n -c "
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN ('recovery_incidents', 'recovery_locks');

SELECT routine_name, routine_type
FROM information_schema.routines
WHERE routine_schema = 'public'
  AND routine_name = 'try_start_recovery';
"
```

Expected: both tables and the `try_start_recovery` function. Use the function's parameter order exactly as defined in the SQL file: container name first, incident UUID second. Keep SQL parameterized in n8n.

## 7. Configure the Windows Ollama service and reverse tunnel

On Windows, verify Ollama is running and the models are present:

```bash
curl http://127.0.0.1:11434/api/tags
ollama list
```

If needed, pull the models:

```bash
ollama pull qwen2.5:3b
ollama pull nomic-embed-text
```

The EC2 SSH server must permit the intended reverse-listen address and port. In the previous lab, the reverse tunnel listened on the EC2 Docker bridge gateway at `DOCKER_GATEWAY_IP:11435`, with SSH configured to permit that listen address. Re-check the actual Docker gateway on a new instance; do not assume it will always be `DOCKER_GATEWAY_IP`.

From Windows Git Bash, run the reverse tunnel (replace the key path, gateway address if different, and public IP):

```bash
ssh -o ServerAliveInterval=30 -o ServerAliveCountMax=3 \
  -i "C:/path/to/your-key.pem" \
  -N -R DOCKER_GATEWAY_IP:11435:127.0.0.1:11434 \
  ec2-user@EC2_PUBLIC_IP
```

Keep this terminal open while n8n uses Ollama. Verify from inside the n8n container:

```bash
docker exec n8n sh -c 'wget -qO- http://DOCKER_GATEWAY_IP:11435/api/tags'
```

If the request fails, check Ollama, the reverse tunnel, the SSH server's `PermitListen` configuration and the actual Docker gateway. Do not expose Ollama publicly.

## 8. Configure Confluence and the runbook

Create or locate the recovery runbook in your Confluence site. The previous lab used the title **Server Downtime Recovery Runbook for AWS EC2 Docker Containers**; the page ID will differ in a new site.

The runbook should contain:
- stable title and page identifier;
- version and approval status;
- explicit scope and eligible failure criteria;
- prohibited actions and escalation criteria;
- maximum restart attempts and cooldown;
- verification requirements.

The workflow expects explicit metadata, including an approved state and an explicit automatic-recovery authorization field. In the learning lab, the approved test metadata used `approval_status=approved` and `automatic_recovery_authorized=true`. Set these only after reviewing the runbook; approval does not override the deterministic policy or database gate.

Create a Confluence credential in n8n and update the workflow's page ID/site references for the new environment.

## 9. Import and configure the n8n workflow

1. Open n8n through the SSH tunnel.
2. Import `workflow/n8n-workflow.json`.
3. Review every node and connection; imported workflow JSON does not restore credentials.
4. Recreate and assign the required credentials:
   - SSH credential for the restricted monitor account.
   - Separate restricted SSH credential for the restart helper, if enabling that branch.
   - Confluence API credential.
   - SMTP credential for notification nodes.
5. Update Confluence page identifiers, EC2 host references, Docker gateway address and any environment-specific values.
6. Confirm the Ollama HTTP Request node points to the reverse-tunnel address and uses the intended model.
7. Confirm the workflow's fixed container allowlist is `demo-app`.
8. Keep the workflow inactive or use manual execution until all connections and policy branches are reviewed.

The workflow export is a template. Recreating n8n credentials and checking environment-specific node settings is mandatory.

## 10. Test in safe stages

Run the following sequence and record the results in the project progress log:

1. **Infrastructure:** `docker compose ps` shows n8n and PostgreSQL healthy.
2. **UI:** n8n is reachable only through the SSH local-forward tunnel.
3. **Monitor SSH:** status and bounded logs work for `demo-app`; arbitrary commands and other container names are rejected.
4. **Ollama:** the n8n container can call the local model through the reverse tunnel.
5. **Confluence:** the workflow retrieves the correct runbook and validates its identity, version and approval metadata.
6. **AI advisory:** malformed or incomplete model output fails closed; AI output never creates restart permission.
7. **Graceful-stop test:** a deliberate normal stop (exit code 0) is escalated and does not consume a restart attempt.
8. **Database:** incident idempotency, lock contention, expiry, cooldown and attempt-limit denials are tested.
9. **Restart helper:** test argument validation and authorization-denial paths first. Do not bypass database checks or reset attempt counters to force a successful test.
10. **Recovery verification:** only after reviewing all guards, perform a fresh disposable failure-injection test and verify the application-level health state, incident state, attempt count, lock cleanup and notification.

The current recorded lab has a corrected restart script, a database authorization gate and an n8n recovery branch, but **successful automatic recovery remains unverified**. Do not call this production-ready.

## 11. Operational commands

Check services:

```bash
cd /opt/self-healing-monitor
docker compose ps
docker compose logs --tail 100 n8n
docker compose logs --tail 100 postgres
```

Check the demo container:

```bash
docker inspect demo-app --format 'Status={{.State.Status}} ExitCode={{.State.ExitCode}} OOMKilled={{.State.OOMKilled}}'
```

Check database objects and recent incidents:

```bash
docker exec n8n-postgres psql -U n8n -d n8n -c "SELECT incident_id, container_name, status, restart_attempts, max_restart_attempts, updated_at FROM recovery_incidents ORDER BY updated_at DESC LIMIT 10;"
```

Stop the lab without deleting persistent volumes:

```bash
cd /opt/self-healing-monitor
docker compose down
```

Start it again:

```bash
docker compose up -d
```

Do not use `docker compose down -v` unless you intentionally want to delete the persistent n8n and PostgreSQL volumes.

## 12. Backup and restore

Before an instance replacement or termination:

- Export workflow JSON from n8n and inspect it for secrets.
- Create a PostgreSQL logical backup using `pg_dump` and store it securely outside the EC2 instance.
- Back up the n8n data volume, or use a supported n8n backup procedure.
- Preserve the exact `N8N_ENCRYPTION_KEY` and Compose/environment configuration in a secure password manager.
- Copy host-installed scripts and SSH configuration that are not already represented in Git.
- Test restore on a fresh instance before deleting the original if the data matters.

GitHub stores the project source, not the live n8n credential store, PostgreSQL incident records or Docker volumes.

## 13. Terminate or pause the EC2 lab

If you are finished:
1. Export and back up anything you need.
2. Stop the Compose stack if you want a clean shutdown.
3. In the AWS EC2 console, terminate the instance only after checking the root EBS volume's delete-on-termination setting and any separately attached volumes.
4. Check for unattached EBS volumes, snapshots, Elastic IPs and other billable resources after termination.
5. Remove unneeded resources deliberately; snapshots are backups and may incur storage charges.

If you want to keep the instance for a short break, stopping it usually reduces compute charges, but EBS storage and any retained Elastic IP or other resources may still cost money. Review the current AWS billing details for your region and resource types.

## 14. Repository map

- `workflow/n8n-workflow.json` — exported n8n workflow template.
- `database/schema.sql` — incident and recovery-lock tables.
- `database/try_start_recovery.sql` — guarded attempt/lock reservation function.
- `scripts/n8n-monitor-gateway.sh` — forced-command SSH gateway.
- `scripts/n8n-monitor-readonly.sh` — allowlisted status/log helper.
- `scripts/n8n-monitor-restart.sh` — fixed restart helper with database and container checks.
- `docs/ec2-prerequisites.md` — new-instance checklist.
- `docs/project-working-guide.md` — this end-to-end guide.

## 15. Completion checklist

- [ ] New EC2 instance and security group created.
- [ ] Docker and Compose installed.
- [ ] n8n and PostgreSQL started with persistent volumes.
- [ ] n8n UI accessed only through SSH tunnel.
- [ ] Restricted monitor account and forced-command gateway tested.
- [ ] Database schema and recovery function installed.
- [ ] Windows Ollama reverse tunnel verified from n8n.
- [ ] Confluence runbook and n8n credentials configured.
- [ ] Workflow imported and environment-specific values updated.
- [ ] Safe negative tests passed.
- [ ] Successful authorized recovery and cleanup verified in a disposable test.
- [ ] Backups and restore procedure tested before any production adaptation.
