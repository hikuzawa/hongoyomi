# -*- coding: utf-8 -*-
"""Fetches App Store provisioning profiles for Hongoyomi (and optionally
HongoyomiWidgetExtension when App Group + widget profile are ready).

Environment variables:
    APPSTORE_API_KEY_ID / APPSTORE_ISSUER_ID / APPSTORE_API_PRIVATE_KEY
    BUNDLE_ID (default: com.hikuzawa.hongoyomi)
    WIDGET_BUNDLE_ID (default: com.hikuzawa.hongoyomi.HongoyomiWidget)
    APP_GROUP_ID (default: group.com.hikuzawa.hongoyomi)
    WIDGET_MODE (auto | required | disabled, default: auto)
"""
import base64
import hashlib
import json
import os
import plistlib
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

KEY_ID = os.environ["APPSTORE_API_KEY_ID"]
ISSUER_ID = os.environ["APPSTORE_ISSUER_ID"]
RAW_PRIVATE_KEY = os.environ["APPSTORE_API_PRIVATE_KEY"]
BUNDLE_ID = os.environ.get("BUNDLE_ID", "com.hikuzawa.hongoyomi")
WIDGET_BUNDLE_ID = os.environ.get(
    "WIDGET_BUNDLE_ID", "com.hikuzawa.hongoyomi.HongoyomiWidget"
)
APP_GROUP_ID = os.environ.get("APP_GROUP_ID", "group.com.hikuzawa.hongoyomi")
WIDGET_MODE = os.environ.get("WIDGET_MODE", "auto").strip().lower()
CERT_SHA1 = os.environ.get("CERT_SHA1", "").strip().upper()


def normalize_private_key(raw: str) -> str:
    value = raw.strip().replace("\\n", "\n")
    if "BEGIN PRIVATE KEY" in value:
        return value + ("\n" if not value.endswith("\n") else "")
    decoded = base64.b64decode(value).decode("utf-8").strip()
    if "BEGIN PRIVATE KEY" in decoded:
        return decoded + "\n"
    return value


PRIVATE_KEY = normalize_private_key(RAW_PRIVATE_KEY)


def _b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def _der_to_raw_es256(der: bytes) -> bytes:
    if len(der) < 8 or der[0] != 0x30:
        raise ValueError("Invalid DER ECDSA signature header")
    idx = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7F)
    if der[idx] != 0x02:
        raise ValueError("Invalid DER integer tag for r")
    r_len = der[idx + 1]
    r_bytes = der[idx + 2 : idx + 2 + r_len]
    idx += 2 + r_len
    if der[idx] != 0x02:
        raise ValueError("Invalid DER integer tag for s")
    s_len = der[idx + 1]
    s_bytes = der[idx + 2 : idx + 2 + s_len]
    return int.from_bytes(r_bytes, "big").to_bytes(32, "big") + int.from_bytes(
        s_bytes, "big"
    ).to_bytes(32, "big")


def token() -> str:
    now = int(time.time())
    header = {"alg": "ES256", "kid": KEY_ID, "typ": "JWT"}
    payload = {
        "iss": ISSUER_ID,
        "iat": now,
        "exp": now + 1200,
        "aud": "appstoreconnect-v1",
    }
    header_b64 = _b64url(
        json.dumps(header, separators=(",", ":"), sort_keys=True).encode("utf-8")
    )
    payload_b64 = _b64url(
        json.dumps(payload, separators=(",", ":"), sort_keys=True).encode("utf-8")
    )
    signing_input = f"{header_b64}.{payload_b64}"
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


class AscHttpError(RuntimeError):
    def __init__(self, code: int, body: str) -> None:
        super().__init__(f"App Store Connect API returned {code}: {body[:300]}")
        self.code = code
        self.body = body


def request_json(method: str, path: str, body: dict | None = None) -> dict:
    last_err = None
    data = json.dumps(body).encode("utf-8") if body is not None else None
    for attempt in range(1, 5):
        headers = {"Authorization": f"Bearer {token()}"}
        if data is not None:
            headers["Content-Type"] = "application/json"
        req = urllib.request.Request(
            f"https://api.appstoreconnect.apple.com{path}",
            data=data,
            headers=headers,
            method=method,
        )
        try:
            with urllib.request.urlopen(req, timeout=30) as res:
                raw = res.read()
                return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as e:
            err_body = e.read().decode("utf-8", "replace")
            raise AscHttpError(e.code, err_body) from e
        except Exception as e:
            last_err = e
            print(f"Network retry {attempt}/4 for {method} {path}: {e}", flush=True)
            time.sleep(attempt * 3)
    sys.exit(f"Failed to contact App Store Connect API after retries: {last_err}")


def get(path: str) -> dict:
    try:
        return request_json("GET", path)
    except AscHttpError as e:
        sys.exit(str(e))


def profile_cert_sha1s(parsed_plist: dict) -> set[str]:
    result: set[str] = set()
    for cert_der in parsed_plist.get("DeveloperCertificates") or []:
        if isinstance(cert_der, (bytes, bytearray)):
            result.add(hashlib.sha1(cert_der).hexdigest().upper())
    return result


def parse_profile_plist(profile_bytes: bytes) -> dict:
    start = profile_bytes.find(b"<?xml")
    if start == -1:
        start = profile_bytes.find(b"<plist")
    end = profile_bytes.rfind(b"</plist>")
    if start == -1 or end == -1:
        raise ValueError("Could not locate XML plist inside .mobileprovision")
    return plistlib.loads(profile_bytes[start : end + len(b"</plist>")])


def find_profile(
    profiles: list[dict],
    bundle_map: dict[str, str],
    bundle_id: str,
    name_hint: str,
    cert_sha1: str = "",
) -> dict | None:
    candidates = []
    for p in profiles:
        attrs = p.get("attributes", {})
        if attrs.get("profileType") != "IOS_APP_STORE":
            continue
        if attrs.get("profileState") != "ACTIVE":
            continue
        rel = (p.get("relationships", {}).get("bundleId", {}).get("data") or {})
        if bundle_map.get(rel.get("id")) != bundle_id:
            continue
        if cert_sha1:
            content = base64.b64decode(attrs["profileContent"])
            sha1s = profile_cert_sha1s(parse_profile_plist(content))
            if cert_sha1 not in sha1s:
                print(
                    f"Skipping stale profile [{bundle_id}]: {attrs.get('name')} "
                    f"(certs={sorted(sha1s)}, expected={cert_sha1})"
                )
                continue
        candidates.append(p)
    if not candidates:
        return None
    return next(
        (p for p in candidates if p["attributes"]["name"] == name_hint),
        candidates[0],
    )


def find_bundle_id_resource(bundle_id: str) -> dict | None:
    encoded_id = urllib.parse.quote(bundle_id, safe="")
    bundle_resp = get(f"/v1/bundleIds?filter[identifier]={encoded_id}&limit=20")
    return next(
        (
            item
            for item in bundle_resp.get("data", [])
            if item.get("attributes", {}).get("identifier") == bundle_id
        ),
        None,
    )


def create_profile_for_cert(
    bundle_id: str, cert_sha1: str, base_name: str
) -> dict:
    bundle_item = find_bundle_id_resource(bundle_id)
    if bundle_item is None:
        sys.exit(f"App Store Connect 上に Bundle ID `{bundle_id}` が見つかりません。")

    certs_resp = get("/v1/certificates?limit=200")
    cert_item = None
    for item in certs_resp.get("data", []):
        content_b64 = item.get("attributes", {}).get("certificateContent") or ""
        if not content_b64:
            continue
        sha1 = hashlib.sha1(base64.b64decode(content_b64)).hexdigest().upper()
        if sha1 == cert_sha1:
            cert_item = item
            break
    if cert_item is None:
        sys.exit(
            f"App Store Connect 上に SHA-1 `{cert_sha1}` と一致する配布証明書が見つかりません。"
        )

    candidates = [
        f"{base_name} {cert_sha1[:6]}",
        f"{base_name} {cert_sha1[:6]}-{int(time.time()) % 10000}",
    ]
    for idx, profile_name in enumerate(candidates):
        payload = {
            "data": {
                "type": "profiles",
                "attributes": {
                    "name": profile_name,
                    "profileType": "IOS_APP_STORE",
                },
                "relationships": {
                    "bundleId": {
                        "data": {"type": "bundleIds", "id": bundle_item["id"]}
                    },
                    "certificates": {
                        "data": [{"type": "certificates", "id": cert_item["id"]}]
                    },
                },
            }
        }
        try:
            resp = request_json("POST", "/v1/profiles", payload)
            print(
                f"Created profile [{bundle_id}]: {profile_name} "
                f"(cert={cert_sha1[:10]}...)"
            )
            return resp["data"]
        except AscHttpError as e:
            if e.code in (409, 422) and idx == 0:
                print(
                    f"Profile name `{profile_name}` conflict (HTTP {e.code}); retrying with unique suffix."
                )
                continue
            if e.code == 403:
                sys.exit(
                    f"APIキーにプロファイル作成権限がありません (HTTP 403)。"
                    f"Apple Developer Portal で `{bundle_id}` の App Store プロファイルを "
                    f"証明書 `{cert_sha1}` で再発行してください。\n{e.body[:300]}"
                )
            sys.exit(
                f"`{bundle_id}` のプロファイル自動作成に失敗しました (HTTP {e.code})。\n"
                f"Apple Developer Portal で証明書 `{cert_sha1}` を選んで再発行してください。\n"
                f"{e.body[:300]}"
            )
    sys.exit(f"`{bundle_id}` のプロファイル自動作成に失敗しました。")


def install_profile(target: dict, bundle_id: str) -> tuple[str, str, str, list[str]]:
    attrs = target["attributes"]
    content = base64.b64decode(attrs["profileContent"])
    uuid = attrs["uuid"]
    name = attrs["name"]
    parsed = parse_profile_plist(content)
    team_ids = parsed.get("TeamIdentifier") or []
    team_id = team_ids[0] if team_ids else ""
    entitlements = parsed.get("Entitlements") or {}
    groups = entitlements.get("com.apple.security.application-groups") or []
    if isinstance(groups, str):
        groups = [groups]

    folder = os.path.expanduser("~/Library/MobileDevice/Provisioning Profiles")
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, f"{uuid}.mobileprovision")
    with open(path, "wb") as f:
        f.write(content)

    print(
        f"Installed [{bundle_id}]: {name} ({uuid}) team={team_id} "
        f"app_groups={groups} -> {path}"
    )
    return name, uuid, team_id, list(groups)


def append_summary(text: str) -> None:
    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_path:
        with open(summary_path, "a", encoding="utf-8") as f:
            f.write(text + "\n")


def main() -> None:
    if "--check-auth" in sys.argv[1:]:
        get("/v1/apps?limit=1")
        print("App Store Connect auth OK")
        return

    if WIDGET_MODE not in {"auto", "required", "disabled"}:
        sys.exit(f"Invalid WIDGET_MODE: {WIDGET_MODE}")

    payload = get("/v1/profiles?limit=200&include=bundleId")
    profiles = payload.get("data", [])
    bundle_map = {
        item["id"]: item["attributes"]["identifier"]
        for item in payload.get("included", [])
        if item.get("type") == "bundleIds"
    }

    main_target = find_profile(
        profiles, bundle_map, BUNDLE_ID, "Hongoyomi App Store", CERT_SHA1
    )
    if main_target is None and CERT_SHA1:
        print(
            f"No ACTIVE profile for [{BUNDLE_ID}] matches cert {CERT_SHA1}; creating one via ASC API."
        )
        main_target = create_profile_for_cert(
            BUNDLE_ID, CERT_SHA1, "Hongoyomi App Store CI"
        )
    if main_target is None:
        sys.exit(
            f"{BUNDLE_ID} 向けの ACTIVE な IOS_APP_STORE プロファイルが見つかりません。"
        )
    main_name, main_uuid, team_id, main_groups = install_profile(
        main_target, BUNDLE_ID
    )
    if not team_id:
        sys.exit("メインプロファイルから TeamIdentifier を取得できませんでした。")

    include_widget = False
    widget_name = ""
    widget_uuid = ""
    reasons: list[str] = []

    if WIDGET_MODE != "disabled":
        widget_target = find_profile(
            profiles,
            bundle_map,
            WIDGET_BUNDLE_ID,
            "Hongoyomi Widget App Store",
            CERT_SHA1,
        )
        if widget_target is None and CERT_SHA1 and APP_GROUP_ID in main_groups:
            if find_bundle_id_resource(WIDGET_BUNDLE_ID) is not None:
                print(
                    f"No ACTIVE profile for [{WIDGET_BUNDLE_ID}] matches cert {CERT_SHA1}; creating one via ASC API."
                )
                widget_target = create_profile_for_cert(
                    WIDGET_BUNDLE_ID, CERT_SHA1, "Hongoyomi Widget App Store CI"
                )
        if widget_target is None:
            reasons.append(
                f"`{WIDGET_BUNDLE_ID}` の ACTIVE な App Store プロファイルが見つかりません。"
            )
        else:
            w_name, w_uuid, _, widget_groups = install_profile(
                widget_target, WIDGET_BUNDLE_ID
            )
            if APP_GROUP_ID not in widget_groups:
                reasons.append(
                    f"`{WIDGET_BUNDLE_ID}` のプロファイルに App Group `{APP_GROUP_ID}` が含まれていません。"
                )
            if APP_GROUP_ID not in main_groups:
                reasons.append(
                    f"`{BUNDLE_ID}` のプロファイルに App Group `{APP_GROUP_ID}` が含まれていません。"
                )
            if not reasons:
                include_widget = True
                widget_name = w_name
                widget_uuid = w_uuid

        if not include_widget and WIDGET_MODE == "required":
            sys.exit(
                "WidgetKit ビルドに必要なプロビジョニング設定が不足しています:\n- "
                + "\n- ".join(reasons)
            )

    if include_widget:
        append_summary(
            f"### 署名プロファイル確認\n"
            f"- 本体: `{main_name}` (`{BUNDLE_ID}`)\n"
            f"- WidgetKit: `{widget_name}` (`{WIDGET_BUNDLE_ID}`)\n"
            f"- App Group: `{APP_GROUP_ID}` 有効（WidgetKit 同梱）"
        )
    elif WIDGET_MODE == "disabled":
        append_summary(
            f"### 署名プロファイル確認\n"
            f"- 本体: `{main_name}` (`{BUNDLE_ID}`)\n"
            f"- WidgetKit: 無効指定 (`widget_mode=disabled`)"
        )
    else:
        reason_lines = "\n".join(f"  - {r}" for r in reasons)
        append_summary(
            f"### 署名プロファイル確認（WidgetKit なしで継続）\n"
            f"- 本体: `{main_name}` (`{BUNDLE_ID}`) / Team `{team_id}`\n"
            f"- WidgetKit スキップ理由:\n{reason_lines}\n"
            f"- WidgetKit を有効化する手順（Apple Developer Portal）:\n"
            f"  1. Identifiers → App Groups で `{APP_GROUP_ID}` を作成\n"
            f"  2. Identifiers で `{BUNDLE_ID}` に App Groups (`{APP_GROUP_ID}`) を有効化\n"
            f"  3. Identifiers で App ID `{WIDGET_BUNDLE_ID}` を作成し App Groups (`{APP_GROUP_ID}`) を有効化\n"
            f"  4. Profiles で `{BUNDLE_ID}` と `{WIDGET_BUNDLE_ID}` の App Store プロファイルを再発行\n"
            f"  5. `iOS TestFlight` ワークフローを再実行（`widget_mode=auto` または `required`）"
        )

    github_env = os.environ.get("GITHUB_ENV")
    if github_env:
        with open(github_env, "a", encoding="utf-8") as f:
            f.write(f"TEAM_ID={team_id}\n")
            f.write(f"PROFILE_NAME={main_name}\n")
            f.write(f"PROFILE_UUID={main_uuid}\n")
            f.write(f"INCLUDE_WIDGET={'true' if include_widget else 'false'}\n")
            f.write(f"WIDGET_PROFILE_NAME={widget_name}\n")
            f.write(f"WIDGET_PROFILE_UUID={widget_uuid}\n")


if __name__ == "__main__":
    main()
