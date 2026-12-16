#!/usr/bin/env python3
"""
Официальный нативный генератор JWT токенов для Apple App Store Connect API (RFC 7515 ES256 / IEEE P1363 standard).
"""
import os, sys, base64, json, urllib.request, urllib.error, subprocess, time
from pathlib import Path

key_id     = os.environ.get("APPSTORE_KEY_ID", "").strip()
issuer_id  = os.environ.get("APPSTORE_ISSUER_ID", "").strip()
key_path   = os.environ.get("AUTH_KEY_PATH", "").strip()
runner_tmp = Path(os.environ.get("RUNNER_TEMP", "/tmp"))
github_env = os.environ.get("GITHUB_ENV", "/tmp/env")

if not key_id or not issuer_id or not key_path:
    print("❌ Ошибка: не заданы переменные API ключа!")
    sys.exit(1)

try:
    from cryptography.hazmat.primitives import serialization, hashes
    from cryptography.hazmat.primitives.asymmetric import ec, utils
except ImportError:
    subprocess.run([sys.executable, "-m", "pip", "install", "--break-system-packages", "cryptography"], check=True)
    from cryptography.hazmat.primitives import serialization, hashes
    from cryptography.hazmat.primitives.asymmetric import ec, utils

# Читаем .p8 ключ
with open(key_path, "rb") as f:
    key_bytes = f.read().replace(b"\r\n", b"\n").replace(b"\r", b"\n").strip()
    pk = serialization.load_pem_private_key(key_bytes, password=None)

def base64url_encode(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b'=').decode('utf-8')

# Генерируем RFC 7515 JWS ES256 токен вручную для 100% совместимости с Apple API
now = int(time.time())
header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
payload = {
    "iss": issuer_id,
    "iat": now - 10,
    "exp": now + 1100,
    "aud": "appstoreconnect-v1"
}

header_b64 = base64url_encode(json.dumps(header, separators=(',', ':')).encode('utf-8'))
payload_b64 = base64url_encode(json.dumps(payload, separators=(',', ':')).encode('utf-8'))

signing_input = f"{header_b64}.{payload_b64}".encode('utf-8')

# DER подпись из cryptography
der_signature = pk.sign(signing_input, ec.ECDSA(hashes.SHA256()))

# Конвертируем DER подпись (ASN.1) в формат IEEE P1363 (ровно 64 байта R+S), требуемый Apple API
r, s = utils.decode_dss_signature(der_signature)
raw_signature = r.to_bytes(32, byteorder='big') + s.to_bytes(32, byteorder='big')
sig_b64 = base64url_encode(raw_signature)

token = f"{header_b64}.{payload_b64}.{sig_b64}"

def api_request(method, path, body=None):
    url = f"https://api.appstoreconnect.apple.com/v1{path}"
    data = json.dumps(body).encode("utf-8") if body else None
    req = urllib.request.Request(
        url,
        data=data,
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json"
        },
        method=method
    )
    try:
        with urllib.request.urlopen(req) as r:
            if r.status == 204:
                return {"status": "success"}
            res_content = r.read()
            if not res_content or not res_content.strip():
                return {"status": "success"}
            return json.loads(res_content)
    except urllib.error.HTTPError as e:
        err_b = e.read().decode("utf-8", errors="ignore")
        print(f"⚠️ Apple API Answer [{e.code}]: {err_b}")
        return {"error_code": e.code, "body": err_b}

print("🔑 [1/4] Генерация локальной парной пары ключей и CSR...")
csr_key_path = Path(runner_tmp) / "dist.key"
csr_path = Path(runner_tmp) / "dist.csr"

subprocess.run(["openssl", "genrsa", "-out", str(csr_key_path), "2048"], check=True)
subprocess.run([
    "openssl", "req", "-new", "-key", str(csr_key_path),
    "-out", str(csr_path), "-subj", "/CN=iOS Distribution/O=ArmenianBible/C=US"
], check=True)

csr_raw = csr_path.read_text()
csr_pem = csr_raw.replace("-----BEGIN CERTIFICATE REQUEST-----", "").replace("-----END CERTIFICATE REQUEST-----", "").replace("\r", "").replace("\n", "").strip()

print("🍎 [2/4] Запрос на создание iOS Distribution сертификата в Apple...")
create_payload = {
    "data": {
        "type": "certificates",
        "attributes": {
            "certificateType": "IOS_DISTRIBUTION",
            "csrContent": csr_pem
        }
    }
}

res = api_request("POST", "/certificates", create_payload)

cer_b64 = None
if "data" in res and "attributes" in res["data"]:
    cer_b64 = res["data"]["attributes"]["certificateContent"]
    print("✅ Сертификат подписи успешно сгенерирован Apple API!")
else:
    print("⚠️ Лимит сертификатов исчерпан. Выполняем авто-освобождение слота через API...")
    certs_res = api_request("GET", "/certificates?filter[certificateType]=IOS_DISTRIBUTION")
    if not certs_res.get("data"):
        certs_res = api_request("GET", "/certificates?filter[certificateType]=DISTRIBUTION")
        
    for old_cert in certs_res.get("data", []):
        cert_id = old_cert["id"]
        print(f"🗑 Авто-отзыв старого сертификата {cert_id}...")
        api_request("DELETE", f"/certificates/{cert_id}")
        
    print("🔄 Повторная генерация свежего сертификата подписи...")
    res_retry = api_request("POST", "/certificates", create_payload)
    if "data" in res_retry and "attributes" in res_retry["data"]:
        cer_b64 = res_retry["data"]["attributes"]["certificateContent"]
        print("✅ Свежий сертификат подписи успешно сгенерирован!")

if cer_b64:
    # Сохраняем .cer и собираем .p12
    cer_path = runner_tmp / "dist.cer"
    p12_path = runner_tmp / "dist.p12"
    cer_path.write_bytes(base64.b64decode(cer_b64))
    
    # Конвертируем DER сертификат в PEM
    subprocess.run([
        "openssl", "x509", "-inform", "DER", "-in", str(cer_path), "-out", str(runner_tmp / "dist.pem")
    ], check=True)
    
    # Собираем .p12 через openssl (используем -legacy для совместимости OpenSSL 3.x с macOS Keychain)
    p12_cmd = [
        "openssl", "pkcs12", "-export", "-legacy", "-out", str(p12_path),
        "-inkey", str(csr_key_path), "-in", str(runner_tmp / "dist.pem"),
        "-passout", "pass:123456"
    ]
    res_p12 = subprocess.run(p12_cmd)
    if res_p12.returncode != 0:
        subprocess.run([
            "openssl", "pkcs12", "-export", "-out", str(p12_path),
            "-inkey", str(csr_key_path), "-in", str(runner_tmp / "dist.pem"),
            "-passout", "pass:123456"
        ], check=True)
    
    keychain_path = os.environ.get("KEYCHAIN_PATH", "")
    keychain_password = os.environ.get("KEYCHAIN_PASSWORD", "123456")
    if keychain_path and Path(keychain_path).exists():
        print(f"🔑 Импорт .p12 сертификата в Keychain: {keychain_path}")
        subprocess.run([
            "security", "import", str(p12_path),
            "-k", keychain_path,
            "-P", "123456",
            "-A", "-T", "/usr/bin/codesign", "-T", "/usr/bin/security"
        ], check=True)
        subprocess.run([
            "security", "list-keychains", "-d", "user", "-s", keychain_path, "login.keychain-db"
        ], check=True)
        try:
            subprocess.run([
                "security", "set-key-partition-list",
                "-S", "apple-tool:,apple:,codesign:",
                "-s", "-k", keychain_password, keychain_path
            ], check=True)
        except Exception as e:
            print(f"⚠️ Warning during set-key-partition-list: {e}")
        print("✅ Сертификат подписи успешно импортирован и зарегистирован в Keychain!")

    # Привязываем новый сертификат к профилям
    cert_id_new = res.get("data", {}).get("id") if "data" in res else None
    if not cert_id_new and "res_retry" in locals() and "data" in res_retry:
        cert_id_new = res_retry["data"]["id"]

    if cert_id_new:
        print("🔄 Проверка и генерация точных профилей провижининга для приложения и виджета...")
        
        def find_bundle_id(target_identifier):
            res_filtered = api_request("GET", f"/bundleIds?filter[identifier]={target_identifier}")
            for item in res_filtered.get("data", []):
                if item.get("attributes", {}).get("identifier") == target_identifier:
                    return item["id"]
            res_all = api_request("GET", "/bundleIds?limit=100")
            for item in res_all.get("data", []):
                if item.get("attributes", {}).get("identifier") == target_identifier:
                    return item["id"]
            return None
        
        main_b_id = find_bundle_id("com.samvel.armenianbible")
        widget_b_id = find_bundle_id("com.samvel.armenianbible.BibleWidget")
                
        if not widget_b_id:
            print("⚙️ Регистрация нового Bundle ID [com.samvel.armenianbible.BibleWidget]...")
            create_bid_res = api_request("POST", "/bundleIds", {
                "data": {
                    "type": "bundleIds",
                    "attributes": {
                        "identifier": "com.samvel.armenianbible.BibleWidget",
                        "name": "ArmenianBible Widget Extension",
                        "platform": "IOS"
                    }
                }
            })
            if "data" in create_bid_res:
                widget_b_id = create_bid_res["data"]["id"]
                print(f"✅ Bundle ID виджета зарегистрирован: {widget_b_id}")

        # Приложение для часов: возможностей (App Group, iCloud) ему не нужно. Bundle ID регистрируется как iOS,
        # и профиль для часов тот же IOS_APP_STORE
        watch_b_id = find_bundle_id("com.samvel.armenianbible.watchkitapp")
        if not watch_b_id:
            print("⚙️ Регистрация нового Bundle ID [com.samvel.armenianbible.watchkitapp]...")
            create_watch_res = api_request("POST", "/bundleIds", {
                "data": {
                    "type": "bundleIds",
                    "attributes": {
                        "identifier": "com.samvel.armenianbible.watchkitapp",
                        "name": "Luys Watch App",
                        "platform": "IOS"
                    }
                }
            })
            if "data" in create_watch_res:
                watch_b_id = create_watch_res["data"]["id"]
                print(f"✅ Bundle ID приложения для часов зарегистрирован: {watch_b_id}")

        # Окошки для циферблата часов (WidgetKit): тоже без App Group и iCloud. Идентификатор обязан начинаться
        # с идентификатора приложения для часов, иначе Apple не примет вложенное расширение
        complications_b_id = find_bundle_id("com.samvel.armenianbible.watchkitapp.complications")
        if not complications_b_id:
            print("⚙️ Регистрация нового Bundle ID [com.samvel.armenianbible.watchkitapp.complications]...")
            create_complications_res = api_request("POST", "/bundleIds", {
                "data": {
                    "type": "bundleIds",
                    "attributes": {
                        "identifier": "com.samvel.armenianbible.watchkitapp.complications",
                        "name": "Luys Watch Complications",
                        "platform": "IOS"
                    }
                }
            })
            if "data" in create_complications_res:
                complications_b_id = create_complications_res["data"]["id"]
                print(f"✅ Bundle ID окошек для циферблата зарегистрирован: {complications_b_id}")
            else:
                print(f"⚠️ Bundle ID окошек не зарегистрирован: {create_complications_res}")

        # ─── Гарантия наличия App Group и привязки к Bundle ID ────────
        target_group_id = None
        app_groups_res = api_request("GET", "/appGroups?limit=100")
        for g in app_groups_res.get("data", []):
            if g.get("attributes", {}).get("groupId") == "group.com.samvel.ArmenianBible":
                target_group_id = g.get("id")
                break
        
        if not target_group_id:
            print("📦 Создание App Group group.com.samvel.ArmenianBible в Apple Developer Portal...")
            create_grp_res = api_request("POST", "/appGroups", {
                "data": {
                    "type": "appGroups",
                    "attributes": {
                        "groupId": "group.com.samvel.ArmenianBible",
                        "name": "Armenian Bible Lock Screen Group"
                    }
                }
            })
            if "data" in create_grp_res:
                target_group_id = create_grp_res["data"]["id"]
                print(f"✅ App Group создана: {target_group_id}")

        for bid_name, bid_val in [("Main App", main_b_id), ("Widget", widget_b_id)]:
            if not bid_val:
                continue
            caps_res = api_request("GET", f"/bundleIds/{bid_val}/bundleIdCapabilities")
            has_app_groups = any(c.get("attributes", {}).get("capabilityType") == "APP_GROUPS" for c in caps_res.get("data", []))
            if not has_app_groups:
                print(f"⚙️ Включение возможности APP_GROUPS для {bid_name}...")
                add_cap_res = api_request("POST", "/bundleIdCapabilities", {
                    "data": {
                        "type": "bundleIdCapabilities",
                        "attributes": {"capabilityType": "APP_GROUPS"},
                        "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bid_val}}}
                    }
                })
                print(f"  Результат добавления APP_GROUPS для {bid_name}: {add_cap_res}")
            
            if target_group_id:
                link_res = api_request("POST", f"/bundleIds/{bid_val}/relationships/appGroups", {
                    "data": [{"type": "appGroups", "id": target_group_id}]
                })
                print(f"  Результат привязки App Group к {bid_name}: {link_res}")

        # iCloud (хранилище «ключ-значение») для синхронизации данных пользователя между устройствами
        if main_b_id:
            icloud_caps = api_request("GET", f"/bundleIds/{main_b_id}/bundleIdCapabilities")
            has_icloud = any(c.get("attributes", {}).get("capabilityType") == "ICLOUD" for c in icloud_caps.get("data", []))
            if not has_icloud:
                print("⚙️ Включение возможности ICLOUD для Main App...")
                add_icloud_res = api_request("POST", "/bundleIdCapabilities", {
                    "data": {
                        "type": "bundleIdCapabilities",
                        "attributes": {
                            "capabilityType": "ICLOUD",
                            "settings": [{"key": "ICLOUD_VERSION", "options": [{"key": "XCODE_6", "enabled": True}]}]
                        },
                        "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": main_b_id}}}
                    }
                })
                print(f"  Результат добавления ICLOUD для Main App: {add_icloud_res}")
            else:
                print("✅ ICLOUD уже включён для Main App")

        p_list = api_request("GET", "/profiles?filter[profileType]=IOS_APP_STORE&limit=100")
        for p_item in p_list.get("data", []):
            p_id = p_item["id"]
            p_name = p_item["attributes"]["name"]
            if "ArmenianBible" in p_name or "Widget" in p_name or p_name.startswith("Luys_Watch"):
                print(f"🗑 Очистка старого профиля [{p_name}] ({p_id})...")
                api_request("DELETE", f"/profiles/{p_id}")
        time.sleep(2)

        def create_profile_with_retry(base_name, bundle_id, cert_id):
            for attempt in range(1, 4):
                p_name = base_name if attempt == 1 else f"{base_name}_{int(time.time())}"
                print(f"⚙️ Создание профиля [{p_name}] для bundle ID {bundle_id} (попытка {attempt}/3)...")
                res = api_request("POST", "/profiles", {
                    "data": {
                        "type": "profiles",
                        "attributes": {
                            "name": p_name,
                            "profileType": "IOS_APP_STORE"
                        },
                        "relationships": {
                            "bundleId": {"data": {"type": "bundleIds", "id": bundle_id}},
                            "certificates": {"data": [{"type": "certificates", "id": cert_id}]}
                        }
                    }
                })
                if "data" in res and "id" in res["data"]:
                    print(f"✅ Профиль [{p_name}] успешно создан: {res['data']['id']}")
                    return res["data"]["id"]
                print(f"⚠️ Ошибка создания профиля, пауза 3 сек...")
                time.sleep(3)
            return None

        if main_b_id:
            create_profile_with_retry("ArmenianBible_Clean_AppStore", main_b_id, cert_id_new)

        if widget_b_id:
            create_profile_with_retry("ArmenianBible_Widget_AppStore", widget_b_id, cert_id_new)

        # В имени нет «ArmenianBible» и «Widget»: по этим словам скрипт узнаёт профили приложения и виджета
        if watch_b_id:
            create_profile_with_retry("Luys_Watch_AppStore", watch_b_id, cert_id_new)

        # Имя начинается с «Luys_Watch», поэтому старый профиль чистится в цикле выше. «Widget» в имени нет нарочно:
        # по этому слову скрипт узнаёт профиль виджета для iPhone
        if complications_b_id:
            create_profile_with_retry("Luys_Watch_Complications_AppStore", complications_b_id, cert_id_new)

print("📲 [3/4] Скачивание профилей для приложения, виджета и часов...")
time.sleep(2)
pp_dir = Path.home() / "Library/MobileDevice/Provisioning Profiles"
pp_dir.mkdir(parents=True, exist_ok=True)

main_uuid = None
widget_uuid = None
watch_uuid = None
complications_uuid = None
last_uuid = None

def fetch_and_install_profiles():
    global main_uuid, widget_uuid, watch_uuid, complications_uuid, last_uuid
    profiles_res = api_request("GET", "/profiles?filter[profileType]=IOS_APP_STORE&limit=100")
    for p in profiles_res.get("data", []):
        name = p["attributes"]["name"]
        pp_b64 = p["attributes"]["profileContent"]
        pp_bytes = base64.b64decode(pp_b64)
        
        tmp_pp = runner_tmp / f"temp_{p['id']}.mobileprovision"
        tmp_pp.write_bytes(pp_bytes)
        
        try:
            uuid = subprocess.check_output(f"security cms -D -i '{tmp_pp}' | plutil -extract UUID raw -", shell=True, text=True).strip()
        except Exception:
            import uuid as u_lib
            uuid = str(u_lib.uuid4())

        try:
            app_id = subprocess.check_output(f"security cms -D -i '{tmp_pp}' | plutil -extract Entitlements.application-identifier raw -", shell=True, text=True).strip()
        except Exception:
            app_id = ""
            
        dest_pp = pp_dir / f"{uuid}.mobileprovision"
        dest_pp.write_bytes(pp_bytes)

        # Профиль окошек циферблата тоже узнаётся только по App ID: он не должен достаться ни часам, ни виджету iPhone
        if app_id.endswith(".com.samvel.armenianbible.watchkitapp.complications"):
            if not complications_uuid:
                complications_uuid = uuid
                print(f"✅ Профиль окошек циферблата смонтирован [{name}] (App ID: {app_id}): {uuid}")
            continue

        # Профиль часов узнаётся только по App ID и не должен достаться приложению или виджету
        if app_id.endswith(".com.samvel.armenianbible.watchkitapp"):
            if not watch_uuid:
                watch_uuid = uuid
                print(f"✅ Профиль часов смонтирован [{name}] (App ID: {app_id}): {uuid}")
            continue
        last_uuid = uuid

        if (app_id.endswith(".com.samvel.armenianbible.BibleWidget") or "Widget" in name) and not widget_uuid:
            widget_uuid = uuid
            print(f"✅ Профиль виджета смонтирован [{name}] (App ID: {app_id}): {uuid}")
        elif (app_id.endswith(".com.samvel.armenianbible") or "ArmenianBible" in name) and not main_uuid:
            main_uuid = uuid
            print(f"✅ Профиль основного приложения смонтирован [{name}] (App ID: {app_id}): {uuid}")

fetch_and_install_profiles()

if not main_uuid or not widget_uuid or not watch_uuid or not complications_uuid:
    print("⏳ Ожидание обновления профилей в Apple API...")
    time.sleep(3)
    fetch_and_install_profiles()

# Если один из профилей не разделился по имени, берем логические доступные
if not main_uuid and last_uuid:
    main_uuid = last_uuid
    print(f"✅ Назначен основной профиль: {main_uuid}")

with open(github_env, "a", encoding="utf-8") as f:
    if main_uuid:
        f.write(f"MAIN_APP_PROFILE_UUID={main_uuid}\n")
    if widget_uuid:
        f.write(f"WIDGET_PROFILE_UUID={widget_uuid}\n")
    if watch_uuid:
        f.write(f"WATCH_PROFILE_UUID={watch_uuid}\n")
    if complications_uuid:
        f.write(f"WATCH_COMPLICATIONS_PROFILE_UUID={complications_uuid}\n")

print("✨ [4/4] Подготовка завершена!")
