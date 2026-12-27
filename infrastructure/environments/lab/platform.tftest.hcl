mock_provider "proxmox" {
  mock_resource "proxmox_virtual_environment_vm" { defaults = { ipv4_addresses = [["127.0.0.1"], ["192.0.2.24"]] } }
  mock_resource "proxmox_download_file" { defaults = { id = "local:iso/u.img" } }
  mock_resource "proxmox_virtual_environment_file" { defaults = { id = "local:snippets/a.yaml" } }
}
mock_provider "proxmox" {
  alias = "mixed"
  mock_resource "proxmox_virtual_environment_vm" { defaults = { ipv4_addresses = [["127.0.0.1"], ["198.51.100.35"], ["192.0.2.24"]] } }
  mock_resource "proxmox_download_file" { defaults = { id = "local:iso/u.img" } }
  mock_resource "proxmox_virtual_environment_file" { defaults = { id = "local:snippets/a.yaml" } }
}
variables {
  endpoint       = "https://pve.invalid:8006/"
  node           = "pve"
  admin          = "192.0.2.1"
  management     = ["198.51.100.128/25", "::/0"]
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
run "separate_frontend" {
  command = plan
  variables {
    machines = {
      frontend = {
        id     = 102, cpu = 1, limit = 1, ram = 1024, disk = 12
        bridge = "vmbr0", vlan = 410, address = "192.0.2.5/24", gateway = "192.0.2.1"
      }
      devops = {
        id     = 100, cpu = 2, limit = 2, ram = 4096, disk = 80
        bridge = "vmbr0", vlan = 420, address = "198.51.100.5/25", gateway = "198.51.100.1"
      }
      runner = {
        id     = 101, cpu = 4, limit = 3, ram = 7168, disk = 88
        bridge = "vmbr0", vlan = 430, address = "203.0.113.5/24", gateway = "203.0.113.1"
      }
    }
  }
  assert {
    condition     = output.inventory.all.vars.split_web && output.inventory.all.vars.forge_address == "198.51.100.5" && keys(output.inventory.all.children.proxies.hosts) == ["frontend"] && keys(output.inventory.all.children.runners.hosts) == ["runner"]
    error_message = "The proxy must never be treated as a worker."
  }
}
run "reject_dynamic_backend" {
  command = plan
  variables {
    machines = {
      frontend = { id = 102, cpu = 1, limit = 1, ram = 1024, disk = 12 }
      devops   = { id = 100, cpu = 2, limit = 2, ram = 4096, disk = 80 }
    }
  }
  expect_failures = [terraform_data.guard]
}
run "mixed_lab" {
  command   = plan
  providers = { proxmox = proxmox.mixed }
  variables {
    machines = {
      devops = { id = 801, cpu = 2, limit = 2, ram = 4096, disk = 40, expected_cidr = "192.0.2.0/24" }
      runner = { id = 802, cpu = 2, limit = 2, ram = 4096, disk = 40, vlan = 410, address = "203.0.113.42/24", gateway = "203.0.113.1", expected_cidr = "203.0.113.0/24" }
    }
  }
  assert {
    condition     = output.inventory.all.vars.forge_address == "192.0.2.24" && output.inventory.all.children.runners.hosts.runner.ansible_host == "203.0.113.42"
    error_message = "Inventory must select the lease on the expected subnet and retain the tagged runner's address."
  }
}
run "invalid_vlan" {
  command = plan
  variables {
    machines = {
      devops = { id = 801, cpu = 2, limit = 2, ram = 4096, disk = 40, vlan = 4095 }
    }
  }
  expect_failures = [terraform_data.guard]
}
