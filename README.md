# Lab 2. Оркестрація застосунку «Notes» у Kubernetes

[![lab2-k8s-orchestration](https://github.com/kuznietsovam/lab2-k8s-orchestration/actions/workflows/lab2-ci.yml/badge.svg)](https://github.com/kuznietsovam/lab2-k8s-orchestration/actions/workflows/lab2-ci.yml)

Практичний проєкт № 2 з дисципліни «Адміністрування Unix-подібних операційних систем» (ХНУРЕ).
**Тема:** використання оркестраторів для автоматизації процесів підготовки проєкту до релізу.
**Виконала:** Кузнецова Мирослава.

## Про проєкт

«Notes» — клієнт-серверний застосунок нотаток, який розгортається в багатовузловому кластері k3s (k3d: 1 server + 2 agents).

| Компонент | Образ | Призначення |
|---|---|---|
| frontend | `lab2/notes-frontend:1.0` (nginx) | веб-інтерфейс і проксі `/api/` до backend |
| backend | `lab2/notes-backend:1.0` (Flask, gunicorn) | REST API, журнал запитів |
| redis | `redis:7-alpine` | зберігання нотаток і лічильника звернень |
| log-collector / logviewer | `lab2/notes-logtail:1.0` (Python) | читання та перегляд журналу |

Застосунок розгортається у двох варіантах:

- **Один Pod** (namespace `notes-pod`): чотири контейнери, спільний том `emptyDir` для логів.
- **Окремі Deployment** (namespace `notes`): frontend ×2, backend ×2, redis ×1, logviewer ×1.

```text
Браузер ──► Ingress / NodePort / LoadBalancer ──► frontend ──► backend ──► redis ──► PV/PVC
                                                                  │
                                                                  └──► hostPath (логи) ──► logviewer
```

## Вимоги

Docker, kubectl, k3d (перевірено з v5.9.0), bash, curl, python3.
На Linux користувач має входити до групи `docker`:

```bash
sudo usermod -aG docker $USER && newgrp docker
```

## Швидкий старт

```bash
git clone https://github.com/kuznietsovam/lab2-k8s-orchestration.git
cd lab2-k8s-orchestration
./scripts/run-all.sh
```

Скрипт перевіряє середовище, збирає образи, створює кластер, розгортає обидва варіанти, виконує smoke-тести та виводить звіт про кластер.

### Адреси

| Що | Адреса |
|---|---|
| Застосунок (Ingress) | http://notes.localhost:8088 |
| Застосунок в одному Pod | http://pod.localhost:8088 |
| Журнал (Deployment) | http://logs.localhost:8088/logs |
| Журнал (один Pod) | http://pod-logs.localhost:8088/logs |
| NodePort | http://127.0.0.1:30080 |
| LoadBalancer | http://127.0.0.1:8081 |

### Інформація про кластер

```bash
export KUBECONFIG="$PWD/.kube/lab2.yaml"
kubectl get pods -A
kubectl get deployments,replicasets,services,ingress -n notes
kubectl get pv,pvc -A
./scripts/50-info.sh
```

### Локальний запуск без Kubernetes

```bash
./scripts/05-compose.sh          # запуск, перевірка і зупинка
./scripts/05-compose.sh --keep   # залишити запущеним: http://127.0.0.1:18080
```

### Видалення

```bash
./scripts/teardown.sh
```

## Структура репозиторію

```text
app/                    вихідний код і Dockerfile (backend, frontend, logtail)
k8s/00-common/          конфігурація кластера k3d
k8s/10-single-pod/      один Pod з чотирма контейнерами
k8s/20-multi-deploy/    Deployment, Service, Ingress, PV/PVC, ConfigMap, Secret
scripts/                запуск, перевірки, звіт, видалення
evidence/               виводи команд і скріншоти
.github/workflows/      CI/CD
docker-compose.yml      локальний запуск
```

## Відповідність завданню

| № | Вимога | Реалізація | Підтвердження |
|---|---|---|---|
| 1 | RedHat Developer Sandbox | туторіал із 5 уроків | [evidence/redhat](evidence/redhat/SUMMARY.md) |
| 2 | Кілька застосунків у різних образах | 3 власні образи та Redis | [compose](evidence/00-compose.txt) |
| 3 | Кілька контейнерів в одному Pod | `notes-pod.yaml` | [pod](evidence/03-medium-pod.txt) |
| 4 | Deployment і взаємодія сервісів | ClusterIP та DNS кластера | [deploy](evidence/08-deploy-rs.txt), [DNS](evidence/11-service-dns.txt) |
| 5 | Томи, Secret, ConfigMap | emptyDir, hostPath, PV/PVC | [emptyDir](evidence/04-medium-emptydir.txt), [hostPath](evidence/13-hostpath.txt), [PV](evidence/14-pv-persistence.txt) |
| 6 | Ingress, LoadBalancer, NodePort, ClusterIP | Traefik і ServiceLB | [services](evidence/09-services.txt), [доступ](evidence/12-external-access.txt) |
| 7 | Інформація про Pod і Deployment | `50-info.sh` | [pods](evidence/05-all-pods.txt), [running](evidence/06-running-pods.txt), [containers](evidence/07-running-containers.txt) |

## CI/CD

Workflow [`lab2-ci.yml`](.github/workflows/lab2-ci.yml) складається з трьох етапів:

1. **validate**: shellcheck, kubeconform, `docker compose config`.
2. **deploy-and-test**: кластер k3d на runner, `run-all.sh`, звіт, артефакт `lab2-logs`.
3. **publish-images**: публікація образів у GHCR, лише після успішних тестів і для push у `main`.

## Скріншоти

| Ingress | Статистика з hostPath |
|---|---|
| ![Ingress](evidence/screens/ui-ingress-notes.png) | ![hostPath](evidence/screens/stats-hostpath.png) |

> Пароль Redis у маніфестах і `docker-compose.yml` демонстраційний, лише для лабораторної роботи. У реальному проєкті секрети не зберігають у репозиторії.
