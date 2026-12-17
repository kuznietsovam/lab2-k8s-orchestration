#!/usr/bin/env bash
# Stage 2 (item 2 / medium #2): run the multi-service app locally with docker compose (no Kubernetes).
source "$(dirname "$0")/lib.sh"
cd "$LAB_DIR" || exit
step "docker compose up (build + run 4 services)"
cmd docker compose up -d --build
retry 60 curl -fsS http://127.0.0.1:18080/healthz || fail "frontend did not start"
step "Client -> server -> Redis through the nginx frontend"
cmd curl -fsS http://127.0.0.1:18080/api/info; echo
cmd curl -fsS -X POST -H 'Content-Type: application/json' -d '{"text":"hello from docker compose"}' http://127.0.0.1:18080/api/notes; echo
cmd curl -fsS http://127.0.0.1:18080/api/notes; echo
step "log-collector reads the log written by the backend (shared volume)"
sleep 2; cmd curl -fsS http://127.0.0.1:18081/logs
cmd docker compose ps
if [ "${1:-}" != "--keep" ]; then step "docker compose down -v"; cmd docker compose down -v; fi
