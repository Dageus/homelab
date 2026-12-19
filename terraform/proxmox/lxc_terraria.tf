import {
  to = proxmox_virtual_environment_container.terraria
  id = "${var.proxmox_node}/201"
}

resource "proxmox_virtual_environment_container" "terraria" {
  node_name   = var.proxmox_node
  vm_id       = local.standalone_guests.terraria.vm_id
  description = "Terraria server (game server configured manually inside)"
  tags        = ["terraform", "debian", "games"]

  unprivileged  = true
  start_on_boot = true

  operating_system {
    template_file_id = proxmox_download_file.debian-12-standard.id
    type             = "debian"
  }

  features {
    nesting = true
  }

  cpu {
    cores = 1
  }

  memory {
    dedicated = 2048
    swap      = 2048
  }

  disk {
    datastore_id = "SSD_Storage"
    size         = 4
  }

  initialization {
    hostname = "terraria"

    ip_config {
      ipv4 {
        address = "${local.lan_prefix}.${local.standalone_guests.terraria.ip_suffix}/24"
        gateway = "192.168.1.1"
      }
    }
  }

  network_interface {
    name     = "veth0"
    bridge   = "vmbr0"
    firewall = true
  }

  lifecycle {
    ignore_changes  = [operating_system]
    prevent_destroy = true
  }
}
