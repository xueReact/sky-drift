"""
SKY DRIFT - Asset & License Compliance Auditor + Size Breakdown Reporter
Verifies every referenced res:// asset exists, confirms zero forbidden licenses in ASSET_MANIFEST.csv,
and reports package size breakdown by world/category.
"""
import csv
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "ASSET_MANIFEST.csv"
FORBIDDEN_LICENSES = {"NC", "ND", "GPL", "UNKNOWN", "PROPRIETARY"}


def main():
    print("=== 1. Checking ASSET_MANIFEST.csv License Compliance ===")
    rows = []
    with open(MANIFEST, encoding="utf-8") as f:
        for r in csv.DictReader(f):
            rows.append(r)
            lic = r["license"].upper()
            for bad in FORBIDDEN_LICENSES:
                if bad in lic:
                    raise SystemExit(f"FORBIDDEN LICENSE DETECTED: {r['asset_id']} -> {r['license']}")
            p = ROOT / r["local_path"]
            if not p.exists():
                print(f"  [WARN] Manifest path missing: {r['local_path']}")
    print(f"  [PASS] {len(rows)} audited assets, 0 forbidden licenses.")

    print("\n=== 2. Checking All res:// Asset References in src/ ===")
    missing = []
    checked = set()
    for gd in (ROOT / "src").rglob("*.gd"):
        txt = gd.read_text(encoding="utf-8")
        for m in re.findall(r'res://[A-Za-z0-9_./\-]+', txt):
            if m.endswith("/") or "%" in m:
                continue
            if m in checked:
                continue
            checked.add(m)
            rel = m.replace("res://", "")
            if not (ROOT / rel).exists():
                missing.append((gd.name, m))
    if missing:
        for fn, m in missing:
            print(f"  [MISSING] {fn}: {m}")
    else:
        print(f"  [PASS] All {len(checked)} static res:// paths exist on disk.")

    print("\n=== 3. Runtime Asset Size Breakdown (MB) ===")
    imp = ROOT / "assets" / "imported"
    total = 0
    for sub in sorted(imp.iterdir()):
        if not sub.is_dir():
            continue
        sz = sum(f.stat().st_size for f in sub.rglob("*") if f.is_file())
        total += sz
        print(f"  {sub.name:14s}: {sz / 1024 / 1024:6.2f} MB")
    print(f"  {'TOTAL ASSETS':14s}: {total / 1024 / 1024:6.2f} MB")


if __name__ == "__main__":
    main()
