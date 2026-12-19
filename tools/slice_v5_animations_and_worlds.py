"""
SKY DRIFT V5.0 — Multi-Frame Hand-Painted Character Animation Slicer & Neon City Cutout Pipeline
Slices 4 Studio Ghibli / Spiritfarer sprite sheets into perfectly aligned, zero-jitter,
anti-aliased alpha PNG frames + extracts the rain-soaked Neon City rooftop platform.
"""
from collections import deque
from pathlib import Path
from PIL import Image, ImageFilter

BRAIN = Path(r"C:\Users\MSI\.gemini\antigravity\brain\29edc781-d194-4661-9ac6-8b600652d4ba")
ART = Path(__file__).resolve().parent.parent / "assets" / "art_2d"
ANIM = ART / "anim"
PROOF = Path(__file__).resolve().parent.parent / "tests" / "qa_output" / "v5_anim_proof.png"

SHEETS = {
    "walk": (BRAIN / "sky_explorer_walk_cycle_sheet_v2_1797669119978.jpg", 4, 2, "bottom"),
    "freefall": (BRAIN / "sky_explorer_skydiving_spritesheet_v2_1797669137436.jpg", 3, 2, "center"),
    "paraglider": (BRAIN / "paraglider_soaring_spritesheet_1797669084542.jpg", 3, 2, "center"),
    "swim": (BRAIN / "swim_breaststroke_spritesheet_v2_1797669236489.jpg", 3, 2, "center"),
}

NEON_BG = BRAIN / "neo_tokyo_twilight_panorama_v2_1797669214882.jpg"
NEON_ROOF = BRAIN / "rooftop_launch_platform_v3_1797669292494.jpg"


def is_bg_white(r: int, g: int, b: int, lum_thresh: int = 232, sat_thresh: int = 24) -> bool:
    mx = max(r, g, b)
    mn = min(r, g, b)
    return (mn >= lum_thresh) and ((mx - mn) <= sat_thresh)


def extract_alpha(img: Image.Image, remove_cavities: bool = True, cavity_min: int = 90, lum_thresh: int = 232) -> Image.Image:
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    cand = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            r, g, b, _ = px[x, y]
            if is_bg_white(r, g, b, lum_thresh=lum_thresh, sat_thresh=26):
                cand[y][x] = True

    bg = [[False] * w for _ in range(h)]
    q = deque()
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

    if remove_cavities:
        visited = [[False] * w for _ in range(h)]
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                if cand[y][x] and not bg[y][x] and not visited[y][x]:
                    r, g, b, _ = px[x, y]
                    if min(r, g, b) < 244 or (max(r, g, b) - min(r, g, b)) > 12:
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
                                if min(rr, gg, bb) >= 240 and (max(rr, gg, bb) - min(rr, gg, bb)) <= 16:
                                    visited[ny][nx] = True
                                    cq.append((nx, ny))
                    if len(comp) >= cavity_min:
                        for tx, ty in comp:
                            bg[ty][tx] = True

    alpha_img = Image.new("L", (w, h), 255)
    apx = alpha_img.load()
    for y in range(h):
        for x in range(w):
            if bg[y][x]:
                apx[x, y] = 0

    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if not bg[y][x]:
                if bg[y - 1][x] or bg[y + 1][x] or bg[y][x - 1] or bg[y][x + 1]:
                    r, g, b, _ = px[x, y]
                    lum = (r + g + b) / 3.0
                    if lum > 202:
                        a = max(0, min(255, int((248 - lum) * 4.5)))
                        apx[x, y] = a
                        if a > 0:
                            frac = a / 255.0
                            nr = max(0, min(255, int((r - 255 * (1.0 - frac)) / max(frac, 0.25))))
                            ng = max(0, min(255, int((g - 255 * (1.0 - frac)) / max(frac, 0.25))))
                            nb = max(0, min(255, int((b - 255 * (1.0 - frac)) / max(frac, 0.25))))
                            px[x, y] = (nr, ng, nb, a)

    rgba.putalpha(alpha_img.filter(ImageFilter.GaussianBlur(radius=0.55)))
    return rgba


def crop_tight(rgba: Image.Image, pad: int = 4) -> Image.Image:
    bbox = rgba.getchannel("A").point(lambda v: 255 if v > 18 else 0).getbbox()
    if not bbox:
        return rgba
    w, h = rgba.size
    return rgba.crop((max(0, bbox[0] - pad), max(0, bbox[1] - pad), min(w, bbox[2] + pad), min(h, bbox[3] + pad)))


def slice_grid_uniform(name: str, src_path: Path, cols: int, rows: int, align_mode: str):
    print(f"  Slicing {name} ({cols}x{rows}, align={align_mode})...")
    raw = Image.open(src_path)
    rgba = extract_alpha(raw, remove_cavities=True, cavity_min=80, lum_thresh=232)
    w, h = rgba.size
    cw = w / cols
    ch = h / rows

    tight_frames = []
    max_w = 0
    max_h = 0
    for r in range(rows):
        for c in range(cols):
            cell = rgba.crop((int(c * cw), int(r * ch), int((c + 1) * cw), int((r + 1) * ch)))
            t = crop_tight(cell, pad=6)
            tight_frames.append(t)
            max_w = max(max_w, t.width)
            max_h = max(max_h, t.height)

    # Normalize ALL frames in this cycle onto an IDENTICAL canvas size so zero jump/jitter occurs in AnimatedSprite2D!
    out_w = max_w + 16
    out_h = max_h + 16
    out_dir = ANIM / name
    out_dir.mkdir(parents=True, exist_ok=True)
    saved = []
    for idx, tf in enumerate(tight_frames):
        canvas = Image.new("RGBA", (out_w, out_h), (0, 0, 0, 0))
        ox = (out_w - tf.width) // 2
        if align_mode == "bottom":
            oy = out_h - tf.height - 6  # Lock feet strictly on ground baseline!
        else:
            oy = (out_h - tf.height) // 2
        canvas.paste(tf, (ox, oy), tf)
        fp = out_dir / f"frame_{idx:02d}.png"
        canvas.save(fp, optimize=True)
        saved.append(canvas)
    print(f"    [OK] {len(saved)} frames saved to {out_dir.name}/ ({out_w}x{out_h})")
    return saved


def main():
    print("=== SKY DRIFT V5.0: Slicing 26 Hand-Painted Animation Frames + Neon City ===")
    all_sets = {}
    for name, (src, cols, rows, align) in SHEETS.items():
        all_sets[name] = slice_grid_uniform(name, src, cols, rows, align)

    # Neon Rainy City Panorama & Foreground Rooftop Cutout
    bg_neon = Image.open(NEON_BG).convert("RGB")
    bg_neon.save(ART / "bg_neon_city.png", optimize=True)
    print(f"  [OK] bg_neon_city.png ({bg_neon.size})")

    roof_raw = Image.open(NEON_ROOF)
    roof_rgba = crop_tight(extract_alpha(roof_raw, remove_cavities=True, cavity_min=45, lum_thresh=232), pad=6)
    roof_rgba.save(ART / "fg_neon_rooftop.png", optimize=True)
    print(f"  [OK] fg_neon_rooftop.png ({roof_rgba.size})")

    # Build dark-background visual proof sheet!
    proof = Image.new("RGB", (1600, 960), (22, 28, 48))
    y_cur = 18
    for name in ("walk", "freefall", "paraglider", "swim"):
        frames = all_sets[name]
        x_cur = 18
        target_h = 150 if name != "paraglider" else 175
        for fr in frames:
            sc = target_h / max(fr.height, 1)
            rs = fr.resize((int(fr.width * sc), target_h), Image.LANCZOS)
            proof.paste(rs, (x_cur, y_cur), rs)
            x_cur += rs.width + 10
        y_cur += target_h + 18

    # Paste neon rooftop cutout on bottom right
    sc_r = 220 / max(roof_rgba.height, 1)
    rs_r = roof_rgba.resize((int(roof_rgba.width * sc_r), 220), Image.LANCZOS)
    proof.paste(rs_r, (18, y_cur), rs_r)
    PROOF.parent.mkdir(parents=True, exist_ok=True)
    proof.save(PROOF)
    print(f"  [PROOF] Saved {PROOF}")


if __name__ == "__main__":
    main()
