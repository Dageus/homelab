locals {
  job_hunting_tarball = "${path.module}/../../nixos/job-hunting/result/tarball/nixos-job-hunting.tar.xz"
}

resource "proxmox_virtual_environment_file" "nixos_job_hunting_template" {
  content_type = "vztmpl"
  datastore_id = "local"
  node_name    = var.proxmox_node

  source_file {
    path = local.job_hunting_tarball
  }

  lifecycle {
    precondition {
      condition     = fileexists(local.job_hunting_tarball)
      error_message = "NixOS template not built. Run: (cd nixos/job-hunting && nix build path:.#nixosConfigurations.job-hunting.config.system.build.tarball)"
    }
  }
}

resource "proxmox_virtual_environment_container" "job_hunting" {
  node_name   = var.proxmox_node
  vm_id       = local.standalone_guests["job-hunting"].vm_id
  description = "NixOS LXC: job-hunting-suite (daily scan + prune, tmux with Claude Code)"
  tags        = ["terraform", "nixos", "jobs"]

  unprivileged  = true
  start_on_boot = true

  operating_system {
    template_file_id = proxmox_virtual_environment_file.nixos_job_hunting_template.id
    type             = "nixos"
  }

  features {
    nesting = true
  }

  cpu {
    cores = 2
  }

  memory {
    dedicated = 2048
    swap      = 1024
  }

  disk {
    datastore_id = "local"
    size         = 16
  }

  protection = true

  initialization {
    hostname = "job-hunting"

    ip_config {
      ipv4 {
        address = "${local.lan_prefix}.${local.standalone_guests["job-hunting"].ip_suffix}/24"
        gateway = "192.168.1.1"
      }
    }
  }

  network_interface {
    bridge = "vmbr0"
    name   = "veth0"
  }

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [operating_system]
  }
}
