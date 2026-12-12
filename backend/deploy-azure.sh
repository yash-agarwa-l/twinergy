#!/usr/bin/env bash
# Deploys the published backend image to Azure Container Instances.
# Needs the Azure CLI, signed in with `az login`.
#
#   ./deploy-azure.sh                 deploy the image of the current commit
#   TAG=latest ./deploy-azure.sh      deploy another tag
#
# Settings (environment variables, all optional):
#   RESOURCE_GROUP  default twinergy
#   LOCATION        default centralindia
#   NAME            container name, default twinergy-backend
#   DNS_LABEL       default twinergy-<random>, kept in .azure-dns-label
#   ADMIN_KEY, DEVICE_API_KEY   generated when unset, kept in .azure-keys
#   SETUP_FILE      rooms layout to restore afterwards, default setup.json if present
set -euo pipefail
cd "$(dirname "$0")"

IMAGE_REPO=ghcr.io/yash-agarwa-l/twinergy-backend
TAG=${TAG:-$(git rev-parse HEAD)}
RESOURCE_GROUP=${RESOURCE_GROUP:-twinergy}
LOCATION=${LOCATION:-centralindia}
NAME=${NAME:-twinergy-backend}

command -v az >/dev/null || { echo "Install the Azure CLI first: brew install azure-cli"; exit 1; }
az account show >/dev/null 2>&1 || { echo "Sign in first: az login"; exit 1; }

# Keep the same address and keys across redeploys, so boards and the app keep working.
if [[ -z "${DNS_LABEL:-}" ]]; then
  [[ -f .azure-dns-label ]] || echo "twinergy-$(openssl rand -hex 3)" > .azure-dns-label
  DNS_LABEL=$(cat .azure-dns-label)
fi
if [[ -f .azure-keys ]]; then source .azure-keys; fi
ADMIN_KEY=${ADMIN_KEY:-$(openssl rand -hex 16)}
DEVICE_API_KEY=${DEVICE_API_KEY:-$(openssl rand -hex 16)}
umask 077
printf 'ADMIN_KEY=%s\nDEVICE_API_KEY=%s\n' "$ADMIN_KEY" "$DEVICE_API_KEY" > .azure-keys

echo "Registering the container service (first time only)…"
az provider register --namespace Microsoft.ContainerInstance --wait >/dev/null

echo "Creating resource group $RESOURCE_GROUP in $LOCATION…"
az group create --name "$RESOURCE_GROUP" --location "$LOCATION" --output none

echo "Deploying $IMAGE_REPO:$TAG…"
az container create \
  --resource-group "$RESOURCE_GROUP" --name "$NAME" --location "$LOCATION" \
  --image "$IMAGE_REPO:$TAG" --os-type Linux --cpu 1 --memory 1 \
  --ports 3000 --protocol TCP --ip-address Public --dns-name-label "$DNS_LABEL" \
  --restart-policy Always \
  --secure-environment-variables ADMIN_KEY="$ADMIN_KEY" DEVICE_API_KEY="$DEVICE_API_KEY" \
  --output none

FQDN=$(az container show -g "$RESOURCE_GROUP" -n "$NAME" --query ipAddress.fqdn -o tsv)
URL="http://$FQDN:3000"

echo "Waiting for $URL/api/health…"
for _ in $(seq 1 60); do
  if curl -fsS --max-time 5 "$URL/api/health" >/dev/null 2>&1; then
    echo "Server is up: $URL"
    break
  fi
  sleep 5
done
curl -fsS --max-time 5 "$URL/api/health" >/dev/null || { echo "Server did not answer; see: az container logs -g $RESOURCE_GROUP -n $NAME"; exit 1; }

SETUP_FILE=${SETUP_FILE:-setup.json}
if [[ -f "$SETUP_FILE" ]]; then
  echo "Restoring rooms from $SETUP_FILE…"
  TWINERGY_URL="$URL" ADMIN_KEY="$ADMIN_KEY" npm run --silent setup -- "$SETUP_FILE"
fi

echo
echo "Server:  $URL"
echo "Keys are in backend/.azure-keys (not committed)."
echo "Stop billing:  az container stop -g $RESOURCE_GROUP -n $NAME"
echo "Delete all:    az group delete -n $RESOURCE_GROUP --yes"
