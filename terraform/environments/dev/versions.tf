terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.70"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }

  # Optional remote backend (recommended for teams & CI).
  # First bootstrap using `terraform/modules/remote-state`, then uncomment:
  #
  # backend "s3" {
  #   bucket         = "REPLACE_WITH_YOUR_TFSTATE_BUCKET"
  #   key            = "eks-gitops-platform/dev/terraform.tfstate"
  #   region         = "us-east-1"
  #   dynamodb_table = "REPLACE_WITH_YOUR_LOCK_TABLE"
  #   encrypt        = true
  # }
}
