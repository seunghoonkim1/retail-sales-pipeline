variable "project" {
  description = "Project name, used in resource names"
  type        = string
  default     = "retail-sales-pipeline"
}

variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-2"
}