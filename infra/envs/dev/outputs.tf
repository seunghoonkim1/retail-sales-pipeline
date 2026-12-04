output "bronze_bucket_name" {
  value = module.environment.bronze_bucket_name
}

output "table_bucket_arn" {
  value = module.environment.table_bucket_arn
}

output "athena_workgroup" {
  value = module.environment.athena_workgroup
}

output "athena_results_bucket" {
  value = module.environment.athena_results_bucket
}