#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Zero-dependency App Store Connect setup & review submission tool for Hongoyomi.

Uses Python stdlib + `openssl` for ES256 JWT signing (no PyJWT/requests required).
Reads credentials from environment variables or ASC_DATA_DIR / LIA_DATA_DIR.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

APP_ID = os.environ.get("APP_STORE_APPLE_ID", "6804348315")
BUNDLE_ID = "com.hikuzawa.hongoyomi"
LOCALE = "ja"
SUPPORT_URL = "https://hikuzawa.github.io/hongoyomi.html"
PRIVACY_URL = "https://hikuzawa.github.io/hongoyomi.html"
MARKETING_URL = "https://hikuzawa.github.io/hongoyomi.html"

APP_NAME = "本ごよみ - 読書記録と読書カレンダー"
APP_SUBTITLE = "書影カレンダーと再読を静かに残す書庫"
KEYWORDS = "本,読書,管理,積読,書棚,蔵書,記録,日記,ISBN,バーコード,文庫,小説,漫画,メモ,ウィジェット,書籍,ブック,本棚"
PROMOTIONAL_TEXT = (
    "広告なし・アカウント不要。読了した本が並ぶ書影カレンダーと、再読のあゆみを静かに残せる個人書庫アプリ。"
    "ISBNバーコード読取とCSVバックアップにも無料対応。"
)
DESCRIPTION = """「本ごよみ」は、和紙のように静かな手ざわりで読書の記録を残す、個人書庫アプリです。
アカウント登録も広告もありません。あなたの読書記録は、ずっとお使いの端末内にだけ大切に保存されます。

◆ 主な機能（すべて無料・冊数無制限・広告なし）

・書影カレンダー（看板画面）
読了した日のマスに書影や栞タイルが静かに並びます。月表示・年表示を切り替えられ、日付をタップするとその日に読み終えた本と所要日数がすぐに見つかります。

・4つのステータスで本棚を整理
「読みたい / 積読 / 読書中 / 読了」を1タップで切替。検索・並び替え・グリッド/リスト切替・状態フィルタ・再読バッジ（×2）で、蔵書が増えても見やすく保てます。

・再読の記録と縦型タイムライン
同じ本を何度読んでも、開始日・読了日・所要日数をセッションごとに記録。「もう一度読む（再読を開始）」ボタンとひとことメモで、読書の記憶を丁寧に残せます。

・すばやい登録（連続バーコード読取対応）
登録ステータスを先に選んで、ISBNバーコード読取またはキーワード検索（Apple Books / 国立国会図書館 / openBD）から1タップで登録できます。手入力にも対応しています。

・ホーム画面ウィジェット（小・中）
iPhoneのホーム画面に「今月の読了回数」と「いま読んでいる本」を表示。記録を更新すると自動で反映されます。

・安心のローカル保存 & CSVバックアップ
クラウドへの強制送信やログインは不要。設定画面から本棚CSV・読書履歴CSVをいつでも書き出し・復元できます。

・受賞作の裏話リンク連携（任意・設定でオフ可）
登録した本が姉妹Webメディア「賞と裏話の本棚（HON-NO-URA）」に収録されている場合、執筆の裏話へすぐアクセスできます。

◆ 本ごよみ Plus（買い切り ¥600・月額なし）

基本の読書記録・カレンダー・ウィジェット・CSVバックアップ＆復元はずっと無料でお使いいただけます。
一度きりの購入「本ごよみ Plus」では、以下の機能を追加解放できます。
・紙の質感テーマ（生成り文庫・薄藍和紙）
・年間読書まとめカードのPNG画像書き出し・共有
・個人開発の継続・改善への応援

静かな個人書庫を、いつでも手元に。"""

IAP_PRODUCT_ID = "com.hikuzawa.hongoyomi.plus"
IAP_REFERENCE_NAME = "Hongoyomi Plus"
IAP_DISPLAY_NAME = "本ごよみ Plus"
IAP_DESCRIPTION = "紙の質感テーマと年間読書まとめカードのPNG書き出しを解放します。買い切りです。"
IAP_PRICE_JPY = "600"
IAP_REVIEW_NOTE = (
    "「設定」タブ上部の「本ごよみ Plus を見る」ボタンから購入画面を開けます。"
    "買い切り（非消耗型）で、紙の質感テーマ（生成り文庫・薄藍和紙）と"
    "年間読書まとめカードのPNG画像書き出しを解放します。購入復元ボタンも同じ画面内にあります。\n\n"
    "Open the Settings tab and tap '本ごよみ Plus を見る' at the top to view the non-consumable "
    "one-time purchase sheet (includes Restore Purchases). It unlocks additional paper themes "
    "and PNG export for the Yearly Reading Summary Card."
)

REVIEW_CONTACT = {
    "contactFirstName": os.environ.get("ASC_CONTACT_FIRST_NAME", ""),
    "contactLastName": os.environ.get("ASC_CONTACT_LAST_NAME", ""),
    "contactEmail": os.environ.get("ASC_CONTACT_EMAIL", ""),
    "contactPhone": os.environ.get("ASC_CONTACT_PHONE", ""),
    "demoAccountRequired": False,
}
ASC_COPYRIGHT = os.environ.get("ASC_COPYRIGHT", "Hongoyomi")
REVIEW_NOTES = (
    "本ごよみはアカウント登録不要・端末内保存の読書記録アプリです（ログイン情報不要）。\n"
    "・書籍追加: 右下「＋本を追加」からISBNバーコード読取（カメラ権限使用）、キーワード検索、手入力が利用できます。\n"
    "・ホーム画面ウィジェット: アプリ起動後にApp Group（group.com.hikuzawa.hongoyomi）へ同期されます。\n"
    "・アプリ内課金（com.hikuzawa.hongoyomi.plus / 非消耗型 ¥600）: 設定タブ「本ごよみ Plus を見る」および暦タブ「年 → まとめカード」からアクセスでき、購入復元ボタンを備えています。\n"
    "・姉妹Webメディア連携: 設定でオフにできる任意リンクです。アプリ内ブラウザ（Safari View Controller）で開きます。\n\n"
    "No account or sign-in is required; all data is stored locally on device. "
    "Camera permission is used solely for scanning ISBN barcodes (keyword search and manual entry are also available). "
    "The one-time non-consumable IAP (com.hikuzawa.hongoyomi.plus) is accessible from Settings -> '本ごよみ Plus を見る' and Calendar -> '年' -> 'まとめカード', with a Restore Purchases button."
)

SCREENSHOT_SETS = {
    "APP_IPHONE_67": "6.7-inch",
    "APP_IPHONE_65": "6.5-inch",
    "APP_IPAD_PRO_3GEN_129": "ipad-13inch",
}

EDITABLE_STATES = {
    "PREPARE_FOR_SUBMISSION",
    "DEVELOPER_REJECTED",
    "REJECTED",
    "METADATA_REJECTED",
    "INVALID_BINARY",
}

AGE_FREQ_NONE = {
    "alcoholTobaccoOrDrugUseOrReferences",
    "contests",
    "gamblingSimulated",
    "gunsOrOtherWeapons",
    "horrorOrFearThemes",
    "matureOrSuggestiveThemes",
    "medicalOrTreatmentInformation",
    "profanityOrCrudeHumor",
    "sexualContentGraphicAndNudity",
    "sexualContentOrNudity",
    "violenceCartoonOrFantasy",
    "violenceRealistic",
    "violenceRealisticProlongedGraphicOrSadistic",
}
AGE_BOOL_FALSE = {
    "advertising",
    "ageAssurance",
    "datingAndRelationships",
    "gambling",
    "healthOrWellnessTopics",
    "lootBox",
    "messagingAndChat",
    "parentalControls",
    "sharedLocation",
    "socialMedia",
    "socialMediaAgeRestricted",
    "unrestrictedWebAccess",
    "userGeneratedContent",
}


def load_credentials() -> tuple[str, str, str]:
    key_id = os.environ.get("APPSTORE_API_KEY_ID", "").strip()
    issuer_id = os.environ.get("APPSTORE_ISSUER_ID", "").strip()
    raw_key = os.environ.get("APPSTORE_API_PRIVATE_KEY", "").strip()
    if key_id and issuer_id and raw_key:
        norm = raw_key.replace("\\n", "\n")
        if "BEGIN PRIVATE KEY" not in norm:
            decoded = base64.b64decode(norm).decode("utf-8").strip()
            if "BEGIN PRIVATE KEY" in decoded:
                norm = decoded
        return key_id, issuer_id, norm if norm.endswith("\n") else norm + "\n"

    data_dir = os.environ.get("ASC_DATA_DIR") or os.environ.get("LIA_DATA_DIR")
    if data_dir:
        cfg_path = Path(data_dir) / "ios_appstore_config.json"
        key_path = Path(data_dir) / "asc_auth_key.p8"
        if cfg_path.is_file() and key_path.is_file():
            cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
            pem = key_path.read_text(encoding="utf-8").strip() + "\n"
            return cfg["key_id"], cfg["issuer_id"], pem

    sys.exit("App Store Connect API credentials not found in env or ASC_DATA_DIR / LIA_DATA_DIR.")


KEY_ID, ISSUER_ID, PRIVATE_KEY = load_credentials()


def _b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def _der_to_raw_es256(der: bytes) -> bytes:
    idx = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7F)
    r_len = der[idx + 1]
    r_bytes = der[idx + 2 : idx + 2 + r_len]
    idx += 2 + r_len
    s_len = der[idx + 1]
    s_bytes = der[idx + 2 : idx + 2 + s_len]
    return int.from_bytes(r_bytes, "big").to_bytes(32, "big") + int.from_bytes(
        s_bytes, "big"
    ).to_bytes(32, "big")


def make_token() -> str:
    now = int(time.time())
    header = _b64url(
        json.dumps({"alg": "ES256", "kid": KEY_ID, "typ": "JWT"}, separators=(",", ":")).encode()
    )
    payload = _b64url(
        json.dumps(
            {"iss": ISSUER_ID, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
            separators=(",", ":"),
        ).encode()
    )
    signing_input = f"{header}.{payload}"
    openssl_bin = shutil.which("openssl") or "/usr/bin/openssl"
    fd, key_path = tempfile.mkstemp(suffix=".p8")
    try:
        os.chmod(key_path, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(PRIVATE_KEY)
        proc = subprocess.run(
            [openssl_bin, "dgst", "-sha256", "-sign", key_path],
            input=signing_input.encode("ascii"),
            capture_output=True,
            check=True,
        )
    finally:
        if os.path.exists(key_path):
            os.unlink(key_path)
    return f"{signing_input}.{_b64url(_der_to_raw_es256(proc.stdout))}"


def api(method: str, path: str, body: Any = None) -> tuple[int, dict[str, Any]]:
    url = path if path.startswith("http") else f"https://api.appstoreconnect.apple.com{path}"
    data = json.dumps(body).encode("utf-8") if body is not None else None
    for attempt in range(1, 4):
        headers = {"Authorization": f"Bearer {make_token()}"}
        if data is not None:
            headers["Content-Type"] = "application/json"
        req = urllib.request.Request(url, data=data, headers=headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=60) as res:
                raw = res.read().decode("utf-8", "replace")
                return res.status, (json.loads(raw) if raw.strip() else {})
        except urllib.error.HTTPError as e:
            raw = e.read().decode("utf-8", "replace")
            try:
                return e.code, (json.loads(raw) if raw.strip() else {})
            except json.JSONDecodeError:
                return e.code, {"raw": raw[:1500]}
        except Exception as e:
            if attempt == 3:
                raise
            print(f"  [retry {attempt}] {method} {path}: {e}", flush=True)
            time.sleep(attempt * 2)
    raise RuntimeError("unreachable")


def get_all(path: str) -> list[dict[str, Any]]:
    items: list[dict[str, Any]] = []
    next_url: str | None = path
    while next_url:
        st, data = api("GET", next_url)
        if st != 200:
            raise RuntimeError(f"GET {next_url} -> HTTP {st}: {json.dumps(data, ensure_ascii=False)[:600]}")
        items.extend(data.get("data") or [])
        next_url = (data.get("links") or {}).get("next")
    return items


def upload_asset(reservation: dict[str, Any], content: bytes) -> None:
    ops = (reservation.get("attributes") or {}).get("uploadOperations") or []
    if not ops:
        raise RuntimeError("No uploadOperations in reservation")
    for op in ops:
        offset = op.get("offset", 0)
        length = op.get("length", len(content))
        headers = {h["name"]: h["value"] for h in op.get("requestHeaders") or []}
        req = urllib.request.Request(
            op["url"],
            data=content[offset : offset + length],
            headers=headers,
            method=op.get("method", "PUT"),
        )
        with urllib.request.urlopen(req, timeout=180) as res:
            if res.status >= 400:
                raise RuntimeError(f"Asset upload HTTP {res.status}")


def validate_lengths() -> None:
    checks = [
        ("APP_NAME", APP_NAME, 30),
        ("APP_SUBTITLE", APP_SUBTITLE, 30),
        ("KEYWORDS", KEYWORDS, 100),
        ("PROMOTIONAL_TEXT", PROMOTIONAL_TEXT, 170),
        ("DESCRIPTION", DESCRIPTION, 4000),
        ("IAP_DISPLAY_NAME", IAP_DISPLAY_NAME, 30),
        ("IAP_DESCRIPTION", IAP_DESCRIPTION, 55),
    ]
    for label, val, limit in checks:
        if len(val) > limit:
            sys.exit(f"{label} exceeds {limit} chars ({len(val)})")
        print(f"  {label}: {len(val)}/{limit} chars")


def check_ok(label: str, status: int, data: dict[str, Any], ok=(200, 201, 204)) -> None:
    if status not in ok:
        print(f"  ERROR {label} (HTTP {status}): {json.dumps(data, ensure_ascii=False)[:1000]}")
        raise RuntimeError(f"{label} failed (HTTP {status})")


def setup_app_info_and_categories(app_id: str, dry_run: bool) -> str:
    print("\n[1] App情報・カテゴリ・Privacy URL")
    infos = get_all(f"/v1/apps/{app_id}/appInfos")
    editable = [
        i
        for i in infos
        if (i.get("attributes") or {}).get("appStoreState")
        not in {"READY_FOR_SALE", "REPLACED_WITH_NEW_INFO"}
    ] or infos
    app_info_id = editable[0]["id"]

    locs = get_all(f"/v1/appInfos/{app_info_id}/appInfoLocalizations")
    loc = next((x for x in locs if (x.get("attributes") or {}).get("locale") == LOCALE), None)
    if loc:
        attrs = loc.get("attributes") or {}
        print(f"  current name={attrs.get('name')!r} subtitle={attrs.get('subtitle')!r} privacy={attrs.get('privacyPolicyUrl')!r}")
        if not dry_run:
            st, data = api(
                "PATCH",
                f"/v1/appInfoLocalizations/{loc['id']}",
                {
                    "data": {
                        "type": "appInfoLocalizations",
                        "id": loc["id"],
                        "attributes": {
                            "name": APP_NAME,
                            "subtitle": APP_SUBTITLE,
                            "privacyPolicyUrl": PRIVACY_URL,
                        },
                    }
                },
            )
            check_ok("patch appInfoLocalizations", st, data)
            print("  AppInfo localization updated.")

    st, detail = api(
        "GET", f"/v1/appInfos/{app_info_id}?include=primaryCategory,secondaryCategory"
    )
    rels = (detail.get("data") or {}).get("relationships") or {}
    cur_p = ((rels.get("primaryCategory") or {}).get("data") or {}).get("id")
    cur_s = ((rels.get("secondaryCategory") or {}).get("data") or {}).get("id")
    print(f"  current categories: primary={cur_p} secondary={cur_s}")
    if (cur_p != "BOOKS" or cur_s != "LIFESTYLE") and not dry_run:
        st, data = api(
            "PATCH",
            f"/v1/appInfos/{app_info_id}",
            {
                "data": {
                    "type": "appInfos",
                    "id": app_info_id,
                    "relationships": {
                        "primaryCategory": {"data": {"type": "appCategories", "id": "BOOKS"}},
                        "secondaryCategory": {"data": {"type": "appCategories", "id": "LIFESTYLE"}},
                    },
                }
            },
        )
        check_ok("patch categories", st, data)
        print("  Categories set: BOOKS / LIFESTYLE")
    return app_info_id


def setup_content_rights_price_availability_age(app_id: str, app_info_id: str, dry_run: bool) -> list[str]:
    print("\n[2] コンテンツ配信権・価格・配信地域・年齢制限")
    st, app_resp = api("GET", f"/v1/apps/{app_id}")
    cur_cr = ((app_resp.get("data") or {}).get("attributes") or {}).get("contentRightsDeclaration")
    print(f"  contentRightsDeclaration={cur_cr}")
    if cur_cr != "DOES_NOT_USE_THIRD_PARTY_CONTENT" and not dry_run:
        st, data = api(
            "PATCH",
            f"/v1/apps/{app_id}",
            {
                "data": {
                    "type": "apps",
                    "id": app_id,
                    "attributes": {"contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"},
                }
            },
        )
        check_ok("patch contentRights", st, data)
        print("  Content rights set.")

    # Free app price schedule (base JPN)
    base_terr = None
    st, ps = api("GET", f"/v1/apps/{app_id}/appPriceSchedule?include=baseTerritory")
    if st == 200:
        for inc in ps.get("included") or []:
            if inc.get("type") == "territories":
                base_terr = inc.get("id")
    print(f"  appPriceSchedule baseTerritory={base_terr} (HTTP {st})")
    if base_terr != "JPN" and not dry_run:
        points = get_all(f"/v1/apps/{app_id}/appPricePoints?filter[territory]=JPN&limit=200")
        free_pt = next((p for p in points if (p.get("attributes") or {}).get("customerPrice") == "0"), None)
        if not free_pt:
            raise RuntimeError("Could not find 0 JPY app price point")
        st, data = api(
            "POST",
            "/v1/appPriceSchedules",
            {
                "data": {
                    "type": "appPriceSchedules",
                    "relationships": {
                        "app": {"data": {"type": "apps", "id": app_id}},
                        "baseTerritory": {"data": {"type": "territories", "id": "JPN"}},
                        "manualPrices": {"data": [{"type": "appPrices", "id": "${price1}"}]},
                    },
                },
                "included": [
                    {
                        "id": "${price1}",
                        "type": "appPrices",
                        "attributes": {"startDate": None, "endDate": None},
                        "relationships": {
                            "appPricePoint": {
                                "data": {"type": "appPricePoints", "id": free_pt["id"]}
                            }
                        },
                    }
                ],
            },
        )
        check_ok("create appPriceSchedule", st, data)
        print("  App price set to Free (base JPN).")

    # App territories / availability
    territories = [t["id"] for t in get_all("/v1/territories?limit=200")]
    print(f"  total territories from API: {len(territories)}")
    st_av, av_data = api("GET", f"/v2/appAvailabilities/{app_id}")
    print(f"  appAvailabilities GET HTTP {st_av}")
    if st_av == 404 and not dry_run:
        inc_items = []
        rel_items = []
        for idx, code in enumerate(territories):
            tid = f"${{ta-{idx}}}"
            rel_items.append({"type": "territoryAvailabilities", "id": tid})
            inc_items.append(
                {
                    "type": "territoryAvailabilities",
                    "id": tid,
                    "attributes": {"available": True},
                    "relationships": {
                        "territory": {"data": {"type": "territories", "id": code}}
                    },
                }
            )
        st, data = api(
            "POST",
            "/v2/appAvailabilities",
            {
                "data": {
                    "type": "appAvailabilities",
                    "attributes": {"availableInNewTerritories": True},
                    "relationships": {
                        "app": {"data": {"type": "apps", "id": app_id}},
                        "territoryAvailabilities": {"data": rel_items},
                    },
                },
                "included": inc_items,
            },
        )
        if st in (200, 201):
            print(f"  App availability set for {len(territories)} territories.")
        else:
            print(f"  WARNING appAvailabilities POST HTTP {st}: {json.dumps(data, ensure_ascii=False)[:600]}")

    # Age rating (4+) — only patch keys returned by Apple GET
    st, ar = api("GET", f"/v1/appInfos/{app_info_id}/ageRatingDeclaration")
    check_ok("get ageRatingDeclaration", st, ar)
    ar_data = ar.get("data") or {}
    ar_id = ar_data.get("id")
    ar_attrs = ar_data.get("attributes") or {}
    patch_ar: dict[str, Any] = {}
    for k, v in ar_attrs.items():
        if k in AGE_FREQ_NONE and v != "NONE":
            patch_ar[k] = "NONE"
        elif k in AGE_BOOL_FALSE and v is not False:
            patch_ar[k] = False
    print(f"  ageRatingDeclaration keys to update: {len(patch_ar)} ({sorted(patch_ar.keys())})")
    if patch_ar and not dry_run:
        st, data = api(
            "PATCH",
            f"/v1/ageRatingDeclarations/{ar_id}",
            {
                "data": {
                    "type": "ageRatingDeclarations",
                    "id": ar_id,
                    "attributes": patch_ar,
                }
            },
        )
        if st == 200:
            print("  Age rating set (4+).")
        else:
            print(f"  WARNING ageRating patch HTTP {st}: {json.dumps(data, ensure_ascii=False)[:600]}")
            # Retry dropping newly-added keys if any fail validation
            fallback = {
                k: v
                for k, v in patch_ar.items()
                if k not in {"datingAndRelationships", "sharedLocation", "socialMediaAgeRestricted"}
            }
            st2, data2 = api(
                "PATCH",
                f"/v1/ageRatingDeclarations/{ar_id}",
                {
                    "data": {
                        "type": "ageRatingDeclarations",
                        "id": ar_id,
                        "attributes": fallback,
                    }
                },
            )
            check_ok("patch ageRating fallback", st2, data2)
            print("  Age rating fallback set (4+).")

    return territories


def setup_iap(app_id: str, territories: list[str], screenshots_dir: Path | None, dry_run: bool) -> dict[str, Any] | None:
    print(f"\n[3] アプリ内課金 ({IAP_PRODUCT_ID})")
    items = get_all(f"/v1/apps/{app_id}/inAppPurchasesV2?filter[productId]={urllib.parse.quote(IAP_PRODUCT_ID)}")
    iap = next((x for x in items if (x.get("attributes") or {}).get("productId") == IAP_PRODUCT_ID), None)
    if iap:
        print(f"  existing IAP id={iap['id']} state={(iap.get('attributes') or {}).get('state')}")
    else:
        print("  IAP not found; will create.")
        if dry_run:
            return None
        st, created = api(
            "POST",
            "/v2/inAppPurchases",
            {
                "data": {
                    "type": "inAppPurchases",
                    "attributes": {
                        "name": IAP_REFERENCE_NAME,
                        "productId": IAP_PRODUCT_ID,
                        "inAppPurchaseType": "NON_CONSUMABLE",
                        "reviewNote": IAP_REVIEW_NOTE,
                        "familySharable": False,
                    },
                    "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
                }
            },
        )
        check_ok("create IAP", st, created)
        iap = created["data"]
        print(f"  Created IAP id={iap['id']}")

    iap_id = iap["id"]
    if dry_run:
        return iap

    # Localization
    locs = get_all(f"/v2/inAppPurchases/{iap_id}/inAppPurchaseLocalizations")
    ja_loc = next((x for x in locs if (x.get("attributes") or {}).get("locale") == LOCALE), None)
    if ja_loc:
        st, data = api(
            "PATCH",
            f"/v1/inAppPurchaseLocalizations/{ja_loc['id']}",
            {
                "data": {
                    "type": "inAppPurchaseLocalizations",
                    "id": ja_loc["id"],
                    "attributes": {"name": IAP_DISPLAY_NAME, "description": IAP_DESCRIPTION},
                }
            },
        )
        check_ok("patch IAP loc", st, data)
    else:
        st, data = api(
            "POST",
            "/v1/inAppPurchaseLocalizations",
            {
                "data": {
                    "type": "inAppPurchaseLocalizations",
                    "attributes": {
                        "locale": LOCALE,
                        "name": IAP_DISPLAY_NAME,
                        "description": IAP_DESCRIPTION,
                    },
                    "relationships": {
                        "inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": iap_id}}
                    },
                }
            },
        )
        check_ok("create IAP loc", st, data)
    print("  IAP localization ensured.")

    # Price schedule (¥600)
    st_ps, ps_data = api("GET", f"/v2/inAppPurchases/{iap_id}/iapPriceSchedule")
    if st_ps != 200 or not ps_data.get("data"):
        pts = get_all(f"/v2/inAppPurchases/{iap_id}/pricePoints?filter[territory]=JPN&limit=200")
        pt = next((p for p in pts if (p.get("attributes") or {}).get("customerPrice") == IAP_PRICE_JPY), None)
        if not pt:
            raise RuntimeError(f"Could not find {IAP_PRICE_JPY} JPY IAP price point")
        st, data = api(
            "POST",
            "/v1/inAppPurchasePriceSchedules",
            {
                "data": {
                    "type": "inAppPurchasePriceSchedules",
                    "relationships": {
                        "inAppPurchase": {"data": {"type": "inAppPurchases", "id": iap_id}},
                        "baseTerritory": {"data": {"type": "territories", "id": "JPN"}},
                        "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${price1}"}]},
                    },
                },
                "included": [
                    {
                        "id": "${price1}",
                        "type": "inAppPurchasePrices",
                        "attributes": {"startDate": None, "endDate": None},
                        "relationships": {
                            "inAppPurchasePricePoint": {
                                "data": {"type": "inAppPurchasePricePoints", "id": pt["id"]}
                            }
                        },
                    }
                ],
            },
        )
        check_ok("create IAP priceSchedule", st, data)
        print(f"  IAP price set to ¥{IAP_PRICE_JPY}.")
    else:
        print("  IAP price already set.")

    # Availability
    st_av, av_data = api("GET", f"/v2/inAppPurchases/{iap_id}/inAppPurchaseAvailability")
    if st_av != 200 or not av_data.get("data"):
        codes = territories or ["JPN"]
        st, data = api(
            "POST",
            "/v1/inAppPurchaseAvailabilities",
            {
                "data": {
                    "type": "inAppPurchaseAvailabilities",
                    "attributes": {"availableInNewTerritories": True},
                    "relationships": {
                        "inAppPurchase": {"data": {"type": "inAppPurchases", "id": iap_id}},
                        "availableTerritories": {
                            "data": [{"type": "territories", "id": c} for c in codes]
                        },
                    },
                }
            },
        )
        check_ok("create IAP availability", st, data)
        print(f"  IAP availability set ({len(codes)} territories).")
    else:
        print("  IAP availability already set.")

    # Review screenshot
    shot_path = screenshots_dir / "iap_review" / "plus_sheet.png" if screenshots_dir else None
    st_rs, rs_data = api("GET", f"/v2/inAppPurchases/{iap_id}/appStoreReviewScreenshot")
    rs_state = ((rs_data.get("data") or {}).get("attributes") or {}).get("assetDeliveryState", {}).get("state")
    if rs_state and rs_state != "AWAITING_UPLOAD":
        print(f"  IAP review screenshot already exists (state={rs_state}).")
    elif shot_path and shot_path.is_file():
        content = shot_path.read_bytes()
        st, resv = api(
            "POST",
            "/v1/inAppPurchaseAppStoreReviewScreenshots",
            {
                "data": {
                    "type": "inAppPurchaseAppStoreReviewScreenshots",
                    "attributes": {"fileName": shot_path.name, "fileSize": len(content)},
                    "relationships": {
                        "inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": iap_id}}
                    },
                }
            },
        )
        check_ok("reserve IAP screenshot", st, resv)
        r_data = resv["data"]
        upload_asset(r_data, content)
        st, fin = api(
            "PATCH",
            f"/v1/inAppPurchaseAppStoreReviewScreenshots/{r_data['id']}",
            {
                "data": {
                    "type": "inAppPurchaseAppStoreReviewScreenshots",
                    "id": r_data["id"],
                    "attributes": {
                        "uploaded": True,
                        "sourceFileChecksum": hashlib.md5(content).hexdigest(),
                    },
                }
            },
        )
        check_ok("commit IAP screenshot", st, fin)
        print(f"  IAP review screenshot uploaded ({shot_path.name}).")
    else:
        print("  WARNING: IAP review screenshot not found; skipping.")

    st_f, fresh = api("GET", f"/v2/inAppPurchases/{iap_id}")
    if st_f == 200 and fresh.get("data"):
        iap = fresh["data"]
        print(f"  IAP refreshed state={(iap.get('attributes') or {}).get('state')}")
    return iap


def setup_version_metadata_screenshots_build(
    app_id: str,
    version_str: str,
    build_number: str,
    screenshots_dir: Path | None,
    replace_screenshots: bool,
    dry_run: bool,
) -> str:
    print(f"\n[4] App Store バージョン {version_str}・掲載文・スクショ・Build {build_number}・審査情報")
    versions = get_all(f"/v1/apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=50")
    editable = [
        v for v in versions if (v.get("attributes") or {}).get("appStoreState") in EDITABLE_STATES
    ]
    if editable:
        ver = editable[0]
        vid = ver["id"]
        attrs = ver.get("attributes") or {}
        print(f"  editable version id={vid} current={attrs.get('versionString')} state={attrs.get('appStoreState')}")
        if not dry_run:
            st, data = api(
                "PATCH",
                f"/v1/appStoreVersions/{vid}",
                {
                    "data": {
                        "type": "appStoreVersions",
                        "id": vid,
                        "attributes": {
                            "versionString": version_str,
                            "copyright": ASC_COPYRIGHT,
                            "releaseType": "AFTER_APPROVAL",
                        },
                    }
                },
            )
            check_ok("patch appStoreVersion", st, data)
            print(f"  Version patched to {version_str} (AFTER_APPROVAL, copyright={ASC_COPYRIGHT}).")
    else:
        print("  No editable version found; will create.")
        if dry_run:
            return ""
        st, created = api(
            "POST",
            "/v1/appStoreVersions",
            {
                "data": {
                    "type": "appStoreVersions",
                    "attributes": {
                        "platform": "IOS",
                        "versionString": version_str,
                        "copyright": ASC_COPYRIGHT,
                        "releaseType": "AFTER_APPROVAL",
                    },
                    "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
                }
            },
        )
        check_ok("create appStoreVersion", st, created)
        vid = created["data"]["id"]

    if dry_run:
        return vid

    # Version localization
    locs = get_all(f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations")
    loc = next((x for x in locs if (x.get("attributes") or {}).get("locale") == LOCALE), None)
    loc_attrs = {
        "description": DESCRIPTION,
        "keywords": KEYWORDS,
        "promotionalText": PROMOTIONAL_TEXT,
        "supportUrl": SUPPORT_URL,
        "marketingUrl": MARKETING_URL,
    }
    if loc:
        st, data = api(
            "PATCH",
            f"/v1/appStoreVersionLocalizations/{loc['id']}",
            {
                "data": {
                    "type": "appStoreVersionLocalizations",
                    "id": loc["id"],
                    "attributes": loc_attrs,
                }
            },
        )
        check_ok("patch version localization", st, data)
        loc_id = loc["id"]
    else:
        st, data = api(
            "POST",
            "/v1/appStoreVersionLocalizations",
            {
                "data": {
                    "type": "appStoreVersionLocalizations",
                    "attributes": {"locale": LOCALE, **loc_attrs},
                    "relationships": {
                        "appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}
                    },
                }
            },
        )
        check_ok("create version localization", st, data)
        loc_id = data["data"]["id"]
    print("  Version localization updated.")

    # Screenshots
    if screenshots_dir and screenshots_dir.is_dir():
        sets = get_all(f"/v1/appStoreVersionLocalizations/{loc_id}/appScreenshotSets")
        by_type = {(s.get("attributes") or {}).get("screenshotDisplayType"): s for s in sets}
        for display_type, sub in SCREENSHOT_SETS.items():
            folder = screenshots_dir / sub
            images = sorted(folder.glob("*.png")) if folder.is_dir() else []
            if not images:
                print(f"  WARNING: no screenshots in {folder}")
                continue
            sset = by_type.get(display_type)
            if sset:
                existing = get_all(f"/v1/appScreenshotSets/{sset['id']}/appScreenshots")
                if existing and not replace_screenshots:
                    print(f"  {display_type}: already has {len(existing)} screenshot(s); skipping.")
                    continue
                for shot in existing:
                    api("DELETE", f"/v1/appScreenshots/{shot['id']}")
            else:
                st, created_set = api(
                    "POST",
                    "/v1/appScreenshotSets",
                    {
                        "data": {
                            "type": "appScreenshotSets",
                            "attributes": {"screenshotDisplayType": display_type},
                            "relationships": {
                                "appStoreVersionLocalization": {
                                    "data": {"type": "appStoreVersionLocalizations", "id": loc_id}
                                }
                            },
                        }
                    },
                )
                check_ok(f"create screenshot set {display_type}", st, created_set)
                sset = created_set["data"]

            for img_path in images:
                content = img_path.read_bytes()
                st, resv = api(
                    "POST",
                    "/v1/appScreenshots",
                    {
                        "data": {
                            "type": "appScreenshots",
                            "attributes": {"fileName": img_path.name, "fileSize": len(content)},
                            "relationships": {
                                "appScreenshotSet": {
                                    "data": {"type": "appScreenshotSets", "id": sset["id"]}
                                }
                            },
                        }
                    },
                )
                check_ok(f"reserve screenshot {img_path.name}", st, resv)
                r_data = resv["data"]
                upload_asset(r_data, content)
                st, fin = api(
                    "PATCH",
                    f"/v1/appScreenshots/{r_data['id']}",
                    {
                        "data": {
                            "type": "appScreenshots",
                            "id": r_data["id"],
                            "attributes": {
                                "uploaded": True,
                                "sourceFileChecksum": hashlib.md5(content).hexdigest(),
                            },
                        }
                    },
                )
                check_ok(f"commit screenshot {img_path.name}", st, fin)
            print(f"  {display_type}: uploaded {len(images)} screenshots.")

    # Attach build
    q = urllib.parse.urlencode(
        {"filter[app]": app_id, "filter[version]": str(build_number), "limit": "5"}
    )
    st, builds = api("GET", f"/v1/builds?{q}")
    check_ok("get builds", st, builds)
    b = next(
        (x for x in (builds.get("data") or []) if str((x.get("attributes") or {}).get("version")) == str(build_number)),
        None,
    )
    if not b:
        raise RuntimeError(f"Build {build_number} not found")
    b_state = (b.get("attributes") or {}).get("processingState")
    if b_state != "VALID":
        raise RuntimeError(f"Build {build_number} processingState={b_state}")
    st, data = api(
        "PATCH",
        f"/v1/appStoreVersions/{vid}/relationships/build",
        {"data": {"type": "builds", "id": b["id"]}},
    )
    check_ok("attach build", st, data)
    print(f"  Attached build {build_number} (id={b['id']}, state={b_state}).")

    # App Store Review Detail
    rd_attrs = {**REVIEW_CONTACT, "notes": REVIEW_NOTES}
    st_rd, rd = api("GET", f"/v1/appStoreVersions/{vid}/appStoreReviewDetail")
    if st_rd == 200 and rd.get("data"):
        rd_id = rd["data"]["id"]
        st, data = api(
            "PATCH",
            f"/v1/appStoreReviewDetails/{rd_id}",
            {"data": {"type": "appStoreReviewDetails", "id": rd_id, "attributes": rd_attrs}},
        )
        check_ok("patch reviewDetail", st, data)
    else:
        st, data = api(
            "POST",
            "/v1/appStoreReviewDetails",
            {
                "data": {
                    "type": "appStoreReviewDetails",
                    "attributes": rd_attrs,
                    "relationships": {
                        "appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}
                    },
                }
            },
        )
        check_ok("create reviewDetail", st, data)
    print("  App Store Review Detail saved.")
    return vid


def submit_for_review(app_id: str, version_id: str, iap: dict[str, Any] | None) -> tuple[bool, str]:
    print("\n[5] App Store 審査提出")
    subs = get_all(f"/v1/apps/{app_id}/reviewSubmissions?filter[platform]=IOS&limit=20")
    sub_id = next(
        (
            s["id"]
            for s in subs
            if (s.get("attributes") or {}).get("state") in {"READY_FOR_REVIEW", "UNRESOLVED_ISSUES"}
        ),
        None,
    )
    if sub_id:
        print(f"  Reusing submission draft id={sub_id}")
    else:
        st, created = api(
            "POST",
            "/v1/reviewSubmissions",
            {
                "data": {
                    "type": "reviewSubmissions",
                    "attributes": {"platform": "IOS"},
                    "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
                }
            },
        )
        check_ok("create reviewSubmission", st, created)
        sub_id = created["data"]["id"]
        print(f"  Created reviewSubmission id={sub_id}")

    existing_items = get_all(
        f"/v1/reviewSubmissions/{sub_id}/items?include=appStoreVersion&limit=50"
    )
    has_ver = any(
        (((it.get("relationships") or {}).get("appStoreVersion") or {}).get("data") or {}).get("id")
        == version_id
        and (it.get("attributes") or {}).get("state") != "REMOVED"
        for it in existing_items
    )
    if not has_ver:
        st, data = api(
            "POST",
            "/v1/reviewSubmissionItems",
            {
                "data": {
                    "type": "reviewSubmissionItems",
                    "relationships": {
                        "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub_id}},
                        "appStoreVersion": {"data": {"type": "appStoreVersions", "id": version_id}},
                    },
                }
            },
        )
        check_ok("add appStoreVersion item", st, data)
        print("  Added appStoreVersion to submission.")

    if iap is not None:
        iap_state = (iap.get("attributes") or {}).get("state")
        has_iap = any(
            (((it.get("relationships") or {}).get("inAppPurchaseV2") or {}).get("data") or {}).get("id")
            == iap["id"]
            and (it.get("attributes") or {}).get("state") != "REMOVED"
            for it in existing_items
        )
        if not has_iap and iap_state in {"READY_TO_SUBMIT", "WAITING_FOR_REVIEW"}:
            st, data = api(
                "POST",
                "/v1/reviewSubmissionItems",
                {
                    "data": {
                        "type": "reviewSubmissionItems",
                        "relationships": {
                            "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub_id}},
                            "inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": iap["id"]}},
                        },
                    }
                },
            )
            if st in (200, 201):
                print(f"  Added IAP {IAP_PRODUCT_ID} to submission.")
            else:
                print(f"  WARNING adding IAP item HTTP {st}: {json.dumps(data, ensure_ascii=False)[:600]}")
        else:
            print(f"  IAP inclusion skipped (state={iap_state}, already={has_iap}).")

    st, sub_resp = api(
        "PATCH",
        f"/v1/reviewSubmissions/{sub_id}",
        {
            "data": {
                "type": "reviewSubmissions",
                "id": sub_id,
                "attributes": {"submitted": True},
            }
        },
    )
    if st == 200:
        state = ((sub_resp.get("data") or {}).get("attributes") or {}).get("state")
        print(f"  SUBMITTED! submission={sub_id} state={state}")
        return True, str(state)

    print(f"  SUBMISSION BLOCKED (HTTP {st}):")
    print(json.dumps(sub_resp, ensure_ascii=False, indent=2)[:2000])
    return False, f"BLOCKED_HTTP_{st}"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", default="0.6.0")
    parser.add_argument("--build", default="5")
    parser.add_argument("--screenshots-dir", default="")
    parser.add_argument("--replace-screenshots", action="store_true")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--skip-submit", action="store_true")
    parser.add_argument("--submit-only", action="store_true")
    args = parser.parse_args()

    print("=== Hongoyomi App Store Connect Release Setup ===")
    validate_lengths()
    ss_dir = Path(args.screenshots_dir) if args.screenshots_dir else None

    if args.submit_only:
        versions = get_all(f"/v1/apps/{APP_ID}/appStoreVersions?filter[platform]=IOS&limit=20")
        ver = next(
            (v for v in versions if (v.get("attributes") or {}).get("appStoreState") in EDITABLE_STATES),
            None,
        )
        if not ver:
            sys.exit("No editable version found.")
        items = get_all(f"/v1/apps/{APP_ID}/inAppPurchasesV2?filter[productId]={urllib.parse.quote(IAP_PRODUCT_ID)}")
        iap = next((x for x in items if (x.get("attributes") or {}).get("productId") == IAP_PRODUCT_ID), None)
        ok, state = submit_for_review(APP_ID, ver["id"], iap)
        print(f"\n=== FINAL STATE: submitted={ok} state={state} ===")
        return

    app_info_id = setup_app_info_and_categories(APP_ID, args.dry_run)
    territories = setup_content_rights_price_availability_age(APP_ID, app_info_id, args.dry_run)
    iap = setup_iap(APP_ID, territories, ss_dir, args.dry_run)
    version_id = setup_version_metadata_screenshots_build(
        APP_ID,
        args.version,
        str(args.build),
        ss_dir,
        args.replace_screenshots,
        args.dry_run,
    )

    if args.dry_run or args.skip_submit:
        print("\n=== SETUP COMPLETE (submission skipped) ===")
        return

    ok, state = submit_for_review(APP_ID, version_id, iap)
    print(f"\n=== FINAL STATE: submitted={ok} state={state} ===")
    if not ok:
        sys.exit(2)


if __name__ == "__main__":
    main()
