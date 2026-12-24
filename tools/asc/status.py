import json, os, time, urllib.request, jwt
k=open(os.path.expanduser(f"~/private_keys/AuthKey_{os.environ['ASC_KEY_ID']}.p8")).read(); t=int(time.time())
tok=jwt.encode({"iss":os.environ["ASC_ISSUER_ID"],"iat":t,"exp":t+600,"aud":"appstoreconnect-v1"},k,algorithm="ES256",headers={"kid":os.environ["ASC_KEY_ID"],"typ":"JWT"})
r=urllib.request.Request("https://api.appstoreconnect.apple.com/v1/apps/6850861061/appStoreVersions?limit=3",headers={"Authorization":"Bearer "+tok})
for v in json.load(urllib.request.urlopen(r))["data"]: print("VERSION", v["attributes"]["versionString"], v["attributes"]["appStoreState"], v["attributes"].get("appVersionState"))
