"""Submits the version being prepared to App Review (run by CI with the ASC key).

python3 submit.py <listing.json>
Only after the owner asked for it. Prints what App Store Connect says is missing, if anything."""
import json, os, sys, time, urllib.request, urllib.error
import jwt

cfg = json.load(open(sys.argv[1])); APP = cfg["appId"]
key = open(os.path.expanduser(f"~/private_keys/AuthKey_{os.environ['ASC_KEY_ID']}.p8")).read()
t = int(time.time())
TOK = jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": t, "exp": t + 1100, "aud": "appstoreconnect-v1"},
                 key, algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})

def api(method, path, body=None):
    req = urllib.request.Request("https://api.appstoreconnect.apple.com" + path, method=method,
                                 data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Authorization": "Bearer " + TOK, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read(); return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read(); return e.code, (json.loads(raw) if raw else {})

_, j = api("GET", f"/v1/apps/{APP}/appStoreVersions?filter[platform]=IOS&limit=10&include=build")
ver = next((v for v in j["data"] if v["attributes"]["appStoreState"] in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED")), None)
if not ver: sys.exit("No version waiting to be submitted (already in review?): " + ", ".join(v["attributes"]["appStoreState"] for v in j["data"]))
print("version", ver["attributes"]["versionString"], ver["attributes"]["appStoreState"])
if not (ver.get("relationships", {}).get("build", {}).get("data")):
    sys.exit("No build attached to the version yet.")

# Reuse an open submission if there is one.
_, j = api("GET", f"/v1/reviewSubmissions?filter[app]={APP}&filter[platform]=IOS&limit=10")
sub = next((s for s in j.get("data", []) if s["attributes"]["state"] in ("READY_FOR_REVIEW",)), None)
if not sub:
    s, j = api("POST", "/v1/reviewSubmissions", {"data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
                "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}})
    if s not in (200, 201): sys.exit(f"Could not start a submission ({s}): {json.dumps(j.get('errors', j))[:1500]}")
    sub = j["data"]
SUB = sub["id"]
s, j = api("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems",
           "relationships": {"reviewSubmission": {"data": {"type": "reviewSubmissions", "id": SUB}},
                             "appStoreVersion": {"data": {"type": "appStoreVersions", "id": ver["id"]}}}}})
if s not in (200, 201, 409):
    sys.exit(f"App Store Connect says something is missing ({s}):\n" + "\n".join(f"- {e.get('title')}: {e.get('detail')}" for e in j.get("errors", [])))
s, j = api("PATCH", f"/v1/reviewSubmissions/{SUB}", {"data": {"type": "reviewSubmissions", "id": SUB, "attributes": {"submitted": True}}})
if s not in (200, 201):
    sys.exit(f"Submit refused ({s}):\n" + "\n".join(f"- {e.get('title')}: {e.get('detail')}" for e in j.get("errors", [])))
print("Submitted for review:", j["data"]["attributes"]["state"])
