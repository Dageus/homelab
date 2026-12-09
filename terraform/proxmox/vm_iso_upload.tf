resource "proxmox_download_file" "debian_cloud_image" {
  node_name    = var.proxmox_node
  datastore_id = "local"
  content_type = "import"
  url          = "https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2"
  # "latest" is republished upstream; only VM creation uses it, so don't re-download
  # (and touch n8n's import_from) every time Debian publishes a new build.
  overwrite = false
}

resource "proxmox_download_file" "nixos_image" {
  node_name    = var.proxmox_node
  datastore_id = "local"
  content_type = "iso"
  url          = "https://releases.nixos.org/nixos/24.05/nixos-24.05.7376.b134951a4c9f/nixos-minimal-24.05.7376.b134951a4c9f-x86_64-linux.iso"
  file_name    = "nixos.iso"
}

