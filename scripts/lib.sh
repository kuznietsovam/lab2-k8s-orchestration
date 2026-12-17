#!/usr/bin/env bash
# Common settings for all Lab 2 scripts. Works on Linux, macOS, WSL and Git Bash.
set -Eeuo pipefail
export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'     # Git Bash: do not rewrite /var/... paths

LAB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLUSTER="${CLUSTER:-lab2}"
# Dedicated kubeconfig: the user's ~/.kube/config is never read or modified.
export KUBECONFIG="${LAB2_KUBECONFIG:-$LAB_DIR/.kube/lab2.yaml}"
# Git Bash on Windows: native kubectl.exe/k3d.exe need a Windows-style path
if command -v cygpath >/dev/null 2>&1; then KUBECONFIG="$(cygpath -m "$KUBECONFIG")"; export KUBECONFIG; fi
INGRESS_PORT="${INGRESS_PORT:-8088}"
LB_PORT="${LB_PORT:-8081}"
NODEPORT="${NODEPORT:-30080}"
# Used by scripts/10-cluster.sh after sourcing this file.
# shellcheck disable=SC2034
IMAGES=(lab2/notes-backend:1.0 lab2/notes-frontend:1.0 lab2/notes-logtail:1.0)

step() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m[ OK ]\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*" >&2; exit 1; }
cmd()  { printf '\033[2m$ %s\033[0m\n' "$*"; "$@"; }     # echo a command, then run it

# retry <seconds> <command...>: run until it succeeds or the time is over
retry() {
  local limit=$1; shift; local t=0
  until "$@" >/dev/null 2>&1; do
    t=$((t+2)); [ "$t" -ge "$limit" ] && return 1; sleep 2
  done
}
