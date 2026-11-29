import json
import logging
import os
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

import boto3
import psycopg
from botocore.exceptions import BotoCoreError, ClientError


LOGGER = logging.getLogger("production_multicloud_app")
STATIC_DIR = Path(__file__).parent / "static"
SECRET_CACHE_SECONDS = 300


class DatabaseUnavailable(Exception):
    pass


class Database:
    def __init__(
        self,
        *,
        secret_arn,
        region,
        host,
        port,
        name,
        secrets_client=None,
        connection_factory=None,
    ):
        self.secret_arn = secret_arn
        self.host = host
        self.port = port
        self.name = name
        self.secrets_client = (
            secrets_client
            if secrets_client is not None
            else boto3.client("secretsmanager", region_name=region)
        )
        self.connection_factory = (
            connection_factory if connection_factory is not None else psycopg.connect
        )
        self._credentials = None
        self._credentials_expiry = 0
        self._credentials_lock = threading.Lock()

    def _get_credentials(self):
        if self._credentials and time.monotonic() < self._credentials_expiry:
            return self._credentials

        with self._credentials_lock:
            if self._credentials and time.monotonic() < self._credentials_expiry:
                return self._credentials

            secret = self.secrets_client.get_secret_value(SecretId=self.secret_arn)
            secret_string = secret.get("SecretString")
            if not isinstance(secret_string, str):
                raise ValueError("Database secret has no string value")

            payload = json.loads(secret_string)
            if not isinstance(payload, dict):
                raise ValueError("Database secret has an invalid format")

            username = payload.get("username")
            password = payload.get("password")
            if not isinstance(username, str) or not isinstance(password, str):
                raise ValueError("Database secret is missing credentials")

            self._credentials = {"username": username, "password": password}
            self._credentials_expiry = time.monotonic() + SECRET_CACHE_SECONDS
            return self._credentials

    def check(self):
        try:
            credentials = self._get_credentials()
            with self.connection_factory(
                host=self.host,
                port=self.port,
                dbname=self.name,
                user=credentials["username"],
                password=credentials["password"],
                connect_timeout=3,
                sslmode="require",
            ) as connection:
                result = connection.execute("SELECT 1").fetchone()
                if result != (1,):
                    raise ValueError(
                        "Database health query returned an unexpected result"
                    )
        except (
            BotoCoreError,
            ClientError,
            psycopg.Error,
            ValueError,
            TypeError,
            KeyError,
        ) as error:
            LOGGER.warning("Database health check failed (%s)", type(error).__name__)
            raise DatabaseUnavailable from error


def create_handler(database):
    class ApplicationHandler(BaseHTTPRequestHandler):
        server_version = "Application"
        sys_version = ""

        def do_GET(self):
            path = urlsplit(self.path).path
            if path == "/":
                self._send_file(STATIC_DIR / "index.html", "text/html; charset=utf-8")
            elif path == "/static/styles.css":
                self._send_file(STATIC_DIR / "styles.css", "text/css; charset=utf-8")
            elif path == "/static/app.js":
                self._send_file(
                    STATIC_DIR / "app.js", "text/javascript; charset=utf-8"
                )
            elif path == "/static/ajewole-juliet-modupe.jpg":
                self._send_file(
                    STATIC_DIR / "ajewole-juliet-modupe.jpg", "image/jpeg"
                )
            elif path == "/static/aws-platform-architecture.svg":
                self._send_file(
                    STATIC_DIR / "aws-platform-architecture.svg", "image/svg+xml"
                )
            elif path == "/static/identity-and-data-boundaries.svg":
                self._send_file(
                    STATIC_DIR / "identity-and-data-boundaries.svg", "image/svg+xml"
                )
            elif path == "/static/green-release-flow.svg":
                self._send_file(
                    STATIC_DIR / "green-release-flow.svg", "image/svg+xml"
                )
            elif path == "/health":
                self._health()
            else:
                self._send_json(404, {"status": "not_found"})

        def _health(self):
            try:
                database.check()
            except DatabaseUnavailable:
                self._send_json(
                    503, {"status": "error", "database": "unavailable"}
                )
                return

            self._send_json(200, {"status": "ok", "database": "connected"})

        def _send_file(self, file_path, content_type):
            self._send(
                200,
                file_path.read_bytes(),
                content_type,
                "public, max-age=300",
            )

        def _send_json(self, status, payload):
            self._send(
                status,
                json.dumps(payload).encode("utf-8"),
                "application/json; charset=utf-8",
                "no-store",
            )

        def _send(self, status, body, content_type, cache_control):
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", cache_control)
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("X-Frame-Options", "DENY")
            self.send_header("Referrer-Policy", "strict-origin-when-cross-origin")
            self.send_header(
                "Content-Security-Policy",
                "default-src 'self'; style-src 'self'; script-src 'self'; "
                "connect-src 'self'; object-src 'none'; base-uri 'none'; "
                "frame-ancestors 'none'",
            )
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, format_string, *args):
            LOGGER.info("%s - %s", self.address_string(), format_string % args)

    return ApplicationHandler


def main():
    logging.basicConfig(
        level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s"
    )
    database = Database(
        secret_arn=os.environ["DATABASE_SECRET_ARN"],
        region=os.environ["AWS_REGION"],
        host=os.environ["DATABASE_HOST"],
        port=int(os.environ["DATABASE_PORT"]),
        name=os.environ["DATABASE_NAME"],
    )
    port = int(os.environ["APP_PORT"])
    server = ThreadingHTTPServer(("0.0.0.0", port), create_handler(database))
    LOGGER.info("Application listening on port %s", port)
    server.serve_forever()


if __name__ == "__main__":
    main()
