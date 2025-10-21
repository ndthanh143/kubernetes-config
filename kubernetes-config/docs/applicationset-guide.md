# ApplicationSet Configuration Guide

This guide explains how the ArgoCD ApplicationSet works to automatically manage multiple applications across environments.

## How ApplicationSet Works

The ApplicationSet controller scans the Git repository for a specific directory pattern and automatically creates ArgoCD Applications based on what it finds.

### Directory Pattern

The ApplicationSet is configured to scan for:
```
apps/*/overlays/*
```

This means:
- `apps/` - Root directory for all applications
- `*` - Any application name (e.g., `nestjs-app`, `user-service`)
- `overlays/` - Fixed directory name for environment configurations
- `*` - Any environment name (e.g., `dev`, `stage`, `prod`)

### Example Structure

```
apps/
├── nestjs-app/
│   └── overlays/
│       ├── dev/     → Creates Application: nestjs-app-dev
│       └── stage/   → Creates Application: nestjs-app-stage
├── user-service/
│   └── overlays/
│       ├── dev/     → Creates Application: user-service-dev
│       └── stage/   → Creates Application: user-service-stage
└── api-gateway/
    └── overlays/
        ├── dev/     → Creates Application: api-gateway-dev
        ├── stage/   → Creates Application: api-gateway-stage
        └── prod/    → Creates Application: api-gateway-prod
```

## ApplicationSet Template

The ApplicationSet uses this template to create Applications:

```yaml
template:
  metadata:
    name: '{{path[1]}}-{{path[3]}}'  # app-name + environment
    namespace: argocd
    labels:
      app.kubernetes.io/name: '{{path[1]}}'    # Application name
      environment: '{{path[3]}}'               # Environment name
  spec:
    project: microservices-platform
    source:
      repoURL: https://github.com/YOUR_USERNAME/kubernetes-config.git
      targetRevision: HEAD
      path: '{{path}}'                         # Full path to overlay
    destination:
      server: https://kubernetes.default.svc
      namespace: '{{path[1]}}-{{path[3]}}'     # app-name-environment
```

### Path Variables

When ApplicationSet finds `apps/nestjs-app/overlays/dev/`:
- `{{path[0]}}` = `apps`
- `{{path[1]}}` = `nestjs-app`
- `{{path[2]}}` = `overlays`
- `{{path[3]}}` = `dev`
- `{{path}}` = `apps/nestjs-app/overlays/dev`

## Adding New Applications

### Automatic Discovery

1. Create the directory structure:
   ```bash
   mkdir -p apps/my-new-app/overlays/{dev,stage}
   ```

2. Add required files (see main README for details)

3. Commit and push:
   ```bash
   git add apps/my-new-app/
   git commit -m "Add my-new-app configuration"
   git push
   ```

4. ApplicationSet automatically creates Applications within 3 minutes

### Verification

Check that Applications were created:
```bash
# List all applications
argocd app list

# Check specific applications
argocd app get my-new-app-dev
argocd app get my-new-app-stage
```

## Adding New Environments

### For All Applications

1. Create new overlay directories:
   ```bash
   find apps -name "overlays" -type d | while read overlay_dir; do
     mkdir -p "$overlay_dir/prod"
     # Copy and modify files from stage environment
     cp -r "$overlay_dir/stage/"* "$overlay_dir/prod/"
     # Update configurations for production
   done
   ```

2. Update ArgoCD Project to allow new namespace pattern:
   ```yaml
   destinations:
   - namespace: '*-prod'  # Add this line
     server: https://kubernetes.default.svc
   ```

### For Specific Application

1. Create environment directory:
   ```bash
   mkdir -p apps/nestjs-app/overlays/prod
   ```

2. Add required files and configurations

3. ApplicationSet will automatically create `nestjs-app-prod` Application

## Environment-Specific Configuration

### Using Different Generators

You can also use list generators for more control:

```yaml
generators:
- list:
    elements:
    - app: nestjs-app
      env: dev
      namespace: nestjs-app-dev
      replicas: 1
    - app: nestjs-app
      env: stage
      namespace: nestjs-app-stage
      replicas: 3
    - app: user-service
      env: dev
      namespace: user-service-dev
      replicas: 1
```

### Using Matrix Generators

Combine multiple generators:

```yaml
generators:
- matrix:
    generators:
    - git:
        repoURL: https://github.com/YOUR_USERNAME/kubernetes-config.git
        revision: HEAD
        directories:
        - path: apps/*
    - list:
        elements:
        - env: dev
          replicas: 1
        - env: stage
          replicas: 3
```

## Sync Policies

### Automatic Sync

Current configuration enables automatic sync:
```yaml
syncPolicy:
  automated:
    prune: true      # Remove resources not in Git
    selfHeal: true   # Correct drift automatically
    allowEmpty: false
```

### Manual Sync

To disable automatic sync:
```yaml
syncPolicy:
  syncOptions:
  - CreateNamespace=true
  # Remove automated section
```

## Troubleshooting ApplicationSet

### Check ApplicationSet Status

```bash
kubectl describe applicationset microservices-platform -n argocd
```

### View Generated Applications

```bash
kubectl get applications -n argocd -l argocd.argoproj.io/application-set-name=microservices-platform
```

### ApplicationSet Logs

```bash
kubectl logs -l app.kubernetes.io/name=argocd-applicationset-controller -n argocd
```

### Common Issues

1. **Applications not created**:
   - Verify directory structure matches pattern
   - Check ApplicationSet generator configuration
   - Ensure repository is accessible

2. **Applications created with wrong names**:
   - Check path template variables
   - Verify directory naming follows pattern

3. **Sync failures**:
   - Check individual Application status
   - Verify Kustomize builds correctly
   - Check ArgoCD Project permissions

## Best Practices

### Naming Conventions

- **Applications**: Use kebab-case (e.g., `user-service`, `api-gateway`)
- **Environments**: Use short names (e.g., `dev`, `stage`, `prod`)
- **Namespaces**: Follow pattern `<app-name>-<environment>`

### Directory Structure

- Keep consistent structure across all applications
- Use base + overlays pattern with Kustomize
- Place common resources in base directory
- Use patches for environment-specific changes

### ApplicationSet Management

- Use Git generator for dynamic discovery
- Keep ApplicationSet configuration simple
- Use ArgoCD Projects for RBAC and policies
- Monitor ApplicationSet health regularly

## Advanced Configuration

### Conditional Application Creation

Use path exclusions to skip certain directories:

```yaml
generators:
- git:
    repoURL: https://github.com/YOUR_USERNAME/kubernetes-config.git
    revision: HEAD
    directories:
    - path: apps/*/overlays/*
      exclude: apps/*/overlays/experimental
```

### Multi-Cluster Deployment

Deploy to different clusters per environment:

```yaml
template:
  spec:
    destination:
      server: |
        {{- if eq .path.path[3] "prod" -}}
        https://prod-cluster.example.com
        {{- else -}}
        https://kubernetes.default.svc
        {{- end -}}
```

### Progressive Delivery

Implement progressive delivery with different sync waves:

```yaml
template:
  metadata:
    annotations:
      argocd.argoproj.io/sync-wave: |
        {{- if eq .path.path[3] "dev" -}}
        "1"
        {{- elif eq .path.path[3] "stage" -}}
        "2"
        {{- else -}}
        "3"
        {{- end -}}
```