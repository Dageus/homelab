variable "cloudflare_api_token" {
  type        = string
  sensitive   = true
  nullable    = false
  description = "Account token allowed to manage R2 buckets and create account API tokens. Used only by this root."
}

variable "account_id" {
  type        = string
  nullable    = false
  description = "Cloudflare account ID."
}

variable "state_bucket_name" {
  type        = string
  default     = "homelab-tfstate"
  description = "R2 bucket holding Terraform state."
}

variable "backup_bucket_name" {
  type        = string
  default     = "homelab-backups"
  description = "R2 bucket for off-site backups."
}

variable "location" {
  type        = string
  default     = "weur"
  description = "R2 location hint. Only honoured when the bucket is first created."

  validation {
    condition     = contains(["apac", "eeur", "enam", "weur", "wnam", "oc"], var.location)
    error_message = "location must be one of: apac, eeur, enam, weur, wnam, oc."
  }
}

variable "jurisdiction" {
  type        = string
  default     = "eu"
  description = "Set to \"eu\" to guarantee data stays in the EU (changes the S3 endpoint)."

  validation {
    condition     = contains(["default", "eu"], var.jurisdiction)
    error_message = "jurisdiction must be \"default\" or \"eu\"."
  }
}
