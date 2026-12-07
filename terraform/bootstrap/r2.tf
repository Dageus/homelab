locals {
  buckets = {
    tfstate = var.state_bucket_name
    backups = var.backup_bucket_name
  }

  r2_endpoint = (var.jurisdiction == "default"
    ? "https://${var.account_id}.r2.cloudflarestorage.com"
  : "https://${var.account_id}.${var.jurisdiction}.r2.cloudflarestorage.com")
}

data "cloudflare_account_api_token_permission_groups_list" "r2_read" {
  account_id = var.account_id
  name       = "Workers R2 Storage Bucket Item Read"
}

data "cloudflare_account_api_token_permission_groups_list" "r2_write" {
  account_id = var.account_id
  name       = "Workers R2 Storage Bucket Item Write"
}

resource "cloudflare_r2_bucket" "this" {
  for_each = local.buckets

  account_id    = var.account_id
  name          = each.value
  location      = var.location
  jurisdiction  = var.jurisdiction
  storage_class = "Standard"

  lifecycle {
    prevent_destroy = true
  }
}

resource "cloudflare_account_token" "bucket_rw" {
  for_each = local.buckets

  account_id = var.account_id
  name       = "r2-${each.value}-rw"

  policies = [{
    effect = "allow"
    permission_groups = [
      { id = data.cloudflare_account_api_token_permission_groups_list.r2_read.result[0].id },
      { id = data.cloudflare_account_api_token_permission_groups_list.r2_write.result[0].id },
    ]
    resources = jsonencode({
      "com.cloudflare.edge.r2.bucket.${var.account_id}_${var.jurisdiction}_${cloudflare_r2_bucket.this[each.key].name}" = "*"
    })
  }]
}
