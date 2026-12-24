#!/usr/bin/env python3
"""Turns Xcode's exported en.xcloc into Localization/keys.json: every English key the compiler found, per file.

Usage: scripts/xliff_keys.py <folder with en.xcloc> <keys.json>

The export comes from `xcodebuild -exportLocalizations`, so the keys and their format specifiers (%lld, %@)
are exactly what the app looks up at run time.
"""
import glob, json, os, sys
import xml.etree.ElementTree as ET

NS = {"x": "urn:oasis:names:tc:xliff:document:1.2"}


def main(folder, out):
    paths = glob.glob(os.path.join(folder, "**", "*.xliff"), recursive=True)
    if not paths:
        sys.exit(f"No .xliff under {folder}")
    files = {}
    for path in paths:
        for f in ET.parse(path).getroot().findall("x:file", NS):
            name = f.get("original", "")
            units = {}
            for unit in f.iter("{%s}trans-unit" % NS["x"]):
                source = unit.find("x:source", NS)
                note = unit.find("x:note", NS)
                units[unit.get("id")] = {"en": source.text or "" if source is not None else "",
                                         "note": (note.text or "") if note is not None else ""}
            if units:
                files.setdefault(name, {}).update(units)
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    with open(out, "w", encoding="utf-8") as f:
        json.dump(files, f, ensure_ascii=False, indent=1, sort_keys=True)
        f.write("\n")
    print({name: len(units) for name, units in files.items()})


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
