terraform {
  required_version = ">= 1.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Local state (terraform.tfstate lives in this directory and is gitignored).
  # To move to an S3 backend later, add a `backend "s3" { ... }` block here
  # and run `terraform init -migrate-state`.
}
