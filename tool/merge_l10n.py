#!/usr/bin/env python3
"""Merge per-module key fragments in tool/l10n_keys/*.json into ARB files.

Each fragment file is a JSON object mapping key -> {"zh": ..., "en": ...} with an
optional "types" map (e.g. {"types": {"count": "int"}}) for placeholders written
as {count} inside values. Duplicate keys across files are rejected so parallel
modules never silently overwrite one another.

Usage:
  python3 tool/merge_l10n.py          # write lib/l10n/arb/app_{en,zh}.arb
  python3 tool/merge_l10n.py --check  # verify committed ARB files are up to date
"""

import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
FRAG_DIR = ROOT / "tool" / "l10n_keys"
ARB_DIR = ROOT / "lib" / "l10n" / "arb"
PLACEHOLDER_RE = re.compile(r"\{([a-zA-Z][a-zA-Z0-9]*)\}")


def build(locale: str) -> dict:
    entries: dict = {"@@locale": locale}
    owner: dict[str, str] = {}
    for path in sorted(FRAG_DIR.glob("*.json")):
        data = json.loads(path.read_text(encoding="utf-8"))
        for key, spec in data.items():
            if key.startswith("@@"):
                continue
            if key in entries:
                raise SystemExit(
                    f"duplicate l10n key '{key}' in {path.name} and {owner[key]}"
                )
            zh = spec.get("zh", "").strip()
            en = spec.get("en", "").strip()
            if not zh or not en:
                raise SystemExit(f"key '{key}' in {path.name} missing zh or en")
            entries[key] = spec[locale]
            meta: dict = {}
            names = sorted(set(PLACEHOLDER_RE.findall(en)) | set(PLACEHOLDER_RE.findall(zh)))
            if names:
                types = spec.get("types", {})
                meta["placeholders"] = {
                    n: {"type": types.get(n, "String")} for n in names
                }
            if meta:
                entries[f"@{key}"] = meta
            owner[key] = path.name
    return entries


def main() -> int:
    check = "--check" in sys.argv
    outputs = {
        ARB_DIR / "app_en.arb": json.dumps(build("en"), ensure_ascii=False, indent=2, sort_keys=False) + "\n",
        ARB_DIR / "app_zh.arb": json.dumps(build("zh"), ensure_ascii=False, indent=2, sort_keys=False) + "\n",
    }
    # Keep deterministic key ordering (en first after @@locale, keys alphabetical).
    for path, text in list(outputs.items()):
        data = json.loads(text)
        keys = sorted(k for k in data if k != "@@locale")
        ordered: dict = {"@@locale": data["@@locale"]}
        for k in keys:
            if k.startswith("@"):
                continue
            ordered[k] = data[k]
            if f"@{k}" in data:
                ordered[f"@{k}"] = data[f"@{k}"]
        outputs[path] = json.dumps(ordered, ensure_ascii=False, indent=2) + "\n"

    if check:
        ok = True
        for path, expected in outputs.items():
            current = path.read_text(encoding="utf-8") if path.exists() else ""
            if current != expected:
                print(f"l10n ARB out of date: {path.relative_to(ROOT)}", file=sys.stderr)
                ok = False
        return 0 if ok else 1

    ARB_DIR.mkdir(parents=True, exist_ok=True)
    for path, text in outputs.items():
        path.write_text(text, encoding="utf-8")
    print(f"wrote {len(build('en'))} keys/locale to {ARB_DIR}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
