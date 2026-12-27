# Network placement

Use the machines map in the selected environment's terraform.tfvars. Start with [settings.example](../infrastructure/environments/lab/settings.example). Each guest can override the default bridge, select a VLAN on a VLAN-aware bridge, or omit vlan for an untagged network. Existing bridges, switch trunks, routing, DHCP and ACLs are operator-managed.

- Without frontend, Nginx runs on devops and connects over loopback. Assign devops and each runner independently.
- For three independently placed services, replace the entire machines block with [segmented.example](../infrastructure/environments/lab/segmented.example). Keep the keys frontend and devops. All other keys become workers. Use distinct fixed IPv4 addresses with CIDR and gateways on frontend and devops. Workers may use DHCP.
- For separate untagged bridges, use e.g. vmbr1, vmbr2 and vmbr3 and remove vlan on each. Verify that every bridge exists on the target node.

| Source | Destination | Allow |
| --- | --- | --- |
| Approved clients, workers and Git guest | Frontend | TCP 443 |
| Frontend static IP | Git guest | TCP 3000 with TLS |
| Admin controller | Each guest | TCP 22 |
| Git guest | External repository | Backup transport |

The provider opens 443 on the web guest for all routed sources. Limit clients upstream. Require default-deny inter-VLAN routing, source anti-spoofing and no source NAT between web and Git. Allow only necessary DNS, time and update traffic plus GitHub pulls. Block worker access to management, database and backend. Keep the public Forgejo domain pointed at the frontend, including from the Git guest for API calls.

## Two-network lab

All subnet, VLAN and guest identifiers here are fictional. Put real values only in the ignored `terraform.tfvars` file. Keep the mirror owner and credentials in the encrypted Ansible inventory. The settings example puts Nginx and Forgejo together on untagged DHCP (192.0.2.0/24) and the worker on VLAN 410 (203.0.113.0/24). Reserve the service lease for DNS. Confirm the worker address and gateway with the router. Replace the sample endpoint, admin source, management exclusions, public key and backup store. Confirm both IDs are free and allow 8 GiB of guest RAM and 80 GiB of disk plus host overhead.

Check the native VLAN and DHCP scope before boot. Keep management separate from both guest networks. The optional expected_cidr filters guest agent addresses when generating inventory. A missing or ambiguous match stops output and may occur after guest creation. Check the lease and interface list before retrying.

## Backend certificates

In split mode add the following variables to the encrypted Ansible settings. Use a separate server certificate with backend_name in the DNS subject alternative names. The CA file must validate its chain. Keep the public frontend certificate and key separate. Never disable verification.

```yaml
backend_name: git-backend.example.org
backend_cert_file: /secure/git-backend-chain.pem
backend_key_file: /secure/git-backend-key.pem
backend_ca_file: /secure/backend-ca.pem
```

Run make plan, review changes, then make apply to regenerate inventory before make configure and make deploy. Back up frontend certificate sources independently. Rebuild the proxy from Ansible after recovery. Keep the backend IP stable for restored Compose bindings.

## Existing installations

The 12 GiB RAM and 180 GiB disk example targets fresh installations. Never shrink an existing worker disk in place. Plan capacity and guest migration separately, take tested backups, schedule downtime and retire old proxy listeners and credentials after cutover. Check that the runner reaches the domain on 443 but cannot reach the backend on 3000 or Proxmox on 8006. Verify these paths with the actual router and Proxmox firewall before accepting workloads.
