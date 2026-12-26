# Compatibility record

The sandbox used the [OpenTofu release](https://github.com/opentofu/opentofu/releases/tag/v1.13.13) and [bpg 0.127.0](https://github.com/bpg/terraform-provider-proxmox/tree/v0.127.0) against its actual provider schema. Both are MPL-2.0. The provider targets Proxmox VE 9.x (AGPL). Confirm your patch level and storage permissions in a disposable lab.

The [Ubuntu 26.04 release manifest](https://cloud-images.ubuntu.com/releases/26.04/release/SHA256SUMS) supplied the amd64 hash. The URL rolls forward. Verify SHA256SUMS.gpg with a trusted Ubuntu cloud signing key before changing sha. Keep a verified copy for rebuilds. Image rotation can replace disks.

[Forgejo releases](https://forgejo.org/releases/) listed 15.0.15 on the LTS line. [Runner 12.13.3](https://code.forgejo.org/forgejo/runner/src/tag/v12.13.3) supplied the container settings. Both use GPL licensing. Validate registration and API fields live. PostgreSQL 17 (PostgreSQL License) is an intentional major pin. Never change major against an existing volume.

Ubuntu packages supply Docker Engine and Compose (Apache-2.0), Nginx (BSD), Restic (BSD), cloud-init and guest tools. Ansible Core is GPL. Renovate (AGPL) and Trivy (Apache-2.0) run separately. Inspect image licenses and SBOMs before redistribution. Package revisions, Renovate tag availability and container interoperability still require live checks. Resolve rolling tags to reviewed digests for production. Prometheus and Grafana are optional external consumers, not installed.
