#!/usr/bin/env bash
# HIGH level: Deployments in different Pods, Services, Ingress, ConfigMap/Secret, PV/PVC, hostPath.
source "$(dirname "$0")/lib.sh"; cd "$LAB_DIR" || exit
step "kubectl apply: base (Namespace, Secret, ConfigMap, PV, PVC)"
cmd kubectl apply -f k8s/20-multi-deploy/00-base.yaml
step "kubectl apply: workloads (4 Deployments)"
cmd kubectl apply -f k8s/20-multi-deploy/10-workloads.yaml
step "kubectl apply: services + ingress"
cmd kubectl apply -f k8s/20-multi-deploy/20-services.yaml
for d in redis backend logviewer frontend; do cmd kubectl -n notes rollout status deploy/$d --timeout=180s; done