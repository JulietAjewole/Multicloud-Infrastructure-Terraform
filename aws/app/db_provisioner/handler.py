import json
import logging
import secrets

import boto3
import psycopg
from botocore.exceptions import ClientError
from psycopg import sql


LOGGER = logging.getLogger()


def _read_application_credentials(secrets_client, secret_arn, expected_username):
    try:
        response = secrets_client.get_secret_value(SecretId=secret_arn)
    except ClientError as error:
        if error.response.get("Error", {}).get("Code") == "ResourceNotFoundException":
            return None
        raise

    secret_string = response.get("SecretString")
    if not isinstance(secret_string, str):
        raise ValueError("Application database secret has no string value")

    credentials = json.loads(secret_string)
    if (
        not isinstance(credentials, dict)
        or credentials.get("username") != expected_username
        or not isinstance(credentials.get("password"), str)
    ):
        raise ValueError("Application database secret has an invalid format")

    return credentials


def provision(event, *, secrets_client, connection_factory):
    database_host = event["database_host"]
    database_port = int(event["database_port"])
    database_name = event["database_name"]
    database_username = event["database_username"]
    master_secret_arn = event["master_secret_arn"]
    application_secret_arn = event["application_secret_arn"]

    application_credentials = _read_application_credentials(
        secrets_client, application_secret_arn, database_username
    )
    is_new_credential = application_credentials is None
    if is_new_credential:
        application_credentials = {
            "username": database_username,
            "password": secrets.token_urlsafe(48),
        }

    master_response = secrets_client.get_secret_value(SecretId=master_secret_arn)
    master_secret_string = master_response.get("SecretString")
    if not isinstance(master_secret_string, str):
        raise ValueError("RDS master secret has no string value")

    master_credentials = json.loads(master_secret_string)
    master_username = master_credentials.get("username")
    master_password = master_credentials.get("password")
    if not isinstance(master_username, str) or not isinstance(master_password, str):
        raise ValueError("RDS master secret has an invalid format")

    with connection_factory(
        host=database_host,
        port=database_port,
        dbname=database_name,
        user=master_username,
        password=master_password,
        connect_timeout=5,
        sslmode="require",
    ) as connection:
        role_exists = connection.execute(
            "SELECT 1 FROM pg_roles WHERE rolname = %s", (database_username,)
        ).fetchone()
        role_statement = (
            sql.SQL("ALTER ROLE {} LOGIN PASSWORD {}")
            if role_exists
            else sql.SQL("CREATE ROLE {} LOGIN PASSWORD {}")
        )
        connection.execute(
            role_statement.format(
                sql.Identifier(database_username),
                sql.Literal(application_credentials["password"]),
            )
        )
        connection.execute(
            sql.SQL("GRANT CONNECT ON DATABASE {} TO {}").format(
                sql.Identifier(database_name),
                sql.Identifier(database_username),
            )
        )

    if is_new_credential:
        secrets_client.put_secret_value(
            SecretId=application_secret_arn,
            SecretString=json.dumps(application_credentials),
        )

    LOGGER.info("Reconciled the least-privilege application database role")
    return {"status": "ready", "database": database_name}


def lambda_handler(event, context):
    del context
    return provision(
        event,
        secrets_client=boto3.client("secretsmanager"),
        connection_factory=psycopg.connect,
    )
