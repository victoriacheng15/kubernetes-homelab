# ==============================================================================
# Standalone Utility LXC Containers (bpg/proxmox)
# ==============================================================================

locals {
  containers = {
    ansible = {
      node_name    = "pve-01"
      vm_id        = 300
      description  = "Ansible Automation Control Node"
      tags         = ["automation", "utility"]
      host_offset  = 0
      ipv4_gateway = var.network_gateway
    }
    pihole = {
      node_name    = "pve-01"
      vm_id        = 301
      description  = "Local DNS Server and Ad-blocking Sinkhole"
      tags         = ["dns", "utility"]
      host_offset  = 1
      ipv4_gateway = var.network_gateway
    }
    nginx = {
      node_name    = "pve-01"
      vm_id        = 302
      description  = "Local Reverse Proxy & Domain Router (*.home.arpa)"
      tags         = ["proxy", "utility"]
      host_offset  = 2
      ipv4_gateway = var.network_gateway
    }
    storage = {
      node_name    = "pve-02"
      vm_id        = 303
      description  = "Local Samba (SMB) Network Storage & Backups"
      tags         = ["storage", "utility"]
      host_offset  = 3
      ipv4_gateway = var.network_gateway
      disk_size    = 20
    }
  }
}

resource "proxmox_virtual_environment_container" "containers" {
  for_each     = local.containers
  node_name    = each.value.node_name
  vm_id        = each.value.vm_id
  unprivileged = true
  description  = each.value.description
  tags         = each.value.tags

  operating_system {
    template_file_id = var.container_template_file_id
    type             = "debian"
  }

  initialization {
    hostname = each.key

    ip_config {
      ipv4 {
        address = try(each.value.ipv4_address, "${cidrhost(var.utility_subnet, var.utility_start_host + each.value.host_offset)}/${split("/", var.utility_subnet)[1]}")
        gateway = try(each.value.ipv4_gateway, null)
      }
    }

    user_account {
      keys = [trimspace(var.ansible_ssh_public_key)]
    }
  }

  cpu {
    cores = try(each.value.cores, 1)
  }

  memory {
    dedicated = try(each.value.memory, 512)
    swap      = try(each.value.swap, 512)
  }

  disk {
    datastore_id = try(each.value.datastore_id, "local-lvm")
    size         = try(each.value.disk_size, 8)
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0"
  }

  features {
    nesting = true
  }

  lifecycle {
    ignore_changes = [
      operating_system[0].template_file_id,
      initialization[0].user_account,
      unprivileged,
    ]
  }
}

# ==============================================================================
# Ephemeral Sandbox LXC Containers (bpg/proxmox)
# ==============================================================================

resource "proxmox_virtual_environment_container" "sandbox" {
  for_each     = var.sandbox_containers
  node_name    = try(each.value.node_name, "pve-01")
  vm_id        = each.value.vm_id
  unprivileged = true
  description  = "Ephemeral Sandbox LXC in 800-series for testing services"
  tags         = try(each.value.tags, ["sandbox"])

  operating_system {
    template_file_id = coalesce(each.value.template_file_id, var.container_template_file_id)
    type             = "debian"
  }

  initialization {
    hostname = each.key

    ip_config {
      ipv4 {
        address = "${cidrhost(var.utility_subnet, var.sandbox_container_start_host + each.value.host_offset)}/${split("/", var.utility_subnet)[1]}"
        gateway = var.network_gateway
      }
    }

    user_account {
      keys = [trimspace(var.ansible_ssh_public_key)]
    }
  }

  cpu {
    cores = try(each.value.cores, 1)
  }

  memory {
    dedicated = try(each.value.memory, 512)
    swap      = try(each.value.swap, 512)
  }

  disk {
    datastore_id = try(each.value.datastore_id, "local-lvm")
    size         = try(each.value.disk_size, 8)
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0"
  }

  features {
    nesting = true
  }

  lifecycle {
    ignore_changes = [
      operating_system[0].template_file_id,
      initialization[0].user_account,
      unprivileged,
    ]
  }
}
