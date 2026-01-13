# Bottlerocket EKS Quick Reference

## 🚀 Quick Start (3 Commands)

```bash
# 1. Create the cluster (takes ~15-20 minutes)
./setup.sh

# 2. Verify everything is working
./verify.sh

# 3. Deploy demo app
kubectl apply -f examples/nginx-demo.yaml
```

## 📋 Prerequisites Installation

```bash
# Install eksctl (macOS)
brew install eksctl

# Install kubectl (macOS)
brew install kubectl

# Configure AWS CLI
aws configure
```

## 🔍 Useful Commands

### Check Cluster Status
```bash
# View all nodes
kubectl get nodes -o wide

# Check OS version
kubectl get nodes -o jsonpath='{.items[*].status.nodeInfo.osImage}'

# View node details
kubectl describe node <node-name>
```

### Access Admin Container
```bash
# Deploy admin pod
kubectl apply -f examples/admin-container.yaml

# Access the shell
kubectl exec -it bottlerocket-admin-shell -n kube-system -- bash

# Inside admin container, check Bottlerocket API
apiclient get settings
```

### Test eBPF Support
```bash
# Deploy eBPF demo
kubectl apply -f examples/ebpf-demo.yaml

# Access bpftrace
kubectl exec -it -n ebpf-demo $(kubectl get pod -n ebpf-demo -l app=bpftrace -o jsonpath='{.items[0].metadata.name}') -- bash

# Run a simple trace (inside the pod)
bpftrace -e 'tracepoint:syscalls:sys_enter_openat { printf("%s %s\n", comm, str(args->filename)); }'
```

### View Demo Application
```bash
# Check deployment status
kubectl get all -n demo

# Get LoadBalancer URL
kubectl get svc nginx-service -n demo

# View logs
kubectl logs -n demo -l app=nginx --tail=50
```

## 🐛 Troubleshooting

### Cluster Creation Fails
```bash
# Check eksctl version
eksctl version

# Verify AWS credentials
aws sts get-caller-identity

# Check for existing clusters
eksctl get cluster --region us-west-2
```

### Nodes Not Ready
```bash
# Check node status
kubectl get nodes

# Describe node for events
kubectl describe node <node-name>

# Check kubelet logs (from admin container)
journalctl -u kubelet -n 100
```

### Admin Container Can't Access Host
```bash
# Verify pod is privileged
kubectl get pod bottlerocket-admin-shell -n kube-system -o yaml | grep privileged

# Check volume mounts
kubectl describe pod bottlerocket-admin-shell -n kube-system
```

## 🧹 Cleanup

```bash
# Delete everything
./cleanup.sh

# Or manually
eksctl delete cluster --name bottlerocket-demo --region us-west-2
```

## 💰 Cost Estimates

- **EKS Control Plane**: $0.10/hour
- **2x t3.medium instances**: $0.0416/hour each
- **Data transfer**: Minimal for demo
- **Total**: ~$0.18/hour or ~$4.32/day

## 📚 Bottlerocket-Specific Features

### API Client Usage (from admin container)
```bash
# Get all settings
apiclient get settings

# Get specific setting
apiclient get settings.kubernetes.cluster-name

# Set a value
apiclient set settings.motd="Hello Bottlerocket"

# Apply changes
apiclient apply
```

### Check Update Status
```bash
# Check for updates
apiclient check-updates

# View current version
apiclient get os.version-id
```

### View Host Containers
```bash
# List running host containers
ctr -n k8s.io containers list

# View images
ctr -n k8s.io images list
```

## 🔗 Important Links

- **Bottlerocket GitHub**: https://github.com/bottlerocket-os/bottlerocket
- **EKS User Guide**: https://docs.aws.amazon.com/eks/latest/userguide/
- **eksctl Documentation**: https://eksctl.io/
- **Bottlerocket Admin Container**: https://github.com/bottlerocket-os/bottlerocket-admin-container

## 🎯 Demo Scenarios

### 1. Show Immutability
```bash
# Try to modify the host (will fail)
kubectl exec -it bottlerocket-admin-shell -n kube-system -- bash
# Inside: touch /host/usr/bin/test
# Result: Read-only file system error
```

### 2. Show eBPF Support
```bash
kubectl apply -f examples/ebpf-demo.yaml
# Then exec into the pod and run bpftrace commands
```

### 3. Show API-Based Configuration
```bash
# From admin container
apiclient get settings | jq .
```

## ⚡ Pro Tips

1. **Use SSM for access** instead of SSH (enabled by default)
2. **Monitor costs** with AWS Cost Explorer
3. **Enable cluster autoscaling** for production use
4. **Use spot instances** to reduce costs (not in this demo)
5. **Tag everything** for easy cleanup and cost tracking
