"""notes-logtail: log collector / viewer (stdlib only).

Reads LOG_FILE (a JSON line per request written by *another* container),
* echoes every new line to stdout  ->  `kubectl logs <pod> -c log-collector`
* serves an HTTP view on :8080     ->  /logs (last lines), /stats (aggregates)

The very same image is used twice:
  - as a sidecar inside the single Pod (volume type emptyDir),
  - as an independent Deployment (volume type hostPath, other Pod).
"""
import collections
import json
import os
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LOG_FILE = os.getenv("LOG_FILE", "/var/log/app/access.log")
TAIL_LINES = int(os.getenv("TAIL_LINES", "30"))
SOURCE = os.getenv("SOURCE_NAME", "collector")


def tail_lines(n):
    try:
        with open(LOG_FILE, "r", encoding="utf-8") as fh:
            return list(collections.deque(fh, maxlen=n))
    except FileNotFoundError:
        return []


def follow():
    """Print new lines as they appear (like `tail -F`)."""
    pos = 0
    while True:
        try:
            size = os.path.getsize(LOG_FILE)
            if size < pos:
                pos = 0  # truncated / rotated
            if size > pos:
                with open(LOG_FILE, "r", encoding="utf-8") as fh:
                    fh.seek(pos)
                    for line in fh:
                        print(f"[{SOURCE}] {line.rstrip()}", flush=True)
                    pos = fh.tell()
        except FileNotFoundError:
            pass
        time.sleep(1)


def stats():
    by_status, by_pod, total = collections.Counter(), collections.Counter(), 0
    for line in tail_lines(100000):
        try:
            e = json.loads(line)
        except ValueError:
            continue
        total += 1
        by_status[str(e.get("status"))] += 1
        by_pod[e.get("pod", "?")] += 1
    return {"source": SOURCE, "log_file": LOG_FILE, "total": total,
            "by_status": by_status, "by_pod": by_pod}


class Handler(BaseHTTPRequestHandler):
    def _send(self, code, body, ctype="application/json"):
        data = body.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", ctype + "; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):  # noqa: N802
        if self.path.startswith("/logs"):
            self._send(200, "".join(tail_lines(TAIL_LINES)) or "(log is empty)\n", "text/plain")
        elif self.path.startswith("/stats"):
            self._send(200, json.dumps(stats(), ensure_ascii=False))
        elif self.path.startswith("/health"):
            self._send(200, '{"status":"ok"}')
        else:
            self._send(404, '{"error":"try /logs or /stats"}')

    def log_message(self, *args):  # silence default access log
        pass


if __name__ == "__main__":
    threading.Thread(target=follow, daemon=True).start()
    print(f"[{SOURCE}] watching {LOG_FILE}, http on :8080", flush=True)
    ThreadingHTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
