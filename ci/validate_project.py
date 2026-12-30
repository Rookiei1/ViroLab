#!/usr/bin/env python3
"""Validates ViroLab localization coverage (9 locales), 3D part ID consistency, PrivacyInfo, and AppIcon."""
import json
import re
import struct
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP_DIR = ROOT / "ViroLab"
LOCALES = ["en", "zh-Hans", "zh-Hant", "ja", "ko", "ar", "es", "fr", "de"]

def check_icon():
    icon = APP_DIR / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
    assert icon.exists(), f"Missing icon: {icon}"
    data = icon.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n", "AppIcon.png is not a valid PNG"
    w, h = struct.unpack(">II", data[16:24])
    color_type = data[25]
    assert (w, h) == (1024, 1024), f"Expected 1024x1024 icon, got {w}x{h}"
    assert color_type == 2, f"Expected opaque RGB PNG (color_type=2), got {color_type}"
    print(f"[OK] AppIcon.png verified ({w}x{h}, opaque RGB)")

def check_privacy_info():
    p = APP_DIR / "PrivacyInfo.xcprivacy"
    assert p.exists(), "Missing PrivacyInfo.xcprivacy"
    ET.parse(p)
    print("[OK] PrivacyInfo.xcprivacy valid XML")

def check_localizations():
    loc_path = APP_DIR / "Localizable.xcstrings"
    info_path = APP_DIR / "InfoPlist.xcstrings"
    assert loc_path.exists(), "Missing Localizable.xcstrings"
    assert info_path.exists(), "Missing InfoPlist.xcstrings"

    catalog = json.loads(loc_path.read_text(encoding="utf-8"))
    strings = catalog["strings"]

    # Check every key in catalog has all 9 non-empty locales
    for key, entry in strings.items():
        locs = entry.get("localizations", {})
        for loc in LOCALES:
            val = locs.get(loc, {}).get("stringUnit", {}).get("value", "")
            assert val.strip(), f"Missing/empty translation for key='{key}' locale='{loc}'"

    # Scan Swift files for L10n.tr("...") and known *Key: "..."
    referenced_keys = set()
    tr_pat = re.compile(r'L10n\.tr\(\s*"([^"]+)"')
    key_prop_pat = re.compile(
        r'(?:nameKey|taglineKey|summaryKey|transmissionKey|preventionKey|analogyKey|functionKey|'
        r'targetDrugKey|hostCellKey|receptorKey|drugCounterKey|promptKey|hintKey|explainKey)\s*:\s*"([^"]+)"'
    )
    fact_pat = re.compile(r'"(fact\.[a-z0-9_.]+\.[0-9]+)"')
    filter_pat = re.compile(r'return\s+"((?:filter|game|lab)\.[a-z0-9_.]+)"')

    for swift_file in APP_DIR.rglob("*.swift"):
        txt = swift_file.read_text(encoding="utf-8")
        for pat in (tr_pat, key_prop_pat, fact_pat, filter_pat):
            referenced_keys.update(pat.findall(txt))

    missing = sorted(k for k in referenced_keys if k not in strings)
    assert not missing, f"Missing localization keys referenced in Swift code: {missing}"

    # Verify InfoPlist.xcstrings covers all 9 locales
    info_cat = json.loads(info_path.read_text(encoding="utf-8"))
    for k in ("CFBundleDisplayName", "CFBundleName"):
        for loc in LOCALES:
            val = info_cat["strings"][k]["localizations"][loc]["stringUnit"]["value"]
            assert val.strip(), f"Empty InfoPlist value for {k}/{loc}"

    print(f"[OK] Verified {len(referenced_keys)} referenced keys & {len(strings)} catalog entries across {len(LOCALES)} locales")

def check_3d_part_ids():
    catalog_src = (APP_DIR / "Models" / "VirusCatalog.swift").read_text(encoding="utf-8")
    builder_src = (APP_DIR / "Scene3D" / "VirusSceneBuilder.swift").read_text(encoding="utf-8")

    catalog_parts = set(re.findall(r'VirusPartSpec\(\s*id:\s*"([^"]+)"', catalog_src))
    builder_parts = set(re.findall(r'partID:\s*"([^"]+)"', builder_src))
    builder_parts.update(re.findall(r'isNA \? "([^"]+)" : "([^"]+)"', builder_src)[0] if 'isNA ?' in builder_src else [])

    missing_in_3d = sorted(catalog_parts - builder_parts)
    assert not missing_in_3d, f"Parts defined in VirusCatalog but never registered in 3D VirusSceneBuilder: {missing_in_3d}"
    print(f"[OK] All {len(catalog_parts)} virus 3D part IDs are registered in VirusSceneBuilder")

def main():
    check_icon()
    check_privacy_info()
    check_localizations()
    check_3d_part_ids()
    print("ALL VIROLAB VALIDATIONS PASSED.")

if __name__ == "__main__":
    main()
