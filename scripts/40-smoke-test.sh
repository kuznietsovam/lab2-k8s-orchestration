#!/usr/bin/env bash
# Verifies behaviour, not just "pods are Running". Exits non-zero on the first failed check.
source "$(dirname "$0")/lib.sh"; cd "$LAB_DIR" || exit
H() { curl -fsS --max-time 10 -H "Host: $1" "http://127.0.0.1:$INGRESS_PORT$2"; }
check() { local name=$1; shift; if "$@"; then ok "$name"; else fail "$name"; fi; }

step "MEDIUM: single Pod with emptyDir"
check "ingress pod.localhost -> frontend -> backend -> redis" retry 60 H pod.localhost /api/ready
curl -fsS -X POST -H 'Host: pod.localhost' -H 'Content-Type: application/json' \
     -d '{"text":"smoke-single-pod"}' "http://127.0.0.1:$INGRESS_PORT/api/notes" >/dev/null
check "note stored in Redis (same Pod)"          bash -c "curl -fsS -H 'Host: pod.localhost' http://127.0.0.1:$INGRESS_PORT/api/notes | grep -q smoke-single-pod"
sleep 3
check "log-collector container prints backend log via emptyDir" \
      bash -c "kubectl -n notes-pod logs notes -c log-collector | grep -q '/api/notes'"
check "collector HTTP view shows the same log"   bash -c "curl -fsS -H 'Host: pod-logs.localhost' http://127.0.0.1:$INGRESS_PORT/stats | grep -q '\"total\"'"
check "collector mount is read-only"             bash -c "! kubectl -n notes-pod exec notes -c log-collector -- sh -c 'echo x >> /var/log/app/access.log' 2>/dev/null"

step "HIGH: Deployments in different Pods"
check "ingress notes.localhost"                  retry 60 H notes.localhost /api/ready
check "NodePort  :$NODEPORT"                     retry 60 curl -fsS "http://127.0.0.1:$NODEPORT/api/ready"
check "LoadBalancer :$LB_PORT"                   retry 60 curl -fsS "http://127.0.0.1:$LB_PORT/api/ready"
pods=$(for _ in $(seq 1 30); do H notes.localhost /api/info | python3 -c 'import sys,json;print(json.load(sys.stdin)["pod"])' 2>/dev/null || python -c 'import sys,json;print(json.load(sys.stdin)["pod"])'; done | sort -u | wc -l)
check "Service load-balances over >=2 backend Pods (saw $pods)" test "$pods" -ge 2
check "frontend runs >=2 replicas"               test "$(kubectl -n notes get deploy frontend -o jsonpath='{.status.readyReplicas}')" -ge 2
sleep 3
check "hostPath: logviewer (other Pod) sees logs written by backend Pods" \
      bash -c "curl -fsS -H 'Host: logs.localhost' http://127.0.0.1:$INGRESS_PORT/stats | python3 -c 'import sys,json;d=json.load(sys.stdin);sys.exit(0 if d[\"total\"]>0 and len(d[\"by_pod\"])>=2 else 1)'"
check "hostPath dir exists on the node"          bash -c "docker exec k3d-${CLUSTER}-agent-0 ls /var/lab2/logs/access.log"

step "HIGH: PV/PVC persistence of Redis (data survives Pod deletion)"
curl -fsS -X POST -H 'Host: notes.localhost' -H 'Content-Type: application/json' \
     -d '{"text":"survive-redis-restart"}' "http://127.0.0.1:$INGRESS_PORT/api/notes" >/dev/null
sleep 2                                           # appendfsync everysec
kubectl -n notes delete pod -l app=redis --wait=true >/dev/null
kubectl -n notes rollout status deploy/redis --timeout=120s >/dev/null
check "note still there after redis Pod was recreated" \
      retry 90 bash -c "curl -fsS -H 'Host: notes.localhost' http://127.0.0.1:$INGRESS_PORT/api/notes | grep -q survive-redis-restart"
check "PVC is Bound"                             test "$(kubectl -n notes get pvc redis-data -o jsonpath='{.status.phase}')" = Bound
check "Secret is used (Redis rejects empty password)" \
      bash -c "! kubectl -n notes exec deploy/redis -- redis-cli ping 2>&1 | grep -q PONG"
ok "ALL SMOKE TESTS PASSED"
