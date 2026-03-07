module "actual_budget" {
  source = "./modules/lxc_docker"

  ssh_public_key_path = var.ssh_public_key_path
  lxc_template_vm_id = var.container_docker_template_id

  container = {
    name      = "actual-budget"
    vm_id     = 118
    memory    = 2048
    disk_size = 8
    tags      = ["terraform", "finance", "docker"]
    password  = "actualbudget"
  }
}
