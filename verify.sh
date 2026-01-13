#!/bin/bash

set -e

echo "=========================================="
echo "Bottlerocket Cluster Verification"
echo "=========================================="
echo ""

# Check if cluster exists
echo "1. Checking cluster status..."
kubectl cluster-info || { echo "❌ Cannot connect to cluster"; exit 1; }
echo "✅ Cluster is accessible"
echo ""

# Check nodes
echo "2. Checking nodes..."
NODE_COUNT=$(kubectl get nodes --no-headers | wc -l)
echo "   Found $NODE_COUNT nodes"
kubectl get nodes -o wide
echo ""

# Verify Bottlerocket OS
echo "3. Verifying Bottlerocket OS..."
echo "   OS Images:"
kubectl get nodes -o jsonpath='{range .items[*]}{"   - "}{.metadata.name}{": "}{.status.nodeInfo.osImage}{"\n"}{end}'

BOTTLEROCKET_COUNT=$(kubectl get nodes -o jsonpath='{.items[*].status.nodeInfo.osImage}' | grep -c "Bottlerocket" || echo "0")
if [ "$BOTTLEROCKET_COUNT" -gt 0 ]; then
    echo "✅ Found $BOTTLEROCKET_COUNT Bottlerocket node(s)"
else
    echo "⚠️  No Bottlerocket nodes found"
fi
echo ""

# Check system pods
echo "4. Checking system pods..."
kubectl get pods -n kube-system -o wide
echo ""

# Check node labels
echo "5. Checking Bottlerocket-specific labels..."
kubectl get nodes --show-labels | grep -E "(bottlerocket|eks.amazonaws.com/nodegroup)" || echo "   No specific labels found"
echo ""

# Check for eBPF support
echo "6. Checking eBPF kernel support..."
echo "   Checking if /sys/kernel/debug is available on nodes..."
NODE_NAME=$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}')
echo "   Testing on node: $NODE_NAME"

# Create a temporary pod to check eBPF support
cat <<EOF | kubectl apply -f - >/dev/null 2>&1
apiVersion: v1
kind: Pod
metadata:
  name: ebpf-check
  namespace: default
spec:
  hostNetwork: true
  hostPID: true
  nodeName: $NODE_NAME
  containers:
  - name: checker
    image: alpine:latest
    command: ["/bin/sh", "-c", "sleep 30"]
    securityContext:
      privileged: true
    volumeMounts:
    - name: debugfs
      mountPath: /sys/kernel/debug
  volumes:
  - name: debugfs
    hostPath:
      path: /sys/kernel/debug
  restartPolicy: Never
EOF

sleep 5
if kubectl exec ebpf-check -- ls /sys/kernel/debug/tracing >/dev/null 2>&1; then
    echo "✅ eBPF support available (debugfs accessible)"
else
    echo "⚠️  Cannot verify eBPF support"
fi
kubectl delete pod ebpf-check >/dev/null 2>&1 || true
echo ""

# Summary
echo "=========================================="
echo "Verification Summary"
echo "=========================================="
echo "Total Nodes: $NODE_COUNT"
echo "Bottlerocket Nodes: $BOTTLEROCKET_COUNT"
echo "Cluster: $(kubectl config current-context)"
echo ""
echo "Next steps:"
echo "  - Deploy demo app: kubectl apply -f examples/nginx-demo.yaml"
echo "  - Access admin container: kubectl apply -f examples/admin-container.yaml"
echo "  - Test eBPF: kubectl apply -f examples/ebpf-demo.yaml"
echo ""
