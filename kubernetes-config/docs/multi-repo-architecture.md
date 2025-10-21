# Multi-Repository GitOps Architecture

This document explains the architecture and workflows for managing multiple applications using separate app and config repositories.

## 🏗️ Architecture Overview

```
┌─────────────────────┐    ┌─────────────────────┐    ┌─────────────────────┐
│   App Repository    │    │  Config Repository  │    │  Kubernetes Cluster │
│   (nestjs-app)     │    │ (kubernetes-config) │    │                     │
├─────────────────────┤    ├─────────────────────┤    ├─────────────────────┤
│ • Source Code       │    │ • K8s Manifests     │    │ • Running Apps      │
│ • Dockerfile        │    │ • Kustomize Overlays│    │ • ArgoCD            │
│ • Tests             │◄──►│ • ArgoCD Config     │◄──►│ • Monitoring        │
│ • CI/CD Pipeline    │    │ • Scripts           │    │ • Logging           │
└─────────────────────┘    └─────────────────────┘    └─────────────────────┘
```

## 📁 Repository Structure

### App Repository (`nestjs-app`)
```
nestjs-app/
├── src/                    # Application source code
├── test/                   # Test files
├── Dockerfile             # Container image definition
├── package.json           # Dependencies and scripts
├── .github/workflows/     # CI/CD pipelines
│   └── build-and-push.yml
├── .env.example           # Environment variables template
└── README.md              # Application documentation
```

### Config Repository (`kubernetes-config`)
```
kubernetes-config/
├── apps/                           # Application configurations
│   ├── nestjs-app/                # NestJS application
│   │   ├── base/                  # Base Kubernetes manifests
│   │   └── overlays/              # Environment-specific overlays
│   │       ├── dev/
│   │       └── stage/
│   └── user-service/              # Additional applications
├── argocd/                        # ArgoCD configurations
│   ├── applicationsets/           # Multi-app management
│   └── projects/                  # RBAC and policies
├── scripts/                       # Utility scripts
└── docs/                          # Documentation
```

## 🔄 GitOps Workflow

### 1. Development Workflow

```mermaid
graph LR
    A[Developer] -->|Push Code| B[App Repo]
    B -->|Trigger| C[CI Pipeline]
    C -->|Build & Test| D[Docker Image]
    C -->|Update| E[Config Repo]
    E -->|Sync| F[ArgoCD]
    F -->|Deploy| G[Kubernetes]
```

### 2. Detailed Process

1. **Code Changes**:
   ```bash
   git clone https://github.com/YOUR_USERNAME/nestjs-app.git
   cd nestjs-app
   # Make changes
   git add .
   git commit -m "Add new feature"
   git push origin develop  # or main
   ```

2. **CI Pipeline Execution**:
   - Runs tests and linting
   - Builds Docker image
   - Pushes to container registry
   - Updates config repository with new image tag

3. **Config Repository Update**:
   ```bash
   # Automatically done by CI pipeline
   cd kubernetes-config/apps/nestjs-app/overlays/dev
   kustomize edit set image ghcr.io/YOUR_USERNAME/nestjs-app:sha-abc123
   git commit -m "Update nestjs-app dev to sha-abc123"
   git push
   ```

4. **ArgoCD Synchronization**:
   - Detects changes in config repository
   - Applies changes to Kubernetes cluster
   - Updates application to new version

## 🚀 Setting Up the Architecture

### 1. Create Repositories

```bash
# Create app repository
gh repo create nestjs-app --public
cd nestjs-app
# Add your application code
git add .
git commit -m "Initial commit"
git push origin main

# Create config repository
gh repo create kubernetes-config --public
cd kubernetes-config
# Add Kubernetes manifests
git add .
git commit -m "Initial config"
git push origin main
```

### 2. Configure Repository Secrets

#### In App Repository (`nestjs-app`):
```bash
# Add secret for config repository access
gh secret set CONFIG_REPO_TOKEN --body "your_github_token"
```

#### Required Permissions:
- `CONFIG_REPO_TOKEN`: GitHub token with write access to config repository

### 3. Setup ArgoCD

```bash
# Install ArgoCD
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# Apply config repository resources
kubectl apply -f kubernetes-config/argocd/projects/
kubectl apply -f kubernetes-config/argocd/applicationsets/
```

## 🔧 Configuration Management

### Environment Mapping

| Branch | Environment | Namespace | Replicas | Resources |
|--------|-------------|-----------|----------|-----------|
| `develop` | dev | `app-name-dev` | 1 | Low |
| `main` | stage | `app-name-stage` | 3 | Medium |
| `release/*` | prod | `app-name-prod` | 5 | High |

### Image Tag Strategy

```yaml
# Development (develop branch)
image: ghcr.io/YOUR_USERNAME/nestjs-app:develop-sha123

# Staging (main branch)  
image: ghcr.io/YOUR_USERNAME/nestjs-app:main-sha456

# Production (release tag)
image: ghcr.io/YOUR_USERNAME/nestjs-app:v1.2.3
```

## 🚦 CI/CD Pipeline Details

### App Repository Pipeline (`build-and-push.yml`)

```yaml
name: Build and Push App

on:
  push:
    branches: [ main, develop ]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
    - uses: actions/checkout@v4
    - name: Run tests
      run: npm test

  build-and-push:
    needs: test
    runs-on: ubuntu-latest
    steps:
    - name: Build Docker image
      run: docker build -t app:${{ github.sha }} .
    
    - name: Push to registry
      run: docker push ghcr.io/${{ github.repository }}:${{ github.sha }}

  update-config:
    needs: build-and-push
    runs-on: ubuntu-latest
    steps:
    - name: Update config repository
      run: |
        git clone https://github.com/${{ github.repository_owner }}/kubernetes-config.git
        cd kubernetes-config
        ./scripts/update-image-tag.sh ${{ github.event.repository.name }} ${{ env.ENVIRONMENT }} ${{ github.sha }}
        git push
```

### Config Repository Pipeline (`validate-manifests.yml`)

```yaml
name: Validate Manifests

on:
  push:
    paths: ['apps/**', 'argocd/**']

jobs:
  validate:
    runs-on: ubuntu-latest
    steps:
    - name: Validate all manifests
      run: |
        find apps -name "overlays" | while read overlay_dir; do
          find $overlay_dir -mindepth 1 -maxdepth 1 -type d | while read env_dir; do
            kustomize build $env_dir | kubectl --dry-run=client apply -f -
          done
        done
```

## 🔐 Security Considerations

### Repository Access

1. **App Repository**:
   - Developers have write access
   - CI pipeline has read access
   - Config repository token for updates

2. **Config Repository**:
   - Ops team has write access
   - Developers have read access
   - ArgoCD has read access

### Secret Management

```yaml
# In app repository CI/CD
env:
  CONFIG_REPO_TOKEN: ${{ secrets.CONFIG_REPO_TOKEN }}
  REGISTRY_TOKEN: ${{ secrets.GITHUB_TOKEN }}

# In Kubernetes
apiVersion: v1
kind: Secret
metadata:
  name: app-secrets
type: Opaque
data:
  database-password: <base64-encoded>
```

## 🎯 Benefits of This Architecture

### Separation of Concerns
- **App teams** focus on application code
- **Platform teams** manage infrastructure and deployment configs
- **Security teams** control access and policies

### Scalability
- Easy to add new applications
- Consistent deployment patterns
- Centralized configuration management

### Security
- Limited access to production configs
- Audit trail for all changes
- Automated validation and compliance

### Reliability
- Immutable deployments
- Rollback capabilities
- Environment parity

## 🐛 Troubleshooting

### Common Issues

1. **Config repo update fails**:
   ```bash
   # Check token permissions
   gh auth status
   
   # Verify repository access
   git clone https://github.com/YOUR_USERNAME/kubernetes-config.git
   ```

2. **ArgoCD not syncing**:
   ```bash
   # Check application status
   argocd app get app-name-env
   
   # Force refresh
   argocd app refresh app-name-env
   ```

3. **Image pull errors**:
   ```bash
   # Check image exists
   docker pull ghcr.io/YOUR_USERNAME/app:tag
   
   # Verify registry permissions
   kubectl get secret regcred
   ```

### Debugging Commands

```bash
# Check pipeline status
gh run list --repo YOUR_USERNAME/nestjs-app

# View ArgoCD applications
kubectl get applications -n argocd

# Check image tags in config
grep -r "newTag:" apps/*/overlays/*/

# Validate specific environment
kustomize build apps/nestjs-app/overlays/dev | kubectl --dry-run=client apply -f -
```

## 📈 Monitoring and Observability

### Key Metrics to Track

1. **Deployment Frequency**: How often are deployments happening?
2. **Lead Time**: Time from commit to production
3. **MTTR**: Mean time to recovery from failures
4. **Change Failure Rate**: Percentage of deployments causing issues

### Recommended Tools

```yaml
# Add to your applications
- Prometheus: Metrics collection
- Grafana: Visualization and dashboards
- Jaeger: Distributed tracing
- Fluentd: Log aggregation
- AlertManager: Alerting and notifications
```

## 🚀 Advanced Patterns

### Progressive Delivery

```yaml
# Canary deployments
apiVersion: argoproj.io/v1alpha1
kind: Rollout
metadata:
  name: app-rollout
spec:
  strategy:
    canary:
      steps:
      - setWeight: 10
      - pause: {duration: 10m}
      - setWeight: 50
      - pause: {duration: 10m}
```

### Multi-Cluster Deployment

```yaml
# Different clusters per environment
dev: cluster-dev.example.com
stage: cluster-stage.example.com
prod: cluster-prod.example.com
```

### Feature Flags Integration

```yaml
# Environment-specific feature flags
apiVersion: v1
kind: ConfigMap
metadata:
  name: feature-flags
data:
  NEW_FEATURE_ENABLED: "true"  # dev
  # NEW_FEATURE_ENABLED: "false"  # stage/prod
```

This architecture provides a robust, scalable foundation for managing multiple applications with GitOps principles while maintaining security and operational excellence.