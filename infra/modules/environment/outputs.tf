output "bronze_bucket_name" {
  description = "Name of this environment's bronze bucket"
  value       = aws_s3_bucket.bronze.bucket
}

output "bronze_bucket_arn" {
  description = "ARN of this environment's bronze bucket, for IAM policies"
  value       = aws_s3_bucket.bronze.arn
}

output "table_bucket_arn" {
  description = "ARN of this environment's S3 table bucket (silver and gold)"
  value       = aws_s3tables_table_bucket.warehouse.arn
}

output "athena_workgroup" {
  description = "Name of this environment's Athena workgroup"
  value       = aws_athena_workgroup.main.name
}

output "athena_results_bucket" {
  description = "Name of this environment's Athena results bucket"
  value       = aws_s3_bucket.athena_results.bucket
}