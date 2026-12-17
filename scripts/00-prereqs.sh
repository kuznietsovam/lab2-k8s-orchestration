#!/usr/bin/env bash
# Stage 1 (items 1-3): check container runtime + kubectl + k3d and DOCKER ACCESS FOR A NON-ROOT USER.
source "$(dirname "$0")/lib.sh"
step "Container manager: Docker"
cmd docker --version
cmd docker info --format 'server={{.ServerVersion}} os={{.OperatingSystem}} cpus={{.NCPU}} mem={{.MemTotal}}'
step "Docker access for the CURRENT (non-root) user"
if [ -S /var/run/docker.sock ]; then
  echo "user: $(id -un)  uid=$(id -u)"
  cmd id
  cmd ls -l /var/run/docker.sock
  id -nG | tr ' ' '\n' | grep -qx docker && ok "user is a member of group 'docker'" \
     || { [ "$(id -u)" = 0 ] && echo "running as root"; } \
     || fail "add the user to the docker group: sudo usermod -aG docker \$USER && newgrp docker"
else
  echo "(no /var/run/docker.sock: Docker Desktop talks through a named pipe/context)"
  cmd docker context show
fi
cmd docker ps --format 'table {{.Names}}\t{{.Image}}' >/dev/null && ok "docker works without sudo"
step "Orchestrator tooling"
cmd kubectl version --client
cmd k3d version
