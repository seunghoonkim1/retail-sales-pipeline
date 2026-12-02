provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = var.project
      ManagedBy = "terraform"
      Purpose   = "spike-iceberg" # marks everything here as temporary
    }
  }
}

resource "random_id" "suffix" {
  byte_length = 4
}

# Holds the spike's Iceberg data and metadata files, plus Athena query results.
resource "aws_s3_bucket" "spike" {
  bucket = "${var.project}-spike-iceberg-${random_id.suffix.hex}"

  # Spike only: lets terraform destroy delete the bucket even when it contains files.
  # Never set this on a bucket holding real data.
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "spike" {
  bucket                  = aws_s3_bucket.spike.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# A namespace in the Glue catalog for the spike's Iceberg tables.
resource "aws_glue_catalog_database" "spike" {
  name         = "retail_spike"
  location_uri = "s3://${aws_s3_bucket.spike.bucket}/warehouse/retail_spike"
}

# Athena settings, including where query results are saved.
resource "aws_athena_workgroup" "spike" {
  name          = "retail-spike"
  force_destroy = true

  configuration {
    enforce_workgroup_configuration = true

    result_configuration {
      output_location = "s3://${aws_s3_bucket.spike.bucket}/athena-results/"
    }
  }
}

# An S3 table bucket: AWS-managed storage for Iceberg tables.
resource "aws_s3tables_table_bucket" "spike" {
  name = "${var.project}-spike-tables-${random_id.suffix.hex}"
}

# A namespace in the table bucket: the equivalent of a Glue database.
resource "aws_s3tables_namespace" "spike" {
  namespace        = "retail_spike"
  table_bucket_arn = aws_s3tables_table_bucket.spike.arn
}