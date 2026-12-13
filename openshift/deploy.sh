#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

if [ -f "$SCRIPT_DIR/oc.exe" ]; then
    OC="$SCRIPT_DIR/oc.exe"
elif command -v oc >/dev/null 2>&1; then
    OC="oc"
else
    echo "ERROR: OpenShift CLI (oc) not found."
    echo "Install oc and add it to PATH, or place oc.exe inside openshift/."
    exit 1
fi

echo "Using OpenShift CLI: $OC"

if ! "$OC" whoami; then
    echo "ERROR: Please login to OpenShift first."
    exit 1
fi

echo "Logged in successfully."

if ! "$OC" get secret db-secret >/dev/null 2>&1; then
    read -r -s -p "Enter database password: " DB_PASSWORD
    echo

    if [ -z "$DB_PASSWORD" ]; then
        echo "ERROR: Database password cannot be empty."
        exit 1
    fi

    "$OC" create secret generic db-secret \
        --from-literal=db_password="$DB_PASSWORD"

    unset DB_PASSWORD
else
    echo "Secret db-secret already exists. Keeping it."
fi

if ! "$OC" get secret jwt-secret >/dev/null 2>&1; then
    read -r -s -p "Enter JWT secret: " JWT_SECRET
    echo

    if [ -z "$JWT_SECRET" ]; then
        echo "ERROR: JWT secret cannot be empty."
        exit 1
    fi

    "$OC" create secret generic jwt-secret \
        --from-literal=jwt_secret="$JWT_SECRET"

    unset JWT_SECRET
else
    echo "Secret jwt-secret already exists. Keeping it."
fi

echo ""
echo "Deploying TrackFlow database..."

"$OC" apply -f "$ROOT_DIR/openshift/database/pvc.yaml"
"$OC" apply -f "$ROOT_DIR/openshift/database/service.yaml"
"$OC" apply -f "$ROOT_DIR/openshift/database/deployment.yaml"

"$OC" rollout status deployment/trackflow-db --timeout=240s

echo ""
echo "Deploying TrackFlow backend..."

"$OC" apply -f "$ROOT_DIR/openshift/backend/configmap.yaml"
"$OC" apply -f "$ROOT_DIR/openshift/backend/service.yaml"
"$OC" apply -f "$ROOT_DIR/openshift/backend/deployment.yaml"

"$OC" rollout status deployment/trackflow-backend --timeout=240s

echo ""
echo "Deploying TrackFlow frontend..."

"$OC" apply -f "$ROOT_DIR/openshift/frontend/service.yaml"
"$OC" apply -f "$ROOT_DIR/openshift/frontend/deployment.yaml"
"$OC" apply -f "$ROOT_DIR/openshift/frontend/route.yaml"

"$OC" rollout status deployment/trackflow-frontend --timeout=240s

echo ""
echo "TrackFlow deployment status"

"$OC" get pods
"$OC" get services
"$OC" get routes

echo ""
echo "Application URL"

"$OC" get route trackflow-frontend \
    -o jsonpath='https://{.spec.host}{"\n"}'

echo ""
echo "TrackFlow deployment completed successfully!"
