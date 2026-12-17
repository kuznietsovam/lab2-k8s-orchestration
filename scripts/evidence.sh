#!/usr/bin/env bash
# Captures REAL command output into evidence/*.txt for the report (ANSI stripped, OS user name masked).
# Requires a running cluster (./scripts/run-all.sh). Safe to re-run; scaling/pod deletions are reverted.
source "$(dirname "$0")/lib.sh"; cd "$LAB_DIR" || exit
OUT="$LAB_DIR/evidence"; mkdir -p "$OUT"
clean() { sed -E 's/\x1b\[[0-9;]*[A-Za-z]//g; s/\r//g' | sed -E "s#C:\\\\Users\\\\[A-Za-z0-9._-]+#C:\\\\Users\\\\student#g; s#/c/Users/[A-Za-z0-9._-]+#/home/student#g; s#$(id -un 2>/dev/null || echo __none__)#student#g"; }
ev() { # ev <file> <cmd>...   (each cmd is a shell string, shown with a '$ ' prompt)
  local f=$1; shift
  [ -n "${ONLY:-}" ] && [[ " $ONLY " != *" ${f%%-*} "* ]] && return 0     # ONLY="03 15" re-captures selected steps
  { for c in "$@"; do printf '$ %s\n' "$c"; bash -c "$c" 2>&1 || true; echo; done; } | clean > "$OUT/$f.txt"
  echo "captured $f"
}
N="-n notes"; P="-n notes-pod"

ev 01-versions \
  "docker --version" "kubectl version --client" "k3d version" \
  "docker info --format 'Server={{.ServerVersion}}  CPUs={{.NCPU}}  Mem={{.MemTotal}}'"
ev 02-cluster \
  "k3d cluster list" "kubectl cluster-info" "kubectl get nodes -o wide | cut -c1-118" \
  "kubectl get nodes --show-labels | grep -o 'lab2/storage=local' | head -1; kubectl get nodes -L lab2/storage"
ev 03-medium-pod \
  "kubectl $P get pod notes -o wide" \
  "kubectl $P get pod notes -o jsonpath='{range .spec.containers[*]}{.name}{\"\\t\"}{.image}{\"\\n\"}{end}'" \
  "kubectl $P get pod notes -o jsonpath='{.spec.volumes[?(@.name==\"logs\")]}'; echo" \
  "kubectl $P get pod notes -o jsonpath='{range .spec.containers[*]}{.name}{\" mounts: \"}{range .volumeMounts[?(@.name==\"logs\")]}{.mountPath}{\" readOnly=\"}{.readOnly}{end}{\"\\n\"}{end}'"
ev 04-medium-emptydir \
  "kubectl $P exec notes -c backend -- ls -l /var/log/app" \
  "kubectl $P exec notes -c backend -- tail -n 3 /var/log/app/access.log" \
  "kubectl $P logs notes -c log-collector --tail=4" \
  "kubectl $P exec notes -c log-collector -- sh -c 'echo test >> /var/log/app/access.log'" \
  "curl -s -H 'Host: pod-logs.localhost' http://127.0.0.1:$INGRESS_PORT/stats; echo"
ev 05-all-pods "kubectl get pods -A | cut -c1-120"
ev 06-running-pods "kubectl get pods -A --field-selector=status.phase=Running | cut -c1-120"
ev 07-running-containers \
  "kubectl get pods -A -o jsonpath='{range .items[*]}{.metadata.namespace}{\"/\"}{.metadata.name}{\"\\n\"}{range .status.containerStatuses[?(@.state.running)]}{\"    running container: \"}{.name}{\"  (\"}{.image}{\")\\n\"}{end}{end}' | grep -vE 'kube-system'"
ev 08-deploy-rs "kubectl get deployments $N" "kubectl get replicasets $N" "kubectl get pods $N -o wide | cut -c1-135"
ev 09-services "kubectl get svc $N" "kubectl get ingress $N" "kubectl get endpoints $N"
ev 10-config-storage "kubectl get configmap,secret $N" "kubectl get configmap notes-config $N -o yaml | sed -n '/^data:/,/^kind:/p'" \
  "kubectl get pv,pvc -A | cut -c1-140" \
  "kubectl $N get secret redis-credentials -o jsonpath='{.data.REDIS_PASSWORD}' | sed 's/./*/g'; echo '   (value stored base64-encoded, hidden here)'"
ev 11-service-dns \
  "kubectl $N exec deploy/frontend -- wget -qO- http://backend:5000/api/info; echo" \
  "kubectl $N exec deploy/frontend -- nslookup backend.notes.svc.cluster.local 2>&1 | tail -4" \
  "kubectl $N exec deploy/backend -- python -c \"import socket;print('redis ->', socket.gethostbyname('redis'))\""
ev 12-external-access \
  "curl -s -H 'Host: notes.localhost' http://127.0.0.1:$INGRESS_PORT/api/info; echo   # Ingress (Traefik)" \
  "curl -s http://127.0.0.1:$NODEPORT/api/info; echo   # NodePort $NODEPORT" \
  "curl -s http://127.0.0.1:$LB_PORT/api/info; echo   # LoadBalancer $LB_PORT" \
  "for i in 1 2 3 4 5 6; do curl -s -H 'Host: notes.localhost' http://127.0.0.1:$INGRESS_PORT/api/info | python -c 'import sys,json;d=json.load(sys.stdin);print(d[\"pod\"],d[\"node\"])'; done | sort | uniq -c"
ev 13-hostpath \
  "kubectl $N get pods -l 'app in (backend,logviewer)' -o wide | cut -c1-130" \
  "kubectl $N get deploy backend -o jsonpath='{.spec.template.spec.volumes}'; echo" \
  "kubectl $N exec deploy/backend -- ls -l /var/log/app" \
  "kubectl $N exec deploy/logviewer -- ls -l /var/log/app" \
  "docker exec k3d-${CLUSTER}-agent-0 ls -l /var/lab2/logs" \
  "curl -s -H 'Host: logs.localhost' http://127.0.0.1:$INGRESS_PORT/stats; echo" \
  "kubectl $N logs deploy/logviewer --tail=3"
ev 14-pv-persistence \
  "kubectl $N exec deploy/backend -- python -c \"import redis,os;r=redis.Redis(host='redis',password=os.environ['REDIS_PASSWORD'],decode_responses=True);r.lpush('notes','kept on PV before delete');print('stored:',r.lrange('notes',0,0))\"" \
  "sleep 2; docker exec k3d-${CLUSTER}-agent-0 ls -l /var/lab2/redis /var/lab2/redis/appendonlydir" \
  "kubectl $N delete pod -l app=redis --wait=true" \
  "kubectl $N rollout status deploy/redis --timeout=120s" \
  "sleep 3; kubectl $N exec deploy/backend -- python -c \"import redis,os;r=redis.Redis(host='redis',password=os.environ['REDIS_PASSWORD'],decode_responses=True);print('after restart:',r.lrange('notes',0,1))\""
ev 15-scale-selfheal \
  "kubectl $N scale deployment frontend --replicas=4" "kubectl $N rollout status deploy/frontend --timeout=120s" \
  "kubectl $N get deploy,rs -l app=frontend" "kubectl $N get pods -l app=frontend -o wide | cut -c1-120" \
  "kubectl $N delete \$(kubectl $N get pod -l app=backend -o name | head -1)" \
  "kubectl $N rollout status deploy/backend --timeout=120s; kubectl $N get pods -l app=backend" \
  "kubectl $N scale deployment frontend --replicas=2" "kubectl $N rollout status deploy/frontend --timeout=120s"
ev 16-top "kubectl top nodes" "kubectl top pods -A --containers | grep -E 'NAMESPACE|notes'" \
  "kubectl $N get pods -o custom-columns='POD:.metadata.name,CPU_REQ:.spec.containers[*].resources.requests.cpu,MEM_REQ:.spec.containers[*].resources.requests.memory,CPU_LIM:.spec.containers[*].resources.limits.cpu,MEM_LIM:.spec.containers[*].resources.limits.memory'"
echo "evidence written to $OUT"
