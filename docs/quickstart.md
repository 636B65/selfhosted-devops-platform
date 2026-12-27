# Quickstart for a two-VM lab

Start with GitHub as the primary service and Forgejo as a private pull mirror. Nginx runs on the Git guest. The worker stays idle until you enable native Actions. No public inbound forwarding is needed. This walkthrough targets a fresh lab and still requires validation on physical Proxmox hardware.

## 1. Prepare Proxmox and DNS

The [lab example](../infrastructure/environments/lab/settings.example) uses the following layout. Replace its documentation addresses with your own networks.

| Guest | Services | Example network | RAM | Disk |
| --- | --- | --- | ---: | ---: |
| 801 devops | Nginx, Forgejo, PostgreSQL | Untagged DHCP | 4 GiB | 40 GiB |
| 802 runner | Docker, idle worker | VLAN 410, static IPv4 | 4 GiB | 40 GiB |

Check free IDs and actual storage capacity on Proxmox VE 9. Enable ISO images and snippets on local storage. Prepare external backup storage, a privilege-separated token and dedicated node SSH access for snippet uploads. See [operations](operations.md) for permissions.

Prepare the VLAN-aware bridge, switch trunks, routing, DHCP, DNS and firewalls before boot. Allow controller SSH to both guests and HTTPS to devops. Block worker access to management, including IPv6. Review [security boundaries](../SECURITY.md). For three guests see [network placement](networks.md).

Choose a DNS name such as git.example.org. Obtain its certificate chain and key outside the checkout. The controller and guests must trust the issuing CA. Use a Proxmox endpoint matching its trusted certificate.

## 2. Prepare a Linux controller

Use Bash, Git, Make, OpenSSH, OpenSSL, Python 3.12 with venv and [OpenTofu](https://opentofu.org/docs/intro/install/) 1.13.13. Run commands from the repository root unless indicated.

```bash
umask 077
git clone -b feature/platform https://github.com/636B65/selfhosted-devops-platform.git
cd selfhosted-devops-platform
python3 -m venv .venv
source .venv/bin/activate
pip install ansible-core
make init
tofu -chdir=infrastructure/environments/lab validate
```

## 3. Configure the guests

```bash
lab=infrastructure/environments/lab
cp "$lab/settings.example" "$lab/terraform.tfvars"
nano "$lab/terraform.tfvars"
```

- Set endpoint, node, bridge and backup_storage to existing Proxmox resources.
- Set admin to your controller's source IP with /32. List protected networks in management. Keep the controller outside blocked prefixes.
- Paste only the Ubuntu guest public SSH key into public_key.
- For devops, set expected_cidr to your DHCP subnet. For runner, replace vlan, address, gateway and expected_cidr together. Reserve its static IP outside the DHCP pool.
- Adjust budget if you increase the guest allocations. Keep enough RAM and disk free for Proxmox.

For example, to use tagged DHCP on the Git guest and static addressing on the worker, replace only the machines block. These VLANs and subnets must already exist.

```hcl
machines = {
  devops = {
    id = 801, cpu = 2, limit = 2, ram = 4096, disk = 40
    vlan = 20, address = "dhcp", expected_cidr = "192.168.20.0/24"
  }
  runner = {
    id = 802, cpu = 2, limit = 2, ram = 4096, disk = 40
    vlan = 30, address = "192.168.30.42/24"
    gateway = "192.168.30.1", expected_cidr = "192.168.30.0/24"
  }
}
```

## 4. Review and provision

Verify the node SSH fingerprint and load the dedicated key into ssh-agent. Replace the SSH username below. Enter the complete token in user@realm!tokenid=secret format at the hidden prompt. Keep state on encrypted storage.

```bash
export PROXMOX_VE_SSH_USERNAME=replace_me
read -rsp 'Proxmox API token: ' PROXMOX_VE_API_TOKEN
echo
export PROXMOX_VE_API_TOKEN
make plan
```

Expect two new VMs and no removals. Stop on unexpected changes. Review the interactive plan again before accepting.

```bash
make apply
unset PROXMOX_VE_API_TOKEN
ansible-inventory -i ansible/inventories/lab.json --graph
```

Check the generated inventory addresses against the console. Reserve the devops DHCP lease and point your DNS name at that IP. Connect once as ubuntu to each guest, verify its SSH fingerprint against the console and wait for cloud-init to finish.

## 5. Configure secrets

Create the Vault password file once and back it up separately. In later sessions reactivate the virtual environment and export the same password file path. Generate a separate database password with `openssl rand -hex 32`.

```bash
export ANSIBLE_VAULT_PASSWORD_FILE="$HOME/.devopslab-vault"
test -e "$ANSIBLE_VAULT_PASSWORD_FILE" || openssl rand -hex 32 > "$ANSIBLE_VAULT_PASSWORD_FILE"
chmod 600 "$ANSIBLE_VAULT_PASSWORD_FILE"
ansible-vault create ansible/inventories/vault-lab.yml
```

In the encrypted editor enter your own values. The certificate paths refer to files on the controller.

```yaml
domain: git.example.org
cert_file: /secure/fullchain.pem
key_file: /secure/privkey.pem
db_password: REPLACE_WITH_RANDOM_HEX
primary: false
closed: true
owner: automation
repositories:
  - name: selfhosted-devops-platform
    github: 636B65/selfhosted-devops-platform
    private: true
```

## 6. Start Forgejo and Nginx

For the first health check, deploy only the application and proxy. This defers Restic and worker configuration until step 9.

```bash
make configure
(cd ansible && ansible-playbook -i inventories/lab.json -e @inventories/vault-lab.yml playbooks/deploy.yml --tags forgejo)
curl --fail https://git.example.org/api/healthz
```

Expect HTTP 200. If verification fails, check DNS, the certificate names and guest trust stores before continuing.

## 7. Create the first administrator

Connect to devops as ubuntu. Run these commands on that guest once, replacing the email address.

```bash
sudo -i
cd /opt/platform
docker compose exec -u git forgejo forgejo admin user create \
  --admin --username operator --email admin@example.org \
  --random-password --must-change-password
```

Save the generated password securely. Sign in at the HTTPS domain, change the password and enroll a passkey or YubiKey.

## 8. Mirror the first repository

Create a non-admin account called automation. As that user issue a token with repository write permissions. Back on the controller, add forge_token to the encrypted settings and run the repository playbook.

```bash
ansible-vault edit ansible/inventories/vault-lab.yml
make repositories
```

Check automation/selfhosted-devops-platform in Forgejo. Confirm it is private and its latest commit matches GitHub after synchronization. Keep primary false to prevent duplicate jobs.

## 9. Enable backups before adding real data

Prepare an off-host Restic destination and root SSH credentials for the archive alias on devops. Add these settings with your own values using ansible-vault edit.

```yaml
restic_repository: sftp:archive:/backups/forgejo
restic_password: REPLACE_WITH_AN_INDEPENDENT_RANDOM_PASSWORD
backup_keep: 7
```

Run `make deploy` on the controller to install backup tooling and prepare the idle worker. For a new empty repository, complete the [one-time Restic initialization on devops](operations.md#recovery-drill) before the scheduled backup. Then run the following on the controller.

```bash
make backup
make verify
```

The backup briefly stops Forgejo. Verification needs space for a restored copy and a temporary database. Check the latest snapshot and complete a recovery drill before relying on the lab.
