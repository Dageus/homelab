resource "proxmox_virtual_environment_container" "container" {
  node_name   = var.proxmox_node
  vm_id       = var.container.vm_id
  description = "LXC for ${var.container.name}"
  # Cloned from the Debian template; the OS tag drives the Ansible group tag_debian.
  tags = distinct(concat(var.container.tags, ["debian"]))

  start_on_boot = true
  protection    = false

  clone {
    datastore_id = "local"
    node_name    = var.proxmox_clone_node
    vm_id        = var.lxc_template_vm_id
  }

  disk {
    datastore_id = "local"
    size         = var.container.disk_size
  }

  memory {
    dedicated = var.container.memory
    swap      = 2048
  }

  initialization {
    hostname = var.container.name

    ip_config {
      ipv4 {
        address = "192.168.1.${var.container.ip_suffix}/24"
        gateway = "192.168.1.1"
      }
    }

    ip_config {
      ipv4 {
        address = "10.10.10.${var.container.ip_suffix}/16"
        # gateway = "10.10.10.1"
      }
    }
  }

  network_interface {
    bridge = "vmbr0"
    name   = "veth0"
  }
  network_interface {
    bridge = "vmbr1"
    name   = "veth1"
  }

  features {
    nesting = true
    keyctl  = true
  }

  # GPU passthrough
  dynamic "device_passthrough" {
    for_each = var.gpu_passthrough ? toset(var.gpu_devices) : []
    content {
      path = device_passthrough.value
    }
  }

  dynamic "mount_point" {
    for_each = var.container.mount_points
    content {
      volume = mount_point.value.volume
      path   = mount_point.value.path
      read_only   = mount_point.value.read_only
    }
  }

  dynamic "device_passthrough" {
    for_each = var.enable_tun ? [1] : []
    content {
      path = "/dev/net/tun"
    }
  }
}
