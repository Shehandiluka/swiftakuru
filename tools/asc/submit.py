"""Checks the version being prepared and (with --submit) sends it to App Review.
Prints only whether fields are filled, never their values. Submits only when everything needed is there.
usage: python3 submit.py [--submit]
"""
import json, os, sys, time, urllib.request, urllib.error, jwt

APP = "6850861061"
k = open(os.path.expanduser(f"~/private_keys/AuthKey_{os.environ['ASC_KEY_ID']}.p8")).read()
t = int(time.time())
TOK = jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": t, "exp": t + 1200, "aud": "appstoreconnect-v1"}, k, algorithm="ES256",
                 headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})


def api(method, path, body=None):
    req = urllib.request.Request("https://api.appstoreconnect.apple.com" + path, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={"Authorization": "Bearer " + TOK, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b"{}")


_, j = api("GET", f"/v1/apps/{APP}/appStoreVersions?filter[platform]=IOS&limit=5")
ver = next((v for v in j["data"] if v["attributes"]["appStoreState"] in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED")), None)
if not ver: sys.exit("no version being prepared")
V = ver["id"]
print("VERSION", ver["attributes"]["versionString"], ver["attributes"]["appStoreState"])

# fill what a new version does not copy: What's New (from listing.json) and the reviewer test login (from the live version)
cfg = json.load(open(os.path.join(os.path.dirname(__file__), "../../appstore/listing.json")))
_, ls0 = api("GET", f"/v1/appStoreVersions/{V}/appStoreVersionLocalizations")
for l in ls0["data"]:
    if not l["attributes"].get("whatsNew") and cfg.get("whatsNew"):
        s_, _ = api("PATCH", f"/v1/appStoreVersionLocalizations/{l['id']}", {"data": {"type": "appStoreVersionLocalizations", "id": l["id"], "attributes": {"whatsNew": cfg["whatsNew"]}}})
        print("whatsNew filled", l["attributes"]["locale"], s_)
live = next((v for v in j["data"] if v["id"] != V and v["attributes"]["appStoreState"] in ("READY_FOR_SALE", "READY_FOR_DISTRIBUTION")), None)
_, rd0 = api("GET", f"/v1/appStoreVersions/{V}/appStoreReviewDetail")
cur = rd0.get("data")
if live and cur and not cur["attributes"].get("demoAccountName"):
    _, old = api("GET", f"/v1/appStoreVersions/{live['id']}/appStoreReviewDetail")
    oa = (old.get("data") or {}).get("attributes", {})
    copy = {k_: oa[k_] for k_ in ("demoAccountName", "demoAccountPassword", "demoAccountRequired", "contactPhone") if oa.get(k_) is not None}
    if copy.get("demoAccountName"):
        s_, _ = api("PATCH", f"/v1/appStoreReviewDetails/{cur['id']}", {"data": {"type": "appStoreReviewDetails", "id": cur["id"], "attributes": copy}})
        print("reviewer test login copied from", live["attributes"]["versionString"], s_)
    else:
        print("live version has no reviewer test login")
if live and cur:
    _, old = api("GET", f"/v1/appStoreVersions/{live['id']}/appStoreReviewDetail")
    on = ((old.get("data") or {}).get("attributes") or {}).get("notes") or ""
    if on and on != (cur["attributes"].get("notes") or ""):
        s_, _ = api("PATCH", f"/v1/appStoreReviewDetails/{cur['id']}", {"data": {"type": "appStoreReviewDetails", "id": cur["id"], "attributes": {"notes": on}}})
        print("review notes copied from", live["attributes"]["versionString"], "(", len(on), "chars )", s_)
    else:
        print("review notes already the same as", live["attributes"]["versionString"])
problems = []

_, b = api("GET", f"/v1/appStoreVersions/{V}/build")
bd = b.get("data")
print("BUILD", bd["attributes"]["version"] if bd else None, bd["attributes"].get("processingState") if bd else "")
if not bd: problems.append("no build")

_, rd = api("GET", f"/v1/appStoreVersions/{V}/appStoreReviewDetail")
a = (rd.get("data") or {}).get("attributes", {})
for f in ("contactFirstName", "contactLastName", "contactPhone", "contactEmail", "notes", "demoAccountName", "demoAccountPassword"):
    print("REVIEW", f, "set" if a.get(f) else "EMPTY")
print("REVIEW demoAccountRequired", a.get("demoAccountRequired"))
if not a.get("contactPhone"): problems.append("review contact phone empty")
if a.get("demoAccountRequired") and not (a.get("demoAccountName") and a.get("demoAccountPassword")): problems.append("demo account empty")

_, ls = api("GET", f"/v1/appStoreVersions/{V}/appStoreVersionLocalizations")
for l in ls["data"]:
    la = l["attributes"]
    print("LOCALE", la["locale"], "whatsNew", "set" if la.get("whatsNew") else "EMPTY", "description", "set" if la.get("description") else "EMPTY")
    if not la.get("whatsNew"): problems.append("whatsNew empty " + la["locale"])
    _, ss = api("GET", f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets?include=appScreenshots")
    for s in ss["data"]:
        _, sc = api("GET", f"/v1/appScreenshotSets/{s['id']}/appScreenshots")
        states = [x["attributes"].get("assetDeliveryState", {}).get("state") for x in sc["data"]]
        print("SHOTS", s["attributes"]["screenshotDisplayType"], len(states), states)
        if any(st != "COMPLETE" for st in states): problems.append("screenshots still processing")

print("PROBLEMS", problems or "none")
if "--submit" in sys.argv:
    if problems: sys.exit("not submitted: " + "; ".join(problems))
    s, r = api("POST", "/v1/reviewSubmissions", {"data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
                                                          "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}})
    print("reviewSubmission", s)
    if s not in (200, 201): print(json.dumps(r)[:800]); sys.exit(1)
    RS = r["data"]["id"]
    s, r = api("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
        "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": RS}}, "appStoreVersion": {"data": {"type": "appStoreVersions", "id": V}}}}})
    print("item", s)
    if s not in (200, 201): print(json.dumps(r)[:800]); sys.exit(1)
    s, r = api("PATCH", f"/v1/reviewSubmissions/{RS}", {"data": {"type": "reviewSubmissions", "id": RS, "attributes": {"submitted": True}}})
    print("submitted", s, (r.get("data") or {}).get("attributes", {}).get("state"))
    if s != 200: print(json.dumps(r)[:800]); sys.exit(1)
