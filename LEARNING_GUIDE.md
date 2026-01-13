# Learning Guide: Commented Code Overview

All code files in this project have been heavily commented for learning purposes. This guide helps you navigate the codebase.

## 📚 Learning Path

### Level 1: Basics (Start Here)
1. **README.md** - Project overview and quick start
2. **QUICKSTART.md** - Command reference
3. **setup.sh** - Fully commented setup script
   - Learn: Bash scripting, prerequisite checking, eksctl usage
   - Key concepts: Command substitution, error handling, user prompts

### Level 2: Configuration
4. **cluster-config.yaml** - eksctl cluster configuration
   - Learn: YAML structure, EKS components, networking basics
   - Key concepts: VPC, subnets, IAM roles, managed node groups
   
5. **examples/nginx-demo.yaml** - Kubernetes manifest
   - Learn: Kubernetes resources (Deployment, Service, ConfigMap)
   - Key concepts: Labels, selectors, probes, resource limits

### Level 3: Testing & Migration
6. **test-migration.sh** - Migration testing script
   - Learn: Advanced bash, kubectl commands, testing patterns
   - Key concepts: hostPath volumes, privileged containers, DaemonSets
   
7. **MIGRATION.md** - Comprehensive migration guide
   - Learn: Differences between Bottlerocket and traditional Linux
   - Key concepts: Immutability, containerization patterns

### Level 4: Infrastructure as Code (Terraform)
8. **terraform/variables.tf** - Variable definitions
   - Learn: Terraform variables, types, defaults
   - Key concepts: Input variables, type constraints, documentation
   
9. **terraform/providers.tf** - Provider configuration
   - Learn: Terraform providers, version constraints
   - Key concepts: Provider authentication, default tags
   
10. **terraform/eks.tf** - EKS cluster definition
    - Learn: Complex Terraform resources, data sources
    - Key concepts: Resource dependencies, data sources, templates
    
11. **terraform/templates/bottlerocket-userdata.toml.tpl** - Bottlerocket config
    - Learn: TOML format, Bottlerocket API
    - Key concepts: Template rendering, API-driven configuration

## 🎯 Key Concepts by File

### Bash Scripting (`setup.sh`, `test-migration.sh`)
```bash
# Variable with default value
VAR=${1:-"default"}

# Check if command exists
command -v aws >/dev/null 2>&1 || { echo "Error"; exit 1; }

# Heredoc (multi-line string)
cat <<EOF
Content here
EOF

# Loop with process substitution
while IFS= read -r line; do
  echo "$line"
done < <(command)
```

### YAML Kubernetes (`cluster-config.yaml`, `nginx-demo.yaml`)
```yaml
# Structure
apiVersion: v1          # API version
kind: Pod               # Resource type
metadata:               # Metadata
  name: my-pod
  labels:              # Key-value pairs
    app: demo
spec:                  # Specification
  containers:          # List
  - name: nginx        # List item
    image: nginx:alpine
```

### Terraform (All `.tf` files)
```hcl
# Variable definition
variable "name" {
  description = "Help text"
  type        = string
  default     = "value"
}

# Resource
resource "aws_eks_cluster" "main" {
  name = var.name
  # ...
}

# Data source (read-only)
data "aws_ssm_parameter" "ami" {
  name = "/path/to/parameter"
}

# Reference other resources
resource_type.name.attribute
```

### TOML Bottlerocket (`bottlerocket-userdata.toml.tpl`)
```toml
# Section
[settings]
key = "value"

# Nested section
[settings.kubernetes]
cluster-name = "my-cluster"

# Labels subsection
[settings.kubernetes.node-labels]
"label-key" = "label-value"
```

## 💡 Learning Tips

### Understanding Comments
- **What**: Describes what the code does
- **Why**: Explains the reasoning/decision
- **How**: Shows the mechanism/implementation
- **Note**: Important caveats or gotchas

Example:
```bash
# What: Check if AWS CLI is installed
# Why: Required to interact with AWS services
# How: command -v checks PATH for executable
# Note: >/dev/null suppresses output, we only want exit code
command -v aws >/dev/null 2>&1 || { echo "Error"; exit 1; }
```

### Comment Symbols by Language
- **Bash**: `#` for single line
- **YAML**: `#` for single line
- **Terraform/HCL**: `#` or `//` for single line, `/* */` for multi-line
- **TOML**: `#` for single line

### Reading Strategy
1. **Top-down**: Read file headers first (purpose, overview)
2. **Section-by-section**: Understand each major section
3. **Line-by-line**: For complex commands/configurations
4. **Cross-reference**: Jump between related files

### Hands-On Practice
1. **Modify values**: Change instance types, cluster names
2. **Add features**: Add new labels, change resource limits
3. **Break things**: Comment out lines to see what fails
4. **Fix errors**: Terraform will tell you what's wrong

## 🔍 Where to Find Specific Topics

### AWS/EKS Concepts
- **VPC & Networking**: `terraform/vpc.tf`, `cluster-config.yaml` (vpc section)
- **IAM Roles**: `terraform/iam.tf`, `cluster-config.yaml` (iam section)
- **EKS Cluster**: `terraform/eks.tf`, `cluster-config.yaml`
- **Node Groups**: `terraform/eks.tf` (node group resource)

### Kubernetes Concepts
- **Pods**: `examples/nginx-demo.yaml` (Deployment template)
- **Services**: `examples/nginx-demo.yaml` (Service section)
- **Labels & Selectors**: All Kubernetes YAML files
- **Probes**: `examples/nginx-demo.yaml` (liveness/readiness)
- **ConfigMaps**: `examples/nginx-demo.yaml` (ConfigMap section)

### Bottlerocket-Specific
- **TOML Configuration**: `terraform/templates/bottlerocket-userdata.toml.tpl`
- **Admin Access**: `examples/admin-container.yaml`
- **Immutability**: `MIGRATION.md` (differences section)
- **eBPF**: `examples/ebpf-demo.yaml`

### DevOps Practices
- **IaC**: All Terraform files
- **Testing**: `test-migration.sh`
- **Documentation**: All `.md` files
- **Automation**: `setup.sh`, `cleanup.sh`

## 📖 External Learning Resources

### Bash Scripting
- [Bash Guide for Beginners](https://tldp.org/LDP/Bash-Beginners-Guide/html/)
- [ShellCheck](https://www.shellcheck.net/) - Validate your scripts

### Kubernetes
- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [kubectl Cheat Sheet](https://kubernetes.io/docs/reference/kubectl/cheatsheet/)

### Terraform
- [Terraform Documentation](https://www.terraform.io/docs)
- [Learn Terraform](https://learn.hashicorp.com/terraform)

### AWS EKS
- [EKS Documentation](https://docs.aws.amazon.com/eks/)
- [EKS Best Practices](https://aws.github.io/aws-eks-best-practices/)

### Bottlerocket
- [Bottlerocket GitHub](https://github.com/bottlerocket-os/bottlerocket)
- [Bottlerocket Documentation](https://bottlerocket.dev/)

## ❓ Common Questions

### "What does this symbol mean?"
- `${}` - Variable substitution in bash/YAML
- `|` - Pipe (send output to next command) or YAML multi-line string
- `||` - Logical OR in bash (do this if previous failed)
- `&&` - Logical AND in bash (do this if previous succeeded)
- `>` - Redirect output to file
- `2>&1` - Redirect stderr to stdout
- `~>` - Terraform version constraint (pessimistic operator)

### "Why are there so many files?"
Each file has a specific purpose:
- **Separation of concerns**: Easier to find and modify
- **Reusability**: Variables can be used across files
- **Best practices**: Industry-standard project structure

### "Which approach should I use?"
- **eksctl** (YAML + scripts): Faster, simpler, good for demos/learning
- **Terraform** (`.tf` files): Better for production, version control, teams

### "Can I mix approaches?"
Not recommended. Choose one:
- Use eksctl for simplicity
- Use Terraform for production/scale

## 🎓 Next Steps

After understanding the code:
1. ✅ Run `./setup.sh` to create a real cluster
2. ✅ Deploy `examples/nginx-demo.yaml`
3. ✅ Explore with `kubectl get all -n demo`
4. ✅ Try modifying configurations
5. ✅ Read `MIGRATION.md` for production considerations
6. ✅ Experiment with Terraform approach
7. ✅ Clean up with `./cleanup.sh`

## 💬 Feedback

The comments are designed to be:
- **Educational**: Explain concepts, not just code
- **Practical**: Show real-world patterns
- **Progressive**: Start simple, add complexity

If something is unclear, the comments probably need improvement!

---

Happy Learning! 🚀
