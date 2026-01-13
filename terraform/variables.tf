# =============================================================================
# Terraform Variables for Bottlerocket EKS Cluster
# =============================================================================
# Variables make Terraform configurations reusable and customizable
# You can override these by:
#   1. Creating terraform.tfvars file
#   2. Using -var flag: terraform apply -var="region=us-east-1"
#   3. Environment variables: TF_VAR_region=us-east-1
# =============================================================================

# -----------------------------------------------------------------------------
# AWS Region Configuration
# -----------------------------------------------------------------------------
variable "region" {
  description = "AWS region where all resources will be created"
  type        = string
  default     = "us-west-2"  # Change based on your location/requirements
  # Common regions: us-east-1, us-west-2, eu-west-1, ap-southeast-1
}

# -----------------------------------------------------------------------------
# Cluster Configuration
# -----------------------------------------------------------------------------
variable "cluster_name" {
  description = "Name of the EKS cluster (must be unique within account/region)"
  type        = string
  default     = "bottlerocket-demo"
  # Naming convention: project-environment-purpose
}

variable "cluster_version" {
  description = "Kubernetes version for the EKS cluster"
  type        = string
  default     = "1.30"
  # Available versions: 1.28, 1.29, 1.30
  # Check AWS docs for latest supported versions
}

variable "environment" {
  description = "Environment name (used for tagging and organization)"
  type        = string
  default     = "demo"
  # Common values: dev, staging, production, demo
}

# -----------------------------------------------------------------------------
# Network Configuration
# -----------------------------------------------------------------------------
variable "vpc_cidr" {
  description = "CIDR block for the VPC (determines IP address range)"
  type        = string
  default     = "10.0.0.0/16"
  # /16 = 65,536 IP addresses (more than enough for most clusters)
  # Private RFC1918 ranges: 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16
}

# -----------------------------------------------------------------------------
# Node Group Configuration
# -----------------------------------------------------------------------------
variable "instance_type" {
  description = "EC2 instance type for Bottlerocket worker nodes"
  type        = string
  default     = "t3.medium"
  # t3.medium = 2 vCPUs, 4 GB RAM (~$0.0416/hour)
  # Common options:
  #   - t3.small: 2 vCPUs, 2 GB RAM (very small workloads)
  #   - t3.medium: 2 vCPUs, 4 GB RAM (demo/dev)
  #   - t3.large: 2 vCPUs, 8 GB RAM (production small)
  #   - m5.large: 2 vCPUs, 8 GB RAM (general purpose production)
}

variable "desired_size" {
  description = "Desired number of worker nodes in the node group"
  type        = number
  default     = 2
  # Start with 2 for HA (high availability)
  # Auto-scaling will adjust between min_size and max_size
}

variable "min_size" {
  description = "Minimum number of worker nodes (for auto-scaling)"
  type        = number
  default     = 2
  # Never scale below this number
  # 2 = minimum for HA across availability zones
}

variable "max_size" {
  description = "Maximum number of worker nodes (for auto-scaling)"
  type        = number
  default     = 4
  # Auto-scaling won't create more than this
  # Set based on expected peak load
}

variable "disk_size" {
  description = "Disk size in GB for worker node root volumes"
  type        = number
  default     = 30
  # Bottlerocket uses this for:
  #   - OS (small, immutable)
  #   - Container images
  #   - Container ephemeral storage
  # 30 GB is sufficient for most demo/dev workloads
  # Increase for image-heavy workloads
}

# -----------------------------------------------------------------------------
# Feature Flags
# -----------------------------------------------------------------------------
variable "enable_ssm" {
  description = "Enable AWS Systems Manager for node access (replaces SSH)"
  type        = bool
  default     = true
  # SSM Session Manager provides secure terminal access without:
  #   - Opening SSH ports
  #   - Managing SSH keys
  #   - Exposing nodes to internet
  # Recommended: true for security best practices
}

variable "enable_cluster_logging" {
  description = "Enable EKS control plane logging to CloudWatch"
  type        = bool
  default     = true
  # Logs API server, audit, authenticator, controller manager, scheduler
  # Helpful for debugging cluster issues
  # Note: Incurs CloudWatch costs (~$0.50/GB ingested)
}

variable "cluster_log_types" {
  description = "List of control plane logging types to enable"
  type        = list(string)
  default     = ["api", "audit", "authenticator", "controllerManager", "scheduler"]
  # Options:
  #   - api: Kubernetes API server logs
  #   - audit: Kubernetes audit logs (who did what)
  #   - authenticator: IAM authenticator logs
  #   - controllerManager: Controller manager logs
  #   - scheduler: Scheduler decisions
  # You can disable expensive ones like "audit" to save costs
}
