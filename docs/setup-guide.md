# Setup Guide

This guide describes the lab at a high level. Replace every placeholder with values from your own environment. Do not paste secrets into this document or commit populated environment files.

## Prerequisites

- Linux EC2 instance in a supported region.
- Docker Engine and Docker Compose plugin.
- n8n and PostgreSQL containers on a private Docker network.
- Windows or Linux workstation with SSH client.
- Ollama running locally with a suitable chat model.
- Confluence page containing an approved, versioned recovery runbook.
- n8n credentials for SSH, Confluence and (later) SMTP.

## 1. Deploy n8n and PostgreSQL

Create a project directory on the EC2 host. Configure Docker Compose with:
- persistent storage for n8n and PostgreSQL;
- a private application network;
- n8n bound to loopback rather than a public interface;
- generated, strong database credentials;
- a generated n8n encryption key;
- a restart policy appropriate for the lab.

Keep the populated environment file out of source control. Validate the Compose configuration before starting services.

## 2. Create the restricted monitor account

Create a dedicated operating-system account that is not in the Docker group. Install a dedicated SSH public key with a forced command and restrictive SSH options. The forced-command gateway should accept only fixed read-only actions and an explicit container allowlist.

Use root-owned scripts with safe permissions. Validate sudoers syntax with `visudo`. Test both allowed and rejected commands before connecting n8n.

## 3. Connect n8n to the monitor

Create an SSH credential in n8n using the dedicated monitor private key. Configure the SSH node to request only the supported status and log actions. Never store the private key in a workflow Code node or repository.

## 4. Connect local Ollama

Run Ollama on the workstation and pull the chosen model. Establish a secured SSH tunnel from the workstation to the EC2 environment so n8n can reach the local Ollama API without exposing it publicly.

Keep the tunnel active while testing. Confirm API reachability from the n8n network before configuring the HTTP Request node.

## 5. Configure the Confluence runbook

Create a runbook with:
- stable document identifier;
- version;
- explicit approval status;
- scope and eligible failure conditions;
- prohibited actions;
- maximum attempt count and cooldown;
- escalation criteria;
- verification and audit requirements.

Store the Confluence API credential in n8n credentials. Validate the page identity and approval metadata before using its content.

## 6. Configure PostgreSQL

Apply `database/schema.sql`. Review the recovery function separately before installing it. Use parameterized queries from n8n and test uniqueness, lock expiry, concurrent requests and attempt limits.

## 7. Validate in safe stages

1. Confirm status and log collection.
2. Confirm runbook retrieval and metadata validation.
3. Confirm AI output is advisory and schema-validated.
4. Confirm each deterministic policy gate with positive and negative test cases.
5. Confirm incident idempotency.
6. Confirm lock and attempt reservation behaviour.
7. Confirm ambiguous and graceful shutdowns escalate with zero restart attempts.

Do not enable restart execution until the separate restart gateway, verification, lock cleanup and failure handling have been reviewed and tested.

## 8. Export workflow safely

When exporting an n8n workflow, inspect the JSON before committing it. Remove credential references where needed, instance-specific hostnames, internal addresses, page IDs, execution data and any embedded secrets. Never export or commit n8n's encryption key or credential database.
