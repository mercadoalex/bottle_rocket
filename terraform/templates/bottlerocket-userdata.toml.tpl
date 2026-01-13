# =============================================================================
# Bottlerocket User Data (TOML Format)
# =============================================================================
# This is NOT a bash script! Bottlerocket uses TOML for configuration
# This file is rendered by Terraform with cluster-specific values
# The Bottlerocket API reads this on first boot to configure the node
#
# Key differences from traditional user-data:
#   - TOML format (not bash scripts)
#   - API-driven configuration
#   - Immutable after boot (changes require API calls)
# =============================================================================

# -----------------------------------------------------------------------------
# Settings Section
# -----------------------------------------------------------------------------
# Top-level settings that apply to the whole system
[settings]
# Message of the day - shown when accessing admin container
motd = "Welcome to Bottlerocket on EKS (Managed by Terraform)"

# -----------------------------------------------------------------------------
# Kubernetes Settings
# -----------------------------------------------------------------------------
# These tell the kubelet how to join the EKS cluster
[settings.kubernetes]
# Cluster name - must match EKS cluster name
cluster-name = "${cluster_name}"

# API server endpoint - where kubelet connects to control plane
api-server = "${cluster_endpoint}"

# Cluster CA certificate - validates API server identity
# This is base64-encoded by AWS, Bottlerocket decodes it
cluster-certificate = "${cluster_ca}"

# -----------------------------------------------------------------------------
# Node Labels
# -----------------------------------------------------------------------------
# Custom labels that will be applied to this Kubernetes node
# Use these with nodeSelector or nodeAffinity in pod specs
[settings.kubernetes.node-labels]
"managed-by" = "terraform"    # Indicates this node is managed by Terraform
"os" = "bottlerocket"         # Identifies the OS (useful for scheduling)

# You can add more labels here:
# "workload-type" = "general-purpose"
# "team" = "platform"
# "cost-center" = "engineering"
