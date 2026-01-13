#!/bin/bash

set -e

echo "=========================================="
echo "Bottlerocket Cluster Cleanup"
echo "=========================================="
echo ""

CLUSTER_NAME="bottlerocket-demo"
REGION="us-west-2"

echo "This will delete:"
echo "  - EKS Cluster: $CLUSTER_NAME"
echo "  - All associated resources (VPC, subnets, node groups, etc.)"
echo "  - All deployed applications"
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
echo "Deleting cluster..."
echo ""

# Try to delete using eksctl
if command -v eksctl >/dev/null 2>&1; then
    echo "Using eksctl to delete cluster..."
    
    # Check if cluster exists
    if eksctl get cluster --name "$CLUSTER_NAME" --region "$REGION" >/dev/null 2>&1; then
        eksctl delete cluster --name "$CLUSTER_NAME" --region "$REGION" --wait
        echo "✅ Cluster deleted successfully"
    else
        echo "⚠️  Cluster '$CLUSTER_NAME' not found in region '$REGION'"
    fi
else
    echo "⚠️  eksctl not found. Please delete manually:"
    echo "   1. Via AWS Console: EKS → Clusters → Delete"
    echo "   2. Via AWS CLI: aws eks delete-cluster --name $CLUSTER_NAME --region $REGION"
    exit 1
fi

echo ""
echo "=========================================="
echo "Cleanup complete!"
echo "=========================================="
echo ""
echo "💡 Verify in AWS Console that all resources are deleted:"
echo "   - EKS: https://console.aws.amazon.com/eks"
echo "   - EC2: https://console.aws.amazon.com/ec2"
echo "   - VPC: https://console.aws.amazon.com/vpc"
echo ""
