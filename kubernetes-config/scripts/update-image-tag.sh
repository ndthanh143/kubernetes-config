#!/bin/bash

# Auto-update script for config repository
# This script is called by application repositories to update image tags

set -e

APP_NAME=$1
ENVIRONMENT=$2
IMAGE_TAG=$3

if [[ -z "$APP_NAME" || -z "$ENVIRONMENT" || -z "$IMAGE_TAG" ]]; then
  echo "Usage: $0 <app-name> <environment> <image-tag>"
  echo "Example: $0 nestjs-app dev v1.2.3"
  exit 1
fi

OVERLAY_PATH="apps/$APP_NAME/overlays/$ENVIRONMENT"

if [[ ! -d "$OVERLAY_PATH" ]]; then
  echo "Error: Overlay path $OVERLAY_PATH does not exist"
  exit 1
fi

echo "Updating $APP_NAME in $ENVIRONMENT to $IMAGE_TAG..."

cd "$OVERLAY_PATH"

# Update image tag using kustomize
if command -v kustomize &> /dev/null; then
  kustomize edit set image "ghcr.io/YOUR_USERNAME/$APP_NAME:$IMAGE_TAG"
else
  # Fallback: update kustomization.yaml directly
  if [[ -f "kustomization.yaml" ]]; then
    sed -i.bak "s/newTag: .*/newTag: $IMAGE_TAG/" kustomization.yaml
    rm -f kustomization.yaml.bak
  fi
fi

echo "✅ Updated $APP_NAME/$ENVIRONMENT to $IMAGE_TAG"

# Show the change
git diff kustomization.yaml || true