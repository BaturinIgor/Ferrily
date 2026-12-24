#!/usr/bin/env python3
"""Registers the app's bundle IDs in App Store Connect if they are not there yet.

Needs ASC_KEY_ID, ASC_ISSUER_ID and ASC_PRIVATE_KEY in the environment. Prints what it found or made; never the key.
"""
import json, os, sys, time, urllib.error, urllib.parse, urllib.request
import jwt

BUNDLES = [("com.ferrily.app", "Ferrily"), ("com.ferrily.app.widgets", "Ferrily Widgets")]
API = "https://api.appstoreconnect.apple.com/v1"


def token():
    now = int(time.time())
    return jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"},
                      os.environ["ASC_PRIVATE_KEY"], algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"]})


def call(method, path, body=None):
    request = urllib.request.Request(API + path, method=method, data=json.dumps(body).encode() if body else None,
                                     headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        sys.exit(f"{method} {path}: {error.code} {error.read().decode()[:800]}")


for identifier, name in BUNDLES:
    found = call("GET", "/bundleIds?filter[identifier]=" + urllib.parse.quote(identifier))["data"]
    exact = [b for b in found if b["attributes"]["identifier"] == identifier]
    if exact:
        print("already registered:", identifier)
        continue
    call("POST", "/bundleIds", {"data": {"type": "bundleIds",
                                          "attributes": {"identifier": identifier, "name": name, "platform": "IOS"}}})
    print("registered:", identifier)

apps = call("GET", "/apps?filter[bundleId]=com.ferrily.app")["data"]
print("app record:", apps[0]["attributes"]["name"] if apps else "not created yet")
