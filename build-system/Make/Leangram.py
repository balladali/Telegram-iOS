"""Prepare an unsigned personal build in an ephemeral CI checkout."""
import json
import os
import plistlib
import re
import sys
import zipfile
from pathlib import Path


NAME = "Leangram"
SCHEME = "leangram"
BUNDLE = "org.balladali.leangram"


def configuration(env):
    api_id = env.get("TELEGRAM_API_ID", "")
    api_hash = env.get("TELEGRAM_API_HASH", "")
    if not re.fullmatch(r"[1-9][0-9]{0,9}", api_id) or int(api_id) >= 2**31:
        raise ValueError("Missing or invalid TELEGRAM_API_ID")
    if not re.fullmatch(r"[0-9a-fA-F]{32}", api_hash):
        raise ValueError("Missing or invalid TELEGRAM_API_HASH")
    return dict(bundle_id=BUNDLE, api_id=api_id, api_hash=api_hash,
                team_id="UNSIGNED00", is_internal_build="false",
                is_appstore_build="false", appstore_id="0",
                app_specific_url_scheme=SCHEME, premium_iap_product_id="",
                enable_siri=False, enable_icloud=False)


def customize(build):
    # Keep the Bazel target and executable names stable. Only change plist data.
    start = build.index('name = "UrlTypesInfoPlist"')
    end = build.index('""".format(', start)
    urls = build[start:end]
    if urls.count("<string>telegram</string>") != 1 or urls.count("<dict>") != 2:
        raise ValueError("Unexpected URL registration template")
    urls = urls.replace("<string>telegram</string>", f"<string>{SCHEME}</string>")
    urls = urls[:urls.index("</dict>") + len("</dict>")] + urls[urls.rindex("</dict>") + len("</dict>"):]
    build = build[:start] + urls + build[end:]
    if "<string>Telegram</string>" not in build:
        raise ValueError("Unexpected display name template")
    return build.replace("<string>Telegram</string>", f"<string>{NAME}</string>")


def prepare():
    if os.environ.get("GITHUB_REF") != "refs/heads/ci/m2-client" or os.getenv("GITHUB_ACTIONS") != "true":
        raise RuntimeError("Only prepare the disposable M2 checkout")
    config = configuration(os.environ)
    with (Path(os.environ["RUNNER_TEMP"]) / "leangram.json").open("x") as out:
        json.dump(config, out)
    build = Path("Telegram/BUILD")
    build.write_text(customize(build.read_text(encoding="utf-8")), encoding="utf-8")
    for path in Path("Telegram/Telegram-iOS").glob("*.lproj/InfoPlist.strings"):
        text = path.read_text(encoding="utf-8")
        localized = re.sub(r'"CFBundleDisplayName"\s*=\s*"[^"]*";',
                           f'"CFBundleDisplayName" = "{NAME}";', text)
        if localized != text:
            path.write_text(localized, encoding="utf-8")


def verify(path):
    with zipfile.ZipFile(path) as ipa:
        main = plistlib.loads(ipa.read("Payload/Telegram.app/Info.plist"))
        schemes = [scheme for group in main["CFBundleURLTypes"]
                   for scheme in group["CFBundleURLSchemes"]]
        if (main["CFBundleIdentifier"] != BUNDLE or main["CFBundleDisplayName"] != NAME
                or schemes != [SCHEME] or "iPhoneOS" not in main["CFBundleSupportedPlatforms"]):
            raise ValueError("Unexpected Leangram identity or platform")
        extensions = [plistlib.loads(ipa.read(item))["CFBundleIdentifier"]
                      for item in ipa.namelist() if item.endswith(".appex/Info.plist")]
        expected = {BUNDLE + "." + suffix for suffix in (
            "Share", "NotificationContent", "Widget", "SiriIntents",
            "BroadcastUpload", "NotificationService",
        )}
        if len(extensions) != len(expected) or set(extensions) != expected:
            raise ValueError("Unexpected extension identifiers")
        print(BUNDLE, sorted(extensions))


if __name__ == "__main__":
    if sys.argv[1:] == ["prepare"]:
        prepare()
    elif len(sys.argv) == 3 and sys.argv[1] == "verify":
        verify(sys.argv[2])
    else:
        raise SystemExit("Expected prepare or verify <ipa>")
