locals {
  lan_prefix      = "192.168.1"
  internal_prefix = "10.10.10"

  guests_dir = "${path.module}/../../guests"
  guest_specs = { for f in fileset(local.guests_dir, "*.yaml") : trimsuffix(f, ".yaml") => try(yamldecode(file("${local.guests_dir}/${f}")).proxmox, {}) }

  containers = {
    for name, g in local.guest_specs : name => {
      enabled         = try(g.enabled, true)
      vm_id           = try(g.vm_id, null)
      ip_suffix       = try(g.ip_suffix, null)
      memory          = try(g.resources.memory, null)
      cores           = try(g.resources.cores, 1)
      disk_size       = try(g.resources.disk, null)
      gpu_passthrough = try(g.gpu_passthrough, false)
      enable_tun      = try(g.enable_tun, false)
      tags            = try(g.tags, [])
      mount_points = [
        for m in try(g.mounts, []) : { volume = m.volume, path = m.path, read_only = try(m.read_only, false) }
      ]
    } if try(g.template, null) == "docker"
  }

  # vm_n8n.tf, lxc_job_hunting.tf, lxc_terraria.tf
  standalone_guests = {
    for name, g in local.guest_specs : name => {
      vm_id     = try(g.vm_id, null)
      ip_suffix = try(g.ip_suffix, null)
      os        = try(g.os, null)
      type      = try(g.type, null)
    } if try(g.template, null) != "docker"
  }

  # A guest file must say what the guest is; Docker LXCs also need their size.
  invalid_guests = concat(
    [for name, g in local.guest_specs : "${name}: needs proxmox.ip_suffix, proxmox.type (lxc|qemu) and proxmox.os" if !can(tonumber(g.ip_suffix)) || !contains(["lxc", "qemu"], try(g.type, "")) || try(g.os, null) == null],
    [for name, c in local.containers : "${name}: needs proxmox.resources.memory and proxmox.resources.disk" if c.memory == null || c.disk_size == null],
  )
  all_vm_ids = [for g in values(local.guest_specs) : g.vm_id if try(g.vm_id, null) != null]

  enabled_containers = { for name, c in local.containers : name => c if try(c.enabled, true) }

  all_ip_suffixes = concat(
    [for c in values(local.containers) : tonumber(c.ip_suffix)],
    [for g in values(local.standalone_guests) : tonumber(g.ip_suffix)],
  )

  shared          = yamldecode(file("${path.module}/../../shared_vars.yaml"))
  storage_folders = [for f in local.shared.storage_folders : trimsuffix(try(f.path, f), "/")]

  bind_mounts = flatten([
    for name, c in local.enabled_containers : [
      for m in try(c.mount_points, []) : { guest = name, volume = trimsuffix(m.volume, "/") }
    ]
  ])
  undeclared_mounts = [
    for m in local.bind_mounts : "${m.guest}: ${m.volume}"
    if !anytrue([for f in local.storage_folders : m.volume == f || startswith(m.volume, "${f}/")])
  ]
  invalid_hostnames = [for name in keys(local.guest_specs) : name if !can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", name))]
}

module "lxc" {
  source   = "../modules/docker_lxc"
  for_each = local.enabled_containers

  lxc_template_vm_id = var.container_docker_template_id
  gpu_passthrough    = try(each.value.gpu_passthrough, false)
  enable_tun         = try(each.value.enable_tun, false)

  container = {
    name         = each.key
    vm_id        = try(each.value.vm_id, null)
    ip_suffix    = tostring(each.value.ip_suffix)
    memory       = each.value.memory
    cores        = try(each.value.cores, 1)
    disk_size    = each.value.disk_size
    tags         = each.value.tags
    mount_points = try(each.value.mount_points, [])
  }
}

locals {
  guests = merge(
    {
      for name, c in local.enabled_containers : name => {
        vm_id        = module.lxc[name].vm_id
        type         = "lxc"
        os           = "debian"
        lan_ip       = "${local.lan_prefix}.${c.ip_suffix}"
        internal_ip  = "${local.internal_prefix}.${c.ip_suffix}"
        tags         = sort(c.tags)
        mount_points = [for m in try(c.mount_points, []) : m.volume]
      }
    },
    {
      n8n = {
        vm_id        = proxmox_virtual_environment_vm.n8n.vm_id
        type         = local.standalone_guests.n8n.type
        os           = local.standalone_guests.n8n.os
        lan_ip       = "${local.lan_prefix}.${local.standalone_guests.n8n.ip_suffix}"
        internal_ip  = "${local.internal_prefix}.${local.standalone_guests.n8n.ip_suffix}"
        tags         = sort(proxmox_virtual_environment_vm.n8n.tags)
        mount_points = []
      }
      job-hunting = {
        vm_id        = proxmox_virtual_environment_container.job_hunting.vm_id
        type         = local.standalone_guests["job-hunting"].type
        os           = local.standalone_guests["job-hunting"].os
        lan_ip       = "${local.lan_prefix}.${local.standalone_guests["job-hunting"].ip_suffix}"
        internal_ip  = null # LAN only
        tags         = sort(proxmox_virtual_environment_container.job_hunting.tags)
        mount_points = [] # data lives on its rootfs
      }
      terraria = {
        vm_id        = proxmox_virtual_environment_container.terraria.vm_id
        type         = local.standalone_guests.terraria.type
        os           = local.standalone_guests.terraria.os
        lan_ip       = "${local.lan_prefix}.${local.standalone_guests.terraria.ip_suffix}"
        internal_ip  = null # LAN only
        tags         = sort(proxmox_virtual_environment_container.terraria.tags)
        mount_points = []
      }
    },
  )
}

output "guests" {
  value = local.guests

  precondition {
    condition     = length(local.all_ip_suffixes) == length(distinct(local.all_ip_suffixes))
    error_message = "Two guests share an IP suffix: ${join(", ", [for s in distinct(local.all_ip_suffixes) : s if length([for x in local.all_ip_suffixes : x if x == s]) > 1])}"
  }

  precondition {
    condition     = length(local.invalid_guests) == 0
    error_message = "Invalid guest files in guests/: ${join("; ", local.invalid_guests)}"
  }

  precondition {
    condition     = length(local.all_vm_ids) == length(distinct(local.all_vm_ids))
    error_message = "Two guest files share a vm_id."
  }

  precondition {
    condition     = length(local.invalid_hostnames) == 0
    error_message = "Container keys are hostnames and must be valid DNS labels (lowercase, digits, '-', no '_'): ${join(", ", local.invalid_hostnames)}"
  }

  precondition {
    condition     = length(local.undeclared_mounts) == 0
    error_message = "Bind mounts not under any storage_folders entry in shared_vars.yaml (typo, or add the folder so proxmox_init creates it): ${join(", ", local.undeclared_mounts)}"
  }
}
