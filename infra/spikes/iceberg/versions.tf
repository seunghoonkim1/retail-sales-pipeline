terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  backend "s3" {
    bucket       = "retail-sales-pipeline-tfstate-84135748"
    key          = "spikes/iceberg/terraform.tfstate" # its own key, separate from everything else
    region       = "us-east-2"
    use_lockfile = true
    encrypt      = true
  }
}