# New EC2 Instance Prerequisites

_Last reviewed: 2026-11-30_

This document is the rebuild checklist for the **AI-Assisted Self-Healing Docker Monitor** learning lab. It describes a fresh AWS environment; it does not contain credentials, private keys, or environment-specific public IP addresses.

## 1. Recommended EC2 configuration

| Setting | Recommendation |
|---|---|
| Region | Choose a nearby AWS region and keep all lab resources there |
| AMI | Amazon Linux 2023, 64-bit x86 |
| Instance size | Minimum 2 vCPU and 4 GiB RAM for this lab; 2 vCPU / 8 GiB gives more headroom |
| Storage | 20 GiB gp3 EBS minimum; 30 GiB recommended for images, logs and database growth |
| Key pair | Create or select an RSA/ED25519-compatible SSH key supported by your client; keep the private key outside the repository |
| Public access | Public IPv4 only if needed for SSH administration; use a stable Elastic IP only if you specifically need a fixed address |
| IAM role | No broad AWS permissions are required by the application; attach only a narrowly scoped role if a separately chosen AWS feature requires it |

The instance runs n8n and PostgreSQL. Ollama runs on the Windows workstation, not on EC2, so GPU resources are not required on the EC2 instance.

## 2. Security group

Create a dedicated security group for the lab.

| Direction | Protocol / port | Source or destination | Purpose |
|---|---|---|---|
| Inbound | TCP 22 | Your current public IP (/32) only | SSH administration and SSH tunnels |
| Inbound | All other ports | None | No public n8n, PostgreSQL, Docker API or Ollama access |
| Outbound | Required internet access | As required by package and image downloads | OS updates and Docker image pulls |

Do **not** add inbound rules for:
- TCP 5678 (n8n UI)
- TCP 5432 (PostgreSQL)
- TCP 11435 (reverse-tunnel endpoint)
- TCP 2375/2376 (Docker API)

Access the n8n UI through an SSH local-forward tunnel. Keep PostgreSQL on the private Docker network. The Ollama reverse tunnel is an SSH-created connection and must not be exposed through a public security-group rule.

If your workstation IP changes, update the SSH source rule rather than opening port 22 to the world.

## 3. Workstation prerequisites

On the Windows workstation:

- Windows 10/11 with Git Bash or Windows OpenSSH.
- A private SSH key for the EC2 administrator account, stored securely and not committed.
- Git installed and access to the project repository: https://github.com/RepoforKumar/ai-self-healing-docker-monitor
- Ollama installed and running locally on `127.0.0.1:11434`.
- Models used by the current lab: `qwen2.5:3b` and `nomic-embed-text`.
- A working internet connection for GitHub, AWS administration and Confluence.

The EC2 instance does not need Ollama installed. Keep the Ollama service bound to the workstation's loopback interface; use the SSH reverse tunnel for n8n access.

## 4. Software and versions

The last recorded lab used:

| Component | Recorded version / image |
|---|---|
| Operating system | Amazon Linux 2023 |
| n8n | 2.49.8 |
| PostgreSQL | 16-alpine |
| Docker Engine | 25.0.14 |
| Docker Compose | v5.8.1 |
| Ollama chat model | qwen2.5:3b |
| Ollama embedding model | nomic-embed-text |

These are the versions observed in the previous lab, not a promise that they are the newest versions. For a faithful rebuild, pin and verify the versions you intend to use. Do not silently upgrade n8n or PostgreSQL in the middle of a restore.

## 5. External services and credentials

Prepare access to:

1. **Confluence** — a page containing the recovery runbook. The previous lab used a page titled *Server Downtime Recovery Runbook for AWS EC2 Docker Containers*. Page IDs are site-specific; locate the page in the new Confluence site and update the workflow.
2. **SMTP / Gmail** — optional notification credential. Use an app password or approved SMTP credential stored in n8n Credentials, never in the workflow JSON.
3. **GitHub** — access to the repository above.
4. **Ollama** — local workstation service and required models.

Create credentials inside n8n after deployment. Do not place API tokens, Gmail app passwords, SSH private keys or n8n credentials in Git.

## 6. Values to record during provisioning

Keep this information in a private password manager or secure local notes, not in the public repository:

- AWS account and region.
- EC2 instance ID and public IP / Elastic IP, if assigned.
- SSH key-pair name and private-key file location.
- Security-group ID and allowed administrator IP.
- n8n encryption key.
- PostgreSQL password.
- Confluence site, page ID and credential owner.
- SMTP sender identity and credential reference.
- Windows workstation Ollama address and model names.

The n8n encryption key is especially important: credentials stored by n8n depend on it. Preserve the same key when restoring an n8n data backup. If it is lost, encrypted credentials may not be recoverable.

## 7. Backup checklist before deleting an old instance

Before terminating an existing EC2 instance:

- Export the latest n8n workflow JSON and sanitize it.
- Back up the PostgreSQL database if incident history matters.
- Back up the n8n data volume if credentials, users or execution history matter.
- Securely preserve the n8n encryption key and required environment values.
- Save the exact Docker Compose file.
- Save any host-only scripts and configuration not present in Git.
- Confirm the GitHub repository contains the scripts, SQL, workflow export and documentation you need.
- Confirm whether EBS volumes, snapshots or Elastic IPs will remain and continue to incur charges after termination.

Never upload populated `.env` files, database dumps containing secrets, n8n credential databases, private keys or app passwords to the repository.

## 8. Ready-to-build checklist

- [ ] Amazon Linux 2023 EC2 instance launched.
- [ ] SSH inbound restricted to administrator IP.
- [ ] Docker Engine and Docker Compose available.
- [ ] Persistent EBS-backed Docker volumes planned.
- [ ] Windows SSH and Git tools available.
- [ ] Ollama and required models available on Windows.
- [ ] Confluence runbook and SMTP access available.
- [ ] Secure backup location prepared for secrets and encryption key.
- [ ] Project repository cloned and reviewed.

Continue with [the complete project working guide](project-working-guide.md) after the instance is ready.
