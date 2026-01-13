#!/bin/bash

set -e

echo "=========================================="
echo "Terraform Bottlerocket EKS Setup"
echo "=========================================="
echo ""

# Check prerequisites
echo "Checking prerequisites..."

command -v terraform >/dev/null 2>&1 || { echo "❌ Terraform not found. Install: brew install terraform"; exit 1; }
echo "✅ Terraform found: $(terraform version | head -n1)"

command -v aws >/dev/null 2>&1 || { echo "❌ AWS CLI not found. Install: https://aws.amazon.com/cli/"; exit 1; }
echo "✅ AWS CLI found: $(aws --version)"

command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found. Install: brew install kubectl"; exit 1; }
echo "✅ kubectl found: $(kubectl version --client --short 2>/dev/null || kubectl version --client)"

echo ""
echo "Checking AWS credentials..."
aws sts get-caller-identity >/dev/null 2>&1 || { echo "❌ AWS credentials not configured"; exit 1; }
echo "✅ AWS credentials configured"
echo "   Account: $(aws sts get-caller-identity --query Account --output text)"
echo "   Region: $(aws configure get region || echo 'us-west-2')"

echo ""
echo "=========================================="
echo "Initializing Terraform..."
echo "=========================================="
echo ""

cd "$(dirname "$0")"
terraform init

echo ""
echo "=========================================="
echo "Planning Terraform deployment..."
echo "=========================================="
echo ""

terraform plan -out=tfplan

echo ""
echo "=========================================="
echo "Review the plan above."
echo "=========================================="
echo ""
echo "This will create:"
echo "  - VPC with public and private subnets"
echo "  - EKS Cluster (control plane)"
echo "  - Bottlerocket node group (2 nodes)"
echo "  - IAM roles and security groups"
echo ""
echo "Estimated cost: ~$0.18/hour (~$4.32/day)"
echo ""

read -p "Continue with deployment? (y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Aborted."
    rm -f tfplan
    exit 0
fi

echo ""
echo "=========================================="
echo "Applying Terraform configuration..."
echo "=========================================="
echo ""
echo "This will take approximately 15-20 minutes."
echo ""

terraform apply tfplan

echo ""
echo "=========================================="
echo "Cluster created successfully!"
echo "=========================================="
echo ""

# Get cluster name from terraform output
CLUSTER_NAME=$(terraform output -raw cluster_name)
REGION=$(terraform output -raw region)

echo "Configuring kubectl..."
aws eks update-kubeconfig --region "$REGION" --name "$CLUSTER_NAME"

echo ""
echo "Verifying cluster..."
kubectl get nodes -o wide

echo ""
echo "Checking Bottlerocket OS..."
kubectl get nodes -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.nodeInfo.osImage}{"\n"}{end}'

echo ""
echo "=========================================="
echo "Setup complete!"
echo "=========================================="
echo ""
echo "Terraform outputs:"
terraform output
echo ""
echo "Next steps:"
echo "1. Deploy demo app: kubectl apply -f ../examples/nginx-demo.yaml"
echo "2. View nodes: kubectl get nodes"
echo "3. Run verification: ../verify.sh"
echo ""
echo "To destroy later:"
echo "  cd terraform && terraform destroy"
echo ""
echo "💰 Remember: This cluster costs ~$0.18/hour. Destroy when done!"
echo ""
