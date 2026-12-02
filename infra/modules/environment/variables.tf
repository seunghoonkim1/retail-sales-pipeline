variable "project" {
  description = "Project name, used in resource names"
  type        = string
}

variable "stage" {
  description = "Environment name: dev or prod"
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.stage)
    error_message = "stage must be \"dev\" or \"prod\"."
  }
}