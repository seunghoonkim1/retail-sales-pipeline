# Bucket names are global across all AWS accounts, so a random suffix keeps them unique.
# One suffix per environment, shared by all its buckets.
resource "random_id" "suffix" {
  byte_length = 4
}

# Renamed from bronze_suffix: the same resource, so nothing is recreated.
moved {
  from = random_id.bronze_suffix
  to   = random_id.suffix
}

# Raw files exactly as delivered: the permanent record everything else is rebuilt from.
resource "aws_s3_bucket" "bronze" {
  bucket = "${var.project}-${var.stage}-bronze-${random_id.suffix.hex}"

  lifecycle {
    prevent_destroy = true # real data: Terraform refuses to delete this bucket
  }
}

# Keep every previous version of a file, so a corrected re-delivery never erases the original.
resource "aws_s3_bucket_versioning" "bronze" {
  bucket = aws_s3_bucket.bronze.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "bronze" {
  bucket = aws_s3_bucket.bronze.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "bronze" {
  bucket                  = aws_s3_bucket.bronze.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "bronze" {
  bucket = aws_s3_bucket.bronze.id

  # Previous versions are kept for a year, then removed, so storage doesn't grow forever.
  rule {
    id     = "expire-old-versions"
    status = "Enabled"
    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 365
    }
  }

  # Uploads that fail halfway leave hidden fragments; clean them up after a week.
  rule {
    id     = "abort-incomplete-uploads"
    status = "Enabled"
    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  depends_on = [aws_s3_bucket_versioning.bronze]
}