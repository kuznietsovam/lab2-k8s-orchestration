#!/usr/bin/env bash
source "$(dirname "$0")/lib.sh"; cd "$LAB_DIR" || exit
step "Remove cluster '$CLUSTER' and compose stack"
k3d cluster delete "$CLUSTER" || true
docker compose down -v 2>/dev/null || true
rm -f "$KUBECONFIG"
ok "clean"
