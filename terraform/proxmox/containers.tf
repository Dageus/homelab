locals {
  lan_prefix      = "192.168.1"
  internal_prefix = "10.10.10"

  containers = {
    vaultwarden = {
      vm_id     = 101
      ip_suffix = 219
      memory    = 1024
      disk_size = 6
      tags      = ["terraform", "ansible", "docker"]
    }
    nextcloud = {
      vm_id     = 102
      ip_suffix = 212
      memory    = 2048
      disk_size = 6
      tags      = ["terraform", "ansible", "docker", "media", "external_disk"]
      mount_points = [
        { volume = "/mnt/ssd/nextcloud", path = "/nextcloud_data" },
        { volume = "/mnt/ssd/common", path = "/common" },
        { volume = "/mnt/ssd/arr/media/music", path = "/music", read_only = true },
      ]
    }
    cloudflared = {
      vm_id     = 103
      ip_suffix = 206
      memory    = 512
      disk_size = 6
      tags      = ["terraform", "ansible", "docker", "cloudflare", "tunnel"]
    }
    jellyfin = {
      vm_id           = 104
      ip_suffix       = 211
      memory          = 2048
      disk_size       = 30
      gpu_passthrough = true
      tags            = ["terraform", "ansible", "docker", "media", "external_disk"]
      mount_points = [
        { volume = "/mnt/ssd/arr/media", path = "/arr/media" },
      ]
    }
    caddy = {
      vm_id     = 105
      ip_suffix = 205
      memory    = 1024
      disk_size = 6
      tags      = ["terraform", "ansible", "docker", "proxy"]
    }
    immich = {
      vm_id           = 107
      ip_suffix       = 210
      memory          = 4096
      cores           = 4
      disk_size       = 15
      gpu_passthrough = true
      tags            = ["terraform", "ansible", "docker", "media", "external_disk"]
      mount_points = [
        { volume = "/mnt/ssd/immich", path = "/immich_data" },
      ]
    }
    paperless-ngx = {
      vm_id     = 108
      ip_suffix = 215
      memory    = 2048
      disk_size = 6
      tags      = ["terraform", "ansible", "docker", "media"]
      mount_points = [
        { volume = "/mnt/ssd/paperless", path = "/mnt/paperless_ngx_data" },
      ]
    }
    wireguard = {
      vm_id     = 109
      ip_suffix = 220
      memory    = 512
      disk_size = 6
      tags      = ["terraform", "ansible", "docker", "vpn"]
    }
    romm = {
      vm_id     = 110
      ip_suffix = 217
      memory    = 1024
      disk_size = 6
      tags      = ["terraform", "ansible", "docker", "games", "external_disk"]
      mount_points = [
        { volume = "/mnt/ssd/romm", path = "/mnt/romm_data" },
      ]
    }
    arr-stack = {
      vm_id      = 111
      ip_suffix  = 202
      memory     = 4096
      cores      = 2
      disk_size  = 50
      enable_tun = true
      tags       = ["terraform", "ansible", "docker", "media", "external_disk"]
      mount_points = [
        { volume = "/mnt/ssd/arr/", path = "/data" },
      ]
    }
    actual-budget = {
      vm_id     = 112
      ip_suffix = 200
      memory    = 512
      disk_size = 6
      tags      = ["terraform", "ansible", "docker", "finance"]
    }
    overleaf = {
      vm_id     = 113
      ip_suffix = 214
      memory    = 2048
      disk_size = 20
      tags      = ["terraform", "ansible", "docker"]
    }
    blog = {
      vm_id     = 114
      ip_suffix = 203
      memory    = 512
      disk_size = 6
      tags      = ["terraform", "ansible", "docker"]
    }
    glance = {
      vm_id     = 115
      ip_suffix = 209
      memory    = 512
      disk_size = 6
      tags      = ["terraform", "ansible", "docker"]
    }
    adguard = {
      vm_id     = 116
      ip_suffix = 201
      memory    = 1024
      disk_size = 6
      tags      = ["terraform", "ansible", "docker", "vpn"]
    }
    syncthing = {
      vm_id     = 117
      ip_suffix = 218
      memory    = 512
      disk_size = 6
      tags      = ["terraform", "ansible", "docker", "media", "external_disk"]
      mount_points = [
        { volume = "/mnt/ssd/syncthing", path = "/mnt/syncthing_data" },
      ]
    }
    authentik = {
      vm_id     = 120
      ip_suffix = 222
      memory    = 1024
      disk_size = 16
      tags      = ["terraform", "ansible", "docker", "authentication"]
    }
    gatus = {
      vm_id     = 121
      ip_suffix = 221
      memory    = 1024
      disk_size = 6
      tags      = ["terraform", "ansible", "docker", "mgmt"]
    }

    # === disabled
    bytestash = {
      enabled   = false
      ip_suffix = 204
      memory    = 512
      disk_size = 6
      tags      = ["terraform", "ansible", "docker"]
    }
    filebrowser = {
      enabled   = false
      ip_suffix = 207
      memory    = 1024
      disk_size = 6
      tags      = ["terraform", "ansible", "docker", "media", "external_disk"]
    }
    nginx = {
      enabled   = false
      ip_suffix = 213
      memory    = 512
      disk_size = 6
      tags      = ["terraform", "ansible", "docker", "proxy"]
    }
    portainer = {
      enabled   = false
      ip_suffix = 216
      memory    = 1024
      disk_size = 6
      tags      = ["terraform", "ansible", "docker", "mgmt"]
    }
  }

  standalone_guests = {
    n8n         = { ip_suffix = 223, os = "debian", type = "qemu" }
    job-hunting = { ip_suffix = 208, os = "nixos", type = "lxc" }
    terraria    = { ip_suffix = 224, os = "debian", type = "lxc" }
  }

  enabled_containers = { for name, c in local.containers : name => c if try(c.enabled, true) }

  all_ip_suffixes = concat(
    [for c in values(local.containers) : tonumber(c.ip_suffix)],
    [for g in values(local.standalone_guests) : g.ip_suffix],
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
  invalid_hostnames = [for name in keys(local.containers) : name if !can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", name))]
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
    condition     = length(local.invalid_hostnames) == 0
    error_message = "Container keys are hostnames and must be valid DNS labels (lowercase, digits, '-', no '_'): ${join(", ", local.invalid_hostnames)}"
  }

  precondition {
    condition     = length(local.undeclared_mounts) == 0
    error_message = "Bind mounts not under any storage_folders entry in shared_vars.yaml (typo, or add the folder so proxmox_init creates it): ${join(", ", local.undeclared_mounts)}"
  }
}
