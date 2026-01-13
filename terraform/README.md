# Terraform Configuration for Bottlerocket EKS Cluster

This directory contains Terraform configuration for creating an EKS cluster with Bottlerocket nodes.

## Prerequisites

```bash
# Install Terraform
brew install terraform

# Install AWS CLI and configure
aws configure

# Install kubectl
brew install kubectl
```

## Usage

### Initialize Terraform
```bash
cd terraform
terraform init
```

### Plan the deployment
```bash
terraform plan -out=tfplan
```

### Apply the configuration
```bash
terraform apply tfplan
# Or directly: terraform apply
```

### Get kubeconfig
```bash
# Terraform outputs the command automatically
aws eks update-kubeconfig --region us-west-2 --name bottlerocket-demo

# Or use the output
terraform output -raw kubeconfig_command | bash
```

### Verify the cluster
```bash
kubectl get nodes -o wide
```

### Destroy everything
```bash
terraform destroy
```

## Variables

You can customize the deployment by creating a `terraform.tfvars` file:

```hcl
cluster_name = "my-bottlerocket-cluster"
region       = "us-east-1"
instance_type = "t3.large"
desired_size = 3
```

## State Management

For production use, configure remote state:

```hcl
# backend.tf
terraform {
  backend "s3" {
    bucket = "my-terraform-state"
    key    = "bottlerocket-eks/terraform.tfstate"
    region = "us-west-2"
  }
}
```

## Outputs

- `cluster_endpoint` - EKS cluster endpoint
- `cluster_name` - Name of the EKS cluster
- `cluster_certificate_authority_data` - CA certificate
- `kubeconfig_command` - Command to configure kubectl

## Cost Estimate

- EKS Control Plane: ~$0.10/hour
- 2x t3.medium instances: ~$0.08/hour
- **Total: ~$0.18/hour or ~$4.32/day**
