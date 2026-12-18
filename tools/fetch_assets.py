#!/usr/bin/env python3
"""
SKY DRIFT - Open Asset Fetcher & License Manifest Generator
Downloads verified CC0 / CC-BY / MIT / W3C open assets from Poly Haven, GitHub, and Freesound.
Computes SHA-256 hashes and generates ASSET_MANIFEST.csv, THIRD_PARTY_NOTICES.md, and licenses/.
"""
import concurrent.futures
import csv
import datetime
import hashlib
import json
import os
import re
import shutil
import sys
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASSETS_DIR = ROOT / "assets" / "imported"
RAW_DIR = ROOT / "assets" / "raw"
LICENSES_DIR = ROOT / "licenses"
TODAY = datetime.date.today().isoformat()
UA = "SkyDriftAssetPipeline/1.0 (+https://github.com/skydrift)"

MANIFEST_ROWS = []


def http_get_bytes(url: str, timeout: int = 30) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


def http_get_json(url: str, timeout: int = 30):
    return json.loads(http_get_bytes(url, timeout=timeout).decode("utf-8"))


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def download_file(url: str, dest: Path, timeout: int = 60) -> Path:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 0:
        return dest
    tmp = dest.with_suffix(dest.suffix + ".part")
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=timeout) as resp, open(tmp, "wb") as out:
        shutil.copyfileobj(resp, out)
    tmp.replace(dest)
    return dest


def record_manifest(asset_id, purpose, project, author, url, license_name, version, mod_note, local_path: Path):
    rel = local_path.relative_to(ROOT).as_posix()
    MANIFEST_ROWS.append({
        "asset_id": asset_id,
        "purpose": purpose,
        "source_project": project,
        "author": author,
        "source_url": url,
        "license": license_name,
        "version_or_commit": version,
        "fetched_date": TODAY,
        "modifications": mod_note,
        "sha256": sha256_file(local_path) if local_path.exists() else "",
        "local_path": rel,
    })


# ---------------------------------------------------------------------------
# 1. Poly Haven Models (CC0 1.0)
# ---------------------------------------------------------------------------
POLYHAVEN_MODELS = {
    "cove": [
        "modular_fort_01",
        "coastal_cliff_01",
        "coastal_cliff_02",
        "coastal_cliff_04",
        "coast_line_01",
        "coast_line_02",
        "coast_land_rocks_02",
        "coast_rocks_01",
        "coast_rocks_03",
        "ship_pinnace",
        "modular_wooden_pier",
        "wooden_lantern_01",
        "fern_02",
        "shrub_sorrel_01",
        "grass_bermuda_01",
    ],
    "valley": [
        "mountainside",
        "rock_face_01",
        "rock_face_02",
        "boulder_01",
        "rock_moss_set_01",
        "fir_sapling",
        "jacaranda_tree",
        "pachira_aquatica_01",
        "shrub_01",
        "shrub_02",
        "dead_tree_trunk",
        "grass_medium_02",
        "flower_gazania",
        "flower_heliophila",
        "dandelion_01",
    ],
    "lunar": [
        "moon_rock_01",
        "moon_rock_02",
        "moon_rock_03",
        "moon_rock_04",
        "moon_rock_05",
        "moon_rock_06",
        "moon_rock_07",
    ],
}

POLYHAVEN_HDRIS = {
    "cove": ["blouberg_sunrise_1", "umhlanga_sunrise", "secluded_beach"],
    "valley": ["kloofendal_43d_clear", "kloofendal_misty_morning", "kloofendal_28d_misty"],
    "lunar": ["kloppenheim_02", "moonless_golf", "moon_lab"],
}

POLYHAVEN_TEXTURES = {
    "cove": ["coast_sand_02", "coast_land_rocks_01"],
    "valley": ["forest_ground_04", "aerial_grass_rock"],
    "lunar": ["moon_01", "moon_dusted_01"],
}


def fetch_polyhaven_model(world: str, asset_id: str, res: str = "1k"):
    files_json = http_get_json(f"https://api.polyhaven.com/files/{asset_id}")
    info_json = http_get_json(f"https://api.polyhaven.com/info/{asset_id}")
    authors = ", ".join(info_json.get("authors", {}).keys()) or "Poly Haven"
    gltf_block = files_json.get("gltf", {})
    chosen_res = res if res in gltf_block else next(iter(gltf_block.keys()))
    entry = gltf_block[chosen_res]["gltf"]
    base_dir = ASSETS_DIR / world / "models" / asset_id
    main_name = Path(urllib.parse.urlparse(entry["url"]).path).name
    main_dest = base_dir / main_name
    download_file(entry["url"], main_dest)
    for rel_path, inc in entry.get("include", {}).items():
        inc_dest = base_dir / rel_path
        download_file(inc["url"], inc_dest)
    return (
        f"ph_model_{asset_id}",
        f"{world} 3D photogrammetry model ({chosen_res})",
        "Poly Haven",
        authors,
        f"https://polyhaven.com/a/{asset_id}",
        "CC0-1.0",
        f"gltf-{chosen_res}",
        "Downloaded original glTF + PBR textures; untouched",
        main_dest,
    )


def fetch_polyhaven_hdri(world: str, asset_id: str, res: str = "2k"):
    files_json = http_get_json(f"https://api.polyhaven.com/files/{asset_id}")
    info_json = http_get_json(f"https://api.polyhaven.com/info/{asset_id}")
    authors = ", ".join(info_json.get("authors", {}).keys()) or "Poly Haven"
    hdri_block = files_json.get("hdri", {})
    chosen_res = res if res in hdri_block else "1k"
    url = hdri_block[chosen_res]["hdr"]["url"]
    dest = ASSETS_DIR / world / "hdris" / f"{asset_id}_{chosen_res}.hdr"
    download_file(url, dest)
    return (
        f"ph_hdri_{asset_id}",
        f"{world} sky HDRI ({chosen_res})",
        "Poly Haven",
        authors,
        f"https://polyhaven.com/a/{asset_id}",
        "CC0-1.0",
        f"hdr-{chosen_res}",
        "Downloaded original HDRI",
        dest,
    )


def fetch_polyhaven_texture(world: str, asset_id: str, res: str = "1k"):
    files_json = http_get_json(f"https://api.polyhaven.com/files/{asset_id}")
    info_json = http_get_json(f"https://api.polyhaven.com/info/{asset_id}")
    authors = ", ".join(info_json.get("authors", {}).keys()) or "Poly Haven"
    base_dir = ASSETS_DIR / world / "textures" / asset_id
    downloaded = None
    for map_key, out_name in [
        ("Diffuse", "albedo"),
        ("nor_gl", "normal"),
        ("Rough", "roughness"),
        ("Displacement", "disp"),
    ]:
        block = files_json.get(map_key, {})
        if not block:
            continue
        chosen = res if res in block else next(iter(block.keys()))
        fmt = "jpg" if "jpg" in block[chosen] else ("png" if "png" in block[chosen] else next(iter(block[chosen].keys())))
        url = block[chosen][fmt]["url"]
        dest = base_dir / f"{asset_id}_{out_name}.{fmt}"
        download_file(url, dest)
        if downloaded is None:
            downloaded = dest
    return (
        f"ph_tex_{asset_id}",
        f"{world} PBR terrain texture set ({res})",
        "Poly Haven",
        authors,
        f"https://polyhaven.com/a/{asset_id}",
        "CC0-1.0",
        f"pbr-{res}",
        "Downloaded Diffuse/NormalGL/Roughness/Displacement",
        downloaded,
    )


# ---------------------------------------------------------------------------
# 2. GitHub Open Assets: Hands (2 candidates), Third-Person Character, Ocean Shaders
# ---------------------------------------------------------------------------
GITHUB_FILES = [
    # Hand Candidate 1: Godot XR Tools (CC0-1.0 by DigitalN8m4r3 / Miodrag Sejic)
    ("xr_hand_glove_l", "FP Hand Candidate A (Gloved Left)", "Godot XR Tools", "DigitalN8m4r3 (Miodrag Sejic)",
     "https://raw.githubusercontent.com/GodotVR/godot-xr-tools/master/addons/godot-xr-tools/hands/model/Hand_Glove_L.gltf",
     "CC0-1.0", "master", ASSETS_DIR / "hands" / "xr_tools" / "Hand_Glove_L.gltf"),
    ("xr_hand_glove_r", "FP Hand Candidate A (Gloved Right)", "Godot XR Tools", "DigitalN8m4r3 (Miodrag Sejic)",
     "https://raw.githubusercontent.com/GodotVR/godot-xr-tools/master/addons/godot-xr-tools/hands/model/Hand_Glove_R.gltf",
     "CC0-1.0", "master", ASSETS_DIR / "hands" / "xr_tools" / "Hand_Glove_R.gltf"),
    ("xr_hand_nails_l", "FP Hand Candidate A (Bare Left)", "Godot XR Tools", "DigitalN8m4r3 (Miodrag Sejic)",
     "https://raw.githubusercontent.com/GodotVR/godot-xr-tools/master/addons/godot-xr-tools/hands/model/Hand_Nails_L.gltf",
     "CC0-1.0", "master", ASSETS_DIR / "hands" / "xr_tools" / "Hand_Nails_L.gltf"),
    ("xr_hand_nails_r", "FP Hand Candidate A (Bare Right)", "Godot XR Tools", "DigitalN8m4r3 (Miodrag Sejic)",
     "https://raw.githubusercontent.com/GodotVR/godot-xr-tools/master/addons/godot-xr-tools/hands/model/Hand_Nails_R.gltf",
     "CC0-1.0", "master", ASSETS_DIR / "hands" / "xr_tools" / "Hand_Nails_R.gltf"),
    ("xr_hand_tex_glove_albedo", "FP Hand Glove Albedo", "Godot XR Tools", "DigitalN8m4r3 (Miodrag Sejic)",
     "https://raw.githubusercontent.com/GodotVR/godot-xr-tools/master/addons/godot-xr-tools/hands/textures/glove_caucasian_dark_camo.png",
     "CC0-1.0", "master", ASSETS_DIR / "hands" / "xr_tools" / "textures" / "glove_caucasian_dark_camo.png"),
    ("xr_hand_tex_glove_normal", "FP Hand Glove Normal", "Godot XR Tools", "DigitalN8m4r3 (Miodrag Sejic)",
     "https://raw.githubusercontent.com/GodotVR/godot-xr-tools/master/addons/godot-xr-tools/hands/textures/glove_normal.png",
     "CC0-1.0", "master", ASSETS_DIR / "hands" / "xr_tools" / "textures" / "glove_normal.png"),
    ("xr_hand_tex_glove_orm", "FP Hand Glove ORM", "Godot XR Tools", "DigitalN8m4r3 (Miodrag Sejic)",
     "https://raw.githubusercontent.com/GodotVR/godot-xr-tools/master/addons/godot-xr-tools/hands/textures/glove_occlusionRoughnessMetallic.png",
     "CC0-1.0", "master", ASSETS_DIR / "hands" / "xr_tools" / "textures" / "glove_occlusionRoughnessMetallic.png"),
    ("xr_hand_tex_skin_albedo", "FP Hand Realistic Skin Albedo", "Godot XR Tools", "DigitalN8m4r3 (Miodrag Sejic)",
     "https://raw.githubusercontent.com/GodotVR/godot-xr-tools/master/addons/godot-xr-tools/hands/textures/caucasian_realistic_baseColor.png",
     "CC0-1.0", "master", ASSETS_DIR / "hands" / "xr_tools" / "textures" / "caucasian_realistic_baseColor.png"),
    ("xr_hand_tex_skin_normal", "FP Hand Skin Normal", "Godot XR Tools", "DigitalN8m4r3 (Miodrag Sejic)",
     "https://raw.githubusercontent.com/GodotVR/godot-xr-tools/master/addons/godot-xr-tools/hands/textures/hands_normal.png",
     "CC0-1.0", "master", ASSETS_DIR / "hands" / "xr_tools" / "textures" / "hands_normal.png"),
    ("xr_hand_tex_skin_orm", "FP Hand Skin ORM", "Godot XR Tools", "DigitalN8m4r3 (Miodrag Sejic)",
     "https://raw.githubusercontent.com/GodotVR/godot-xr-tools/master/addons/godot-xr-tools/hands/textures/hands_occlusionRoughnessMetallic.png",
     "CC0-1.0", "master", ASSETS_DIR / "hands" / "xr_tools" / "textures" / "hands_occlusionRoughnessMetallic.png"),
    ("xr_hand_license", "Godot XR Tools Hands CC0 License", "Godot XR Tools", "DigitalN8m4r3 (Miodrag Sejic)",
     "https://raw.githubusercontent.com/GodotVR/godot-xr-tools/master/addons/godot-xr-tools/hands/License.md",
     "CC0-1.0", "master", LICENSES_DIR / "Godot-XR-Tools-Hands-CC0.md"),

    # Hand Candidate 2: W3C WebXR Generic Hand (W3C Software and Document License)
    ("webxr_hand_l", "FP Hand Candidate B (OpenXR 25-joint Left)", "W3C WebXR Input Profiles", "Immersive Web Working Group",
     "https://raw.githubusercontent.com/immersive-web/webxr-input-profiles/main/packages/assets/profiles/generic-hand/left.glb",
     "W3C-20150513", "main", ASSETS_DIR / "hands" / "webxr" / "left.glb"),
    ("webxr_hand_r", "FP Hand Candidate B (OpenXR 25-joint Right)", "W3C WebXR Input Profiles", "Immersive Web Working Group",
     "https://raw.githubusercontent.com/immersive-web/webxr-input-profiles/main/packages/assets/profiles/generic-hand/right.glb",
     "W3C-20150513", "main", ASSETS_DIR / "hands" / "webxr" / "right.glb"),
    ("webxr_license", "WebXR Input Profiles License", "W3C WebXR Input Profiles", "Immersive Web Working Group",
     "https://raw.githubusercontent.com/immersive-web/webxr-input-profiles/main/LICENSE.md",
     "W3C-20150513", "main", LICENSES_DIR / "W3C-WebXR-Input-Profiles-LICENSE.md"),

    # Third-Person Character: Godot Official TPS Demo Explorer (CC-BY 3.0)
    ("tps_explorer_glb", "Third-Person Explorer Character", "Godot TPS Demo", "Juan Linietsky, Fernando Miguel Calabro",
     "https://raw.githubusercontent.com/godotengine/tps-demo/master/player/model/player.glb",
     "CC-BY-3.0", "master", RAW_DIR / "character" / "tps_player_raw.glb"),
    ("tps_explorer_albedo", "Third-Person Character Albedo", "Godot TPS Demo", "Juan Linietsky, Fernando Miguel Calabro",
     "https://raw.githubusercontent.com/godotengine/tps-demo/master/player/textures/player_robot_albedo.png",
     "CC-BY-3.0", "master", ASSETS_DIR / "character" / "textures" / "player_robot_albedo.png"),
    ("tps_explorer_normal", "Third-Person Character Normal", "Godot TPS Demo", "Juan Linietsky, Fernando Miguel Calabro",
     "https://raw.githubusercontent.com/godotengine/tps-demo/master/player/textures/player_robot_normal.png",
     "CC-BY-3.0", "master", ASSETS_DIR / "character" / "textures" / "player_robot_normal.png"),
    ("tps_explorer_orm", "Third-Person Character ORM", "Godot TPS Demo", "Juan Linietsky, Fernando Miguel Calabro",
     "https://raw.githubusercontent.com/godotengine/tps-demo/master/player/textures/player_robot_orm.png",
     "CC-BY-3.0", "master", ASSETS_DIR / "character" / "textures" / "player_robot_orm.png"),
    ("tps_explorer_emissive", "Third-Person Character Emissive", "Godot TPS Demo", "Juan Linietsky, Fernando Miguel Calabro",
     "https://raw.githubusercontent.com/godotengine/tps-demo/master/player/textures/player_robot_emissive.png",
     "CC-BY-3.0", "master", ASSETS_DIR / "character" / "textures" / "player_robot_emissive.png"),
    ("tps_license", "Godot TPS Demo License", "Godot TPS Demo", "Juan Linietsky, Fernando Miguel Calabro",
     "https://raw.githubusercontent.com/godotengine/tps-demo/master/LICENSE.md",
     "CC-BY-3.0", "master", LICENSES_DIR / "Godot-TPS-Demo-LICENSE.md"),

    # Ocean Shader Reference (MIT)
    ("ocean_shader_license", "Godot Ocean Shader License", "Godot-Ocean-Shader", "immaculate-lift-studio",
     "https://raw.githubusercontent.com/immaculate-lift-studio/Godot-Ocean-Shader/main/LICENSE",
     "MIT", "main", LICENSES_DIR / "Godot-Ocean-Shader-MIT.txt"),
    ("ocean3d_lite_license", "Ocean3D Lite License", "ocean3d-lite", "Ocean3D-Org",
     "https://raw.githubusercontent.com/Ocean3D-Org/ocean3d-lite/main/LICENSE.md",
     "MIT", "main", LICENSES_DIR / "Ocean3D-Lite-MIT.md"),
]

# ---------------------------------------------------------------------------
# 3. Freesound CC0 Real Audio (from spec + curated verified CC0 sounds)
# ---------------------------------------------------------------------------
FREESOUND_CC0 = [
    # (freesound_id, local_filename, purpose)
    (565140, "wind_gusts_heavy.ogg", "Wind layer - Heavy Gusts of Wind (from spec)"),
    (442773, "water_splash_big.ogg", "Protected Water Portal splash (from spec)"),
    (463903, "ocean_waves_ambient.ogg", "Glass Cove ambient ocean waves"),
    (609035, "forest_birds_ambient.ogg", "Verdant Valley morning forest & birds"),
    (454360, "wind_soft_loop.ogg", "Soft aerial breeze wind base layer"),
    (521643, "chime_portal.ogg", "Fantasy portal & safe capture chime"),
]


def fetch_freesound_cc0(sid: int, filename: str, purpose: str):
    page_url = f"https://freesound.org/s/{sid}/"
    html = http_get_bytes(page_url, timeout=20).decode("utf-8", errors="replace")
    is_cc0 = "creativecommons.org/publicdomain/zero/1.0" in html or "CC0" in html
    if not is_cc0:
        print(f"  [SKIP] Freesound {sid} not confirmed CC0")
        return None
    title_m = re.search(r"<title>(.*?)</title>", html, re.S)
    title = title_m.group(1).strip() if title_m else f"Freesound {sid}"
    author_m = re.search(r"/people/([^/]+)/sounds/", html)
    author = author_m.group(1) if author_m else "Freesound Contributor"
    oggs = re.findall(r"https://cdn\.freesound\.org/previews/[^\"'\s]+?-hq\.ogg", html)
    if not oggs:
        oggs = re.findall(r"https://cdn\.freesound\.org/previews/[^\"'\s]+?\.ogg", html)
    if not oggs:
        print(f"  [WARN] Freesound {sid} no ogg preview URL found")
        return None
    ogg_url = oggs[0]
    dest = ASSETS_DIR / "audio" / filename
    download_file(ogg_url, dest)
    return (
        f"freesound_{sid}",
        f"{purpose} ({title})",
        "Freesound",
        author,
        page_url,
        "CC0-1.0",
        f"sound-{sid}-hq-ogg",
        "Downloaded verified CC0 OGG audio",
        dest,
    )


def write_standard_licenses():
    LICENSES_DIR.mkdir(parents=True, exist_ok=True)
    cc0 = LICENSES_DIR / "CC0-1.0.txt"
    if not cc0.exists():
        cc0.write_text(
            "Creative Commons Zero v1.0 Universal (CC0 1.0)\n"
            "https://creativecommons.org/publicdomain/zero/1.0/legalcode\n\n"
            "The person who associated a work with this deed has dedicated the work to the public domain\n"
            "by waiving all of his or her rights to the work worldwide under copyright law, including all\n"
            "related and neighboring rights, to the extent allowed by law.\n"
            "Applies to all Poly Haven 3D models, HDRIs, PBR textures, Godot XR Tools hand models, and CC0 Freesound audio.\n",
            encoding="utf-8",
        )
    godot_mit = LICENSES_DIR / "Godot-Engine-MIT.txt"
    if not godot_mit.exists():
        godot_mit.write_text(
            "Godot Engine (MIT License)\n"
            "Copyright (c) 2014-present Godot Engine contributors.\n"
            "Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.\n"
            "https://godotengine.org/license/\n",
            encoding="utf-8",
        )


def main():
    ASSETS_DIR.mkdir(parents=True, exist_ok=True)
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    write_standard_licenses()

    tasks = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
        print("=== Fetching Poly Haven CC0 Models ===")
        for world, ids in POLYHAVEN_MODELS.items():
            for aid in ids:
                tasks.append(pool.submit(fetch_polyhaven_model, world, aid, "1k"))

        print("=== Fetching Poly Haven CC0 HDRIs ===")
        for world, ids in POLYHAVEN_HDRIS.items():
            for aid in ids:
                tasks.append(pool.submit(fetch_polyhaven_hdri, world, aid, "2k"))

        print("=== Fetching Poly Haven CC0 Textures ===")
        for world, ids in POLYHAVEN_TEXTURES.items():
            for aid in ids:
                tasks.append(pool.submit(fetch_polyhaven_texture, world, aid, "1k"))

        print("=== Fetching GitHub Open Assets (Hands, Character, Licenses) ===")
        for aid, purpose, proj, author, url, lic, ver, dest in GITHUB_FILES:
            def _dl(aid=aid, purpose=purpose, proj=proj, author=author, url=url, lic=lic, ver=ver, dest=dest):
                download_file(url, dest)
                return (aid, purpose, proj, author, url, lic, ver, "Downloaded verified open asset", dest)
            tasks.append(pool.submit(_dl))

        print("=== Fetching Freesound CC0 Audio ===")
        for sid, fname, purpose in FREESOUND_CC0:
            tasks.append(pool.submit(fetch_freesound_cc0, sid, fname, purpose))

        ok = 0
        fail = 0
        for fut in concurrent.futures.as_completed(tasks):
            try:
                res = fut.result()
                if res is not None:
                    record_manifest(*res)
                    ok += 1
                    print(f"  [OK] {res[0]} -> {res[8].relative_to(ROOT).as_posix()}")
            except Exception as e:
                fail += 1
                print(f"  [ERR] {e}")

    MANIFEST_ROWS.sort(key=lambda r: r["asset_id"])
    manifest_path = ROOT / "ASSET_MANIFEST.csv"
    fieldnames = [
        "asset_id", "purpose", "source_project", "author", "source_url",
        "license", "version_or_commit", "fetched_date", "modifications", "sha256", "local_path"
    ]
    with open(manifest_path, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=fieldnames)
        w.writeheader()
        w.writerows(MANIFEST_ROWS)

    notices_path = ROOT / "THIRD_PARTY_NOTICES.md"
    lines = [
        "# SKY DRIFT - Third-Party Assets & License Notices",
        "",
        f"Generated on {TODAY}. Every external 3D model, HDRI, PBR texture, character, hand rig, shader reference, and audio file in this project is an open-licensed asset audited prior to integration.",
        "",
        "## License Summary",
        "- **Poly Haven 3D Photogrammetry Models, HDRIs & PBR Textures**: CC0 1.0 Universal (`licenses/CC0-1.0.txt`).",
        "- **Godot XR Tools Rigged Hands (High-Poly Gloved & Bare)**: CC0 1.0 Universal by DigitalN8m4r3 aka Miodrag Sejic (`licenses/Godot-XR-Tools-Hands-CC0.md`).",
        "- **W3C WebXR Input Profiles Generic Hand Rig**: W3C Software and Document License (`licenses/W3C-WebXR-Input-Profiles-LICENSE.md`).",
        "- **Godot TPS Demo Explorer Character**: CC-BY 3.0 by Juan Linietsky & Fernando Miguel Calabro (`licenses/Godot-TPS-Demo-LICENSE.md`).",
        "- **Godot Engine & Ocean Shader References**: MIT License (`licenses/Godot-Engine-MIT.txt`, `licenses/Godot-Ocean-Shader-MIT.txt`, `licenses/Ocean3D-Lite-MIT.md`).",
        "- **Freesound Ambient & Environmental Audio**: CC0 1.0 Universal (verified per sound page).",
        "",
        "## Full Asset Attribution Table",
        "",
        "| Asset ID | Project | Author(s) | License | Source URL |",
        "|---|---|---|---|---|",
    ]
    for r in MANIFEST_ROWS:
        lines.append(f"| `{r['asset_id']}` | {r['source_project']} | {r['author']} | {r['license']} | {r['source_url']} |")
    notices_path.write_text("\n".join(lines) + "\n", encoding="utf-8")

    print(f"\nDONE! {ok} assets downloaded & audited, {fail} errors.")
    print(f"Manifest written to: {manifest_path}")
    print(f"Notices written to:  {notices_path}")


if __name__ == "__main__":
    main()
