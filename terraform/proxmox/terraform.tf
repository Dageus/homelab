terraform {
  required_version = ">= 1.10" # use_lockfile

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.102.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.8"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }

  # credentials from AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY.
  #   terraform init -backend-config=backend.hcl -migrate-state
  backend "s3" {
    key                         = "proxmox/terraform.tfstate"
    region                      = "auto"
    use_lockfile                = true
    use_path_style              = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
  }
}
