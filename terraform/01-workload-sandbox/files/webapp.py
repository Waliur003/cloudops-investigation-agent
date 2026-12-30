"""Tiny web app for the incident lab. Standard library only."""

import logging
import os
import signal
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = int(os.environ.get("APP_PORT", "8080"))
LOG_FILE = os.environ.get("APP_LOG_FILE", "/var/log/webapp.log")

logging.Formatter.converter = time.gmtime
logging.basicConfig(
    filename=LOG_FILE,
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s",
    datefmt="%Y-%m-%dT%H:%M:%SZ",
)
log = logging.getLogger("webapp")

ROUTES = {"/": b"incident-lab: hello\n", "/health": b"OK\n"}


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    # Must be longer than the ALB's 60s idle timeout. Otherwise the app closes
    # reused connections first and the ALB returns random 502s.
    timeout = 75

    def do_GET(self):
        start = time.monotonic()
        path = self.path.split("?", 1)[0]
        status = 200 if path in ROUTES else 404
        body = ROUTES.get(path, b"not found\n")

        self.send_response(status)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

        log.log(
            logging.INFO if status < 400 else logging.WARNING,
            "method=GET path=%r status=%d duration_ms=%.1f client=%s agent=%r",
            path,
            status,
            (time.monotonic() - start) * 1000,
            self.client_address[0],
            self.headers.get("User-Agent", "-"),
        )

    def log_message(self, *args):
        """Silence the default stderr access log; do_GET writes its own."""


def main():
    server = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)

    def stop(signum, _frame):
        log.warning("received %s, shutting down", signal.Signals(signum).name)
        # shutdown() blocks until serve_forever() exits, so use another thread.
        threading.Thread(target=server.shutdown).start()

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)

    log.info("webapp started on port %d", PORT)
    server.serve_forever()
    log.info("webapp stopped")


if __name__ == "__main__":
    main()
