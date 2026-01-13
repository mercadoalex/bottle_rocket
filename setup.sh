#!/bin/bash

# =============================================================================
# Bottlerocket EKS Demo Cluster Setup Script
# =============================================================================
# Purpose: Automate the creation of an EKS cluster with Bottlerocket nodes
#          using eksctl (the official AWS tool for EKS management)
#
# What this script does:
#   1. Validates prerequisites (AWS CLI, eksctl, kubectl)
#   2. Checks AWS credentials are configured
#   3. Creates EKS cluster using eksctl with cluster-config.yaml
#   4. Configures kubectl to connect to the new cluster
#   5. Verifies nodes are running and Bottlerocket OS is detected
#
# Time: ~15-20 minutes for complete cluster creation
# Cost: ~$0.18/hour (~$4.32/day) - remember to cleanup when done!
# =============================================================================

# Exit on any error (safer than continuing with failures)
set -e

echo "=========================================="
echo "Bottlerocket EKS Demo Cluster Setup"
echo "=========================================="
echo ""

# =============================================================================
# Step 1: Check Prerequisites
# =============================================================================
# We need three CLI tools installed: aws, eksctl, kubectl
# command -v checks if a command exists in PATH
# >/dev/null 2>&1 suppresses all output (we just want success/failure)
# || { ... } means "if previous command failed, do this"

echo "Checking prerequisites..."

# Check for AWS CLI (required to interact with AWS services)
command -v aws >/dev/null 2>&1 || { echo "❌ AWS CLI not found. Install: https://aws.amazon.com/cli/"; exit 1; }
echo "✅ AWS CLI found: $(aws --version)"

# Check for eksctl (AWS's official EKS management tool)
command -v eksctl >/dev/null 2>&1 || { echo "❌ eksctl not found. Install: brew install eksctl"; exit 1; }
echo "✅ eksctl found: $(eksctl version)"

# Check for kubectl (Kubernetes CLI for managing clusters)
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found. Install: brew install kubectl"; exit 1; }
echo "✅ kubectl found: $(kubectl version --client --short 2>/dev/null || kubectl version --client)"

echo ""
# =============================================================================
# Step 2: Verify AWS Credentials
# =============================================================================
# AWS STS (Security Token Service) get-caller-identity tells us:
#   - Who we are (User/Role ARN)
#   - What account we're in
#   - If credentials are valid
# This is the standard way to verify AWS credentials work

echo "Checking AWS credentials..."
aws sts get-caller-identity >/dev/null 2>&1 || { echo "❌ AWS credentials not configured"; exit 1; }
echo "✅ AWS credentials configured"
# Extract just the account number from the response
echo "   Account: $(aws sts get-caller-identity --query Account --output text)"
# Get configured region, or default to us-west-2
echo "   Region: $(aws configure get region || echo 'us-west-2')"

echo ""
echo "=========================================="
echo "Creating EKS cluster with Bottlerocket..."
echo "=========================================="
echo ""
echo "This will take approximately 15-20 minutes."
echo "Cluster name: bottlerocket-demo"
echo "Region: us-west-2"
echo "Node group: 2x t3.medium instances"
echo ""

# =============================================================================
# Step 3: User Confirmation
# =============================================================================
# Give user a chance to abort before spending money on AWS resources
# -p : Prompt message
# -n 1 : Read only 1 character
# -r : Raw mode (don't interpret backslashes)

read -p "Continue? (y/n) " -n 1 -r
echo
# =~ is regex match: ^[Yy]$ means "exactly Y or y"
# ! negates it (so "if NOT y or Y")
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Aborted."
    exit 1
fi

# =============================================================================
# Step 4: Create the Cluster
# =============================================================================
# eksctl reads cluster-config.yaml which defines:
#   - Cluster name and version
#   - VPC configuration
#   - Node group with Bottlerocket AMI
#   - IAM roles and policies
#   - Add-ons (VPC CNI, CoreDNS, kube-proxy)
# This one command does A LOT:
#   - Creates VPC with subnets across AZs
#   - Creates EKS control plane
#   - Sets up IAM roles
#   - Launches EC2 instances with Bottlerocket
#   - Configures kubectl automatically

eksctl create cluster -f cluster-config.yaml

echo ""
echo "=========================================="
echo "Cluster created successfully!"
echo "=========================================="
echo ""

# =============================================================================
# Step 5: Verify the Cluster
# =============================================================================
# kubectl is now automatically configured by eksctl
# We verify nodes are up and running Bottlerocket

echo "Verifying cluster..."
# Get all nodes with detailed information
# -o wide shows more columns: IP, OS, kernel version, etc.
kubectl get nodes -o wide

echo ""
echo "Checking Bottlerocket OS..."
# Use JSONPath to extract specific fields from node status
# {range .items[*]} : Loop through all nodes
# {.metadata.name}{"\t"}{.status.nodeInfo.osImage} : Print name and OS
# {"\n"}{end} : Newline after each node
kubectl get nodes -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.nodeInfo.osImage}{"\n"}{end}'

echo ""
echo "=========================================="
echo "Setup complete!"
echo "=========================================="
echo ""
echo "Next steps:"
echo "1. Deploy a demo app: kubectl apply -f examples/nginx-demo.yaml"
echo "2. View nodes: kubectl get nodes"
echo "3. Access admin container: kubectl apply -f examples/admin-container.yaml"
echo ""
echo "To delete the cluster later:"
echo "  eksctl delete cluster --name bottlerocket-demo"
echo ""
echo "💰 Remember: This cluster costs ~$0.18/hour. Delete when done!"
echo ""
