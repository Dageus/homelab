output "r2_endpoint" {
  value = local.r2_endpoint
}

output "buckets" {
  value = { for k, b in cloudflare_r2_bucket.this : k => b.name }
}

output "r2_credentials" {
  sensitive = true
  value = {
    for k, t in cloudflare_account_token.bucket_rw : k => {
      access_key_id     = t.id
      secret_access_key = sha256(t.value)
    }
  }
}
