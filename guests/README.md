# Guests

One file per Proxmox guest, named after its hostname.
Easier to manage things this way.

- **Terraform** (`terraform/proxmox/containers.tf`) builds the guest from its `proxmox:` block. Guests with
  `template: docker` are cloned from the Docker LXC template. Others (n8n, job-hunting,
  terraria) have their own resource file and take only their ID and IP from here.
- **Ansible** loads the whole file as the host's variables (`ansible/plugins/vars/guests.py`), like a
  `host_vars` file.
