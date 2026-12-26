variable "node" {}
variable "id" {}
variable "web" {}
variable "admin" {}
variable "blocked" {}
resource "proxmox_virtual_environment_firewall_options" "vm" {
  node_name     = var.node
  vm_id         = var.id
  enabled       = true
  input_policy  = "DROP"
  output_policy = "ACCEPT"
}
resource "proxmox_virtual_environment_firewall_rules" "vm" {
  node_name = var.node
  vm_id     = var.id
  rule {
    type   = "in"
    action = "ACCEPT"
    source = var.admin
    proto  = "tcp"
    dport  = "22"
  }
  dynamic "rule" {
    for_each = var.web ? [1] : []
    content {
      type   = "in"
      action = "ACCEPT"
      proto  = "tcp"
      dport  = "443"
    }
  }
  dynamic "rule" {
    for_each = var.blocked
    content {
      type   = "out"
      action = "DROP"
      dest   = rule.value
    }
  }
}
