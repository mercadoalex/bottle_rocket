#!/bin/bash

set -e

echo "=========================================="
echo "Terraform Bottlerocket Cleanup"
echo "=========================================="
echo ""

cd "$(dirname "$0")"

if [ ! -f "terraform.tfstate" ] && [ ! -f ".terraform/terraform.tfstate" ]; then
    echo "⚠️  No Terraform state found. Nothing to destroy."
    echo ""
    echo "If you have a remote backend, make sure you're in the right directory."
    exit 0
fi

CLUSTER_NAME=$(terraform output -raw cluster_name 2>/dev/null || echo "unknown")

echo "This will destroy all Terraform-managed resources:"
echo "  - EKS Cluster: $CLUSTER_NAME"
echo "  - VPC and all networking resources"
echo "  - IAM roles and policies"
echo "  - All Bottlerocket nodes"
echo ""
echo "⚠️  This action cannot be undone!"
echo ""

read -p "Are you sure you want to continue? (yes/no) " -r
echo
if [[ ! $REPLY =~ ^[Yy][Ee][Ss]$ ]]; then
    echo "Aborted."
    exit 0
fi

echo ""
echo "Destroying resources..."
echo ""

terraform destroy -auto-approve

echo ""
echo "=========================================="
echo "Cleanup complete!"
echo "=========================================="
echo ""
echo "All resources have been destroyed."
echo "Verify in AWS Console:"
echo "  - EKS: https://console.aws.amazon.com/eks"
echo "  - VPC: https://console.aws.amazon.com/vpc"
echo ""
