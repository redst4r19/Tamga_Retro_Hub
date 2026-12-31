#!/usr/bin/env python3
"""Idempotent Android project configurator for Tanga Retro Hub (Canyon Wing).

Run after:
    flutter create --platforms=android --org com.tangaplay --project-name canyon_strike .
"""

from __future__ import annotations

import os
import re
import shutil
import xml.etree.ElementTree as ET
from pathlib import Path

APP_ID = "com.tangaplay.canyonstrike"
APP_LABEL = "Tanga Retro Hub"
COMPILE_SDK = 35
MIN_SDK = 24
TARGET_SDK = 35
BG_HEX = "#09101E"

ANDROID_NS = "http://schemas.android.com/apk/res/android"


def _a(name: str) -> str:
    return f"{{{ANDROID_NS}}}{name}"


def _patch_gradle_kts(gradle_path: Path, use_release_keystore: bool) -> None:
    text = gradle_path.read_text(encoding="utf-8")

    # Preserve newer Flutter SDK defaults (e.g. API 36+) while enforcing minimum floors.
    text, n = re.subn(
        r"(\bcompileSdk\s*=\s*)([^\r\n]+)",
        rf"\g<1>maxOf(flutter.compileSdkVersion, {COMPILE_SDK})",
        text,
        count=1,
    )
    if n == 0:
        raise RuntimeError(f"Could not find compileSdk in {gradle_path}")

    text, n = re.subn(
        r"(\bminSdk\s*=\s*)([^\r\n]+)",
        rf"\g<1>maxOf(flutter.minSdkVersion, {MIN_SDK})",
        text,
        count=1,
    )
    if n == 0:
        raise RuntimeError(f"Could not find minSdk in {gradle_path}")

    text, n = re.subn(
        r"(\btargetSdk\s*=\s*)([^\r\n]+)",
        rf"\g<1>maxOf(flutter.targetSdkVersion, {TARGET_SDK})",
        text,
        count=1,
    )
    if n == 0:
        raise RuntimeError(f"Could not find targetSdk in {gradle_path}")

    # Override applicationId while keeping generated namespace aligned with MainActivity.kt.
    text, n = re.subn(
        r'(\bapplicationId\s*=\s*)"[^"]*"',
        rf'\g<1>"{APP_ID}"',
        text,
        count=1,
    )
    if n == 0:
        raise RuntimeError(f"Could not find applicationId in {gradle_path}")

    if use_release_keystore:
        if 'create("release")' not in text:
            signing_block = """
    signingConfigs {
        create("release") {
            storeFile = file(System.getenv("TAMGA_KEYSTORE_PATH"))
            storePassword = System.getenv("TAMGA_KEYSTORE_PASSWORD")
            keyAlias = System.getenv("TAMGA_KEY_ALIAS")
            keyPassword = System.getenv("TAMGA_KEY_PASSWORD")
        }
    }

    buildTypes {"""
            text, replaced = re.subn(
                r"\n\s*buildTypes\s*\{",
                signing_block,
                text,
                count=1,
            )
            if replaced != 1:
                raise RuntimeError(f"Could not locate buildTypes block in {gradle_path}")

        text = text.replace(
            'signingConfig = signingConfigs.getByName("debug")',
            'signingConfig = signingConfigs.getByName("release")',
            1,
        )

    gradle_path.write_text(text, encoding="utf-8")


def _patch_gradle_groovy(gradle_path: Path, use_release_keystore: bool) -> None:
    text = gradle_path.read_text(encoding="utf-8")

    # SDK levels (preserve newer Flutter SDK defaults while enforcing minimum floors)
    text, n = re.subn(
        r"(\bcompileSdk(?:Version)?\s*(?:=\s*|\s+))([^\r\n]+)",
        rf"compileSdk = Math.max(flutter.compileSdkVersion, {COMPILE_SDK})",
        text,
        count=1,
    )
    if n == 0:
        raise RuntimeError(f"Could not find compileSdk in {gradle_path}")

    text, n = re.subn(
        r"(\bminSdk(?:Version)?\s*(?:=\s*|\s+))([^\r\n]+)",
        rf"minSdk = Math.max(flutter.minSdkVersion, {MIN_SDK})",
        text,
        count=1,
    )
    if n == 0:
        raise RuntimeError(f"Could not find minSdk in {gradle_path}")

    text, n = re.subn(
        r"(\btargetSdk(?:Version)?\s*(?:=\s*|\s+))([^\r\n]+)",
        rf"targetSdk = Math.max(flutter.targetSdkVersion, {TARGET_SDK})",
        text,
        count=1,
    )
    if n == 0:
        raise RuntimeError(f"Could not find targetSdk in {gradle_path}")

    text, n = re.subn(
        r'(\bapplicationId\s*(?:=\s*|\s+))["\'][^"\']*["\']',
        rf'applicationId = "{APP_ID}"',
        text,
        count=1,
    )
    if n == 0:
        raise RuntimeError(f"Could not find applicationId in {gradle_path}")

    if use_release_keystore:
        if "signingConfigs" not in text:
            signing_block = """
    signingConfigs {
        release {
            storeFile file(System.getenv("TAMGA_KEYSTORE_PATH"))
            storePassword System.getenv("TAMGA_KEYSTORE_PASSWORD")
            keyAlias System.getenv("TAMGA_KEY_ALIAS")
            keyPassword System.getenv("TAMGA_KEY_PASSWORD")
        }
    }

    buildTypes {"""
            text, replaced = re.subn(
                r"\n\s*buildTypes\s*\{",
                signing_block,
                text,
                count=1,
            )
            if replaced != 1:
                raise RuntimeError(f"Could not locate buildTypes block in {gradle_path}")

        text = re.sub(
            r"signingConfig\s*=?\s*signingConfigs\.debug",
            "signingConfig = signingConfigs.release",
            text,
            count=1,
        )

    gradle_path.write_text(text, encoding="utf-8")


def configure_gradle() -> None:
    diagnostics_dir = Path("diagnostics")
    diagnostics_dir.mkdir(parents=True, exist_ok=True)

    keystore_path = os.environ.get("TAMGA_KEYSTORE_PATH", "").strip()
    keystore_password = os.environ.get("TAMGA_KEYSTORE_PASSWORD", "").strip()
    key_alias = os.environ.get("TAMGA_KEY_ALIAS", "").strip()
    key_password = os.environ.get("TAMGA_KEY_PASSWORD", "").strip()

    use_release_keystore = bool(
        keystore_path
        and keystore_password
        and key_alias
        and key_password
        and Path(keystore_path).is_file()
    )

    gradle_kts = Path("android/app/build.gradle.kts")
    gradle_groovy = Path("android/app/build.gradle")

    if gradle_kts.is_file():
        _patch_gradle_kts(gradle_kts, use_release_keystore)
        print(f"Configured Kotlin Gradle DSL: {gradle_kts}")
    elif gradle_groovy.is_file():
        _patch_gradle_groovy(gradle_groovy, use_release_keystore)
        print(f"Configured Groovy Gradle DSL: {gradle_groovy}")
    else:
        raise RuntimeError(
            "Neither android/app/build.gradle.kts nor android/app/build.gradle was found."
        )

    if use_release_keystore:
        (diagnostics_dir / "signing-mode.txt").write_text(
            "release-keystore\n",
            encoding="utf-8",
        )
        print("Configured permanent Android release upload keystore signing.")
    else:
        (diagnostics_dir / "signing-mode.txt").write_text(
            "debug-fallback (configure TAMGA_KEYSTORE_* secrets for Google Play upload)\n",
            encoding="utf-8",
        )
        print("Release keystore secrets not set; using debug signing fallback.")


def configure_manifest() -> None:
    manifest_path = Path("android/app/src/main/AndroidManifest.xml")
    if not manifest_path.is_file():
        raise RuntimeError(f"Manifest not found: {manifest_path}")

    ET.register_namespace("android", ANDROID_NS)
    tree = ET.parse(manifest_path)
    root = tree.getroot()

    required_permissions = (
        "android.permission.INTERNET",
        "android.permission.ACCESS_NETWORK_STATE",
    )
    existing_perms = {el.get(_a("name")) for el in root.findall("uses-permission")}
    for perm in required_permissions:
        if perm not in existing_perms:
            root.insert(0, ET.Element("uses-permission", {_a("name"): perm}))

    app = root.find("application")
    if app is None:
        raise RuntimeError("Android <application> element not found in AndroidManifest.xml")

    app.set(_a("label"), APP_LABEL)
    app.set(_a("icon"), "@mipmap/ic_launcher")
    app.set(_a("roundIcon"), "@mipmap/ic_launcher_round")

    launcher_activity = None
    for activity in app.findall("activity"):
        for intent_filter in activity.findall("intent-filter"):
            for category in intent_filter.findall("category"):
                if category.get(_a("name")) == "android.intent.category.LAUNCHER":
                    launcher_activity = activity
                    break
            if launcher_activity is not None:
                break
        if launcher_activity is not None:
            break

    if launcher_activity is None:
        raise RuntimeError("Main LAUNCHER <activity> not found in AndroidManifest.xml")

    launcher_activity.set(_a("screenOrientation"), "portrait")

    tree.write(manifest_path, encoding="utf-8", xml_declaration=True)
    print(f"Configured AndroidManifest.xml: label={APP_LABEL!r}, portrait locked.")


def configure_icons() -> None:
    res_dir = Path("android/app/src/main/res")
    values_dir = res_dir / "values"
    values_dir.mkdir(parents=True, exist_ok=True)

    (values_dir / "ic_launcher_background.xml").write_text(
        f'''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">{BG_HEX}</color>
</resources>
''',
        encoding="utf-8",
    )

    source_root = Path("launcher_icons")
    copied_any_foreground = False
    if source_root.is_dir():
        for mipmap_src in sorted(source_root.glob("mipmap-*")):
            if not mipmap_src.is_dir():
                continue
            dest_dir = res_dir / mipmap_src.name
            dest_dir.mkdir(parents=True, exist_ok=True)
            for png in sorted(mipmap_src.glob("*.png")):
                shutil.copyfile(png, dest_dir / png.name)
                if png.name == "ic_launcher_foreground.png":
                    copied_any_foreground = True

    # Ensure every mipmap density folder has ic_launcher_round.png and foreground fallback
    # so AAPT2 never fails to resolve @mipmap/ic_launcher_round or @mipmap/ic_launcher_foreground.
    for mipmap_dest in sorted(res_dir.glob("mipmap-*")):
        if not mipmap_dest.is_dir() or mipmap_dest.name == "mipmap-anydpi-v26":
            continue
        base_icon = mipmap_dest / "ic_launcher.png"
        round_icon = mipmap_dest / "ic_launcher_round.png"
        fg_icon = mipmap_dest / "ic_launcher_foreground.png"
        if base_icon.is_file() and not round_icon.is_file():
            shutil.copyfile(base_icon, round_icon)
        if not copied_any_foreground and base_icon.is_file() and not fg_icon.is_file():
            shutil.copyfile(base_icon, fg_icon)

    anydpi_dir = res_dir / "mipmap-anydpi-v26"
    anydpi_dir.mkdir(parents=True, exist_ok=True)
    adaptive_xml = '''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
'''
    (anydpi_dir / "ic_launcher.xml").write_text(adaptive_xml, encoding="utf-8")
    (anydpi_dir / "ic_launcher_round.xml").write_text(adaptive_xml, encoding="utf-8")
    print("Configured Android adaptive icons.")


def configure_splash() -> None:
    res_dir = Path("android/app/src/main/res")
    values_dir = res_dir / "values"
    values_dir.mkdir(parents=True, exist_ok=True)

    colors_path = values_dir / "colors.xml"
    if colors_path.is_file():
        tree = ET.parse(colors_path)
        root = tree.getroot()
    else:
        root = ET.Element("resources")
        tree = ET.ElementTree(root)

    splash_color = next(
        (el for el in root.findall("color") if el.get("name") == "splash_background"),
        None,
    )
    if splash_color is None:
        splash_color = ET.SubElement(root, "color", {"name": "splash_background"})
    splash_color.text = BG_HEX
    tree.write(colors_path, encoding="utf-8", xml_declaration=True)

    emblem_src = Path("launcher_icons/splash_emblem.png")
    has_emblem = emblem_src.is_file()
    if has_emblem:
        nodpi_dir = res_dir / "drawable-nodpi"
        nodpi_dir.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(emblem_src, nodpi_dir / "splash_emblem.png")

    emblem_item = ""
    if has_emblem:
        emblem_item = """
    <item>
        <bitmap
            android:gravity="center"
            android:src="@drawable/splash_emblem" />
    </item>"""

    launch_bg_xml = f'''<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/splash_background" />{emblem_item}
</layer-list>
'''
    for drawable_folder in ("drawable", "drawable-v21"):
        target_dir = res_dir / drawable_folder
        target_dir.mkdir(parents=True, exist_ok=True)
        (target_dir / "launch_background.xml").write_text(
            launch_bg_xml,
            encoding="utf-8",
        )
    print(f"Configured Android launch splash screen (emblem={'yes' if has_emblem else 'no'}).")


def main() -> None:
    configure_gradle()
    configure_manifest()
    configure_icons()
    configure_splash()
    print("Tanga Retro Hub Android configuration complete.")


if __name__ == "__main__":
    main()
