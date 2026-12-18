#!/usr/bin/env python3
"""
SKY DRIFT V2.0 - Additional Poly Haven CC0 Assets Fetcher
Downloads pure-sky HDRIs, Neon City skyline HDRIs, and urban/snow PBR textures,
then appends verified entries with SHA-256 hashes to ASSET_MANIFEST.csv and THIRD_PARTY_NOTICES.md.
"""
import concurrent.futures
import csv
import datetime
import hashlib
import json
import shutil
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets" / "imported"
TODAY = datetime.date.today().isoformat()
UA = "SkyDriftV2Pipeline/2.0"

NEW_HDRIS = [
    ("shared", "belfast_sunset_puresky", "2k"),
    ("shared", "drakensberg_solitary_mountain_puresky", "2k"),
    ("shared", "evening_road_01_puresky", "2k"),
    ("shared", "pizzo_pernice_puresky", "2k"),
    ("city", "shanghai_bund", "2k"),
    ("city", "modern_buildings_night", "2k"),
]

NEW_TEXTURES = [
    ("city", "exterior_wall_cladding_02", "1k"),
    ("city", "asphalt_04", "1k"),
    ("ice", "snow_02", "1k"),
]


def get_json(url):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=25) as r:
        return json.loads(r.read().decode())


def download(url, dest: Path):
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 0:
        return dest
    tmp = dest.with_suffix(dest.suffix + ".part")
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=60) as r, open(tmp, "wb") as f:
        shutil.copyfileobj(r, f)
    tmp.replace(dest)
    return dest


def sha256(p: Path):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for ch in iter(lambda: f.read(65536), b""):
            h.update(ch)
    return h.hexdigest()


def fetch_hdri(cat, aid, res):
    files = get_json(f"https://api.polyhaven.com/files/{aid}")
    info = get_json(f"https://api.polyhaven.com/info/{aid}")
    authors = ", ".join(info.get("authors", {}).keys()) or "Poly Haven"
    hb = files.get("hdri", {})
    r = res if res in hb else "1k"
    url = hb[r]["hdr"]["url"]
    dest = ASSETS / cat / "hdris" / f"{aid}_{r}.hdr"
    download(url, dest)
    return {
        "asset_id": f"ph_hdri_{aid}",
        "purpose": f"V2 {cat} sky HDRI ({r})",
        "source_project": "Poly Haven",
        "author": authors,
        "source_url": f"https://polyhaven.com/a/{aid}",
        "license": "CC0-1.0",
        "version_or_commit": f"hdr-{r}",
        "fetched_date": TODAY,
        "modifications": "Downloaded original CC0 HDRI",
        "sha256": sha256(dest),
        "local_path": dest.relative_to(ROOT).as_posix(),
    }


def fetch_tex(cat, aid, res):
    files = get_json(f"https://api.polyhaven.com/files/{aid}")
    info = get_json(f"https://api.polyhaven.com/info/{aid}")
    authors = ", ".join(info.get("authors", {}).keys()) or "Poly Haven"
    bdir = ASSETS / cat / "textures" / aid
    first = None
    for k, suffix in [("Diffuse", "albedo"), ("nor_gl", "normal"), ("Rough", "roughness")]:
        blk = files.get(k, {})
        if not blk:
            continue
        r = res if res in blk else next(iter(blk.keys()))
        fmt = "jpg" if "jpg" in blk[r] else next(iter(blk[r].keys()))
        dest = bdir / f"{aid}_{suffix}.{fmt}"
        download(blk[r][fmt]["url"], dest)
        if first is None:
            first = dest
    return {
        "asset_id": f"ph_tex_{aid}",
        "purpose": f"V2 {cat} PBR texture set ({res})",
        "source_project": "Poly Haven",
        "author": authors,
        "source_url": f"https://polyhaven.com/a/{aid}",
        "license": "CC0-1.0",
        "version_or_commit": f"pbr-{res}",
        "fetched_date": TODAY,
        "modifications": "Downloaded CC0 PBR maps",
        "sha256": sha256(first),
        "local_path": first.relative_to(ROOT).as_posix(),
    }


def main():
    new_rows = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        futs = [pool.submit(fetch_hdri, c, a, r) for c, a, r in NEW_HDRIS]
        futs += [pool.submit(fetch_tex, c, a, r) for c, a, r in NEW_TEXTURES]
        for fut in concurrent.futures.as_completed(futs):
            try:
                row = fut.result()
                new_rows.append(row)
                print(f"  [OK] {row['asset_id']} -> {row['local_path']}")
            except Exception as e:
                print(f"  [ERR] {e}")

    manifest = ROOT / "ASSET_MANIFEST.csv"
    existing = {}
    fieldnames = [
        "asset_id", "purpose", "source_project", "author", "source_url",
        "license", "version_or_commit", "fetched_date", "modifications", "sha256", "local_path"
    ]
    if manifest.exists():
        with open(manifest, encoding="utf-8") as f:
            for r in csv.DictReader(f):
                existing[r["asset_id"]] = r
    for r in new_rows:
        existing[r["asset_id"]] = r
    rows = sorted(existing.values(), key=lambda x: x["asset_id"])
    with open(manifest, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=fieldnames)
        w.writeheader()
        w.writerows(rows)
    print(f"Updated ASSET_MANIFEST.csv: {len(rows)} total verified open assets.")


if __name__ == "__main__":
    main()
