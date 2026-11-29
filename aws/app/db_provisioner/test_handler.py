import json
import unittest

from botocore.exceptions import ClientError
from psycopg import sql

from db_provisioner.handler import provision


class StubSecretsClient:
    def __init__(self, application_secret=None):
        self.application_secret = application_secret
        self.values = []

    def get_secret_value(self, *, SecretId):
        if SecretId == "app-secret" and self.application_secret is None:
            raise ClientError(
                {"Error": {"Code": "ResourceNotFoundException", "Message": "missing"}},
                "GetSecretValue",
            )
        if SecretId == "app-secret":
            return {"SecretString": json.dumps(self.application_secret)}
        if SecretId == "master-secret":
            return {
                "SecretString": json.dumps(
                    {"username": "dbadmin", "password": "master-secret-value"}
                )
            }
        raise AssertionError("Unexpected secret requested")

    def put_secret_value(self, *, SecretId, SecretString):
        self.values.append((SecretId, json.loads(SecretString)))


class StubConnection:
    def __init__(self, role_exists):
        self.role_exists = role_exists
        self.statements = []

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc_value, traceback):
        return False

    def execute(self, query, parameters=None):
        self.statements.append((query, parameters))
        if query == "SELECT 1 FROM pg_roles WHERE rolname = %s":
            return self
        return self

    def fetchone(self):
        return (1,) if self.role_exists else None


class DatabaseProvisionerTests(unittest.TestCase):
    def setUp(self):
        self.event = {
            "database_host": "database.example.test",
            "database_port": 5432,
            "database_name": "appdb",
            "database_username": "application_runtime",
            "master_secret_arn": "master-secret",
            "application_secret_arn": "app-secret",
        }
        self.connections = []

    def connection_factory(self, *, role_exists):
        def connect(**kwargs):
            connection = StubConnection(role_exists)
            self.connections.append((kwargs, connection))
            return connection

        return connect

    def test_creates_a_random_app_credential_without_returning_it(self):
        secrets_client = StubSecretsClient()
        result = provision(
            self.event,
            secrets_client=secrets_client,
            connection_factory=self.connection_factory(role_exists=False),
        )

        self.assertEqual(result, {"status": "ready", "database": "appdb"})
        self.assertEqual(len(secrets_client.values), 1)
        secret_arn, credentials = secrets_client.values[0]
        self.assertEqual(secret_arn, "app-secret")
        self.assertEqual(credentials["username"], "application_runtime")
        self.assertGreaterEqual(len(credentials["password"]), 48)
        connection_args, connection = self.connections[0]
        self.assertEqual(connection_args["sslmode"], "require")
        self.assertEqual(connection_args["user"], "dbadmin")
        self.assertEqual(len(connection.statements), 3)
        self.assertIsInstance(connection.statements[1][0], sql.Composed)
        self.assertTrue(
            connection.statements[1][0].as_string(None).startswith("CREATE ROLE ")
        )

    def test_reuses_existing_secret_and_alters_existing_role(self):
        existing_credentials = {
            "username": "application_runtime",
            "password": "existing-application-password",
        }
        secrets_client = StubSecretsClient(existing_credentials)
        provision(
            self.event,
            secrets_client=secrets_client,
            connection_factory=self.connection_factory(role_exists=True),
        )

        self.assertEqual(secrets_client.values, [])
        query = self.connections[0][1].statements[1][0]
        self.assertIsInstance(query, sql.Composed)
        self.assertTrue(query.as_string(None).startswith("ALTER ROLE "))


if __name__ == "__main__":
    unittest.main()
