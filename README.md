# Bottlerocket EKS Demo Cluster

This project sets up a demo EKS cluster using Bottlerocket as the node OS.

## Prerequisites

- AWS CLI configured with credentials
- eksctl installed
- kubectl installed
- Appropriate AWS permissions to create EKS clusters, VPCs, EC2 instances

## Quick Start

### Option 1: Using eksctl (Fastest for Demo)

```bash
# Create the cluster (simple, fast setup)
./setup.sh

# Verify nodes are running Bottlerocket
kubectl get nodes -o wide
```

### Option 2: Using Terraform (Production-Ready)

```bash
# Create the cluster (IaC, state management)
cd terraform
./setup-terraform.sh

# Or manually:
terraform init
terraform plan
terraform apply
```

**Which to choose?**
- **eksctl** (Option 1): Quick demos, learning, simple setups
- **Terraform** (Option 2): Production, teams, complex infrastructure, version control

## What Gets Created

- EKS Cluster (control plane)
- VPC with public/private subnets
- Bottlerocket node group (2 nodes, t3.medium)
- Required IAM roles and security groups
- Essential add-ons (CoreDNS, kube-proxy, VPC CNI)

## Testing the Cluster

```bash
# Deploy a sample application
kubectl apply -f examples/nginx-demo.yaml

# Check the deployment
kubectl get pods -n demo
kubectl get svc -n demo

# Access the admin container on a Bottlerocket node
kubectl apply -f examples/admin-container.yaml
kubectl exec -it <pod-name> -n kube-system -- bash
```

## Verify Bottlerocket Features

```bash
# Check OS version
kubectl get nodes -o jsonpath='{.items[*].status.nodeInfo.osImage}'

# View node labels
kubectl get nodes --show-labels | grep bottlerocket
```

## Cleanup

```bash
# Using eksctl
eksctl delete cluster -f cluster-config.yaml

# Or by name
eksctl delete cluster --name bottlerocket-demo

# Using Terraform
cd terraform
terraform destroy
```

## Costs

This demo cluster will incur AWS costs:
- EKS Control Plane: ~$0.10/hour
- EC2 Instances (2x t3.medium): ~$0.08/hour
- **Total: ~$0.18/hour or ~$4.32/day**

Always remember to delete the cluster when done!

## Migrating from Amazon Linux / Ubuntu?

**Migration is NOT transparent!** See [MIGRATION.md](MIGRATION.md) for:
- Key differences and gotchas
- Step-by-step migration strategy
- Common scenarios and solutions
- Testing procedures

Quick migration workflow:
```bash
# 1. Add Bottlerocket nodes to existing cluster
./add-bottlerocket-nodegroup.sh your-cluster-name us-west-2 1

# 2. Run migration tests
./test-migration.sh your-cluster-name

# 3. Follow MIGRATION.md for full migration
```

## Resources

- [Bottlerocket Documentation](https://github.com/bottlerocket-os/bottlerocket)
- [EKS Best Practices](https://aws.github.io/aws-eks-best-practices/)
- [eksctl Documentation](https://eksctl.io/)
