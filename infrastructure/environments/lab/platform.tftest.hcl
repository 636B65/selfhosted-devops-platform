mock_provider "proxmox" {
  mock_resource "proxmox_virtual_environment_vm" { defaults = { ipv4_addresses = [["127.0.0.1"], ["192.0.2.3"]] } }
  mock_resource "proxmox_download_file" { defaults = { id = "local:iso/u.img" } }
  mock_resource "proxmox_virtual_environment_file" { defaults = { id = "local:snippets/a.yaml" } }
}
variables {
  endpoint       = "https://pve.invalid:8006/"
  node           = "pve"
  admin          = "192.0.2.1"
  management     = ["198.51.100.0/24", "::/0"]
  public_key     = "ssh-ed25519 mock"
  backup_storage = "pbs"
}
run "defaults" {
  command = plan
  assert {
    condition     = length(module.vm) == 2 && var.machines.runner.ram == 8192
    error_message = "Unexpected topology"
  }
}
run "overflow" {
  command = plan
  variables { budget = { ram = 4096, disk = 90 } }
  expect_failures = [terraform_data.guard]
}
