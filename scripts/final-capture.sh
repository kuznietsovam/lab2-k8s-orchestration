#!/usr/bin/env bash
# Re-creates everything from scratch and records all evidence for the report (one consistent run).
source "$(dirname "$0")/lib.sh"; cd "$LAB_DIR" || exit
S=scripts; E=evidence; mkdir -p $E/screens
clean() { sed -E 's/\x1b\[[0-9;]*[A-Za-z]//g; s/\r//g' | sed -E "s#C:\\\\Users\\\\[A-Za-z0-9._-]+#C:\\\\Users\\\\student#g; s#/c/Users/[A-Za-z0-9._-]+#/home/student#g; s#$(id -un 2>/dev/null || echo __none__)#student#g"; }
bash $S/teardown.sh >/dev/null 2>&1 || true
{ echo '$ ./scripts/05-compose.sh'; bash $S/05-compose.sh 2>&1; } | clean > $E/00-compose.txt
{ echo '$ ./scripts/run-all.sh'; bash $S/run-all.sh 2>&1; } | clean > $E/20-run-all.txt
tail -n 3 $E/20-run-all.txt
bash $S/evidence.sh
retry 90 curl -fsS -m 5 -H "Host: notes.localhost" "http://127.0.0.1:$INGRESS_PORT/api/ready" || fail "ingress not ready"
retry 90 curl -fsS -m 5 -H "Host: pod.localhost" "http://127.0.0.1:$INGRESS_PORT/api/ready" || fail "ingress (pod) not ready"
python - <<'PY'
import json, urllib.request
def call(host, method, path, body=None):
    req = urllib.request.Request(f"http://127.0.0.1:8088{path}", method=method, headers={"Host": host, "Content-Type": "application/json"},
                                 data=json.dumps(body, ensure_ascii=False).encode("utf-8") if body else None)
    return urllib.request.urlopen(req, timeout=10).status
for h in ("notes.localhost", "pod.localhost"): call(h, "DELETE", "/api/notes")
for t in ["Ingress Traefik маршрутизує запити за Host", "hostPath: логи бачить інший под", "Redis зберігає дані на PV (hostPath)"][::-1]:
    call("notes.localhost", "POST", "/api/notes", {"text": t})
call("pod.localhost", "POST", "/api/notes", {"text": "Усі 4 контейнери в одному поді (emptyDir для логів)"})
PY
python ../tools/shots.py $E/screens ui-ingress-notes=http://notes.localhost:$INGRESS_PORT/ ui-nodeport=http://127.0.0.1:$NODEPORT/ ui-loadbalancer=http://127.0.0.1:$LB_PORT/ ui-single-pod=http://pod.localhost:$INGRESS_PORT/ logs-hostpath=http://logs.localhost:$INGRESS_PORT/logs stats-hostpath=http://logs.localhost:$INGRESS_PORT/stats logs-emptydir=http://pod-logs.localhost:$INGRESS_PORT/logs
rm -f $E/run-all-first.log
