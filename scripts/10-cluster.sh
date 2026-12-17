#!/usr/bin/env bash
# Create (idempotently) the k3d cluster, write ITS OWN kubeconfig, import local images.
source "$(dirname "$0")/lib.sh"
cd "$LAB_DIR" || exit
mkdir -p "$(dirname "$KUBECONFIG")"
step "Build images"
for d in backend frontend logtail; do
  tag="lab2/notes-$d:1.0"; cmd docker build -q -t "$tag" "app/$d"
done
step "k3d cluster '$CLUSTER'"
if k3d cluster list 2>/dev/null | awk 'NR>1{print $1}' | grep -qx "$CLUSTER"; then
  ok "cluster already exists"
else
  cmd k3d cluster create --config k8s/00-common/k3d-lab2.yaml \
      --kubeconfig-update-default=false --kubeconfig-switch-context=false --wait --timeout 300s
fi
k3d kubeconfig get "$CLUSTER" > "$KUBECONFIG"; chmod 600 "$KUBECONFIG" 2>/dev/null || true
cmd kubectl get nodes -o wide
step "Wait until all nodes are Ready"
cmd kubectl wait --for=condition=Ready node --all --timeout=180s
step "Import images into the cluster nodes"
cmd k3d image import -c "$CLUSTER" "${IMAGES[@]}"
step "Wait for bundled components: Traefik (Ingress) and metrics-server"
retry 240 kubectl -n kube-system rollout status deploy/traefik --timeout=5s || fail "traefik not ready"
retry 240 kubectl -n kube-system rollout status deploy/metrics-server --timeout=5s || fail "metrics-server not ready"
ok "cluster is ready"
