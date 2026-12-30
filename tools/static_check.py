#!/usr/bin/env python3
"""Pure-stdlib static analyzer for Tanga Retro Hub / Canyon Wing."""

from __future__ import annotations

import re
import struct
import sys
from pathlib import Path
from typing import List, Tuple

ROOT = Path(__file__).resolve().parent.parent
PACKAGE_NAME = "canyon_strike"
PNG_MAGIC = b"\x89PNG\r\n\x1a\n"

EXPECTED_WAV_COUNT = 7
EXPECTED_PNG_COUNT = 16
REQUIRED_SECRETS = (
    "TAMGA_KEYSTORE_BASE64",
    "TAMGA_UPLOAD_KEYSTORE_BASE64",
    "TAMGA_KEYSTORE_PASSWORD",
    "TAMGA_KEY_ALIAS",
    "TAMGA_KEY_PASSWORD",
)


def strip_dart_comments_and_strings(source: str) -> Tuple[str, List[str]]:
    """Replace comments and string literals with spaces while preserving newlines.

    Returns (code_only_text, errors).
    """
    out: List[str] = []
    errors: List[str] = []
    n = len(source)
    i = 0

    while i < n:
        ch = source[i]
        nxt = source[i + 1] if i + 1 < n else ""

        # Single-line comment
        if ch == "/" and nxt == "/":
            out.append("  ")
            i += 2
            while i < n and source[i] != "\n":
                out.append(" ")
                i += 1
            continue

        # Block comment (Dart supports nested /* ... */ comments)
        if ch == "/" and nxt == "*":
            depth = 1
            out.append("  ")
            i += 2
            while i < n and depth > 0:
                if source[i] == "/" and i + 1 < n and source[i + 1] == "*":
                    depth += 1
                    out.append("  ")
                    i += 2
                elif source[i] == "*" and i + 1 < n and source[i + 1] == "/":
                    depth -= 1
                    out.append("  ")
                    i += 2
                elif source[i] == "\n":
                    out.append("\n")
                    i += 1
                else:
                    out.append(" ")
                    i += 1
            if depth != 0:
                errors.append("Unterminated block comment '/*'")
            continue

        # Raw string literal: r'...', r"...", r'''...''', r"""..."""
        if ch == "r" and nxt in ("'", '"'):
            quote = nxt
            if source[i + 1 : i + 4] == quote * 3:
                delim = quote * 3
                out.append("    ")
                i += 4
                closed = False
                while i < n:
                    if source[i : i + 3] == delim:
                        out.append("   ")
                        i += 3
                        closed = True
                        break
                    out.append("\n" if source[i] == "\n" else " ")
                    i += 1
                if not closed:
                    errors.append(f"Unterminated raw multiline string r{delim}")
                continue
            else:
                out.append("  ")
                i += 2
                closed = False
                while i < n:
                    if source[i] == quote:
                        out.append(" ")
                        i += 1
                        closed = True
                        break
                    if source[i] == "\n":
                        out.append("\n")
                        i += 1
                        break
                    out.append(" ")
                    i += 1
                if not closed:
                    errors.append(f"Unterminated raw string r{quote}")
                continue

        # Regular string literal: '...', "...", '''...''', """..."""
        if ch in ("'", '"'):
            quote = ch
            if source[i : i + 3] == quote * 3:
                delim = quote * 3
                out.append("   ")
                i += 3
                closed = False
                while i < n:
                    if source[i] == "\\" and i + 1 < n:
                        out.append("  " if source[i + 1] != "\n" else " \n")
                        i += 2
                        continue
                    if source[i : i + 3] == delim:
                        out.append("   ")
                        i += 3
                        closed = True
                        break
                    out.append("\n" if source[i] == "\n" else " ")
                    i += 1
                if not closed:
                    errors.append(f"Unterminated multiline string {delim}")
                continue
            else:
                out.append(" ")
                i += 1
                closed = False
                while i < n:
                    if source[i] == "\\" and i + 1 < n:
                        out.append("  " if source[i + 1] != "\n" else " \n")
                        i += 2
                        continue
                    if source[i] == quote:
                        out.append(" ")
                        i += 1
                        closed = True
                        break
                    if source[i] == "\n":
                        out.append("\n")
                        i += 1
                        break
                    out.append(" ")
                    i += 1
                if not closed:
                    errors.append(f"Unterminated string literal {quote}")
                continue

        out.append(ch)
        i += 1

    return "".join(out), errors


def check_balanced_delimiters(code_only: str, rel_path: str) -> List[str]:
    """Verify balanced {}, (), [] on comment/string-stripped Dart code."""
    errors: List[str] = []
    stack: List[Tuple[str, int]] = []
    pairs = {"}": "{", ")": "(", "]": "["}
    line = 1

    for ch in code_only:
        if ch == "\n":
            line += 1
        elif ch in ("{", "(", "["):
            stack.append((ch, line))
        elif ch in pairs:
            if not stack:
                errors.append(f"{rel_path}:{line}: unmatched closing '{ch}'")
            else:
                top_ch, top_line = stack.pop()
                if top_ch != pairs[ch]:
                    errors.append(
                        f"{rel_path}:{line}: mismatched '{ch}' (opened '{top_ch}' at line {top_line})"
                    )

    for top_ch, top_line in stack:
        errors.append(f"{rel_path}:{top_line}: unclosed '{top_ch}'")

    return errors


def check_dart_files() -> Tuple[int, List[str]]:
    errors: List[str] = []
    dart_files = sorted(
        list((ROOT / "lib").rglob("*.dart")) + list((ROOT / "test").rglob("*.dart"))
    )

    if not dart_files:
        return 0, ["No .dart files found under lib/ or test/"]

    import_re = re.compile(
        r"""^\s*(?:import|export)\s+['"]([^'"]+)['"]""",
        re.MULTILINE,
    )
    deprecated_re = re.compile(
        r"""\b(withOpacity\s*\(|MaterialStateProperty\b|MaterialState\b)"""
    )
    pure_dart_targets = {
        "lib/games/canyon_strike/level/canyon_generator.dart",
        "lib/games/canyon_strike/canyon_strike_config.dart",
    }
    forbidden_pure_prefixes = ("dart:ui", "package:flutter", "package:flame")

    for path in dart_files:
        rel = path.relative_to(ROOT).as_posix()
        text = path.read_text(encoding="utf-8")

        # 1. Strip strings/comments and check delimiter balance
        code_only, strip_errors = strip_dart_comments_and_strings(text)
        for err in strip_errors:
            errors.append(f"{rel}: {err}")
        errors.extend(check_balanced_delimiters(code_only, rel))

        # 2. Check deprecated API usage in code only
        for match in deprecated_re.finditer(code_only):
            line_no = code_only.count("\n", 0, match.start()) + 1
            errors.append(
                f"{rel}:{line_no}: deprecated API usage '{match.group(1).strip()}'"
            )

        # 3. Resolve imports/exports
        for match in import_re.finditer(text):
            uri = match.group(1)
            line_no = text.count("\n", 0, match.start()) + 1

            if rel in pure_dart_targets:
                if any(uri.startswith(prefix) for prefix in forbidden_pure_prefixes):
                    errors.append(
                        f"{rel}:{line_no}: forbidden engine/UI import '{uri}' in pure Dart file"
                    )

            if uri.startswith("dart:"):
                continue

            if uri.startswith(f"package:{PACKAGE_NAME}/"):
                sub = uri[len(f"package:{PACKAGE_NAME}/") :]
                target = ROOT / "lib" / sub
                if not target.is_file():
                    errors.append(
                        f"{rel}:{line_no}: unresolved package import '{uri}' -> missing {target.relative_to(ROOT)}"
                    )
            elif uri.startswith("package:"):
                continue
            else:
                target = (path.parent / uri).resolve()
                if not target.is_file():
                    errors.append(
                        f"{rel}:{line_no}: unresolved relative import '{uri}'"
                    )

    # 4. Specific required declarations / strings
    screen_file = ROOT / "lib/games/canyon_strike/screens/canyon_strike_screen.dart"
    if not screen_file.is_file():
        errors.append(f"Missing required file: {screen_file.relative_to(ROOT)}")
    else:
        screen_text = screen_file.read_text(encoding="utf-8")
        if not re.search(r"\bclass\s+CanyonStrikeScreen\b", screen_text):
            errors.append(
                "lib/games/canyon_strike/screens/canyon_strike_screen.dart: missing 'class CanyonStrikeScreen'"
            )

    hub_file = ROOT / "lib/hub/screens/hub_home_screen.dart"
    if not hub_file.is_file():
        errors.append(f"Missing required file: {hub_file.relative_to(ROOT)}")
    else:
        hub_text = hub_file.read_text(encoding="utf-8")
        if "Created by Özgür Erbulan" not in hub_text:
            errors.append(
                "lib/hub/screens/hub_home_screen.dart: missing 'Created by Özgür Erbulan'"
            )

    return len(dart_files), errors


def check_yaml_file(path: Path, required_tokens: Tuple[str, ...]) -> List[str]:
    errors: List[str] = []
    rel = path.relative_to(ROOT).as_posix()
    if not path.is_file():
        return [f"Missing YAML file: {rel}"]

    text = path.read_text(encoding="utf-8")
    for idx, line in enumerate(text.splitlines(), start=1):
        leading = line[: len(line) - len(line.lstrip(" \t"))]
        if "\t" in leading:
            errors.append(f"{rel}:{idx}: tab character used for YAML indentation")

    for token in required_tokens:
        if token not in text:
            errors.append(f"{rel}: missing required key/token '{token}'")

    return errors


def check_yaml_and_assets() -> List[str]:
    errors: List[str] = []

    pubspec = ROOT / "pubspec.yaml"
    errors.extend(
        check_yaml_file(
            pubspec,
            (
                f"name: {PACKAGE_NAME}",
                "dependencies:",
                "dev_dependencies:",
                "flutter:",
                "assets/audio/",
            ),
        )
    )

    if pubspec.is_file():
        pub_text = pubspec.read_text(encoding="utf-8")
        in_assets = False
        assets_indent = 0
        for idx, line in enumerate(pub_text.splitlines(), start=1):
            stripped = line.strip()
            if not stripped or stripped.startswith("#"):
                continue
            indent = len(line) - len(line.lstrip(" "))
            if stripped == "assets:":
                in_assets = True
                assets_indent = indent
                continue
            if in_assets:
                if indent <= assets_indent:
                    in_assets = False
                elif stripped.startswith("- "):
                    asset_rel = stripped[2:].strip().strip("'\"")
                    asset_path = ROOT / asset_rel
                    if not asset_path.exists():
                        errors.append(
                            f"pubspec.yaml:{idx}: declared asset path does not exist: {asset_rel}"
                        )

    workflow = ROOT / ".github/workflows/flutter-build.yml"
    errors.extend(
        check_yaml_file(
            workflow,
            ("name:", "on:", "jobs:", "flutter test", "flutter build apk", "flutter build appbundle")
            + REQUIRED_SECRETS,
        )
    )

    return errors


def check_wav_files() -> Tuple[int, List[str]]:
    errors: List[str] = []
    audio_dir = ROOT / "assets/audio"
    wav_files = sorted(audio_dir.glob("*.wav")) if audio_dir.is_dir() else []

    if len(wav_files) != EXPECTED_WAV_COUNT:
        errors.append(
            f"assets/audio: expected {EXPECTED_WAV_COUNT} WAV files, found {len(wav_files)}"
        )

    for path in wav_files:
        rel = path.relative_to(ROOT).as_posix()
        data = path.read_bytes()
        if len(data) < 44:
            errors.append(f"{rel}: file too small ({len(data)} bytes) for valid WAV header")
            continue
        riff = data[0:4]
        wave = data[8:12]
        if riff != b"RIFF" or wave != b"WAVE":
            errors.append(f"{rel}: invalid WAV header (riff={riff!r}, wave={wave!r})")
            continue

        # Walk chunks to find 'data' chunk and verify non-zero PCM payload
        pos = 12
        data_size = 0
        found_data = False
        while pos + 8 <= len(data):
            chunk_id = data[pos : pos + 4]
            chunk_size = struct.unpack_from("<I", data, pos + 4)[0]
            if chunk_id == b"data":
                found_data = True
                data_size = chunk_size
                break
            pos += 8 + chunk_size + (chunk_size % 2)

        if not found_data:
            errors.append(f"{rel}: missing 'data' chunk")
        elif data_size <= 0:
            errors.append(f"{rel}: empty PCM payload (data_size={data_size})")

    return len(wav_files), errors


def check_png_files() -> Tuple[int, List[str]]:
    errors: List[str] = []
    icon_dir = ROOT / "launcher_icons"
    png_files = sorted(icon_dir.rglob("*.png")) if icon_dir.is_dir() else []

    if len(png_files) != EXPECTED_PNG_COUNT:
        errors.append(
            f"launcher_icons: expected {EXPECTED_PNG_COUNT} PNG files, found {len(png_files)}"
        )

    for path in png_files:
        rel = path.relative_to(ROOT).as_posix()
        data = path.read_bytes()
        if len(data) < 8:
            errors.append(f"{rel}: file too small ({len(data)} bytes)")
        elif not data.startswith(PNG_MAGIC):
            errors.append(f"{rel}: invalid PNG magic signature")

    return len(png_files), errors


def main() -> int:
    print("== Tanga Retro Hub Static Analysis ==")
    all_errors: List[str] = []

    dart_count, dart_errors = check_dart_files()
    print(f"[Dart] Checked {dart_count} files -> {len(dart_errors)} error(s)")
    all_errors.extend(dart_errors)

    yaml_errors = check_yaml_and_assets()
    print(f"[YAML] Checked pubspec.yaml & workflow -> {len(yaml_errors)} error(s)")
    all_errors.extend(yaml_errors)

    wav_count, wav_errors = check_wav_files()
    print(f"[WAV]  Checked {wav_count} audio files -> {len(wav_errors)} error(s)")
    all_errors.extend(wav_errors)

    png_count, png_errors = check_png_files()
    print(f"[PNG]  Checked {png_count} icon files -> {len(png_errors)} error(s)")
    all_errors.extend(png_errors)

    if all_errors:
        print("\nErrors found:")
        for err in all_errors:
            print(f"  - {err}")
        return 1

    print("\nALL STATIC CHECKS PASSED (0 errors).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
