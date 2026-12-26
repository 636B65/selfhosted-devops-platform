# Architecture

```mermaid
flowchart TD
  C[OpenTofu controller] -->|API and snippet SSH| P[Proxmox VE 9]
  P --> A[100 devops]
  P --> B[101 runner]
  C -->|generated inventory| D[Ansible]
  D -->|SSH| A
  D -->|SSH| B
  A -->|pull| G[GitHub primary]
  B -->|HTTPS in primary mode| N[Nginx on 100]
  N --> F[Forgejo and registries]
  F --> Q[(PostgreSQL)]
  P --> X[External backup storage or PBS]
  A -->|Restic| Y[External repository]
```

| Guest | vCPU | CPU ceiling | RAM | Disk |
| --- | ---: | ---: | ---: | ---: |
| devops | 2 | 2 | 4096 MiB | 80 GiB |
| runner | 4 | 3 | 8192 MiB | 100 GiB |

One 1.5 CPU, 3 GiB job is the default when enabled. Two jobs are opt-in. Reserve memory and disk space for the host. Check actual thin pool capacity, metadata, root and temporary imports before accepting 180 GiB. Reduce the budget and disks if necessary. Additional keys in machines create separate workers. Increase the budget only after adding physical capacity.

The VM module uses host CPU passthrough. For heterogeneous clusters choose a common CPU model before migration. This design targets one node per root and does not provide HA. Use separate roots and state for additional nodes. No host configuration is silently modified to enable routing or power management.
