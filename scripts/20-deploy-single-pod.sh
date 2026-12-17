#!/usr/bin/env bash
# MEDIUM level: one Pod, several containers, emptyDir.
source "$(dirname "$0")/lib.sh"; cd "$LAB_DIR" || exit
step "kubectl apply: single Pod (redis + backend + frontend + log-collector, emptyDir)"
cmd kubectl apply -f k8s/10-single-pod/notes-pod.yaml
cmd kubectl -n notes-pod wait --for=condition=Ready pod/notes --timeout=180s
cmd kubectl -n notes-pod get pod notes -o wide
