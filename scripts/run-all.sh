#!/usr/bin/env bash
# ONE script that builds and launches everything on the orchestrator (Lab 2, highest level).
#   ./scripts/run-all.sh            full run: cluster + medium + high + smoke tests + info
#   ./scripts/run-all.sh --no-info  same, without the long report (used in CI)
source "$(dirname "$0")/lib.sh"
S="$LAB_DIR/scripts"
bash "$S/00-prereqs.sh"
bash "$S/10-cluster.sh"
bash "$S/20-deploy-single-pod.sh"
bash "$S/30-deploy-multi.sh"
bash "$S/40-smoke-test.sh"
[ "${1:-}" = "--no-info" ] || bash "$S/50-info.sh"
step "DONE"
echo "UI:  http://notes.localhost:$INGRESS_PORT  |  http://pod.localhost:$INGRESS_PORT  |  http://logs.localhost:$INGRESS_PORT/logs"
echo "     NodePort http://127.0.0.1:$NODEPORT  |  LoadBalancer http://127.0.0.1:$LB_PORT"
echo "kubeconfig: export KUBECONFIG=$KUBECONFIG"
