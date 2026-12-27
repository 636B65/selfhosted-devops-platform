# selfhosted-devops-platform

[Quickstart for a two-VM lab](docs/quickstart.md) covers provisioning, first login, mirroring and backups.

Choose [where Nginx, Forgejo and workers run](docs/networks.md) and see the [network diagram](ARCHITECTURE.md#optional-network-separation).

Sandbox preview for a small virtualized host. GitHub owns changes and releases. Forgejo starts as an HTTPS pull mirror with Actions disabled. No physical deployment has been tested.

Read [architecture](ARCHITECTURE.md), [trust boundaries](SECURITY.md) and [operations](docs/operations.md) before provisioning.

## Controller

Use Linux with OpenTofu 1.13.13, Python 3.12 in a virtual environment, Ansible Core, ansible-lint, Molecule, yamllint, ShellCheck, TFLint 0.66.0, Trivy 0.77.0, Node 22+ and Docker Compose v2. See the [CI recipe](.github/workflows/check.yml). No Terraform executable is required.

Run these checks without infrastructure credentials.

```sh
make init
make validate
make test
make ENV=production init validate
```

## Provisioning

First meet the network, storage and identity prerequisites in [operations](docs/operations.md). Use a dedicated checkout per environment. Set ENV=production on every command for a separate state and inventory. Check VM IDs and available capacity before using any example. See the [two-network lab](docs/networks.md#two-network-lab) for untagged DHCP and VLAN 410.

```sh
umask 077
cd infrastructure/environments/lab
cp settings.example terraform.tfvars
$EDITOR terraform.tfvars
cd ../../..
read -rs PROXMOX_VE_API_TOKEN
export PROXMOX_VE_API_TOKEN
make plan
make apply
unset PROXMOX_VE_API_TOKEN
```

Review the interactive plan, including disk and firewall changes. No destroy target is provided. Verify generated inventory addresses and guest SSH fingerprints through a trusted console before proceeding.

## Configuration

Create an encrypted variables file using the keys in ansible/inventories/settings.example. Point ANSIBLE_VAULT_PASSWORD_FILE to a protected external file. Use random hexadecimal database passwords. Never store credentials in examples.

```sh
ansible-vault create ansible/inventories/vault-lab.yml
make configure
make deploy
# Bootstrap accounts and configure external storage as documented first.
make repositories
make backup
make verify
make upgrade
# Fresh replacement only, after reviewing the recovery procedure
make restore APPROVE=RESTORE
```

Role tags include base, security, forgejo, runner and backup. For example, run `cd ansible && ansible-playbook -i inventories/lab.json -e @inventories/vault-lab.yml playbooks/deploy.yml --tags backup`.

## Distribution

The main branch workflow tests a changelog change before publishing a versioned preview, checksums, source archive, source SBOM and a scratch OCI package containing these files. The SBOM includes declared default tags and provider versions. It does not enumerate packages inside images. The package is for extraction, with no executable entrypoint. Inspect the Actions run for actual publication status.

MIT covers original automation. Third-party components retain their own licenses. See [versions](docs/versions.md).
