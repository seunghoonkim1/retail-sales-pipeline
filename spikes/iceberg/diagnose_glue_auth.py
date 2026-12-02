"""Spike diagnostic: which way of giving DuckDB credentials lets it attach Glue?

Tries each option in a fresh connection and reports success or the error.
Never prints credential values.
"""

import os

import duckdb

ACCOUNT_ID = os.environ["AWS_ACCOUNT_ID"]

SECRETS = {
    "A. credential chain, env only": (
        "CREATE SECRET (TYPE s3, PROVIDER credential_chain, CHAIN 'env', "
        "REGION 'us-east-2')"
    ),
    "B. credential chain, default order": (
        "CREATE SECRET (TYPE s3, PROVIDER credential_chain, REGION 'us-east-2')"
    ),
    "C. explicit values from the environment": (
        "CREATE SECRET (TYPE s3, KEY_ID '{key}', SECRET '{secret}', "
        "SESSION_TOKEN '{token}', REGION 'us-east-2')"
    ).format(
        key=os.environ["AWS_ACCESS_KEY_ID"],
        secret=os.environ["AWS_SECRET_ACCESS_KEY"],
        token=os.environ["AWS_SESSION_TOKEN"],
    ),
}

for label, create_secret in SECRETS.items():
    con = duckdb.connect()
    for extension in ("httpfs", "aws", "iceberg"):
        con.execute(f"INSTALL {extension}; LOAD {extension};")
    try:
        con.execute(create_secret)
        con.execute(f"ATTACH '{ACCOUNT_ID}' AS glue (TYPE iceberg, ENDPOINT_TYPE glue)")
        schemas = con.execute(
            "SELECT schema_name FROM information_schema.schemata WHERE catalog_name = 'glue'"
        ).fetchall()
        print(f"{label}: OK, sees {[s[0] for s in schemas]}")
    except duckdb.Error as error:
        print(f"{label}: FAILED, {str(error)[:200]}")
    finally:
        con.close()
