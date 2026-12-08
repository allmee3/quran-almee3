#!/usr/bin/env python3
"""يرفع صور المتجر (٦٫٩ إنش) إلى إصدار التطبيق قيد التجهيز في App Store Connect.

الاستخدام: python3 scripts/upload_screenshots.py APP_ID LOCALE shots/01.jpg shots/02.jpg ...
المفاتيح من تكامل Codemagic: APP_STORE_CONNECT_KEY_IDENTIFIER و APP_STORE_CONNECT_ISSUER_ID و APP_STORE_CONNECT_PRIVATE_KEY
"""
import hashlib
import json
import os
import re
import sys
import time
import urllib.request

import jwt  # PyJWT

API = "https://api.appstoreconnect.apple.com/v1"
# APP_IPHONE_67: الشاشة الكبيرة ٦٫٥–٦٫٩ إنش (1320×2868)، APP_IPHONE_61: المتوسطة ٦٫١–٦٫٣ إنش (1206×2622)
DISPLAY = os.environ.get("DISPLAY_TYPE", "APP_IPHONE_67")


def private_key():
    """يعيد ترتيب المفتاح بصيغة PEM سليمة مهما كانت طريقة حفظه (أسطر مهروبة أو سطر واحد)."""
    raw = os.environ["APP_STORE_CONNECT_PRIVATE_KEY"].strip().strip('"')
    # Codemagic قد يضع مرجعًا بدل المفتاح نفسه: @file:/path أو @env:NAME
    if raw.startswith("@file:"):
        raw = open(os.path.expanduser(raw[len("@file:"):])).read()
    elif raw.startswith("@env:"):
        raw = os.environ[raw[len("@env:"):]]
    elif os.path.isfile(raw):
        raw = open(raw).read()
    raw = raw.strip().replace("\\n", "\n")
    m = re.search(r"-----BEGIN ([A-Z ]*)-----", raw)
    label = m.group(1) if m else "PRIVATE KEY"
    body = re.sub(r"-----(BEGIN|END)[A-Z ]*-----", "", raw)
    body = re.sub(r"\s+", "", body)
    # معلومات تشخيص بلا أسرار
    print(f"key: label={label!r} has_header={bool(m)} body_len={len(body)} prefix={os.environ['APP_STORE_CONNECT_PRIVATE_KEY'][:6]!r}")
    lines = [body[i:i + 64] for i in range(0, len(body), 64)]
    return f"-----BEGIN {label}-----\n" + "\n".join(lines) + f"\n-----END {label}-----\n"


_TOKEN = {}


def token():
    now = int(time.time())
    if _TOKEN.get("exp", 0) > now + 60:
        return _TOKEN["value"]
    _TOKEN["exp"] = now + 1000
    _TOKEN["value"] = jwt.encode(
        {"iss": os.environ["APP_STORE_CONNECT_ISSUER_ID"], "iat": now, "exp": now + 1000, "aud": "appstoreconnect-v1"},
        private_key(),
        algorithm="ES256",
        headers={"kid": os.environ["APP_STORE_CONNECT_KEY_IDENTIFIER"], "typ": "JWT"},
    )
    return _TOKEN["value"]


def call(method, path, body=None):
    url = path if path.startswith("http") else API + path
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", "Bearer " + token())
    if data is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        print("HTTP", e.code, method, url, e.read().decode()[:800])
        raise


def main():
    app_id, locale, files = sys.argv[1], sys.argv[2], sys.argv[3:]
    versions = call("GET", f"/apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=10")["data"]
    editable = [v for v in versions if v["attributes"]["appStoreState"] in
                ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED")]
    if not editable:
        sys.exit("لا يوجد إصدار قابل للتعديل")
    version = editable[0]
    print("Version:", version["attributes"]["versionString"], version["id"])

    locs = call("GET", f"/appStoreVersions/{version['id']}/appStoreVersionLocalizations")["data"]
    loc = next((l for l in locs if l["attributes"]["locale"] == locale), None) or locs[0]
    print("Localization:", loc["attributes"]["locale"], loc["id"])

    sets = call("GET", f"/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets")["data"]
    shot_set = next((s for s in sets if s["attributes"]["screenshotDisplayType"] == DISPLAY), None)
    if shot_set is None:
        shot_set = call("POST", "/appScreenshotSets", {"data": {
            "type": "appScreenshotSets",
            "attributes": {"screenshotDisplayType": DISPLAY},
            "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": loc["id"]}}},
        }})["data"]
    print("Screenshot set:", shot_set["id"])

    # إعادة التشغيل تستبدل الصور التي رفعناها سابقًا
    for old in call("GET", f"/appScreenshotSets/{shot_set['id']}/appScreenshots")["data"]:
        call("DELETE", f"/appScreenshots/{old['id']}")
        print("Removed old screenshot", old["id"])

    for path in files:
        blob = open(path, "rb").read()
        name = os.path.basename(path)
        shot = call("POST", "/appScreenshots", {"data": {
            "type": "appScreenshots",
            "attributes": {"fileName": name, "fileSize": len(blob)},
            "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": shot_set["id"]}}},
        }})["data"]
        for op in shot["attributes"]["uploadOperations"]:
            part = blob[op["offset"]:op["offset"] + op["length"]]
            req = urllib.request.Request(op["url"], data=part, method=op["method"])
            for h in op.get("requestHeaders", []):
                req.add_header(h["name"], h["value"])
            urllib.request.urlopen(req).read()
        call("PATCH", f"/appScreenshots/{shot['id']}", {"data": {
            "type": "appScreenshots", "id": shot["id"],
            "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(blob).hexdigest()},
        }})
        print("Uploaded", name)

    time.sleep(20)
    for s in call("GET", f"/appScreenshotSets/{shot_set['id']}/appScreenshots")["data"]:
        state = (s["attributes"].get("assetDeliveryState") or {}).get("state")
        print(s["attributes"]["fileName"], state)


if __name__ == "__main__":
    main()
