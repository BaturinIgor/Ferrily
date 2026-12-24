#!/usr/bin/env python3
"""Registers the app's bundle IDs in App Store Connect if they are not there yet.

Needs ASC_KEY_ID, ASC_ISSUER_ID and ASC_PRIVATE_KEY in the environment. Prints what it found or made; never the key.
"""
import json, os, sys, time, urllib.error, urllib.parse, urllib.request
import jwt

BUNDLES = [("com.ferrily.app", "Ferrily"), ("com.ferrily.app.widgets", "Ferrily Widgets")]
API = "https://api.appstoreconnect.apple.com/v1"


def pem(raw):
    """The key as PEM, however it was pasted: whole file, one line, base64 of the file, or only the middle part."""
    import base64, re, textwrap
    text = raw.strip().replace("\\n", "\n").replace("\r", "")
    if "BEGIN" not in text:
        try:
            decoded = base64.b64decode(text, validate=True).decode()
            if "BEGIN" in decoded:
                text = decoded.strip()
        except Exception:
            pass
    body = re.sub(r"-----[A-Z ]+-----", "", text)
    body = re.sub(r"\s+", "", body)
    return "-----BEGIN PRIVATE KEY-----\n" + "\n".join(textwrap.wrap(body, 64)) + "\n-----END PRIVATE KEY-----\n"


def key():
    for name in ("ASC_PRIVATE_KEY", "ASC_KEY_P8"):
        raw = os.environ.get(name, "")
        print(f"{name}: {len(raw)} characters, {raw.count(chr(10)) + 1 if raw else 0} lines, header {'yes' if 'BEGIN' in raw else 'no'}")
        if not raw.strip():
            continue
        try:
            candidate = pem(raw)
            jwt.encode({"t": 1}, candidate, algorithm="ES256")
            print("using", name)
            return candidate
        except Exception as error:
            print(f"{name} is not a usable key: {type(error).__name__}")
    sys.exit("No usable private key. ASC_PRIVATE_KEY must hold the whole text of the AuthKey_XXXX.p8 file.")


KEY = None


def token():
    global KEY
    KEY = KEY or key()
    now = int(time.time())
    return jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"},
                      KEY, algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"]})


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
