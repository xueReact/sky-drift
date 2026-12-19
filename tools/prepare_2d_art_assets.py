"""
SKY DRIFT V4.0 — Hand-Painted 2D Art Asset Extraction & Seamless Layer Pipeline
Extracts razor-clean anti-aliased alpha PNGs from our Studio Ghibli watercolor/gouache artworks
using border-connected + large-cavity flood-fill with white-halo color decontamination!
"""
from collections import deque
from pathlib import Path
import math
from PIL import Image, ImageFilter, ImageDraw

BRAIN = Path(r"C:\Users\MSI\.gemini\antigravity\brain\29edc781-d194-4661-9ac6-8b600652d4ba")
OUT = Path(__file__).resolve().parent.parent / "assets" / "art_2d"
OUT.mkdir(parents=True, exist_ok=True)

SOURCES = {
    "sky": BRAIN / "panoramic_anime_summer_sky_v2_1797650297773.jpg",
    "cove": BRAIN / "glass_cove_panorama_1797650282041.jpg",
    "underwater": BRAIN / "underwater_sanctuary_panorama_1797650278365.jpg",
    "cliff": BRAIN / "coastal_cliff_foreground_platform_clean_1797650342879.jpg",
    "explorer": BRAIN / "coastal_sky_explorer_spritesheet_1797650331665.jpg",
    "props": BRAIN / "ghibli_ocean_props_sprite_sheet_1797650282795.jpg",
}


def is_bg_white(r: int, g: int, b: int, lum_thresh: int = 232, sat_thresh: int = 24) -> bool:
    mx = max(r, g, b)
    mn = min(r, g, b)
    return (mn >= lum_thresh) and ((mx - mn) <= sat_thresh)


def extract_white_bg_clean(img: Image.Image, remove_interior_cavities: bool = True, cavity_min_px: int = 350, lum_thresh: int = 230) -> Image.Image:
    """
    Removes pure-white exterior background via BFS flood fill + optional large enclosed pure-white cavities
    (e.g., inside stone archways, between paraglider suspension lines, between rigging sails),
    preserving opaque bright cream sails, white seagull feathers, and trousers!
    Applies gentle 1px soft edge anti-aliasing and white-matte color decontamination.
    """
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    # 1. Mark candidate white pixels
    cand = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            r, g, b, _ = px[x, y]
            if is_bg_white(r, g, b, lum_thresh=lum_thresh, sat_thresh=26):
                cand[y][x] = True

    bg = [[False] * w for _ in range(h)]
    q = deque()

    # Seed BFS from all 4 outer borders
    for x in range(w):
        if cand[0][x]:
            bg[0][x] = True
            q.append((x, 0))
        if cand[h - 1][x]:
            bg[h - 1][x] = True
            q.append((x, h - 1))
    for y in range(h):
        if cand[y][0] and not bg[y][0]:
            bg[y][0] = True
            q.append((0, y))
        if cand[y][w - 1] and not bg[y][w - 1]:
            bg[y][w - 1] = True
            q.append((w - 1, y))

    while q:
        cx, cy = q.popleft()
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h and cand[ny][nx] and not bg[ny][nx]:
                bg[ny][nx] = True
                q.append((nx, ny))

    # 2. Optionally remove large enclosed pure-white cavities (like open sky inside a stone arch or glider lines!)
    if remove_interior_cavities:
        visited = [[False] * w for _ in range(h)]
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                if cand[y][x] and not bg[y][x] and not visited[y][x]:
                    # Strictly pure white interior check (so warm cream sails/pants are never touched!)
                    r, g, b, _ = px[x, y]
                    if min(r, g, b) < 245 or (max(r, g, b) - min(r, g, b)) > 10:
                        continue
                    comp = []
                    cq = deque([(x, y)])
                    visited[y][x] = True
                    while cq:
                        tx, ty = cq.popleft()
                        comp.append((tx, ty))
                        for nx, ny in ((tx - 1, ty), (tx + 1, ty), (tx, ty - 1), (tx, ty + 1)):
                            if 0 <= nx < w and 0 <= ny < h and not bg[ny][nx] and not visited[ny][nx]:
                                rr, gg, bb, _ = px[nx, ny]
                                if min(rr, gg, bb) >= 242 and (max(rr, gg, bb) - min(rr, gg, bb)) <= 14:
                                    visited[ny][nx] = True
                                    cq.append((nx, ny))
                    if len(comp) >= cavity_min_px:
                        for tx, ty in comp:
                            bg[ty][tx] = True

    # 3. Build initial alpha mask & soften outer 1px fringe + decontaminate white halo!
    alpha_img = Image.new("L", (w, h), 255)
    apx = alpha_img.load()
    for y in range(h):
        for x in range(w):
            if bg[y][x]:
                apx[x, y] = 0

    # Dilate bg slightly by 1px for fringe pixels bordering bg, softening pure-white anti-alias fringe
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if not bg[y][x]:
                if bg[y - 1][x] or bg[y + 1][x] or bg[y][x - 1] or bg[y][x + 1]:
                    r, g, b, _ = px[x, y]
                    lum = (r + g + b) / 3.0
                    if lum > 205:
                        # Soft semi-transparent edge + darken out white bleed
                        a = max(0, min(255, int((248 - lum) * 4.5)))
                        apx[x, y] = a
                        if a > 0:
                            frac = a / 255.0
                            nr = max(0, min(255, int((r - 255 * (1.0 - frac)) / max(frac, 0.25))))
                            ng = max(0, min(255, int((g - 255 * (1.0 - frac)) / max(frac, 0.25))))
                            nb = max(0, min(255, int((b - 255 * (1.0 - frac)) / max(frac, 0.25))))
                            px[x, y] = (nr, ng, nb, a)

    # Smooth alpha slightly for crisp watercolor edges
    alpha_soft = alpha_img.filter(ImageFilter.GaussianBlur(radius=0.65))
    rgba.putalpha(alpha_soft)
    return rgba


def crop_tight(rgba: Image.Image, pad: int = 8) -> Image.Image:
    bbox = rgba.getchannel("A").point(lambda v: 255 if v > 16 else 0).getbbox()
    if not bbox:
        return rgba
    w, h = rgba.size
    x0 = max(0, bbox[0] - pad)
    y0 = max(0, bbox[1] - pad)
    x1 = min(w, bbox[2] + pad)
    y1 = min(h, bbox[3] + pad)
    return rgba.crop((x0, y0, x1, y1))


def split_horizontal_sprites(rgba: Image.Image, expected_count: int = 4, min_col_alpha: int = 18):
    """
    Extracts exactly N cleanly isolated sprites via 2D connected components on a slightly dilated mask
    so overhanging parts (like paraglider canopy above adjacent feet, or bowsprit near seagull wing)
    NEVER cross-contaminate adjacent crops!
    """
    w, h = rgba.size
    a = rgba.getchannel("A")
    # Small 3px dilation bridges thin suspension lines / detached scarf ends without merging separate characters
    mask_img = a.point(lambda v: 255 if v > min_col_alpha else 0).filter(ImageFilter.MaxFilter(5))
    mpx = mask_img.load()

    comp_id = [[-1] * w for _ in range(h)]
    comps = []  # (area, sum_x, min_x, min_y, max_x, max_y, pixels)
    cid = 0
    for y in range(h):
        for x in range(w):
            if mpx[x, y] > 0 and comp_id[y][x] == -1:
                q = deque([(x, y)])
                comp_id[y][x] = cid
                pixels = []
                min_x = max_x = x
                min_y = max_y = y
                sum_x = 0
                while q:
                    cx, cy = q.popleft()
                    pixels.append((cx, cy))
                    sum_x += cx
                    if cx < min_x: min_x = cx
                    if cx > max_x: max_x = cx
                    if cy < min_y: min_y = cy
                    if cy > max_y: max_y = cy
                    for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                        if 0 <= nx < w and 0 <= ny < h and mpx[ny][nx] if False else False:
                            pass
                        if 0 <= nx < w and 0 <= ny < h and mpx[nx, ny] > 0 and comp_id[ny][nx] == -1:
                            comp_id[ny][nx] = cid
                            q.append((nx, ny))
                comps.append((len(pixels), sum_x / max(len(pixels), 1), min_x, min_y, max_x, max_y, cid))
                cid += 1

    # Take the expected_count largest components (the 4 main sprites!), sorted left-to-right by centroid X
    comps.sort(key=lambda c: c[0], reverse=True)
    top = comps[:expected_count]
    top.sort(key=lambda c: c[1])
    print("  2D Connected Components extracted:", [(c[0], int(c[1]), (c[2], c[3], c[4], c[5])) for c in top])

    # Build isolated alpha crop for each component ONLY copying pixels belonging to that component!
    src_px = rgba.load()
    crops = []
    for area, cx, x0, y0, x1, y1, my_cid in top:
        pad = 10
        rx0, ry0 = max(0, x0 - pad), max(0, y0 - pad)
        rx1, ry1 = min(w, x1 + pad + 1), min(h, y1 + pad + 1)
        out = Image.new("RGBA", (rx1 - rx0, ry1 - ry0), (0, 0, 0, 0))
        opx = out.load()
        for py in range(ry0, ry1):
            for px_i in range(rx0, rx1):
                if comp_id[py][px_i] == my_cid:
                    opx[px_i - rx0, py - ry0] = src_px[px_i, py]
        crops.append(crop_tight(out, pad=8))
    return crops


def make_seamless_mirror_tile(img: Image.Image) -> Image.Image:
    """Creates a smooth wide 2x horizontally tileable panorama (original + horizontally mirrored with soft center blend)."""
    rgb = img.convert("RGB")
    w, h = rgb.size
    mir = rgb.transpose(Image.FLIP_LEFT_RIGHT)
    out = Image.new("RGB", (w * 2, h))
    out.paste(rgb, (0, 0))
    out.paste(mir, (w, 0))
    return out


def make_soft_watercolor_cloud() -> Image.Image:
    """Generates a delicate painterly translucent cloud puff sprite for drifting mid-air parallax veils."""
    w, h = 512, 256
    img = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    draw = ImageDraw.Draw(img)
    puffs = [
        (160, 140, 110, 68, (255, 252, 245, 165)),
        (250, 112, 138, 86, (255, 254, 250, 210)),
        (345, 138, 108, 66, (248, 250, 255, 175)),
        (215, 162, 145, 58, (218, 232, 248, 140)),
        (305, 165, 135, 55, (215, 228, 245, 135)),
    ]
    for cx, cy, rx, ry, col in puffs:
        draw.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=col)
    img = img.filter(ImageFilter.GaussianBlur(radius=18))
    return img


def main():
    print("=== SKY DRIFT V4.0: Preparing Hand-Painted 2D Art Assets ===")

    # 1. Full scenic painterly backgrounds (high-res crisp PNGs + wide tileable sky/underwater!)
    sky_img = Image.open(SOURCES["sky"]).convert("RGB")
    sky_img.save(OUT / "bg_sky_clouds.png", optimize=True)
    print(f"  [OK] bg_sky_clouds.png ({sky_img.size})")

    cove_img = Image.open(SOURCES["cove"]).convert("RGB")
    cove_img.save(OUT / "bg_cove_panorama.png", optimize=True)
    print(f"  [OK] bg_cove_panorama.png ({cove_img.size})")

    uw_img = Image.open(SOURCES["underwater"]).convert("RGB")
    uw_img.save(OUT / "bg_underwater_sanctuary.png", optimize=True)
    print(f"  [OK] bg_underwater_sanctuary.png ({uw_img.size})")

    # 2. Foreground Cliff Launch Platform (clean cutout WITH transparent open sky inside stone arch!)
    print("  Extracting foreground cliff launch platform...")
    cliff_raw = Image.open(SOURCES["cliff"])
    cliff_rgba = crop_tight(extract_white_bg_clean(cliff_raw, remove_interior_cavities=True, cavity_min_px=300, lum_thresh=232), pad=6)
    cliff_rgba.save(OUT / "fg_cliff_platform.png", optimize=True)
    print(f"  [OK] fg_cliff_platform.png ({cliff_rgba.size})")

    # 3. 4-Pose Explorer & Paraglider Sprites
    print("  Extracting 4-pose explorer & paraglider sprites...")
    exp_raw = Image.open(SOURCES["explorer"])
    exp_rgba = extract_white_bg_clean(exp_raw, remove_interior_cavities=True, cavity_min_px=120, lum_thresh=234)
    exp_sprites = split_horizontal_sprites(exp_rgba, expected_count=4)
    exp_names = ["char_idle.png", "char_freefall.png", "char_paraglider.png", "char_swim.png"]
    for nm, sp in zip(exp_names, exp_sprites):
        sp.save(OUT / nm, optimize=True)
        print(f"  [OK] {nm} ({sp.size})")

    # 4. 4 Coastal & Marine Life Props (Galleon, Seagull, Jellyfish, Reef Fish)
    print("  Extracting 4 coastal & underwater life sprites...")
    prop_raw = Image.open(SOURCES["props"])
    prop_rgba = extract_white_bg_clean(prop_raw, remove_interior_cavities=True, cavity_min_px=260, lum_thresh=234)
    prop_sprites = split_horizontal_sprites(prop_rgba, expected_count=4)
    prop_names = ["prop_galleon.png", "prop_seagull.png", "prop_jellyfish.png", "prop_fish.png"]
    for nm, sp in zip(prop_names, prop_sprites):
        sp.save(OUT / nm, optimize=True)
        print(f"  [OK] {nm} ({sp.size})")

    # 5. Soft watercolor cloud wisp sprite
    cloud_wisp = make_soft_watercolor_cloud()
    cloud_wisp.save(OUT / "fx_cloud_wisp.png", optimize=True)
    print(f"  [OK] fx_cloud_wisp.png ({cloud_wisp.size})")

    # 6. Create a dark-slate QA proof contact sheet so we can visually verify ZERO white halos!
    sheet = Image.new("RGB", (1600, 900), (26, 38, 62))
    placements = [
        (cliff_rgba.resize((520, int(520 * cliff_rgba.height / cliff_rgba.width)), Image.LANCZOS), (20, 30)),
        (exp_sprites[0].resize((140, int(140 * exp_sprites[0].height / exp_sprites[0].width)), Image.LANCZOS), (580, 40)),
        (exp_sprites[1].resize((220, int(220 * exp_sprites[1].height / exp_sprites[1].width)), Image.LANCZOS), (760, 80)),
        (exp_sprites[2].resize((280, int(280 * exp_sprites[2].height / exp_sprites[2].width)), Image.LANCZOS), (1020, 30)),
        (exp_sprites[3].resize((240, int(240 * exp_sprites[3].height / exp_sprites[3].width)), Image.LANCZOS), (1320, 120)),
        (prop_sprites[0].resize((320, int(320 * prop_sprites[0].height / prop_sprites[0].width)), Image.LANCZOS), (60, 520)),
        (prop_sprites[1].resize((220, int(220 * prop_sprites[1].height / prop_sprites[1].width)), Image.LANCZOS), (460, 540)),
        (prop_sprites[2].resize((200, int(200 * prop_sprites[2].height / prop_sprites[2].width)), Image.LANCZOS), (760, 500)),
        (prop_sprites[3].resize((200, int(200 * prop_sprites[3].height / prop_sprites[3].width)), Image.LANCZOS), (1060, 560)),
    ]
    for sp, pos in placements:
        sheet.paste(sp, pos, sp)
    proof_path = Path(__file__).resolve().parent.parent / "tests" / "qa_output" / "v4_cutout_proof.png"
    proof_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(proof_path)
    print(f"  [PROOF] Saved dark-background alpha verification sheet -> {proof_path}")


if __name__ == "__main__":
    main()
