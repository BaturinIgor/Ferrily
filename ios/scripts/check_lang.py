#!/usr/bin/env python3
"""Checks one translation file against en.json: ios/scripts/check_lang.py de"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import localize as L

lang = sys.argv[1]
en, data = L.load("en"), L.load(lang)
errs = []
for key, value in en.items():
    if key in L.SPECIAL:
        if set(value) != set(data.get(key, {})):
            errs.append(f"{key}: keys differ from English")
        continue
    if key not in data:
        errs.append(f"missing {key!r}")
        continue
    tr = data[key]
    if isinstance(value, dict) != isinstance(tr, dict):
        errs.append(f"{key!r}: plural shape differs")
    elif isinstance(tr, dict):
        for c in L.PLURALS[lang]:
            if c not in tr:
                errs.append(f"{key!r}: lacks plural form {c}")
            elif L.specs(tr[c]) != L.specs(value["other"]):
                errs.append(f"{key!r} [{c}]: placeholders differ")
    elif sorted(L.specs(tr)) != sorted(L.specs(value)) or (L.specs(tr) != L.specs(value) and "$" not in tr):
        errs.append(f"{key!r}: placeholders {L.specs(tr)} vs {L.specs(value)}")
    elif not tr.strip():
        errs.append(f"{key!r}: empty")
errs += [f"extra key {k!r}" for k in data if k not in en]
for k, v in data.get("_AppShortcuts", {}).items():
    if "${applicationName}" not in v:
        errs.append(f"Siri phrase {k!r} must keep ${{applicationName}}")
print("\n".join(errs) if errs else f"{lang}: OK, {len(data)} keys")
sys.exit(1 if errs else 0)
