# Red Hat Developer Sandbox — підсумок (ЛР №2, завдання «на 60 балів»)

**Туторіал:** «Learn Kubernetes using the Developer Sandbox» (Red Hat Developer, 5 уроків).
**Середовище:** Red Hat Developer Sandbox (OpenShift), проєкт `kuznietsovam-dev`. Команди виконано у вбудованому Web Terminal консолі (kubectl v1.35.2), токени й паролі не вводились.

| Урок | Що зроблено | Скріншоти |
|---|---|---|
| 0. Акаунт, сторінка туторіалу | Вхід у Sandbox (Welcome, Мирослава), огляд туторіалу | 01, 02 |
| 1. Доступ і підготовка | Проєкт `kuznietsovam-dev` Active; клонування quotesweb, quotemysql, qotd-python | 03, 04 |
| 2. Back-end `quotes` | `kubectl create -f` Deployment, Service, Route; `curl` → qotd, v1, цитата | 05, 06, 07 |
| 3. Front-end `quotesweb` | Deployment, Service, Route; edge TLS; UI отримує цитати; `kubectl scale --replicas=3`, hostname змінюється | 08–14 |
| 4. MariaDB | PVC, Secret, Deployment, Service `mysql`; наповнення БД, 16 цитат | 15–18 |
| 5. Оновлення і самовідновлення | Rolling update на `quotes:v2` (цитати з БД); видалення поду MariaDB → новий под, PVC Bound, дані збережено | 19–23 |

Файли: `transcript.txt` (хід робіт), `01…23-*.jpg` (скріншоти).

## Відхилення від туторіалу
1. Без локального kubectl і токена — Web Terminal Sandbox (уже автентифікований).
2. На двох власних Route (quotes, quotesweb) додано edge TLS (`kubectl patch route`), бо браузер перемикає HTTP → HTTPS.
3. Створено Service `mysql` (файл є в репозиторії, але в тексті туторіалу не описаний).

## Обмеження
- Реєстрація окремо не знімалась (акаунт існував) — доказ: скріншот 02.
- Інші туторіали developers.redhat.com, крім зазначеного, не проходились.
- Очищення (`kubectl delete all -l sandbox=learn-kubernetes`) не виконувалось; ресурси ще працюють у проєкті.
- Скріншот 06 містить сторонні ресурси `sandbox-aap-*`, створені Sandbox заздалегідь (у звіт не включено).
