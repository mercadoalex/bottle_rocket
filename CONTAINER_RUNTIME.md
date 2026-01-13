# Container Runtime: Bottlerocket vs Traditional Linux

## TL;DR: Bottlerocket Uses Containerd ONLY

**You cannot use Docker with Bottlerocket.** It only supports containerd.

## Container Runtime Comparison

### Traditional Amazon Linux / Ubuntu Nodes

```
┌─────────────────────────────────────────┐
│         Amazon Linux 2 / Ubuntu         │
├─────────────────────────────────────────┤
│                                         │
│  Option 1: Docker (Deprecated in K8s)  │
│  ┌──────────────────────────────────┐  │
│  │         Docker Engine            │  │
│  │  ┌────────────────────────────┐  │  │
│  │  │       containerd           │  │  │
│  │  │  ┌──────────────────────┐  │  │  │
│  │  │  │       runc           │  │  │  │
│  │  │  └──────────────────────┘  │  │  │
│  │  └────────────────────────────┘  │  │
│  └──────────────────────────────────┘  │
│              ↑                          │
│         Kubernetes                      │
│         (via dockershim)                │
│                                         │
│  Option 2: containerd (Modern)         │
│  ┌──────────────────────────────────┐  │
│  │         containerd               │  │
│  │  ┌──────────────────────────┐   │  │
│  │  │         runc             │   │  │
│  │  └──────────────────────────┘   │  │
│  └──────────────────────────────────┘  │
│              ↑                          │
│         Kubernetes (CRI)                │
│                                         │
└─────────────────────────────────────────┘
```

### Bottlerocket Nodes

```
┌─────────────────────────────────────────┐
│           Bottlerocket OS               │
├─────────────────────────────────────────┤
│                                         │
│  ONLY Option: containerd               │
│  ┌──────────────────────────────────┐  │
│  │         containerd               │  │
│  │  ┌──────────────────────────┐   │  │
│  │  │         runc             │   │  │
│  │  └──────────────────────────┘   │  │
│  └──────────────────────────────────┘  │
│              ↑                          │
│         Kubernetes (CRI)                │
│                                         │
│  🚫 Docker is NOT available            │
│  🚫 Cannot install Docker               │
│  🚫 No docker command                   │
│                                         │
└─────────────────────────────────────────┘
```

## Why containerd Only?

### 1. **Kubernetes Removed Docker Support**
- Kubernetes v1.20+ deprecated dockershim
- Kubernetes v1.24+ removed dockershim entirely
- containerd is the modern standard

### 2. **Minimalism**
- Bottlerocket strips away unnecessary components
- containerd is lighter than Docker Engine
- Smaller attack surface, fewer dependencies

### 3. **CRI Native**
- containerd implements CRI (Container Runtime Interface) directly
- Docker required dockershim (translation layer) - removed in K8s 1.24
- Better performance without extra layers

### 4. **No Need for Docker**
- You don't need `docker` CLI for Kubernetes
- Kubernetes manages containers, not you directly
- containerd does everything Kubernetes needs

## What This Means for You

### ✅ Things That Work the Same

```bash
# Your container images work identically
# containerd uses OCI (Open Container Initiative) format
# Same as Docker images - fully compatible

# On traditional nodes:
docker pull nginx:alpine
docker run nginx:alpine

# On Bottlerocket (via Kubernetes):
kubectl run nginx --image=nginx:alpine
# containerd pulls and runs the same image
```

### ✅ Image Registries Work the Same

```yaml
# All these work with containerd
apiVersion: v1
kind: Pod
spec:
  containers:
  # Docker Hub (default)
  - image: nginx:alpine
  
  # Amazon ECR
  - image: 123456789.dkr.ecr.us-west-2.amazonaws.com/my-app:v1
  
  # Google GCR
  - image: gcr.io/my-project/my-app:v1
  
  # GitHub Container Registry
  - image: ghcr.io/my-org/my-app:v1
  
  # Private registry
  - image: my-registry.com/my-app:v1
```

### ❌ Things You Cannot Do

```bash
# On Amazon Linux / Ubuntu - These work:
ssh ec2-user@node-ip
docker ps                    # List containers
docker logs <container-id>   # View logs
docker exec -it <id> bash    # Enter container
docker build -t app .        # Build images
docker images               # List images

# On Bottlerocket - These DON'T work:
ssh admin@node-ip           # ❌ No SSH by default
docker ps                   # ❌ No docker command
docker logs                 # ❌ No docker command
docker exec                 # ❌ No docker command
docker build                # ❌ No docker command
docker images              # ❌ No docker command
```

### ✅ Alternatives for Debugging

```bash
# Instead of: docker ps
kubectl get pods --all-namespaces -o wide

# Instead of: docker logs <container>
kubectl logs <pod-name> -c <container-name>

# Instead of: docker exec -it <container> bash
kubectl exec -it <pod-name> -- bash

# Instead of: docker images
# From admin container on Bottlerocket:
kubectl apply -f examples/admin-container.yaml
kubectl exec -it bottlerocket-admin-shell -n kube-system -- bash
# Then inside:
ctr -n k8s.io images list    # containerd's CLI
```

## containerd CLI: ctr and crictl

### Using ctr (containerd's CLI)

```bash
# Access admin container first
kubectl exec -it bottlerocket-admin-shell -n kube-system -- bash

# List containers (like docker ps)
ctr -n k8s.io containers list

# List images (like docker images)
ctr -n k8s.io images list

# Pull an image (like docker pull)
ctr -n k8s.io images pull docker.io/library/nginx:alpine

# Remove an image (like docker rmi)
ctr -n k8s.io images rm docker.io/library/nginx:alpine

# Note: -n k8s.io is the namespace (containerd namespaces, not K8s namespaces)
```

### Using crictl (CRI CLI)

```bash
# crictl is specifically for Kubernetes CRI
# More user-friendly than ctr for debugging

# List pods (not containers)
crictl pods

# List containers
crictl ps

# View container logs
crictl logs <container-id>

# Execute command in container
crictl exec -it <container-id> sh

# Inspect container
crictl inspect <container-id>

# Pull image
crictl pull nginx:alpine
```

## Image Building

### ❌ Cannot Build on Bottlerocket Nodes

```bash
# These don't work on Bottlerocket:
docker build -t my-app .
docker buildx build ...
```

### ✅ Build Images Elsewhere

```bash
# Option 1: Build on your laptop
docker build -t my-registry.com/my-app:v1 .
docker push my-registry.com/my-app:v1

# Option 2: Use CI/CD (GitHub Actions, GitLab CI, etc.)
# GitHub Actions example:
- name: Build and push
  uses: docker/build-push-action@v5
  with:
    push: true
    tags: my-registry.com/my-app:v1

# Option 3: Use AWS CodeBuild
# Builds in AWS, pushes to ECR

# Option 4: Use cloud-native tools
# - buildah (doesn't require Docker)
# - kaniko (runs in Kubernetes)
# - BuildKit (modern builder)

# Then deploy to Bottlerocket cluster:
kubectl apply -f deployment.yaml
```

## Docker Compose Equivalent?

### ❌ Docker Compose Doesn't Work

```yaml
# docker-compose.yml won't work on Bottlerocket
version: '3'
services:
  web:
    image: nginx
    ports:
      - "80:80"
```

### ✅ Use Kubernetes Manifests Instead

```yaml
# Kubernetes equivalent
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 1
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
      - name: nginx
        image: nginx
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: web
spec:
  selector:
    app: web
  ports:
  - port: 80
    targetPort: 80
```

## Migration Checklist

### If You're Using Docker on Traditional Nodes:

- [ ] **Review any scripts using `docker` commands**
  - Replace with `kubectl` commands
  - Or use admin container + `crictl`/`ctr`

- [ ] **Check for direct Docker API access**
  - Some monitoring tools use Docker API
  - Ensure they support containerd/CRI

- [ ] **Update CI/CD pipelines**
  - Build images before deploying
  - Can't build on Bottlerocket nodes

- [ ] **Test Docker socket mounts**
  ```yaml
  # This pattern won't work:
  volumeMounts:
  - name: docker-sock
    mountPath: /var/run/docker.sock
  
  # Use containerd socket instead:
  volumeMounts:
  - name: containerd-sock
    mountPath: /run/containerd/containerd.sock
  ```

- [ ] **Review monitoring/logging agents**
  - Ensure they support containerd
  - Most modern tools do (Prometheus, Datadog, etc.)

## Common Questions

### Q: Will my Docker images work?
**A: Yes!** Docker images and containerd images use the same OCI format. 100% compatible.

### Q: Can I use Docker BuildKit?
**A: Not on Bottlerocket nodes.** Build images elsewhere and push to registry.

### Q: What about Docker registry?
**A: Works perfectly.** containerd pulls from Docker Hub and any OCI-compatible registry.

### Q: Can I install Docker on Bottlerocket?
**A: No.** The filesystem is immutable and Docker isn't included. Design decision.

### Q: Is containerd slower than Docker?
**A: No, it's faster!** Less overhead without dockershim and Docker Engine layers.

### Q: Do I need to learn new commands?
**A: Mostly no.** Use `kubectl` for 99% of tasks. For low-level debugging, learn `crictl` (very similar to docker).

## Command Translation Table

| Docker Command | Bottlerocket Alternative | Where to Run |
|----------------|-------------------------|--------------|
| `docker ps` | `crictl ps` | Admin container |
| `docker ps` | `kubectl get pods` | Anywhere |
| `docker logs <container>` | `crictl logs <id>` | Admin container |
| `docker logs <container>` | `kubectl logs <pod>` | Anywhere |
| `docker exec -it <id> bash` | `crictl exec -it <id> bash` | Admin container |
| `docker exec -it <id> bash` | `kubectl exec -it <pod> -- bash` | Anywhere |
| `docker images` | `crictl images` | Admin container |
| `docker images` | `ctr -n k8s.io images list` | Admin container |
| `docker build` | ❌ Not available | Build elsewhere |
| `docker pull` | `crictl pull` | Admin container |
| `docker inspect` | `crictl inspect` | Admin container |

## Real-World Example

### Before (Amazon Linux with Docker):

```bash
# SSH to node
ssh ec2-user@node-ip

# Debug container issue
docker ps | grep my-app
docker logs <container-id>
docker exec -it <container-id> cat /app/config.json

# Check images
docker images | grep my-app
```

### After (Bottlerocket with containerd):

```bash
# Use kubectl (preferred method)
kubectl get pods -n production | grep my-app
kubectl logs my-app-pod -c my-app-container
kubectl exec -it my-app-pod -- cat /app/config.json

# Or use SSM + admin container (break-glass)
aws ssm start-session --target i-1234567890abcdef0
# Inside admin container:
crictl ps | grep my-app
crictl logs <container-id>
ctr -n k8s.io images list | grep my-app
```

## Summary

| Feature | Docker | containerd |
|---------|--------|-----------|
| **Available on Bottlerocket** | ❌ No | ✅ Yes |
| **Kubernetes Support** | ❌ Removed v1.24+ | ✅ Native CRI |
| **OCI Image Compatibility** | ✅ Yes | ✅ Yes |
| **CLI Available** | ❌ No | ✅ ctr, crictl |
| **Build Images** | ❌ No | ❌ No (build elsewhere) |
| **Performance** | Slower | ⚡ Faster |
| **Footprint** | Larger | 📦 Smaller |

**Bottom Line:** containerd is the standard for Kubernetes. Bottlerocket embraces this fully by only supporting containerd. Your containers will work exactly the same - you just interact with them through Kubernetes APIs instead of Docker CLI.

## Further Reading

- [containerd.io Documentation](https://containerd.io/)
- [CRI-O vs containerd](https://kubernetes.io/docs/setup/production-environment/container-runtimes/)
- [Kubernetes dockershim removal](https://kubernetes.io/blog/2020/12/02/dockershim-faq/)
