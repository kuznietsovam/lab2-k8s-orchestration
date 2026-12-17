#!/usr/bin/env bash
# Item "вивести інформацію": all pods, running pods, running containers, deployments, replicasets, resources.
source "$(dirname "$0")/lib.sh"; cd "$LAB_DIR" || exit
step "Nodes";                       cmd kubectl get nodes -o wide
step "ALL pods (all namespaces)";   cmd kubectl get pods -A -o wide
step "RUNNING pods only";           cmd kubectl get pods -A --field-selector=status.phase=Running
step "RUNNING containers (per pod)"
cmd kubectl get pods -A -o jsonpath='{range .items[*]}{.metadata.namespace}{"/"}{.metadata.name}{"\n"}{range .status.containerStatuses[?(@.state.running)]}{"    container: "}{.name}{"  image: "}{.image}{"\n"}{end}{end}'
step "Deployments";                 cmd kubectl get deployments -A -o wide
step "ReplicaSets";                 cmd kubectl get replicasets -n notes -o wide
step "Services (ClusterIP / NodePort / LoadBalancer)"; cmd kubectl get svc -A
step "Ingress";                     cmd kubectl get ingress -A
step "PersistentVolume / PVC";      cmd kubectl get pv,pvc -A
step "ConfigMap and Secret (values hidden)"; cmd kubectl -n notes get configmap,secret
step "Resource usage: nodes"
retry 120 kubectl top nodes || fail "metrics-server returned no data"
cmd kubectl top nodes
step "Resource usage: pods and containers"
cmd kubectl top pods -A --containers | grep -E 'NAMESPACE|notes' || true
step "Requests/limits declared in the Deployments"
cmd kubectl -n notes get pods -o custom-columns='POD:.metadata.name,CPU_REQ:.spec.containers[*].resources.requests.cpu,MEM_REQ:.spec.containers[*].resources.requests.memory,CPU_LIM:.spec.containers[*].resources.limits.cpu,MEM_LIM:.spec.containers[*].resources.limits.memory'
