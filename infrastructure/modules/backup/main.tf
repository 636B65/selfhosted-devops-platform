variable "ids" {}
variable "storage" {}
variable "schedule" {}
variable "keep" {}
resource "proxmox_backup_job" "daily" {
  id            = "platform-${var.ids[0]}"
  vmid          = var.ids
  storage       = var.storage
  schedule      = var.schedule
  mode          = "snapshot"
  prune_backups = { "keep-last" = tostring(var.keep) }
}
