import json
import threading
import unittest
from http.server import ThreadingHTTPServer
from urllib.error import HTTPError
from urllib.request import urlopen
from xml.etree import ElementTree

import psycopg

from application import Database, DatabaseUnavailable, create_handler


class StubSecretsClient:
    def __init__(self):
        self.calls = 0

    def get_secret_value(self, SecretId):
        self.calls += 1
        return {
            "SecretString": json.dumps(
                {"username": "app-user", "password": "not-a-real-password"}
            )
        }


class StubConnection:
    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc_value, traceback):
        return False

    def execute(self, query):
        if query != "SELECT 1":
            raise AssertionError("Unexpected health query")
        return self

    def fetchone(self):
        return (1,)


class ApplicationTests(unittest.TestCase):
    def setUp(self):
        self.database = StubSecretsClient()
        self.connection_arguments = []

        def connect(**kwargs):
            self.connection_arguments.append(kwargs)
            return StubConnection()

        self.db = Database(
            secret_arn="arn:aws:secretsmanager:eu-north-1:123456789012:secret:test",
            region="eu-north-1",
            host="database.example.test",
            port=5432,
            name="appdb",
            secrets_client=self.database,
            connection_factory=connect,
        )
        self.server = ThreadingHTTPServer(
            ("127.0.0.1", 0), create_handler(self.db)
        )
        self.thread = threading.Thread(target=self.server.serve_forever)
        self.thread.start()
        self.base_url = "http://127.0.0.1:{}".format(self.server.server_port)

    def tearDown(self):
        self.server.shutdown()
        self.thread.join()
        self.server.server_close()

    def test_homepage_and_styles_are_served(self):
        with urlopen(self.base_url + "/") as response:
            self.assertEqual(response.status, 200)
            homepage = response.read()
            self.assertIn(b"Infrastructure", homepage)
            self.assertIn(b"A clear view of the stack.", homepage)
            self.assertIn(b"Produced by: Ajewole Juliet Modupe", homepage)
            self.assertIn(b"/static/ajewole-juliet-modupe.jpg", homepage)
            self.assertIn(b"Browser traffic enters through CloudFront", homepage)
            for diagram in (
                b"/static/aws-platform-architecture.svg",
                b"/static/identity-and-data-boundaries.svg",
                b"/static/green-release-flow.svg",
            ):
                self.assertIn(diagram, homepage)

        with urlopen(
            self.base_url + "/static/ajewole-juliet-modupe.jpg"
        ) as response:
            self.assertEqual(response.status, 200)
            self.assertEqual(response.headers.get_content_type(), "image/jpeg")
            self.assertTrue(response.read().startswith(b"\xff\xd8\xff"))

        for diagram in (
            "aws-platform-architecture.svg",
            "identity-and-data-boundaries.svg",
            "green-release-flow.svg",
        ):
            with urlopen(self.base_url + "/static/" + diagram) as response:
                self.assertEqual(response.status, 200)
                self.assertEqual(response.headers.get_content_type(), "image/svg+xml")
                document = ElementTree.fromstring(response.read())
                self.assertEqual(
                    document.tag, "{http://www.w3.org/2000/svg}svg"
                )

        with urlopen(self.base_url + "/static/styles.css") as response:
            self.assertEqual(response.status, 200)
            self.assertIn(b"prefers-reduced-motion", response.read())

    def test_health_checks_database_with_tls_and_cached_credentials(self):
        for _ in range(2):
            with urlopen(self.base_url + "/health") as response:
                self.assertEqual(response.status, 200)
                self.assertEqual(
                    json.loads(response.read()),
                    {"status": "ok", "database": "connected"},
                )

        self.assertEqual(self.database.calls, 1)
        self.assertEqual(self.connection_arguments[0]["sslmode"], "require")
        self.assertEqual(self.connection_arguments[0]["connect_timeout"], 3)

    def test_database_failure_returns_service_unavailable(self):
        def unavailable(**kwargs):
            raise psycopg.OperationalError("database unavailable")

        self.db.connection_factory = unavailable
        with self.assertRaises(HTTPError) as error:
            urlopen(self.base_url + "/health")
        self.assertEqual(error.exception.code, 503)
        self.assertEqual(
            json.loads(error.exception.read()),
            {"status": "error", "database": "unavailable"},
        )
        error.exception.close()

    def test_database_error_is_wrapped(self):
        def unavailable(**kwargs):
            raise psycopg.OperationalError("database unavailable")

        self.db.connection_factory = unavailable
        with self.assertRaises(DatabaseUnavailable) as error:
            self.db.check()
        self.assertNotIn("not-a-real-password", str(error.exception))

    def test_unknown_route_returns_not_found(self):
        with self.assertRaises(HTTPError) as error:
            urlopen(self.base_url + "/not-found")
        self.assertEqual(error.exception.code, 404)
        error.exception.close()


if __name__ == "__main__":
    unittest.main()
