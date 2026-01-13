# =============================================================================
# Terraform and Provider Configuration
# =============================================================================
# This file configures:
#   1. Required Terraform version
#   2. Required providers and their versions
#   3. Provider authentication and settings
# =============================================================================

terraform {
  # Terraform version constraint
  # >= 1.3 means any version 1.3.0 or higher
  required_version = ">= 1.3"

  # =============================================================================
  # Required Providers
  # =============================================================================
  # Providers are plugins that let Terraform interact with APIs
  # Each provider needs: source (where to download) and version constraints
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"  # ~> means >= 5.0 and < 6.0 (major version locked)
                          # This ensures compatibility while allowing updates
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"  # Used for certificate operations (OIDC setup)
    }
  }
}

# =============================================================================
# AWS Provider Configuration
# =============================================================================
# Configures how Terraform authenticates and interacts with AWS
provider "aws" {
  region = var.region  # Use region from variables.tf

  # Default tags applied to ALL resources created by this provider
  # This is a best practice for:
  #   - Cost tracking (filter by tag in Cost Explorer)
  #   - Resource organization
  #   - Compliance/governance
  default_tags {
    tags = {
      Environment = var.environment            # dev/staging/production
      ManagedBy   = "Terraform"               # Indicates this is IaC-managed
      Project     = "BottlerocketDemo"        # Project name
      # CreatedAt   = timestamp()               # When was this created
      # Add more tags as needed: Owner, CostCenter, Team, etc.
    }
  }
}
