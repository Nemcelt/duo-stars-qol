"""Checks that every prototype of Duo Stars and of this mod has a name in English and French.

Reads .test/data-raw-dump-<variant>.json (written by tools/test-load.ps1, which
runs this script) with the locale files of both mods. The rules are those of
..\\duo-stars\\tools\\check-locale.py.

Usage: python tools/check-locale.py [variant]
"""
import importlib.util
import json
import os
import re
import sys

REPO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
DUO = os.path.join(REPO, "..", "duo-stars")


def main():
    spec = importlib.util.spec_from_file_location("duo_locale", os.path.join(DUO, "tools", "check-locale.py"))
    duo = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(duo)

    keys = {}
    for language in duo.LANGUAGES:
        keys[language] = set()
        for repo in (DUO, REPO):
            duo.REPO = repo
            keys[language] |= duo.load_locale(language)

    variant = sys.argv[1] if len(sys.argv) > 1 else "duo"
    with open(os.path.join(REPO, ".test", f"data-raw-dump-{variant}.json"), encoding="utf-8") as f:
        data = json.load(f)
    missing = set()
    for proto_type, protos in data.items():
        for name, proto in protos.items():
            if not name.startswith("duo-stars-") or "localised_name" in proto or proto.get("hidden"):
                continue
            section = duo.section_for(proto_type, proto)
            if not section:
                continue
            # Factorio names the technologies "x-1", "x-2"... with the key "x".
            key = re.sub(r"-\d+$", "", name) if proto_type == "technology" else name
            missing |= {f"{language}: {section}.{key}" for language in keys if f"{section}.{key}" not in keys[language]}

    for line in sorted(missing):
        print("MISSING " + line)
    print(f"{len(missing)} missing locale entries")
    sys.exit(1 if missing else 0)


if __name__ == "__main__":
    main()
