#!/bin/bash

# Add Bottlerocket node group to existing EKS cluster

set -e

CLUSTER_NAME=${1}
REGION=${2:-"us-west-2"}
NODE_COUNT=${3:-1}

if [ -z "$CLUSTER_NAME" ]; then
    echo "Usage: $0 <cluster-name> [region] [node-count]"
    echo ""
    echo "Example: $0 my-cluster us-west-2 2"
    exit 1
fi

echo "=========================================="
echo "Adding Bottlerocket Node Group"
echo "=========================================="
echo ""
echo "Cluster: $CLUSTER_NAME"
echo "Region: $REGION"
echo "Initial node count: $NODE_COUNT"
echo ""

read -p "Continue? (y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Aborted."
    exit 0
fi

# Check if cluster exists
echo ""
echo "Checking if cluster exists..."
if ! aws eks describe-cluster --name "$CLUSTER_NAME" --region "$REGION" >/dev/null 2>&1; then
    echo "❌ Cluster '$CLUSTER_NAME' not found in region '$REGION'"
    exit 1
fi
echo "✅ Cluster found"

# Create node group
echo ""
echo "Creating Bottlerocket node group..."
echo "This will take about 5-10 minutes..."
echo ""

eksctl create nodegroup \
  --cluster="$CLUSTER_NAME" \
  --region="$REGION" \
  --name=bottlerocket-migration \
  --node-ami-family=Bottlerocket \
  --node-type=t3.medium \
  --nodes="$NODE_COUNT" \
  --nodes-min="$NODE_COUNT" \
  --nodes-max=$((NODE_COUNT * 2)) \
  --node-volume-size=30 \
  --managed=true \
  --node-labels="os=bottlerocket,migration-test=true" \
  --asg-access \
  --full-ecr-access

echo ""
echo "=========================================="
echo "Node group created!"
echo "=========================================="
echo ""

# Verify nodes
echo "Verifying nodes..."
kubectl get nodes -l os=bottlerocket -o wide

echo ""
echo "Node details:"
kubectl get nodes -l os=bottlerocket -o custom-columns=NAME:.metadata.name,OS:.status.nodeInfo.osImage,VERSION:.status.nodeInfo.kubeletVersion

echo ""
echo "=========================================="
echo "Next Steps"
echo "=========================================="
echo ""
echo "1. Run migration tests:"
echo "   ./test-migration.sh $CLUSTER_NAME"
echo ""
echo "2. Review the migration guide:"
echo "   cat MIGRATION.md"
echo ""
echo "3. After testing, to remove this test node group:"
echo "   eksctl delete nodegroup --cluster=$CLUSTER_NAME --region=$REGION --name=bottlerocket-migration"
echo ""
