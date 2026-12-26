variable "node" {}
variable "store" {}
variable "sha" {}
resource "proxmox_download_file" "ubuntu" {
  node_name          = var.node
  datastore_id       = var.store
  content_type       = "iso"
  url                = "https://cloud-images.ubuntu.com/releases/26.04/release/ubuntu-26.04-server-cloudimg-amd64.img"
  file_name          = "ubuntu-${substr(var.sha, 0, 12)}.img"
  checksum_algorithm = "sha256"
  checksum           = var.sha
}
resource "proxmox_virtual_environment_file" "boot" {
  node_name    = var.node
  datastore_id = var.store
  content_type = "snippets"
  source_raw {
    file_name = "platform-agent.yaml"
    data      = file("${path.module}/agent.yaml")
  }
}
output "image" { value = proxmox_download_file.ubuntu.id }
output "vendor" { value = proxmox_virtual_environment_file.boot.id }
