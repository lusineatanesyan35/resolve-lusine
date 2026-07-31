provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "resolve-lusine"
      ManagedBy = "terraform"
    }
  }
}
