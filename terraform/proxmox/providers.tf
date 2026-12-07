provider "proxmox" {
  endpoint = var.proxmox_host
  insecure = true

  username = var.proxmox_user_name
  password = var.proxmox_user_password

  ssh {
    agent       = true
    username    = "root"
    private_key = file(pathexpand(var.ssh_private_key_path))
  }
}
