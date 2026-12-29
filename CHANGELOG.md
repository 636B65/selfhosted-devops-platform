# Changelog

## 0.1.0

First sandbox preview for Proxmox. Physical deployment and recovery drills
remain untested.

- Provision a Forgejo guest and an isolated worker with OpenTofu. Optionally
  place the TLS frontend on a third guest.
- Configure a GitHub pull mirror, backups and recovery with Ansible.
- Publish a source archive, a CycloneDX inventory and SHA-256 checksums.
  The OCI package contains the same files for extraction. The inventory
  includes declared image tags and locked providers, but does not cover
  packages installed inside the images.
- Pin the GitHub Actions used for validation and publishing to commits.
