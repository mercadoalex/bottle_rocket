# Migrating to Bottlerocket from Amazon Linux/Ubuntu

## Executive Summary

**Migration is NOT transparent.** Bottlerocket's immutable, minimal design requires careful planning and testing.

## Key Differences That Impact Migration

### 1. **No Package Manager** ❌
```bash
# Amazon Linux / Ubuntu - This works
sudo yum install strace
sudo apt install tcpdump

# Bottlerocket - This DOESN'T work
# No yum, apt, or any package manager available
```

**Impact:** Any workloads that depend on installing host packages will break.

### 2. **Immutable Root Filesystem** 🔒
```bash
# Amazon Linux / Ubuntu - This works
sudo touch /usr/bin/myapp
sudo vi /etc/myconfig.conf

# Bottlerocket - This FAILS
# /usr, /bin, /lib are read-only
```

**Impact:** Cannot modify system files, install binaries, or change configurations directly.

### 3. **No SSH by Default** 🚫
```bash
# Amazon Linux / Ubuntu
ssh ec2-user@node-ip

# Bottlerocket
# SSH not available by default
# Must use: AWS Systems Manager (SSM) or admin container
```

**Impact:** Different access patterns for debugging and troubleshooting.

### 4. **Minimal OS** 📦
Bottlerocket includes ONLY:
- Container runtime (containerd)
- Kubernetes components
- Essential system utilities

**Missing (compared to AL2/Ubuntu):**
- Python, Node.js, Ruby (no interpreters)
- Shell utilities (no curl, wget on host)
- Debugging tools (no strace, tcpdump, etc.)
- Compilers, development tools
- Most standard Linux utilities

### 5. **API-Based Configuration** ⚙️
```toml
# Amazon Linux / Ubuntu - Direct file editing
sudo vi /etc/kubernetes/kubelet-config.json

# Bottlerocket - API-based
apiclient set settings.kubernetes.max-pods=110
```

**Impact:** Different configuration management approach.

---

## Migration Checklist

### Phase 1: Assessment (Before Migration)

#### ✅ Workload Analysis
- [ ] **Review all DaemonSets** - Do they need host access?
- [ ] **Check privileged containers** - What host features do they use?
- [ ] **Audit hostPath volumes** - Are they accessing system paths?
- [ ] **Identify sidecar patterns** - Do any containers modify the host?
- [ ] **List monitoring/logging agents** - Are they host-dependent?

#### ✅ Custom Scripts/Bootstrap
- [ ] Do you use EC2 user-data scripts?
- [ ] Do you install packages at node startup?
- [ ] Do you modify system files in bootstrap?
- [ ] Do you use configuration management (Ansible, Chef, Puppet)?

#### ✅ Security Tools
- [ ] Antivirus/security agents running on host?
- [ ] Host-based intrusion detection?
- [ ] File integrity monitoring?
- [ ] Custom security controls?

#### ✅ Monitoring & Logging
- [ ] Node exporter or similar running on host?
- [ ] Log forwarding agents (Fluentd, Logstash)?
- [ ] APM agents on the host?
- [ ] Custom metrics collection?

#### ✅ Networking
- [ ] Custom network configurations?
- [ ] Special kernel parameters (sysctl)?
- [ ] Custom iptables rules?
- [ ] VPN or tunneling software?

---

## Common Migration Scenarios

### Scenario 1: DaemonSets That Install Host Packages

**Problem:**
```yaml
# This pattern will FAIL on Bottlerocket
apiVersion: apps/v1
kind: DaemonSet
spec:
  template:
    spec:
      initContainers:
      - name: install-tools
        image: amazonlinux:2
        command: ["/bin/sh", "-c"]
        args:
        - |
          yum install -y iptables conntrack
          cp /usr/sbin/iptables /host/usr/sbin/
        volumeMounts:
        - name: host-usr
          mountPath: /host/usr
      volumes:
      - name: host-usr
        hostPath:
          path: /usr
```

**Solution:** Use container-based tools instead
```yaml
# Run tools from containers, not host
apiVersion: apps/v1
kind: DaemonSet
spec:
  template:
    spec:
      containers:
      - name: network-tools
        image: nicolaka/netshoot  # Contains all networking tools
        command: ["/bin/sh", "-c", "sleep infinity"]
        securityContext:
          privileged: true
        volumeMounts:
        - name: host-network
          mountPath: /host/proc/net
          readOnly: true
      volumes:
      - name: host-network
        hostPath:
          path: /proc/net
```

### Scenario 2: Log Forwarding Agents

**Problem:** Fluentd/Fluent Bit trying to install plugins at runtime

**Solution:** Use pre-built container images
```yaml
# BAD - Tries to install gems at runtime
image: fluent/fluentd:latest
command: ["gem", "install", "fluent-plugin-cloudwatch"]

# GOOD - Use image with plugins pre-installed
image: fluent/fluentd-kubernetes-daemonset:v1-debian-cloudwatch
# Or build custom image with all plugins
```

### Scenario 3: Monitoring Agents (Node Exporter, etc.)

**Problem:** Node exporter needs access to host metrics

**Solution:** Run as privileged DaemonSet with proper mounts
```yaml
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: node-exporter
spec:
  template:
    spec:
      hostNetwork: true
      hostPID: true
      containers:
      - name: node-exporter
        image: prom/node-exporter:latest
        args:
        - --path.procfs=/host/proc
        - --path.sysfs=/host/sys
        - --path.rootfs=/host/root
        - --collector.filesystem.mount-points-exclude=^/(dev|proc|sys|var/lib/docker/.+|var/lib/kubelet/.+)($|/)
        volumeMounts:
        - name: proc
          mountPath: /host/proc
          readOnly: true
        - name: sys
          mountPath: /host/sys
          readOnly: true
        - name: root
          mountPath: /host/root
          mountPropagation: HostToContainer
          readOnly: true
      volumes:
      - name: proc
        hostPath:
          path: /proc
      - name: sys
        hostPath:
          path: /sys
      - name: root
        hostPath:
          path: /
```

### Scenario 4: Custom Kernel Parameters

**Problem:** Need to set sysctl parameters

**Amazon Linux/Ubuntu:**
```bash
echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf
sysctl -p
```

**Bottlerocket Solution:** Use Bottlerocket API
```toml
# In user-data or via apiclient
[settings.kernel.sysctl]
"net.ipv4.ip_forward" = "1"
"net.ipv4.conf.all.forwarding" = "1"
```

Or via Kubernetes pod security context:
```yaml
apiVersion: v1
kind: Pod
spec:
  securityContext:
    sysctls:
    - name: net.ipv4.ip_forward
      value: "1"
```

### Scenario 5: SSH-Based Debugging

**Problem:** Team used to SSH-ing into nodes

**Amazon Linux/Ubuntu:**
```bash
ssh ec2-user@node-ip
```

**Bottlerocket Solution:**
```bash
# Option 1: AWS Systems Manager
aws ssm start-session --target <instance-id>

# Option 2: Admin container (deployed via Kubernetes)
kubectl apply -f examples/admin-container.yaml
kubectl exec -it bottlerocket-admin-shell -n kube-system -- bash

# Option 3: Enable control container (for break-glass scenarios)
# Set via user-data:
[settings.host-containers.admin]
enabled = true
superpowered = true
```

---

## Migration Strategy

### Recommended Approach: Blue/Green Deployment

```
┌─────────────────────────────────────────────┐
│  Existing Cluster (Amazon Linux/Ubuntu)     │
│  ┌─────────┐  ┌─────────┐  ┌─────────┐    │
│  │  Node1  │  │  Node2  │  │  Node3  │    │
│  └─────────┘  └─────────┘  └─────────┘    │
└─────────────────────────────────────────────┘
                    ↓
                    ↓ Add new node group
                    ↓
┌─────────────────────────────────────────────┐
│  Mixed Cluster                              │
│  ┌─────────┐  ┌─────────┐  ┌─────────┐    │
│  │  AL2-1  │  │  AL2-2  │  │  AL2-3  │    │
│  └─────────┘  └─────────┘  └─────────┘    │
│                                             │
│  ┌──────────────┐  ┌──────────────┐       │
│  │ Bottlerocket1│  │ Bottlerocket2│       │
│  └──────────────┘  └──────────────┘       │
└─────────────────────────────────────────────┘
                    ↓
                    ↓ Cordon & drain old nodes
                    ↓
┌─────────────────────────────────────────────┐
│  Bottlerocket Cluster                       │
│  ┌──────────────┐  ┌──────────────┐       │
│  │ Bottlerocket1│  │ Bottlerocket2│       │
│  └──────────────┘  └──────────────┘       │
│  ┌──────────────┐  ┌──────────────┐       │
│  │ Bottlerocket3│  │ Bottlerocket4│       │
│  └──────────────┘  └──────────────┘       │
└─────────────────────────────────────────────┘
```

### Step-by-Step Migration

#### Step 1: Test in Non-Production
```bash
# Create test node group with Bottlerocket
eksctl create nodegroup \
  --cluster=my-cluster \
  --name=bottlerocket-test \
  --node-ami-family=Bottlerocket \
  --nodes=1 \
  --nodes-min=1 \
  --nodes-max=2
```

#### Step 2: Add Node Taints/Labels
```bash
# Taint Bottlerocket nodes to prevent scheduling
kubectl taint nodes -l os=bottlerocket test=true:NoSchedule

# Or use labels to selectively schedule
kubectl label nodes -l kubernetes.io/os=linux node-type=bottlerocket
```

#### Step 3: Test Critical Workloads
```yaml
# Deploy test workload to Bottlerocket nodes
apiVersion: apps/v1
kind: Deployment
metadata:
  name: test-app
spec:
  template:
    spec:
      nodeSelector:
        kubernetes.io/os: linux
        # Use specific label to target Bottlerocket
      tolerations:
      - key: test
        operator: Equal
        value: "true"
        effect: NoSchedule
```

#### Step 4: Validate All Requirements
- [ ] Pods schedule and run correctly
- [ ] DaemonSets deploy successfully
- [ ] Monitoring/logging works
- [ ] Network policies function
- [ ] Storage (PVs/PVCs) mounts correctly
- [ ] SecurityContexts work as expected
- [ ] eBPF-based tools (if any) function

#### Step 5: Gradual Rollout
```bash
# Add production Bottlerocket node group
eksctl create nodegroup \
  --cluster=my-cluster \
  --name=bottlerocket-prod \
  --node-ami-family=Bottlerocket \
  --nodes=2

# Cordon old nodes (prevent new pods)
kubectl cordon -l node-type=amazon-linux

# Drain old nodes (move pods to new nodes)
kubectl drain <node-name> \
  --ignore-daemonsets \
  --delete-emptydir-data \
  --force \
  --grace-period=300

# Monitor pod migrations
kubectl get pods --all-namespaces -o wide --watch

# Delete old node group
eksctl delete nodegroup \
  --cluster=my-cluster \
  --name=amazon-linux-ng
```

---

## Testing Checklist

### Before Migration
- [ ] Inventory all DaemonSets and their requirements
- [ ] Document all custom node configurations
- [ ] List all hostPath volume uses
- [ ] Identify privileged containers
- [ ] Review security policies and tools
- [ ] Document monitoring/logging setup

### During Testing
- [ ] Deploy test node group with Bottlerocket
- [ ] Test pod scheduling
- [ ] Verify DaemonSets deploy correctly
- [ ] Check log forwarding
- [ ] Validate metrics collection
- [ ] Test ingress/egress networking
- [ ] Verify storage functionality
- [ ] Test eBPF-based tools (Cilium, Falco, etc.)
- [ ] Validate security tools
- [ ] Check cluster autoscaling

### After Migration
- [ ] Monitor node health
- [ ] Check pod restart rates
- [ ] Verify all integrations work
- [ ] Test rollback procedures
- [ ] Update runbooks/documentation
- [ ] Train team on new debugging methods

---

## Common Gotchas

### 1. **Container Image Pulls**
Bottlerocket uses containerd, not Docker. Ensure images work with containerd.

### 2. **No Shell in Containers**
Some minimal containers (like distroless) have no shell. Plan debugging accordingly.

### 3. **Different Paths**
- Logs: `/var/log/pods/` (same)
- Container runtime socket: `/run/containerd/containerd.sock` (not `/var/run/docker.sock`)

### 4. **Update Mechanism**
- Amazon Linux: `yum update`
- Bottlerocket: Image-based updates via `apiclient` or automatic updates

### 5. **Troubleshooting Access**
Must use SSM or admin container instead of SSH.

---

## Rollback Plan

If migration fails:

```bash
# 1. Stop draining old nodes
kubectl uncordon <old-node-name>

# 2. Cordon Bottlerocket nodes
kubectl cordon -l os=bottlerocket

# 3. Drain Bottlerocket nodes
kubectl drain <bottlerocket-node> --ignore-daemonsets

# 4. Scale up old node group
eksctl scale nodegroup \
  --cluster=my-cluster \
  --name=old-node-group \
  --nodes=4

# 5. Delete Bottlerocket node group
eksctl delete nodegroup \
  --cluster=my-cluster \
  --name=bottlerocket-ng
```

---

## Tools That Need Attention

### Will Likely Work ✅
- CNI plugins (Calico, Cilium, Weave)
- Ingress controllers (nginx, ALB)
- Service meshes (Istio, Linkerd)
- Standard Kubernetes workloads
- Container-based monitoring

### May Need Modification ⚠️
- Custom DaemonSets with host access
- Logging agents installing plugins
- Security agents modifying host
- Custom bootstrap scripts
- Configuration management tools

### Won't Work ❌
- Host-based package installations
- Direct file system modifications
- SSH-based automation
- Agents requiring specific OS features
- Tools expecting mutable filesystem

---

## Best Practices

1. **Test exhaustively** in non-prod first
2. **Migrate incrementally** with mixed node groups
3. **Monitor closely** during migration
4. **Keep old nodes** available for quick rollback
5. **Update documentation** for new access patterns
6. **Train team** on Bottlerocket-specific debugging
7. **Use node labels** to control pod placement
8. **Automate everything** - no manual node changes

---

## Need Help?

If you have specific workloads or requirements, I can help you:
1. Analyze your existing cluster configuration
2. Identify potential issues
3. Create migration-specific Kubernetes manifests
4. Build testing procedures
5. Develop rollback plans

Just share your current setup and I'll provide specific guidance!
