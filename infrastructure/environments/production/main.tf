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
  type = map(object({ id = number, cpu = number, limit = number, ram = number, disk = number, address = optional(string, "dhcp"), gateway = optional(string), vlan = optional(number), trusted = optional(bool, false) }))
  default = {
    devops = { id = 100, cpu = 2, limit = 2, ram = 4096, disk = 80 }
    runner = { id = 101, cpu = 4, limit = 3, ram = 8192, disk = 100 }
  }
}
provider "proxmox" {
  endpoint = var.endpoint
  ssh { agent = true }
}
resource "terraform_data" "guard" {
  lifecycle {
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
  bridge   = var.bridge
  key      = var.public_key
  image    = module.boot.image
  vendor   = module.boot.vendor
}
module "network" {
  source   = "../../modules/networking"
  for_each = module.vm
  id       = each.value.id
  web      = each.key == "devops"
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
  value = { all = { vars = { ansible_user = "ubuntu" }, children = { for group in ["forge", "runners"] : group => { hosts = { for k, m in module.vm : k => { ansible_host = m.ip, trusted = var.machines[k].trusted } if(k == "devops") == (group == "forge") } } } } }
}
