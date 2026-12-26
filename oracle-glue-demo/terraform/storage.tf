# One bucket per layer, plus one for everything that isn't data: job scripts, the JDBC driver,
# temporary files and Athena results. S3 encrypts all of them by default (SSE-S3).

locals {
  buckets = toset(["bronze", "silver", "gold", "artifacts"])
}

resource "random_id" "buckets" {
  byte_length = 4
}

resource "aws_s3_bucket" "main" {
  for_each = local.buckets

  bucket        = "s3-${local.basename}-${each.key}-${random_id.buckets.hex}"
  force_destroy = true # Demo setting: terraform destroy also deletes the data.
}

resource "aws_s3_bucket_public_access_block" "main" {
  for_each = aws_s3_bucket.main

  bucket                  = each.value.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "artifacts" {
  bucket = aws_s3_bucket.main["artifacts"].id

  rule {
    id     = "expire-temporary-files"
    status = "Enabled"

    filter {
      prefix = "tmp/"
    }

    expiration {
      days = 7
    }
  }
}
