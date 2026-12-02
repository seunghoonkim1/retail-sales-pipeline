provider "aws" {
  region = "us-east-2"

  default_tags {
    tags = {
      Project     = "retail-sales-pipeline"
      Environment = "prod"
      ManagedBy   = "terraform"
    }
  }
}

module "environment" {
  source = "../../modules/environment"

  project = "retail-sales-pipeline"
  stage   = "prod"
}