variable "endpoint" { type = string }
variable "node" { type = string }
variable "admin" { type = string }
variable "management" { type = list(string) }
variable "public_key" { type = string }
variable "backup_storage" { type = string }
variable "schedule" {
  type    = string
  default = "03:00"
}
variable "keep" {
  type    = number
  default = 5
}
variable "bridge" {
  type    = string
  default = "vmbr0"
}
variable "store" {
  type    = string
  default = "local-lvm"
}
variable "image_store" {
  type    = string
  default = "local"
}
variable "sha" {
  type    = string
  default = "3deac6366b7ab3a2f0c60e96292362ec707ea245c8a5d3cbdff02f5afaa6f1c0"
}
variable "budget" {
  type    = object({ ram = number, disk = number })
  default = { ram = 12288, disk = 180 }
}
variable "machines" {
  type = map(object({ id = number, cpu = number, limit = number, ram = number, disk = number, address = optional(string, "dhcp"), gateway = optional(string), expected_cidr = optional(string), bridge = optional(string), vlan = optional(number), trusted = optional(bool, false) }))
  default = {
    devops = { id = 100, cpu = 2, limit = 2, ram = 4096, disk = 80 }
    runner = { id = 101, cpu = 4, limit = 3, ram = 8192, disk = 100 }
  }
}
locals {
  split_web = contains(keys(var.machines), "frontend")
  web       = local.split_web ? "frontend" : "devops"
  groups = {
    forge   = ["devops"]
    proxies = [local.web]
    runners = [for name in keys(var.machines) : name if !contains(["devops", "frontend"], name)]
  }
}
provider "proxmox" {
  endpoint = var.endpoint
  ssh { agent = true }
}
resource "terraform_data" "guard" {
  lifecycle {
    precondition {
      condition = alltrue([for m in var.machines : (
        (m.vlan == null ? true : try(m.vlan >= 1 && m.vlan <= 4094 && floor(m.vlan) == m.vlan, false)) &&
        (m.expected_cidr == null || can(cidrnetmask(m.expected_cidr))) &&
        (m.address == "dhcp" ? m.gateway == null : can(cidrnetmask(m.address)) && can(cidrnetmask("${m.gateway}/32")))
      )])
      error_message = "Use VLAN IDs 1–4094, IPv4 subnets and either DHCP without a gateway or a static IPv4 CIDR with an IPv4 gateway."
    }
    precondition {
      condition = !local.split_web || try(
        can(cidrnetmask(var.machines.frontend.address)) &&
        can(cidrnetmask(var.machines.devops.address)) &&
      split("/", var.machines.frontend.address)[0] != split("/", var.machines.devops.address)[0], false)
      error_message = "Separate frontend and devops guests require distinct static IPv4 CIDRs."
    }
    precondition {
      condition     = contains(keys(var.machines), "devops") && length(var.management) > 0 && length(distinct([for m in var.machines : m.id])) == length(var.machines) && sum([for m in var.machines : m.ram]) <= var.budget.ram && sum([for m in var.machines : m.disk]) <= var.budget.disk
      error_message = "Check management exclusions, VM IDs and available capacity."
    }
  }
}
module "boot" {
  source     = "../../modules/cloud-init"
  node       = var.node
  store      = var.image_store
  sha        = var.sha
  depends_on = [terraform_data.guard]
}
module "vm" {
  source   = "../../modules/proxmox-vm"
  for_each = var.machines
  node     = var.node
  name     = each.key
  spec     = each.value
  store    = var.store
  bridge   = coalesce(each.value.bridge, var.bridge)
  key      = var.public_key
  image    = module.boot.image
  vendor   = module.boot.vendor
}
module "network" {
  source   = "../../modules/networking"
  for_each = module.vm
  id       = each.value.id
  web      = each.key == local.web
  backend  = local.split_web && each.key == "devops"
  proxy_ip = module.vm[local.web].ip
  admin    = var.admin
  blocked  = var.management
  node     = var.node
}
module "backup" {
  source   = "../../modules/backup"
  ids      = [for m in module.vm : tostring(m.id)]
  storage  = var.backup_storage
  schedule = var.schedule
  keep     = var.keep
}
output "inventory" {
  value = {
    all = {
      vars = {
        ansible_user  = "ubuntu"
        split_web     = local.split_web
        forge_address = module.vm["devops"].ip
      }
      children = {
        for group, names in local.groups : group => {
          hosts = { for name in names : name => {
            ansible_host = module.vm[name].ip
            trusted      = var.machines[name].trusted
          } }
        }
      }
    }
  }
}
