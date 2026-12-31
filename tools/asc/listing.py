"""Fills Swift Akuru's App Store page through the App Store Connect API (run by CI with the ASC key).

python3 listing.py <listing.json> [--shots DIR] [--build NUMBER] [--age]
Text, categories, URLs, review contact, screenshots (6.9" iPhone), the build, free price. Never submits for review.
--age also answers the age-rating questions (only after the owner approved the answers)."""
import hashlib, json, os, sys, time, urllib.request, urllib.error
import jwt

args = sys.argv[1:]
cfg = json.load(open(args[0]))
opt = lambda name: args[args.index(name) + 1] if name in args else None
APP = cfg["appId"]; LOC = cfg["locale"]

key = open(os.path.expanduser(f"~/private_keys/AuthKey_{os.environ['ASC_KEY_ID']}.p8")).read()
def token():
    t = int(time.time())
    return jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": t, "exp": t + 1100, "aud": "appstoreconnect-v1"},
                      key, algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})
TOK = token()

def api(method, path, body=None, ok=(200, 201, 204)):
    url = path if path.startswith("http") else "https://api.appstoreconnect.apple.com" + path
    req = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Authorization": "Bearer " + TOK, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read(); return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read(); j = json.loads(raw) if raw else {}
        if e.code not in ok: print(f"  ! {method} {path} -> {e.code} {json.dumps(j.get('errors', j))[:600]}")
        return e.code, j

def step(t): print("\n== " + t)

# ---------------------------------------------------------------- app info (subtitle, privacy URL, categories)
step("App info")
_, j = api("GET", f"/v1/apps/{APP}/appInfos")
EDITABLE = ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "WAITING_FOR_REVIEW")
print("  app infos", [(i["id"][-6:], i["attributes"].get("state"), i["attributes"].get("appStoreState")) for i in j["data"]])
# the editable app info (the live one answers 409); fall back to the only one there is
info = next((i for i in j["data"] if i["attributes"].get("state") in EDITABLE or i["attributes"].get("appStoreState") in EDITABLE), None) \
    or next((i for i in j["data"] if (i["attributes"].get("state") or i["attributes"].get("appStoreState")) not in ("READY_FOR_DISTRIBUTION", "READY_FOR_SALE")), j["data"][0])
INFO = info["id"]
s, _ = api("PATCH", f"/v1/appInfos/{INFO}", {"data": {"type": "appInfos", "id": INFO, "relationships": {
    "primaryCategory": {"data": {"type": "appCategories", "id": cfg["primaryCategory"]}},
    "secondaryCategory": {"data": {"type": "appCategories", "id": cfg["secondaryCategory"]}}}}})
print("  categories", s)
_, j = api("GET", f"/v1/appInfos/{INFO}/appInfoLocalizations")
loc = next((l for l in j["data"] if l["attributes"]["locale"] == LOC), None)
attrs = {"subtitle": cfg["subtitle"], "privacyPolicyUrl": cfg["privacyPolicyUrl"]}
if cfg.get("name"): attrs["name"] = cfg["name"]   # 30 chars; changes only go live with a new version
if loc: s, _ = api("PATCH", f"/v1/appInfoLocalizations/{loc['id']}", {"data": {"type": "appInfoLocalizations", "id": loc["id"], "attributes": attrs}})
else: s, _ = api("POST", "/v1/appInfoLocalizations", {"data": {"type": "appInfoLocalizations", "attributes": {"locale": LOC, **attrs}, "relationships": {"appInfo": {"data": {"type": "appInfos", "id": INFO}}}}})
print("  name + subtitle + privacy URL", LOC, s)

# ---------------------------------------------------------------- the version being prepared
step("Version")
_, j = api("GET", f"/v1/apps/{APP}/appStoreVersions?filter[platform]=IOS&limit=10")
j0 = j["data"]
ver = next((v for v in j["data"] if v["attributes"]["appStoreState"] in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED")), None)
if not ver:
    # the last version is live: start the next one
    s, r = api("POST", "/v1/appStoreVersions", {"data": {"type": "appStoreVersions", "attributes": {"platform": "IOS", "versionString": cfg["version"], "releaseType": "AFTER_APPROVAL"},
                                                         "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}})
    print("  new version", cfg["version"], s)
    ver = r.get("data")
if not ver: sys.exit("no editable version")
VER = ver["id"]
s, _ = api("PATCH", f"/v1/appStoreVersions/{VER}", {"data": {"type": "appStoreVersions", "id": VER, "attributes": {"versionString": cfg["version"], "copyright": cfg["copyright"]}}})
print("  version", cfg["version"], s)
_, j = api("GET", f"/v1/appStoreVersions/{VER}/appStoreVersionLocalizations")
vl = next((l for l in j["data"] if l["attributes"]["locale"] == LOC), None)
attrs = {k: cfg[k] for k in ("description", "keywords", "promotionalText", "supportUrl", "marketingUrl")}
if cfg.get("whatsNew") and any(v["attributes"].get("appStoreState") in ("READY_FOR_DISTRIBUTION", "READY_FOR_SALE") or v["attributes"].get("state") == "READY_FOR_DISTRIBUTION" for v in j0 if v["id"] != VER): attrs["whatsNew"] = cfg["whatsNew"]   # an update (a version is already live)
if vl: s, _ = api("PATCH", f"/v1/appStoreVersionLocalizations/{vl['id']}", {"data": {"type": "appStoreVersionLocalizations", "id": vl["id"], "attributes": attrs}})
else:
    s, r = api("POST", "/v1/appStoreVersionLocalizations", {"data": {"type": "appStoreVersionLocalizations", "attributes": {"locale": LOC, **attrs}, "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": VER}}}}})
    vl = r.get("data")
print("  description/keywords/URLs", s)

# ---------------------------------------------------------------- review details
step("Review details")
rv = cfg["review"]
# phone number and test login stay out of this public repo: filled in App Store Connect directly
attrs = {k: rv[k] for k in ("contactFirstName", "contactLastName", "contactPhone", "contactEmail", "notes", "demoAccountRequired") if k in rv}
s, j = api("GET", f"/v1/appStoreVersions/{VER}/appStoreReviewDetail", ok=(200, 404))
if s == 200 and j.get("data"):
    s, _ = api("PATCH", f"/v1/appStoreReviewDetails/{j['data']['id']}", {"data": {"type": "appStoreReviewDetails", "id": j["data"]["id"], "attributes": attrs}})
else:
    s, _ = api("POST", "/v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": attrs, "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": VER}}}}})
print("  review contact + notes", s)

# ---------------------------------------------------------------- screenshots (6.9" iPhone)
shots = opt("--shots"); SHOT_TYPE = opt("--shots-type") or "APP_IPHONE_67"
if shots and vl:
    step("Screenshots " + SHOT_TYPE)
    _, j = api("GET", f"/v1/appStoreVersionLocalizations/{vl['id']}/appScreenshotSets")
    sset = next((x for x in j["data"] if x["attributes"]["screenshotDisplayType"] == SHOT_TYPE), None)
    if not sset:
        _, r = api("POST", "/v1/appScreenshotSets", {"data": {"type": "appScreenshotSets", "attributes": {"screenshotDisplayType": SHOT_TYPE},
                   "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": vl["id"]}}}}})
        sset = r["data"]
    _, j = api("GET", f"/v1/appScreenshotSets/{sset['id']}/appScreenshots")
    for old in j["data"]: api("DELETE", f"/v1/appScreenshots/{old['id']}")
    for f in sorted(os.listdir(shots)):
        if not f.lower().endswith(".png"): continue
        data = open(os.path.join(shots, f), "rb").read()
        _, r = api("POST", "/v1/appScreenshots", {"data": {"type": "appScreenshots", "attributes": {"fileName": f, "fileSize": len(data)},
                   "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": sset["id"]}}}}})
        sc = r["data"]
        for op in sc["attributes"]["uploadOperations"]:
            part = data[op["offset"]: op["offset"] + op["length"]]
            req = urllib.request.Request(op["url"], method=op["method"], data=part, headers={h["name"]: h["value"] for h in op["requestHeaders"]})
            urllib.request.urlopen(req).read()
        s, _ = api("PATCH", f"/v1/appScreenshots/{sc['id']}", {"data": {"type": "appScreenshots", "id": sc["id"], "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
        print("  ", f, s)

# ---------------------------------------------------------------- build
build = opt("--build")
if build:
    step("Build")
    for _ in range(40):
        _, j = api("GET", f"/v1/builds?filter[app]={APP}&filter[version]={build}&limit=1")
        b = j["data"][0] if j["data"] else None
        if b and b["attributes"]["processingState"] == "VALID": break
        print("  waiting for build", build, b and b["attributes"]["processingState"]); time.sleep(30); TOK = token()
    if b:
        s, _ = api("PATCH", f"/v1/appStoreVersions/{VER}/relationships/build", {"data": {"type": "builds", "id": b["id"]}})
        print("  build", build, "selected", s)

# ---------------------------------------------------------------- free, everywhere
step("Price")
s, j = api("GET", f"/v1/apps/{APP}/appPriceSchedule", ok=(200, 404))
if s == 200 and j.get("data"):
    print("  price schedule already set")
else:
    _, pp = api("GET", f"/v1/apps/{APP}/appPricePoints?filter[territory]=USA&limit=200")
    free = next(p for p in pp["data"] if float(p["attributes"]["customerPrice"]) == 0)
    s, _ = api("POST", "/v1/appPriceSchedules", {"data": {"type": "appPriceSchedules", "relationships": {
        "app": {"data": {"type": "apps", "id": APP}},
        "baseTerritory": {"data": {"type": "territories", "id": "USA"}},
        "manualPrices": {"data": [{"type": "appPrices", "id": "${p0}"}]}}},
        "included": [{"type": "appPrices", "id": "${p0}", "attributes": {"startDate": None},
                      "relationships": {"appPricePoint": {"data": {"type": "appPricePoints", "id": free["id"]}}}}]})
    print("  free", s)
step("Availability")
s, j = api("GET", f"/v1/apps/{APP}/appAvailabilityV2", ok=(200, 404))
if s == 200 and j.get("data"):
    print("  availability already set")
else:
    _, t = api("GET", "/v1/territories?limit=200")
    ids = [x["id"] for x in t["data"]]
    s, _ = api("POST", "/v2/appAvailabilities", {"data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": True},
        "relationships": {"app": {"data": {"type": "apps", "id": APP}},
                          "territoryAvailabilities": {"data": [{"type": "territoryAvailabilities", "id": f"${{t{i}}}"} for i in range(len(ids))]}}},
        "included": [{"type": "territoryAvailabilities", "id": f"${{t{i}}}", "attributes": {"available": True},
                      "relationships": {"territory": {"data": {"type": "territories", "id": tid}}}} for i, tid in enumerate(ids)]})
    print("  all", len(ids), "territories", s)

# ---------------------------------------------------------------- age rating (only with --age, after approval)
step("Age rating")
s, j = api("GET", f"/v1/appInfos/{INFO}/ageRatingDeclaration")
ad = j.get("data", {})
print("  current:", json.dumps(ad.get("attributes", {})))
if "--age" in args and ad:
    ENUMS = {"alcoholTobaccoOrDrugUseOrReferences", "contests", "gamblingSimulated", "gunsOrOtherWeapons", "medicalOrTreatmentInformation",
             "profanityOrCrudeHumor", "sexualContentGraphicAndNudity", "sexualContentOrNudity", "horrorOrFearThemes",
             "matureOrSuggestiveThemes", "violenceCartoonOrFantasy", "violenceRealisticProlongedGraphicOrSadistic", "violenceRealistic"}
    BOOLS = {"advertising", "gambling", "healthOrWellnessTopics", "lootBox", "messagingAndChat", "parentalControls", "ageAssurance",
             "unrestrictedWebAccess", "userGeneratedContent", "sharedLocation", "socialMedia", "socialMediaAgeRestricted", "datingAndRelationships"}
    want = {k: ("NONE" if k in ENUMS else False) for k in ad["attributes"] if k in ENUMS | BOOLS}
    want.update(cfg.get("ageRating", {}))
    s, r = api("PATCH", f"/v1/ageRatingDeclarations/{ad['id']}", {"data": {"type": "ageRatingDeclarations", "id": ad["id"], "attributes": want}})
    if s != 200:
        # a field Apple types differently than guessed: retry with it as the other type
        for e in r.get("errors", []):
            k = (e.get("source") or {}).get("pointer", "").split("/")[-1]
            if k in want: want[k] = "NONE" if isinstance(want[k], bool) else False
        s, r = api("PATCH", f"/v1/ageRatingDeclarations/{ad['id']}", {"data": {"type": "ageRatingDeclarations", "id": ad["id"], "attributes": want}})
    print("  age rating set", s, json.dumps(r.get("data", {}).get("attributes", want)))
print("\nDone. (Not submitted for review.)")
