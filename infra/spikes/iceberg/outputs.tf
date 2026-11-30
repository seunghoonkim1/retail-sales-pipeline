output "bucket_name" {
  description = "Bucket for the spike's Iceberg files and Athena results"
  value       = aws_s3_bucket.spike.bucket
}

output "glue_database" {
  description = "Glue database for the spike's Iceberg tables"
  value       = aws_glue_catalog_database.spike.name
}

output "athena_workgroup" {
  description = "Athena workgroup for the spike"
  value       = aws_athena_workgroup.spike.name
}