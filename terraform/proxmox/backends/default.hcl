# cp backend.hcl.example backend.hcl, then fill in from: (cd ../bootstrap && terraform output)
bucket    = "homelab-tfstate"
endpoints = { s3 = "https://<ACCOUNT_ID>.r2.cloudflarestorage.com" }
