# AWS-managed Iceberg storage for silver and gold (ADR 0008).
# Compaction and snapshot cleanup are handled by S3 Tables.
resource "aws_s3tables_table_bucket" "warehouse" {
  name = "${var.project}-${var.stage}-tables-${random_id.suffix.hex}"

  lifecycle {
    prevent_destroy = true # real data, like bronze
  }
}

# One namespace per layer, so permissions can be granted per layer later
# (for example, Power BI reads gold only).
resource "aws_s3tables_namespace" "layer" {
  for_each = toset(["silver", "gold"])

  namespace        = each.key
  table_bucket_arn = aws_s3tables_table_bucket.warehouse.arn
}