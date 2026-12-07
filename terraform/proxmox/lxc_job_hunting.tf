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
  vm_id       = 122
  description = "NixOS LXC: job-hunting-suite (daily scan + prune, tmux with Claude Code)"
  tags        = ["terraform", "nixos", "jobs"]

  unprivileged  = true
  start_on_boot = true

  operating_system {
    template_file_id = proxmox_virtual_environment_file.nixos_job_hunting_template.id
    type             = "nixos"
  }

  features {
    nesting = true # systemd and the nix sandbox need it
  }

  cpu {
    cores = 2
  }

  # Timers alone fit in 1 GB; 2 GB leaves room for an interactive Claude Code session
  # plus headless Chromium (PDF CVs, liveness checks, Playwright MCP).
  memory {
    dedicated = 2048
    swap      = 1024
  }

  # Nix store (system, career-ops dev shell with Playwright browsers). User data lives on the SSD.
  disk {
    datastore_id = "local"
    size         = 16
  }

  # The whole home of the `jobs` user (clone, tracker data, Claude/gh logins) survives a
  # container rebuild and is picked up by host-level backups. Owner is set in shared_vars.yaml.
  mount_point {
    volume = "/mnt/ssd/job-hunting"
    path   = "/home/jobs"
  }

  initialization {
    hostname = "job-hunting"

    ip_config {
      ipv4 {
        address = "${local.lan_prefix}.${local.standalone_guests["job-hunting"].ip_suffix}/24"
        gateway = "192.168.1.1"
      }
    }
  }

  # LAN only: it talks to the internet and to you over SSH, never to other homelab services.
  network_interface {
    bridge = "vmbr0"
    name   = "veth0"
  }

  lifecycle {
    # A rebuilt template must not replace the running container (and its data).
    ignore_changes = [operating_system]
  }
}
