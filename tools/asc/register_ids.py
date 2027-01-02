"""Registers the App IDs of Shehan's other iPhone apps with the App Store Connect API (run by CI with the ASC key)."""
import json, os, sys, time, urllib.request, urllib.error
import jwt  # pyjwt

APPS = [
    ("com.swiftlabslk.photowiseai", "PhotoWise AI", []),
    ("store.swiftpaypos.swiftcarrom", "Swift Carrom", []),
    ("com.swiftlk.wealthflow", "WealthFlow", ["APP_GROUPS"]),
    ("com.swiftlk.wealthflow.widget", "WealthFlow Widget", ["APP_GROUPS"]),
    ("lk.swiftlabs.televault", "TeleVault", []),
    ("com.swiftlabslk.swiftcut", "SwiftCut", []),
    ("com.swiftlabslk.privategallery", "Swift Private Gallery", []),
    ("com.swiftpaypos.app", "SwiftPayPOS", []),
    ("store.swiftpaypos.swiftakuru", "Swift Akuru", ["APP_GROUPS", "APPLE_ID_AUTH"]),
]

key = open(os.path.expanduser(f"~/private_keys/AuthKey_{os.environ['ASC_KEY_ID']}.p8")).read()
tok = jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": int(time.time()), "exp": int(time.time()) + 900, "aud": "appstoreconnect-v1"},
                 key, algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})

def api(method, path, body=None):
    req = urllib.request.Request("https://api.appstoreconnect.apple.com" + path, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={"Authorization": "Bearer " + tok, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r: return r.status, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b"{}")

ok = True
for ident, name, caps in APPS:
    st, j = api("GET", f"/v1/bundleIds?filter[identifier]={ident}&include=bundleIdCapabilities")
    found = [d for d in j.get("data", []) if d["attributes"]["identifier"] == ident]
    if found:
        bid = found[0]["id"]; have = {c["attributes"]["capabilityType"] for c in j.get("included", []) if c["type"] == "bundleIdCapabilities"}
        print(f"exists   {ident}  caps={sorted(have)}")
    else:
        st, j = api("POST", "/v1/bundleIds", {"data": {"type": "bundleIds", "attributes": {"identifier": ident, "name": name, "platform": "IOS"}}})
        if st != 201: print(f"FAILED   {ident}: {st} {json.dumps(j.get('errors'))}"); ok = False; continue
        bid = j["data"]["id"]; have = set(); print(f"created  {ident}")
    for c in caps:
        if c in have: continue
        attrs = {"capabilityType": c}
        if c == "APPLE_ID_AUTH":
            attrs["settings"] = [{"key": "APPLE_ID_AUTH_APP_CONSENT", "options": [{"key": "PRIMARY_APP_CONSENT"}]}]
        st, j = api("POST", "/v1/bundleIdCapabilities", {"data": {"type": "bundleIdCapabilities", "attributes": attrs,
                     "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bid}}}}})
        print(f"  + {c}: {'ok' if st == 201 else str(st) + ' ' + json.dumps(j.get('errors'))}")

st, j = api("GET", "/v1/apps?limit=50")
print("\nApp Store Connect apps:")
for a in j.get("data", []): print(f"  {a['attributes']['bundleId']}  {a['attributes']['name']}  id={a['id']}")
sys.exit(0 if ok else 1)
