"""Spike diagnostic: call Glue's Iceberg REST endpoint directly, signed with
your credentials, and print AWS's full response, including any reason given.
"""

import os
import urllib.error
import urllib.request

import boto3
from botocore.auth import SigV4Auth
from botocore.awsrequest import AWSRequest

ACCOUNT_ID = os.environ["AWS_ACCOUNT_ID"]
URL = f"https://glue.us-east-2.amazonaws.com/iceberg/v1/config?warehouse={ACCOUNT_ID}"

# Same credentials as before, read from the environment variables.
credentials = boto3.Session().get_credentials().get_frozen_credentials()

# Sign the request exactly as AWS expects: service "glue", region "us-east-2".
request = AWSRequest(method="GET", url=URL)
SigV4Auth(credentials, "glue", "us-east-2").add_auth(request)

try:
    with urllib.request.urlopen(
        urllib.request.Request(URL, headers=dict(request.headers))
    ) as response:
        print("Status:", response.status)
        print(response.read().decode()[:500])
except urllib.error.HTTPError as error:
    print("Status:", error.code)
    print(error.read().decode()[:1000])
