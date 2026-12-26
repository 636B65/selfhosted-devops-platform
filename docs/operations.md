# Operations

## Prepare the lab

Use an existing VLAN-aware bridge, routed VLANs, a separate management segment, HTTPS DNS and a trusted Proxmox CA. Follow [security prerequisites](../SECURITY.md). Enable ISO and snippets on directory storage, images on guest storage and backups on external NFS or PBS. Set bridge, store, image_store, backup_storage, schedule and keep in tfvars. DHCP needs guest agent reporting and stable leases. Static IPv4 requires CIDR and gateway. Check addresses against MAC leases before using inventory.

Use a dedicated privilege-separated API token with intersecting user and token ACLs. Scope VM allocation, audit, power, configuration and backup rights to intended guests or a resource pool. Limit datastore audit, allocation, template download and space to selected stores. Allow network use on the selected bridge and node audit. Cluster backup schedules may require elevated cluster rights. Review denied API calls with the administrator instead of granting Administrator. Snippet upload also requires a dedicated SSH agent identity and restricted node access via PROXMOX_VE_SSH_USERNAME. Verify effective ACLs, SSH command restrictions and host fingerprints in the lab. Exact minimum ACLs have not been tested.

Local state is per root. Keep it on encrypted storage with mode 0600. Before first init optionally copy docs/state.example to backend.tf inside the chosen root. Use an external versioned S3-compatible service supporting locking and encryption, a unique key per environment and credentials from the environment. Export TF_ENCRYPTION from a protected copy of docs/encryption.example with a random passphrase. Escrow that key offline. Existing plaintext state requires a separately reviewed migration. Never lose state or share it between roots.

## First boot and identities

Use dedicated fresh Ubuntu guests. The base role owns Docker configuration. Install internal root certificates in guest, controller, Docker and job trust stores before HTTPS checks. Supply an internal full chain and matching key or use a Let's Encrypt DNS-01 client on the controller. Point cert_file and key_file at differently named files. Run the Forgejo role on renewal. Keep TCP 80 closed.

On the service VM as root in /opt/platform run the following once. Save the generated password securely.

```sh
docker compose exec -u git forgejo forgejo admin user create --admin --username operator --email admin@example.org --random-password --must-change-password
```

Sign in over the permanent HTTPS domain. Enroll a passkey or FIDO2 YubiKey under user security settings and save recovery codes offline. Create a non-admin automation account matching owner, issue a repository-scoped write token and add forge_token to Vault. Use read-only GitHub credentials for private mirrors. Run make repositories. Existing repositories and existing branch policies are preserved. Review visibility, allowed teams and branch protection manually after changes. Native main requires one approval. Use pull requests and signed release tags.

## Cutover and jobs

Pull mirroring transfers Git history and refs. Issues, reviews, PR metadata, secrets, workflow runs, permissions, webhooks, release attachments and package contents need separate migration. Validate LFS objects independently. Workflow files travel with Git. Do not register workers against mirrors.

Freeze GitHub writes and disable its release, Actions and Renovate jobs. Compare refs, transfer metadata and convert the mirror to a regular repository through Forgejo settings. Remove github from its inventory entry. Set primary true, deploy Forgejo alone, issue repository registration tokens, populate runner_tokens and deploy again. Revoke previous registrations before changing trust. Set PLATFORM_PRIMARY=true only on native repositories. Allowlist renovate_targets on a dedicated trusted VM with a scoped renovate_token. For rollback stop jobs first, reconcile new commits, undo these switches and restore GitHub ownership.

Replace GitHub-hosted labels with isolated or trusted, use explicit actions URLs and review token scopes, contexts and unsupported events. The included Forgejo workflow is a smoke test. Port release publishing to the Forgejo releases API and authenticated generic package PUT endpoint before enabling native releases. Never run both publishers. For containers log in to the Forgejo domain with a scoped package token and push owner/image tags. Use rootless BuildKit on an isolated builder without mounting the host socket. The default Node image is not a full build environment. Supply reviewed job images with Python and pytest, Node and npm ci, ShellCheck, Ansible or OpenTofu for fmt, validate and test. OpenTofu can validate compatible Terraform configurations. No proprietary Terraform binary is bundled.

Run scan from a disposable checkout on the worker to write a CycloneDX SBOM to stdout and scan dependencies. The helper requires Docker access and belongs to the operator. Run Trivy directly inside jobs instead. Adjust runner_capacity to 2 only after checking memory and storage. The VM disk caps total use. No per-job filesystem quota is enforced.

## Recovery drill

Prepare a dedicated off-host Restic repository per Forgejo installation. Configure root SSH alias archive, pinned known_hosts and a restricted key on the service VM. Initialize the empty repository once with the following root commands after the backup role installs credentials.

```sh
set -a
source /etc/platform-restic
set +a
restic init
```

Keep Vault, repository password, SSH credentials, TLS material, state and source offline separately. Schedule backups away from PBS jobs. Forgejo stops during dump and upload. The backup includes local repositories, LFS, registry blobs, Compose secrets, configuration and a logical database dump. Remote object stores would require separate protection. Review retention before enabling automatic pruning. Check cron logs, snapshot age and external capacity daily.

Run make backup then make verify with space for another full copy. Verification restores files to a root-only temporary directory and imports the dump into a scratch database. Inspect and securely remove the temporary copy after approval. For disaster recovery use a fresh isolated VM, run configure and only the backup role, restore SSH access to the repository, confirm the latest tagged snapshot and run make restore APPROVE=RESTORE before deploying the stack normally. Existing pg or data directories block restore. Compare Git refs, clone a private repository, fetch packages, check HTTPS and test logins before DNS cutover. Also restore a PBS backup to an unused VM ID with networking disconnected. Never boot duplicate workers on the production network.

## Maintenance and acceptance

Run backup and verification before upgrades. Change forge_version, pg_version within a major, runner_image, trivy_version and renovate_version in Vault after reviewing compatibility. Run make upgrade. A failed schema migration requires restoring matching application data and database together.

Inspect journal alerts at 70%, 85% and 95% root usage. The monitor reports load, memory and available thermal zones. Guest thermal data may be unavailable. Run scripts/monitor independently on the host for actual sensor readings. Set low_power true for the guest tuned profile. Check host power settings separately.

On disposable Proxmox hardware verify checksum failure, snippet upload, cloud-init, agent, VLANs, firewall denials, startup order, second apply and second Ansible run. Test TLS renewal, mirror inactivity, WebAuthn, registry pushes, runner isolation, cgroup limits, disk pressure, backup alerts and recovery before relying on the system.
