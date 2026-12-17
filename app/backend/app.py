"""notes-backend: REST API (server part of the client-server application).

* stores notes in Redis (cache / data layer)
* exposes /api/* endpoints used by the nginx frontend (client part)
* appends every request as one JSON line to LOG_FILE; the file lives on a
  shared volume (emptyDir inside one Pod, hostPath between different Pods)
  where the log-collector reads it.
"""
import json
import os
import socket
import time

import redis
from flask import Flask, jsonify, request

APP_VERSION = os.getenv("APP_VERSION", "1.0.0")
APP_TITLE = os.getenv("APP_TITLE", "Notes")
LOG_FILE = os.getenv("LOG_FILE", "/var/log/app/access.log")
POD_NAME = os.getenv("POD_NAME", socket.gethostname())
NODE_NAME = os.getenv("NODE_NAME", "unknown")
REDIS_HOST = os.getenv("REDIS_HOST", "redis")
REDIS_PORT = int(os.getenv("REDIS_PORT", "6379"))
REDIS_PASSWORD = os.getenv("REDIS_PASSWORD") or None  # comes from a k8s Secret

app = Flask(__name__)
db = redis.Redis(host=REDIS_HOST, port=REDIS_PORT, password=REDIS_PASSWORD,
                 decode_responses=True, socket_connect_timeout=2, socket_timeout=2)


def _write_log(entry: dict) -> None:
    try:
        os.makedirs(os.path.dirname(LOG_FILE), exist_ok=True)
        with open(LOG_FILE, "a", encoding="utf-8") as fh:
            fh.write(json.dumps(entry, ensure_ascii=False) + "\n")
    except OSError:
        pass  # logging must never break the API


@app.before_request
def _start_timer():
    request._t0 = time.perf_counter()


@app.after_request
def _access_log(resp):
    if request.path != "/api/health":  # do not flood logs with probes
        _write_log({
            "ts": time.strftime("%Y-%m-%dT%H:%M:%S%z"),
            "pod": POD_NAME,
            "method": request.method,
            "path": request.path,
            "status": resp.status_code,
            "ms": round((time.perf_counter() - request._t0) * 1000, 2),
        })
    return resp


@app.get("/api/health")  # liveness: process is alive
def health():
    return jsonify(status="ok")


@app.get("/api/ready")  # readiness: Redis reachable
def ready():
    try:
        db.ping()
        return jsonify(status="ready")
    except redis.RedisError as exc:
        return jsonify(status="not-ready", error=str(exc)), 503


@app.get("/api/info")
def info():
    try:
        hits = db.incr("hits")
        redis_ok = True
    except redis.RedisError:
        hits, redis_ok = None, False
    return jsonify(title=APP_TITLE, version=APP_VERSION, pod=POD_NAME,
                   node=NODE_NAME, redis=redis_ok, hits=hits)


@app.get("/api/notes")
def list_notes():
    return jsonify(notes=db.lrange("notes", 0, 49))


@app.post("/api/notes")
def add_note():
    text = (request.get_json(silent=True) or {}).get("text", "").strip()
    if not text:
        return jsonify(error="field 'text' is required"), 400
    db.lpush("notes", f"{text[:200]}  (pod: {POD_NAME})")
    db.ltrim("notes", 0, 49)
    return jsonify(ok=True), 201


@app.delete("/api/notes")
def clear_notes():
    db.delete("notes")
    return jsonify(ok=True)
