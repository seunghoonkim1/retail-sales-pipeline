output "bronze_bucket_name" {
  description = "Name of this environment's bronze bucket"
  value       = aws_s3_bucket.bronze.bucket
}

output "bronze_bucket_arn" {
  description = "ARN of this environment's bronze bucket, for IAM policies"
  value       = aws_s3_bucket.bronze.arn
}