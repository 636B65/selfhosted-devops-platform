variable "name" {}
variable "node" {}
variable "spec" {}
variable "store" {}
variable "bridge" {}
variable "image" {}
variable "vendor" {}
variable "key" {}
resource "proxmox_virtual_environment_vm" "guest" {
  name       = var.name
  node_name  = var.node
  vm_id      = var.spec.id
  on_boot    = true
  protection = true
  startup { order = var.name == "devops" ? 1 : 2 }
  agent { enabled = true }
  cpu {
    cores = var.spec.cpu
    limit = var.spec.limit
    type  = "host"
  }
  memory { dedicated = var.spec.ram }
  scsi_hardware = "virtio-scsi-single"
  disk {
    datastore_id = var.store
    file_id      = var.image
    interface    = "scsi0"
    size         = var.spec.disk
    discard      = "on"
    ssd          = true
  }
  network_device {
    bridge   = var.bridge
    firewall = true
    vlan_id  = var.spec.vlan
  }
  initialization {
    datastore_id        = var.store
    vendor_data_file_id = var.vendor
    user_account {
      username = "ubuntu"
      keys     = [trimspace(var.key)]
    }
    ip_config {
      ipv4 {
        address = var.spec.address
        gateway = var.spec.gateway
      }
    }
  }
}
output "id" { value = proxmox_virtual_environment_vm.guest.vm_id }
locals {
  # Guest agent ordering can change after Docker or VPN interfaces appear.
  addresses = var.spec.address == "dhcp" ? flatten(proxmox_virtual_environment_vm.guest.ipv4_addresses) : [split("/", var.spec.address)[0]]
  candidates = distinct([for ip in local.addresses : ip
    if !startswith(ip, "127.") && !startswith(ip, "169.254.") && (
      var.spec.expected_cidr == null ? true : try(
        cidrhost("${ip}/${split("/", var.spec.expected_cidr)[1]}", 0) == cidrhost(var.spec.expected_cidr, 0), false
      )
    )
  ])
}
output "ip" {
  value = try(local.candidates[0], null)
  precondition {
    condition     = length(local.candidates) == 1
    error_message = "Expected one usable IPv4 address for ${var.name}. Check the guest agent, VLAN, lease and expected_cidr."
  }
}
