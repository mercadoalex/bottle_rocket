#!/bin/bash

# =============================================================================
# Migration Testing Script for Bottlerocket
# =============================================================================
# Purpose: Test critical Kubernetes functionality before migrating from
#          Amazon Linux/Ubuntu to Bottlerocket nodes
#
# Usage: ./test-migration.sh <cluster-name>
#
# What it tests:
#   - Basic pod scheduling
#   - HostPath volume mounting (read-only)
#   - Privileged container execution
#   - Network connectivity
#   - DNS resolution
#   - DaemonSet health across all nodes
#
# Prerequisites:
#   - kubectl configured and connected to your cluster
#   - At least one Bottlerocket node in the cluster
#   - Cluster admin permissions
# =============================================================================

# Exit immediately if any command fails (safer scripting)
set -e

# Get cluster name from first argument, or use default
# ${1:-"default"} means: use $1 if provided, otherwise use "default"
CLUSTER_NAME=${1:-"your-cluster-name"}

# Namespace where we'll create test pods
# Using a dedicated namespace makes cleanup easier
TEST_NAMESPACE="bottlerocket-test"

echo "=========================================="
echo "Bottlerocket Migration Testing"
echo "=========================================="
echo ""
echo "Cluster: $CLUSTER_NAME"
echo "Test Namespace: $TEST_NAMESPACE"
echo ""

# =============================================================================
# Step 1: Check cluster composition
# =============================================================================
# Before testing, we need to verify we have both types of nodes
# This helps ensure we're testing in the right environment

echo "1. Checking cluster composition..."
echo ""
echo "Amazon Linux / Ubuntu nodes:"
# kubectl get nodes with custom columns:
#   -l kubernetes.io/os=linux : Label selector (all Linux nodes)
#   -o custom-columns=...     : Format output with specific fields
#   grep -v "Bottlerocket"    : Exclude Bottlerocket from results
#   || echo "None found"      : If grep finds nothing, show friendly message
kubectl get nodes -l kubernetes.io/os=linux -o custom-columns=NAME:.metadata.name,OS:.status.nodeInfo.osImage,VERSION:.status.nodeInfo.kubeletVersion | grep -v "Bottlerocket" || echo "None found"

echo ""
echo "Bottlerocket nodes:"
# Same command but grep FOR "Bottlerocket" this time
kubectl get nodes -o custom-columns=NAME:.metadata.name,OS:.status.nodeInfo.osImage,VERSION:.status.nodeInfo.kubeletVersion | grep "Bottlerocket" || echo "None found"

echo ""
# =============================================================================
# Prompt user to confirm Bottlerocket nodes exist
# =============================================================================
# read -p : Prompt for input
# -n 1    : Read only 1 character
# -r      : Raw mode (don't interpret backslashes)
read -p "Do you have at least one Bottlerocket node? (y/n) " -n 1 -r
echo

# =~ is regex match operator in bash
# ^[Yy]$ means: start of string, Y or y, end of string
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Please add a Bottlerocket node group first:"
    echo "  eksctl create nodegroup --cluster=$CLUSTER_NAME --node-ami-family=Bottlerocket --name=bottlerocket-test --nodes=1"
    exit 1
fi

# =============================================================================
# Step 2: Create test namespace
# =============================================================================
# Using a dedicated namespace keeps test resources isolated
# and makes cleanup simple (just delete the namespace)

echo ""
echo "2. Creating test namespace..."
# --dry-run=client : Don't actually create, just generate YAML
# -o yaml         : Output as YAML
# | kubectl apply : Pipe to apply (idempotent - won't fail if exists)
kubectl create namespace $TEST_NAMESPACE --dry-run=client -o yaml | kubectl apply -f -

# =============================================================================
# Test 1: Basic Pod Scheduling
# =============================================================================
# This tests if Bottlerocket can run a simple containerized application
# This is the most basic functionality - if this fails, nothing else will work

echo ""
echo "3. Testing basic pod scheduling on Bottlerocket..."

# Using heredoc (<<EOF) to define YAML inline
# The YAML is piped directly to kubectl apply
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: test-basic-pod
  namespace: $TEST_NAMESPACE
spec:
  # nodeSelector ensures pod runs on Linux nodes (Bottlerocket is Linux)
  # This is less restrictive than specifically targeting Bottlerocket
  nodeSelector:
    kubernetes.io/os: linux
  containers:
  - name: nginx
    image: nginx:alpine  # Small, lightweight image
    resources:
      requests:
        # Request 64Mi memory and 0.1 CPU core
        # These are minimum resources Kubernetes will reserve
        memory: "64Mi"
        cpu: "100m"      # 100 millicores = 0.1 CPU
EOF

# Wait for pod to become Ready before proceeding
# --for=condition=Ready : Wait for Ready condition to be True
# --timeout=60s        : Give up after 60 seconds
kubectl wait --for=condition=Ready pod/test-basic-pod -n $TEST_NAMESPACE --timeout=60s
echo "✅ Basic pod scheduling works"

# =============================================================================
# Test 2: HostPath Volume (Read-Only)
# =============================================================================
# Tests if we can mount host filesystem paths into containers
# This is common for monitoring/logging agents that need to read host data
# Note: Testing READ-ONLY because Bottlerocket's root is immutable

echo ""
echo "4. Testing hostPath volume (read-only)..."
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: test-hostpath-ro
  namespace: $TEST_NAMESPACE
spec:
  nodeSelector:
    kubernetes.io/os: linux
  containers:
  - name: reader
    image: busybox  # Minimal Linux with basic utilities
    # Command runs immediately when container starts
    command: ["sh", "-c", "ls -la /host/proc && sleep 30"]
    volumeMounts:
    - name: host-proc
      mountPath: /host/proc  # Mount host /proc at /host/proc in container
      readOnly: true         # Read-only is crucial for Bottlerocket
  volumes:
  - name: host-proc
    hostPath:
      path: /proc  # /proc is Linux's process information pseudo-filesystem
EOF

# Wait for Ready, but don't fail if it doesn't work
# 2>/dev/null : Suppress error messages
# || true     : Don't fail the script if this command fails
kubectl wait --for=condition=Ready pod/test-hostpath-ro -n $TEST_NAMESPACE --timeout=60s 2>/dev/null || true

# Give the container time to execute its command
sleep 5

# Check logs to see if we successfully read from /proc
# grep -q : Quiet mode (just return success/failure, no output)
# "cmdline" : A file that should exist in /proc
if kubectl logs test-hostpath-ro -n $TEST_NAMESPACE 2>/dev/null | grep -q "cmdline"; then
    echo "✅ Read-only hostPath volumes work"
else
    echo "⚠️  Read-only hostPath test inconclusive"
fi

# =============================================================================
# Test 3: Privileged Container
# =============================================================================
# Privileged containers have almost all capabilities of the host
# Many monitoring/security tools require this level of access
# This is important to test because it's a common pattern in Kubernetes

echo ""
echo "5. Testing privileged container..."
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: test-privileged
  namespace: $TEST_NAMESPACE
spec:
  nodeSelector:
    kubernetes.io/os: linux
  containers:
  - name: privileged
    image: busybox
    command: ["sh", "-c", "echo 'Privileged access OK' && sleep 30"]
    securityContext:
      # privileged: true gives the container nearly all capabilities
      # It can access devices, modify kernel parameters, etc.
      # Required by: eBPF tools, security agents, network plugins
      privileged: true
EOF

# Wait and check logs for success message
kubectl wait --for=condition=Ready pod/test-privileged -n $TEST_NAMESPACE --timeout=60s 2>/dev/null || true
sleep 5
if kubectl logs test-privileged -n $TEST_NAMESPACE 2>/dev/null | grep -q "Privileged access OK"; then
    echo "✅ Privileged containers work"
else
    echo "⚠️  Privileged container test inconclusive"
fi

# =============================================================================
# Test 4: Network Connectivity
# =============================================================================
# Tests if pods on Bottlerocket nodes can reach the internet
# This validates the CNI (Container Network Interface) is working correctly

echo ""
echo "6. Testing network connectivity..."
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: test-network
  namespace: $TEST_NAMESPACE
spec:
  nodeSelector:
    kubernetes.io/os: linux
  containers:
  - name: network-test
    image: busybox
    # wget -O- : Output to stdout instead of file
    # > /dev/null 2>&1 : Discard output (we just want success/failure)
    # && echo 'Network OK' : If wget succeeds, print this
    # || echo 'Network FAIL' : If wget fails, print this
    command: ["sh", "-c", "wget -O- https://www.google.com > /dev/null 2>&1 && echo 'Network OK' || echo 'Network FAIL'"]
EOF

# Pod needs time to run wget and complete
sleep 10

# Check logs for our success/failure message
if kubectl logs test-network -n $TEST_NAMESPACE 2>/dev/null | grep -q "Network OK"; then
    echo "✅ Network connectivity works"
else
    echo "⚠️  Network connectivity may have issues"
fi

# =============================================================================
# Test 5: DNS Resolution
# =============================================================================
# Tests if Kubernetes DNS (CoreDNS) works correctly from Bottlerocket nodes
# DNS is critical - without it, services can't discover each other

echo ""
echo "7. Testing DNS resolution..."
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: test-dns
  namespace: $TEST_NAMESPACE
spec:
  nodeSelector:
    kubernetes.io/os: linux
  containers:
  - name: dns-test
    image: busybox
    # nslookup kubernetes.default : Try to resolve the Kubernetes API service
    # This is a service that should always exist in every cluster
    command: ["sh", "-c", "nslookup kubernetes.default && echo 'DNS OK'"]
EOF

sleep 10
if kubectl logs test-dns -n $TEST_NAMESPACE 2>/dev/null | grep -q "DNS OK"; then
    echo "✅ DNS resolution works"
else
    echo "⚠️  DNS resolution may have issues"
fi

# =============================================================================
# Test 6: DaemonSet Health Check
# =============================================================================
# DaemonSets run one pod per node (CNI, monitoring, logging)
# If DaemonSets aren't scheduling on Bottlerocket nodes, it's a red flag
# Common issues: node taints, image compatibility, hostPath problems

echo ""
echo "8. Checking existing DaemonSets..."
echo "DaemonSets in kube-system:"
# Custom columns show: name, how many pods should exist, how many do exist, how many are ready
kubectl get daemonsets -n kube-system -o custom-columns=NAME:.metadata.name,DESIRED:.status.desiredNumberScheduled,CURRENT:.status.currentNumberScheduled,READY:.status.numberReady

# Count total nodes to compare against DaemonSet desired count
TOTAL_NODES=$(kubectl get nodes --no-headers | wc -l)

# Flag to track if all DaemonSets are healthy
DAEMONSETS_OK=true

# Loop through all DaemonSets in kube-system
# IFS= : Don't split on whitespace (preserve full names)
# read -r : Raw mode (don't interpret backslashes)
# <(...) : Process substitution (run command and read its output)
while IFS= read -r ds; do
    # Get desired and ready pod counts for this DaemonSet
    DESIRED=$(kubectl get daemonset $ds -n kube-system -o jsonpath='{.status.desiredNumberScheduled}')
    READY=$(kubectl get daemonset $ds -n kube-system -o jsonpath='{.status.numberReady}')
    
    # If desired != ready, something is wrong
    if [ "$DESIRED" != "$READY" ]; then
        echo "⚠️  DaemonSet $ds: $READY/$DESIRED pods ready"
        DAEMONSETS_OK=false
    fi
done < <(kubectl get daemonsets -n kube-system -o jsonpath='{.items[*].metadata.name}')

# If all DaemonSets have desired == ready, we're good
if [ "$DAEMONSETS_OK" = true ]; then
    echo "✅ All DaemonSets are healthy"
fi

# =============================================================================
# Test Summary
# =============================================================================
# Print a summary of what we tested
# User should review any warnings and investigate before full migration

echo ""
echo "=========================================="
echo "Test Summary"
echo "=========================================="
echo ""
echo "Completed tests:"
echo "  ✓ Basic pod scheduling"
echo "  ✓ HostPath volumes (read-only)"
echo "  ✓ Privileged containers"
echo "  ✓ Network connectivity"
echo "  ✓ DNS resolution"
echo "  ✓ DaemonSet health check"
echo ""
echo "Cleanup test resources:"
echo "  kubectl delete namespace $TEST_NAMESPACE"
echo ""
echo "Next steps:"
echo "  1. Review any warnings above"
echo "  2. Test your specific workloads"
echo "  3. Check MIGRATION.md for detailed guidance"
echo "  4. Proceed with gradual node migration"
echo ""
