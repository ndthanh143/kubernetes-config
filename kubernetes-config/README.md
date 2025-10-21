# Kubernetes Configuration Repository

This repository contains Kubernetes manifests and ArgoCD configurations for managing multiple microservices in a GitOps workflow.

## 🏗️ Repository Structure

```
kubernetes-config/
├── 📁 apps/                          # Application configurations
│   ├── nestjs-app/                   # NestJS application
│   │   ├── base/                     # Base Kubernetes manifests
│   │   │   ├── deployment.yaml
│   │   │   ├── service.yaml
│   │   │   ├── configmap.yaml
│   │   │   ├── ingress.yaml
│   │   │   └── kustomization.yaml
│   │   └── overlays/                 # Environment-specific overlays
│   │       ├── dev/                  # Development environment
│   │       │   ├── namespace.yaml
│   │       │   ├── kustomization.yaml
│   │       │   ├── deployment-patch.yaml
│   │       │   ├── configmap-patch.yaml
│   │       │   └── ingress-patch.yaml
│   │       └── stage/                # Staging environment
│   │           ├── namespace.yaml
│   │           ├── kustomization.yaml
│   │           ├── deployment-patch.yaml
│   │           ├── configmap-patch.yaml
│   │           └── ingress-patch.yaml
│   └── user-service/                 # Example second application
│       ├── base/
│       └── overlays/
├── 🔄 argocd/                        # ArgoCD configurations
│   ├── applicationsets/              # ApplicationSet for multi-app management
│   └── projects/                     # ArgoCD Project definitions
├── 🛠️ scripts/                       # Utility scripts
└── 📚 docs/                          # Documentation
```

## 🚀 Features

- **Multi-Application Support**: Manage multiple microservices from a single config repository
- **Environment Management**: Support for dev, stage, and production environments
- **GitOps Workflow**: Automated deployments using ArgoCD ApplicationSets
- **Kustomize Integration**: Environment-specific configuration management
- **Automated Validation**: CI/CD pipeline validates all manifests
- **Scalable Architecture**: Easy to add new applications and environments

## 📋 Prerequisites

- Kubernetes cluster
- ArgoCD installed and configured
- kubectl CLI tool
- kustomize CLI tool

## 🛠️ Adding a New Application

### 1. Create Application Structure

```bash
mkdir -p apps/my-new-app/{base,overlays/{dev,stage}}
```

### 2. Create Base Manifests

Create the following files in `apps/my-new-app/base/`:

**deployment.yaml**:
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: my-new-app
  labels:
    app: my-new-app
spec:
  replicas: 2
  selector:
    matchLabels:
      app: my-new-app
  template:
    metadata:
      labels:
        app: my-new-app
    spec:
      containers:
      - name: my-new-app
        image: ghcr.io/YOUR_USERNAME/my-new-app:latest
        ports:
        - containerPort: 3000
          name: http
        # Add your container configuration
```

**service.yaml**:
```yaml
apiVersion: v1
kind: Service
metadata:
  name: my-new-app-service
  labels:
    app: my-new-app
spec:
  type: ClusterIP
  ports:
  - port: 80
    targetPort: 3000
    protocol: TCP
    name: http
  selector:
    app: my-new-app
```

**configmap.yaml**:
```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: my-new-app-config
  labels:
    app: my-new-app
data:
  # Add your configuration
```

**kustomization.yaml**:
```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

metadata:
  name: my-new-app-base

resources:
- deployment.yaml
- service.yaml
- configmap.yaml

commonLabels:
  app.kubernetes.io/name: my-new-app
  app.kubernetes.io/component: backend
  app.kubernetes.io/part-of: microservices-platform

images:
- name: ghcr.io/YOUR_USERNAME/my-new-app
  newTag: latest
```

### 3. Create Environment Overlays

For each environment (dev, stage), create:

**namespace.yaml**:
```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: my-new-app-dev
  labels:
    name: my-new-app-dev
    environment: dev
    app: my-new-app
```

**kustomization.yaml**:
```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

metadata:
  name: my-new-app-dev
  namespace: my-new-app-dev

namespace: my-new-app-dev
namePrefix: dev-

resources:
- ../../base
- namespace.yaml

patchesStrategicMerge:
- deployment-patch.yaml
- configmap-patch.yaml

commonLabels:
  environment: dev

images:
- name: ghcr.io/YOUR_USERNAME/my-new-app
  newTag: dev-latest

replicas:
- name: my-new-app
  count: 1
```

### 4. ArgoCD Auto-Discovery

The ApplicationSet will automatically discover your new application when you:

1. Commit and push your changes
2. The ApplicationSet scans the `apps/*/overlays/*` pattern
3. Creates ArgoCD Applications automatically

## 🔄 GitOps Workflow

### Automatic Deployment Process

1. **Code Change**: Developer pushes code to app repository
2. **CI/CD Pipeline**: 
   - Builds and tests application
   - Creates Docker image
   - Pushes image to registry
   - Updates image tag in this config repository
3. **ArgoCD Sync**: 
   - Detects changes in config repository
   - Automatically syncs to Kubernetes cluster
   - Deploys new version

### Manual Operations

**Deploy specific application**:
```bash
argocd app sync nestjs-app-dev
```

**Check application status**:
```bash
argocd app get nestjs-app-dev
```

**View application logs**:
```bash
kubectl logs -l app=nestjs-app -n nestjs-app-dev
```

## 🛠️ Local Development and Testing

### Validate Manifests Locally

```bash
# Validate all applications
find apps -name "overlays" | while read overlay_dir; do
  find $overlay_dir -mindepth 1 -maxdepth 1 -type d | while read env_dir; do
    echo "Validating $env_dir..."
    kustomize build $env_dir | kubectl --dry-run=client apply -f -
  done
done
```

### Test Specific Application

```bash
# Build and validate specific app/environment
kustomize build apps/nestjs-app/overlays/dev | kubectl --dry-run=client apply -f -

# Deploy to local cluster
kustomize build apps/nestjs-app/overlays/dev | kubectl apply -f -
```

### Update Image Tag

```bash
# Use the provided script
./scripts/update-image-tag.sh nestjs-app dev v1.2.3

# Or manually with kustomize
cd apps/nestjs-app/overlays/dev
kustomize edit set image ghcr.io/YOUR_USERNAME/nestjs-app:v1.2.3
```

## 🔧 Configuration Management

### Environment-Specific Settings

Each environment can have different:
- **Resource limits**: CPU/Memory requirements
- **Replica counts**: Number of pod instances
- **Environment variables**: Configuration values
- **Ingress rules**: External access configuration
- **Service configurations**: Internal networking

### Adding New Environment

1. Create new overlay directory: `apps/my-app/overlays/prod/`
2. Copy and modify files from existing environment
3. Update ArgoCD project to include new destination namespace
4. ApplicationSet will auto-discover the new environment

## 🚦 CI/CD Integration

### For Application Repositories

Add this step to your app's CI/CD pipeline:

```yaml
- name: Update config repository
  run: |
    # Checkout config repo
    git clone https://github.com/YOUR_USERNAME/kubernetes-config.git
    cd kubernetes-config
    
    # Update image tag
    ./scripts/update-image-tag.sh $APP_NAME $ENVIRONMENT $IMAGE_TAG
    
    # Commit and push
    git add .
    git commit -m "Update $APP_NAME $ENVIRONMENT to $IMAGE_TAG"
    git push
```

### Repository Secrets

Add these secrets to your application repositories:
- `CONFIG_REPO_TOKEN`: GitHub token with write access to config repository

## 🔐 Security and RBAC

### ArgoCD Project Permissions

The `microservices-platform` project includes:
- **Dev Team**: Can view and sync development environments
- **Ops Team**: Full access to all environments
- **Stage Deployer**: Can deploy to staging environments

### Kubernetes RBAC

Consider adding these RBAC resources:
- ServiceAccounts for each application
- Roles with minimal required permissions
- NetworkPolicies for service isolation

## 📊 Monitoring and Observability

### Recommended Additions

1. **Prometheus ServiceMonitors** for metrics collection
2. **Grafana Dashboards** for visualization
3. **Alerting Rules** for critical issues
4. **Jaeger/OpenTelemetry** for distributed tracing

### Health Checks

All applications should implement:
- `/health/live` - Liveness probe
- `/health/ready` - Readiness probe
- `/metrics` - Prometheus metrics (optional)

## 🐛 Troubleshooting

### Common Issues

**ApplicationSet not creating applications**:
```bash
# Check ApplicationSet status
kubectl describe applicationset microservices-platform -n argocd

# Verify directory structure matches pattern
find apps -type d -name "overlays"
```

**Application sync failures**:
```bash
# Check application status
argocd app get <app-name>

# View sync errors
kubectl describe application <app-name> -n argocd
```

**Kustomize build errors**:
```bash
# Validate kustomization
kustomize build apps/<app-name>/overlays/<env> --enable-helm
```

### Useful Commands

```bash
# List all ArgoCD applications
argocd app list

# Refresh application (re-scan repository)
argocd app refresh <app-name>

# View application resources
argocd app resources <app-name>

# Hard refresh (ignore cache)
argocd app hard-refresh <app-name>
```

## 🤝 Contributing

1. Fork this repository
2. Create a feature branch
3. Add your application following the structure guidelines
4. Test your changes locally
5. Submit a pull request

### Pull Request Checklist

- [ ] Application follows directory structure
- [ ] All required base files are present
- [ ] Environment overlays are configured
- [ ] Manifests pass validation
- [ ] Documentation is updated

## 📚 Additional Resources

- [Kustomize Documentation](https://kustomize.io/)
- [ArgoCD Documentation](https://argo-cd.readthedocs.io/)
- [ApplicationSet Documentation](https://argocd-applicationset.readthedocs.io/)
- [Kubernetes Documentation](https://kubernetes.io/docs/)

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.