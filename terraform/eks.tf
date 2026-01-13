# =============================================================================
# EKS Cluster and Node Group Configuration
# =============================================================================
# This file creates:
#   1. EKS control plane (managed Kubernetes API servers)
#   2. Launch template for Bottlerocket nodes
#   3. EKS managed node group
#   4. OIDC provider for IRSA (IAM Roles for Service Accounts)
# =============================================================================

# -----------------------------------------------------------------------------
# EKS Cluster Resource
# -----------------------------------------------------------------------------
# The EKS cluster is the Kubernetes control plane
# AWS manages: API servers, etcd, controller manager, scheduler
# You manage: Worker nodes (via node groups)
resource "aws_eks_cluster" "main" {
  name     = var.cluster_name
  version  = var.cluster_version
  role_arn = aws_iam_role.cluster.arn  # IAM role for the control plane

  # VPC configuration determines where control plane runs and how pods connect
  vpc_config {
    subnet_ids              = module.vpc.private_subnets    # Control plane in private subnets
    endpoint_private_access = true   # Allow access from within VPC
    endpoint_public_access  = true   # Allow access from internet (for kubectl)
    security_group_ids      = [aws_security_group.node.id]
  }

  # Control plane logs sent to CloudWatch (optional, costs money)
  enabled_cluster_log_types = var.enable_cluster_logging ? var.cluster_log_types : []

  # Ensure IAM roles exist before creating cluster
  # depends_on creates explicit dependency graph
  depends_on = [
    aws_iam_role_policy_attachment.cluster_policy,
    aws_iam_role_policy_attachment.cluster_vpc_policy,
  ]

  tags = {
    Name = var.cluster_name
  }
}

# -----------------------------------------------------------------------------
# Data Source: Latest Bottlerocket AMI
# -----------------------------------------------------------------------------
# AWS publishes Bottlerocket AMIs to SSM Parameter Store
# This data source automatically fetches the latest compatible AMI ID
# Path format: /aws/service/bottlerocket/aws-k8s-{version}/{arch}/latest/image_id
data "aws_ssm_parameter" "bottlerocket_ami" {
  name = "/aws/service/bottlerocket/aws-k8s-${var.cluster_version}/x86_64/latest/image_id"
  # This ensures AMI matches Kubernetes version
  # AWS updates this parameter when new Bottlerocket versions release
}

# -----------------------------------------------------------------------------
# Launch Template for Bottlerocket Nodes
# -----------------------------------------------------------------------------
# Launch templates define HOW EC2 instances are launched
# This is separate from node group (which defines HOW MANY)
# Allows customization of: AMI, user data, networking, storage
resource "aws_launch_template" "bottlerocket" {
  name_prefix = "${var.cluster_name}-bottlerocket-"
  description = "Launch template for Bottlerocket nodes in EKS cluster"

  image_id      = data.aws_ssm_parameter.bottlerocket_ami.value  # Use latest Bottlerocket AMI
  instance_type = var.instance_type                               # t3.medium, etc.

  # Instance Metadata Service v2 (IMDSv2) configuration
  # IMDSv2 is more secure than v1 (requires session token)
  metadata_options {
    http_endpoint               = "enabled"   # Enable metadata service
    http_tokens                 = "required"  # REQUIRE IMDSv2 (security best practice)
    http_put_response_hop_limit = 2           # Allow pods to access metadata
    instance_metadata_tags      = "enabled"   # Enable instance tags in metadata
  }

  # Block device (disk) configuration
  block_device_mappings {
    device_name = "/dev/xvda"  # Root device name for Bottlerocket

    ebs {
      volume_size           = var.disk_size     # GB of storage
      volume_type           = "gp3"             # GP3 = latest SSD type (faster than gp2)
      delete_on_termination = true              # Delete volume when instance terminates
      encrypted             = true              # Always encrypt EBS volumes (best practice)
    }
  }

  # Bottlerocket user data (TOML format, not bash!)
  # base64encode because AWS expects base64-encoded user data
  # templatefile renders the TOML template with variables
  user_data = base64encode(templatefile("${path.module}/templates/bottlerocket-userdata.toml.tpl", {
    cluster_name     = aws_eks_cluster.main.name                        # EKS cluster name
    cluster_endpoint = aws_eks_cluster.main.endpoint                    # API server URL
    cluster_ca       = aws_eks_cluster.main.certificate_authority[0].data  # CA certificate
  }))

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.cluster_name}-bottlerocket-node"
    }
  }

  tag_specifications {
    resource_type = "volume"
    tags = {
      Name = "${var.cluster_name}-bottlerocket-volume"
    }
  }

  tags = {
    Name = "${var.cluster_name}-bottlerocket-lt"
  }
}

# EKS Node Group with Bottlerocket
resource "aws_eks_node_group" "bottlerocket" {
  cluster_name    = aws_eks_cluster.main.name
  node_group_name = "${var.cluster_name}-bottlerocket-ng"
  node_role_arn   = aws_iam_role.node.arn
  subnet_ids      = module.vpc.private_subnets

  scaling_config {
    desired_size = var.desired_size
    max_size     = var.max_size
    min_size     = var.min_size
  }

  launch_template {
    id      = aws_launch_template.bottlerocket.id
    version = "$Latest"
  }

  labels = {
    os                = "bottlerocket"
    environment       = var.environment
    "nodegroup-type"  = "bottlerocket-managed"
  }

  depends_on = [
    aws_iam_role_policy_attachment.node_policy,
    aws_iam_role_policy_attachment.node_cni_policy,
    aws_iam_role_policy_attachment.node_registry_policy,
  ]

  tags = {
    Name = "${var.cluster_name}-bottlerocket-ng"
  }

  lifecycle {
    create_before_destroy = true
    ignore_changes        = [scaling_config[0].desired_size]
  }
}

# OIDC Provider for IRSA (IAM Roles for Service Accounts)
data "tls_certificate" "cluster" {
  url = aws_eks_cluster.main.identity[0].oidc[0].issuer
}

resource "aws_iam_openid_connect_provider" "cluster" {
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.cluster.certificates[0].sha1_fingerprint]
  url             = aws_eks_cluster.main.identity[0].oidc[0].issuer

  tags = {
    Name = "${var.cluster_name}-oidc-provider"
  }
}
