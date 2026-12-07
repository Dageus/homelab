variable "proxmox_user_name" {
  type        = string
  default     = "root@pam"
  description = "Must be root@pam (see providers.tf)."
}
variable "proxmox_user_password" {
  type      = string
  sensitive = true
}
variable "proxmox_host" {
  type        = string
  description = "Proxmox host endpoint or IP"
  default     = "https://192.168.1.93:8006/"
}
variable "proxmox_node" {
  type        = string
  description = "Name of the Proxmox Node where the resources will be deployed"
  default     = "pve"
}
variable "container_docker_template_name" {
  type        = string
  description = "LXC name of the Docker Template Container"
  default     = "docker-template"
}
variable "container_docker_template_id" {
  type        = number
  description = "LXC VM ID of the Docker Template Container"
  default     = 100
}
variable "ssh_private_key_path" {
  type        = string
  description = "Ansible/Terraform SSH private key"
  default     = "~/.ssh/ansible"
}
variable "ssh_public_key_path" {
  type        = string
  description = "Ansible/Terraform SSH public key, authorized on every guest"
  default     = "~/.ssh/ansible.pub"
}
