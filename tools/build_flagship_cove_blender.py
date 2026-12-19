"""
SKY DRIFT V3.0 Flagship Refactor - Blender 5.3 High-Craft Glass Cove Asset Builder
Builds:
1. cove_flagship_terrain.glb (180x180 sculpted coastal island & underwater reef basin):
   - Uses 2K Poly Haven CC0 coast_sand_02 (seabed/beach) + coast_land_rocks_01 (cliff/promontory)
     assigned cleanly by slope & elevation!
   - Features a towering sheer southern sea-cliff promontory at (0, +104m, +92m) where the
     ancient coastal fortress overlook sits naturally on solid rock (NO floating sci-fi pod!).
   - Wide crystal-clear turquoise lagoon (-6m..-18m) with natural submerged reef ridges,
     sandy coves, and dramatic headlands tapering organically underwater into the infinite sea.
2. cliff_fortress_overlook.glb:
   - Grounded stone bastion & cantilevered weathered timber jump-balcony built from real
     Poly Haven CC0 castle_wall_slates_2k & weathered_planks_2k PBR materials.
   - Replaces the primitive geometric ObservationPod completely! Open center leap-gangway
     overlooking the sheer cliff & turquoise cove below (ZERO floating glowing rings!).
3. underwater_kelp.glb & reef_fish.glb:
   - Smooth organic swaying kelp fronds and streamlined iridescent reef fish for vibrant
     underwater exploration life (MultiMeshInstance3D).
"""
import math
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector, noise

ROOT = Path(__file__).resolve().parent.parent
COVE = ROOT / "assets" / "imported" / "cove"
TEX = COVE / "textures"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(name: str, tex_dir: Path, prefix: str, uv_scale=(1.0, 1.0), rough_fallback=0.75, normal_strength=0.95):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    def _find(suf):
        for ext in ("jpg", "png"):
            p = tex_dir / f"{prefix}_{suf}.{ext}"
            if p.exists():
                return p
        return None

    alb = _find("albedo")
    if alb:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(str(alb), check_existing=True)
        t.image.pack()
        nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
        nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])

    nrm = _find("normal")
    if nrm:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(str(nrm), check_existing=True)
        try:
            t.image.colorspace_settings.name = "Non-Color"
        except Exception:
            pass
        t.image.pack()
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = normal_strength
        nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
        nt.links.new(t.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    rgh = _find("roughness")
    if rgh:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(str(rgh), check_existing=True)
        try:
            t.image.colorspace_settings.name = "Non-Color"
        except Exception:
            pass
        t.image.pack()
        nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
        nt.links.new(t.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = rough_fallback

    return mat


def fbm(x: float, z: float, octaves: int = 5, scale: float = 0.012) -> float:
    val = 0.0
    amp = 1.0
    freq = scale
    norm = 0.0
    for _ in range(octaves):
        val += noise.noise(Vector((x * freq, z * freq, 2.71))) * amp
        norm += amp
        amp *= 0.5
        freq *= 2.04
    return val / max(norm, 1e-6)


def cove_height(x: float, z: float) -> float:
    # 1. Wide, expansive sunlit turquoise lagoon basin centered at (0, -68) — 100% open deep water!
    dx_b = x / 138.0
    dz_b = (z + 68.0) / 128.0
    rb = math.sqrt(dx_b * dx_b + dz_b * dz_b)
    lagoon = -17.0 * math.exp(-rb * rb * 0.85)

    # 2. Towering sheer launch cliff promontory on southern edge at (0, +106) rising cleanly to Y = +104m!
    # Drops SHEER & VERTICAL right in front of the cantilevered timber balcony (z = +87 -> +68) so player NEVER clips!
    px = x / 38.0
    pz = (z - 110.0) / 34.0
    pr = math.sqrt(px * px + pz * pz)
    cliff_profile = 1.0 / (1.0 + math.exp((pr - 0.90) * 7.5))
    launch_cliff = 114.0 * cliff_profile
    if z < 89.0:
        sheer = max(0.0, min(1.0, (z - 70.0) / 19.0))
        launch_cliff *= sheer * sheer * (3.0 - 2.0 * sheer)

    # 3. Framing horseshoe coastal headlands pulled wider out so bay feels vast, cinematic & majestic!
    west_head = 58.0 * math.exp(-((x + 152.0) ** 2 / (52.0 ** 2) + (z + 64.0) ** 2 / (96.0 ** 2)))
    east_head = 64.0 * math.exp(-((x - 156.0) ** 2 / (54.0 ** 2) + (z + 62.0) ** 2 / (92.0 ** 2)))
    north_arch = 54.0 * math.exp(-((x - 12.0) ** 2 / (125.0 ** 2) + (z + 235.0) ** 2 / (44.0 ** 2)))
    # Lower pier beach terrace on West cove (-94, -92)
    pier_bench = 15.0 * math.exp(-((x + 102.0) ** 2 + (z + 94.0) ** 2) / (30.0 ** 2))

    # 4. Gentle submerged sandy reef contours deep on seabed (-14m..-10m) — never jutting into surface!
    reef_l = 4.2 * math.exp(-((x + 34.0) ** 2 + (z + 62.0) ** 2) / (28.0 ** 2))
    reef_r = 4.5 * math.exp(-((x - 36.0) ** 2 + (z + 94.0) ** 2) / (30.0 ** 2))

    # Multi-scale organic geological strata + coastal noise
    strata = fbm(x, z, 5, 0.013) * 8.0 + fbm(x + 90.0, z - 60.0, 4, 0.040) * 2.0
    raw = lagoon + launch_cliff + west_head + east_head + north_arch + pier_bench + reef_l + reef_r + strata - 4.2

    # Guarantee open deep lagoon across central bay (-65..+65, z=-145..+45) so ships & swimmer always have rich water!
    bay_open = math.exp(-((x / 72.0) ** 4 + ((z + 52.0) / 88.0) ** 4))
    raw = raw * (1.0 - bay_open * 0.75) + (-15.5 + reef_l * 0.6 + reef_r * 0.6) * (bay_open * 0.75)

    # Level the exact cliff-fortress summit pad around (0, +94) at Y = 103.5m so stone bastion sits flush!
    pad_d = math.sqrt((x / 16.0) ** 2 + ((z - 96.0) / 13.0) ** 2)
    pad_blend = math.exp(-(pad_d ** 3.6))
    raw = raw * (1.0 - pad_blend) + 103.5 * pad_blend

    # Smooth organic island falloff to -20m underwater at outer mesh boundary
    edge_r = math.sqrt((x / 295.0) ** 2 + ((z + 30.0) / 295.0) ** 2)
    island_mask = max(0.0, min(1.0, 1.0 - max(0.0, (edge_r - 0.70) / 0.26)))
    return raw * island_mask - 20.0 * (1.0 - island_mask)


def build_flagship_terrain():
    print("\n=== Building Flagship Glass Cove 180x180 Terrain ===")
    clear_scene()
    size = 620.0
    res = 180
    half = size * 0.5
    step = size / res

    mesh = bpy.data.meshes.new("FlagshipCoveTerrain")
    bm = bmesh.new()

    sand_mat = make_pbr_mat("CoveSand2K", TEX / "coast_sand_02_2k", "coast_sand_02", uv_scale=(34.0, 34.0), normal_strength=0.95)
    rock_mat = make_pbr_mat("CoveCliffRock2K", TEX / "coast_land_rocks_01_2k", "coast_land_rocks_01", uv_scale=(26.0, 26.0), normal_strength=1.15)
    mesh.materials.append(sand_mat)
    mesh.materials.append(rock_mat)

    grid = []
    heights = []
    for iz in range(res + 1):
        row = []
        hrow = []
        z = -half + iz * step - 20.0
        for ix in range(res + 1):
            x = -half + ix * step
            y = cove_height(x, z)
            row.append(bm.verts.new((x, -z, y)))
            hrow.append(y)
        grid.append(row)
        heights.append(hrow)

    uv_layer = bm.loops.layers.uv.new("UVMap")
    for iz in range(res):
        for ix in range(res):
            v00 = grid[iz][ix]
            v10 = grid[iz][ix + 1]
            v11 = grid[iz + 1][ix + 1]
            v01 = grid[iz + 1][ix]
            f = bm.faces.new((v00, v10, v11, v01))
            f.smooth = True
            h_avg = 0.25 * (heights[iz][ix] + heights[iz][ix + 1] + heights[iz + 1][ix + 1] + heights[iz + 1][ix])
            dh = max(abs(heights[iz][ix + 1] - heights[iz][ix]), abs(heights[iz + 1][ix] - heights[iz][ix])) / step
            # Assign cliff rock above sea level or on steep slopes; golden-white coastal sand in lagoon & beach shallows
            f.material_index = 1 if (h_avg > 2.2 or dh > 0.42) else 0
            u0, u1 = ix / res, (ix + 1) / res
            w0, w1 = iz / res, (iz + 1) / res
            f.loops[0][uv_layer].uv = (u0, w0)
            f.loops[1][uv_layer].uv = (u1, w0)
            f.loops[2][uv_layer].uv = (u1, w1)
            f.loops[3][uv_layer].uv = (u0, w1)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("FlagshipCoveTerrain", mesh)
    bpy.context.collection.objects.link(obj)
    out_path = COVE / "cove_flagship_terrain.glb"
    bpy.ops.export_scene.gltf(filepath=str(out_path), export_format="GLB", export_yup=True, export_materials="EXPORT")
    print(f"  [OK] Exported {out_path.name} ({out_path.stat().st_size // 1024} KB)")


def add_uv_box(bm, uv_layer, center, size_xyz, mat_idx, uv_density=0.5):
    """Creates a clean UV-mapped architectural stone/timber block in Blender Z-up coords (X, -Z_godot, Y_godot)."""
    cx, cy_b, cz_b = center[0], -center[2], center[1]
    hx, hy, hz = size_xyz[0] * 0.5, size_xyz[2] * 0.5, size_xyz[1] * 0.5
    verts = [
        bm.verts.new((cx - hx, cy_b - hy, cz_b - hz)),
        bm.verts.new((cx + hx, cy_b - hy, cz_b - hz)),
        bm.verts.new((cx + hx, cy_b + hy, cz_b - hz)),
        bm.verts.new((cx - hx, cy_b + hy, cz_b - hz)),
        bm.verts.new((cx - hx, cy_b - hy, cz_b + hz)),
        bm.verts.new((cx + hx, cy_b - hy, cz_b + hz)),
        bm.verts.new((cx + hx, cy_b + hy, cz_b + hz)),
        bm.verts.new((cx - hx, cy_b + hy, cz_b + hz)),
    ]
    faces_def = [
        ((0, 3, 2, 1), size_xyz[0], size_xyz[2]),  # bottom
        ((4, 5, 6, 7), size_xyz[0], size_xyz[2]),  # top
        ((0, 1, 5, 4), size_xyz[0], size_xyz[1]),  # front
        ((2, 3, 7, 6), size_xyz[0], size_xyz[1]),  # back
        ((1, 2, 6, 5), size_xyz[2], size_xyz[1]),  # right
        ((3, 0, 4, 7), size_xyz[2], size_xyz[1]),  # left
    ]
    for idxs, wu, hv in faces_def:
        f = bm.faces.new([verts[i] for i in idxs])
        f.material_index = mat_idx
        f.smooth = False
        u = wu * uv_density
        v = hv * uv_density
        f.loops[0][uv_layer].uv = (0.0, 0.0)
        f.loops[1][uv_layer].uv = (u, 0.0)
        f.loops[2][uv_layer].uv = (u, v)
        f.loops[3][uv_layer].uv = (0.0, v)


def build_cliff_fortress_overlook():
    """
    Replaces primitive ObservationPod completely!
    Origin (0, 0, 0) corresponds to player standing floor level on the stone bastion terrace,
    with a weathered timber diving plank / overlook deck jutting dramatically northward (-Z) over the 104m sea cliff!
    """
    print("\n=== Building Real Stone & Timber Cliff Fortress Overlook ===")
    clear_scene()
    mesh = bpy.data.meshes.new("CliffFortressOverlook")
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    stone_mat = make_pbr_mat("FortressStone2K", TEX / "castle_wall_slates_2k", "castle_wall_slates", uv_scale=(1.0, 1.0), normal_strength=1.15)
    plank_mat = make_pbr_mat("WeatheredPlanks2K", TEX / "weathered_planks_2k", "weathered_planks", uv_scale=(1.0, 1.0), normal_strength=1.05)

    iron_mat = bpy.data.materials.new("ForgedIron")
    iron_mat.use_nodes = True
    bsdf = iron_mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.07, 0.08, 0.09, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.48
    bsdf.inputs["Metallic"].default_value = 0.88

    mesh.materials.append(stone_mat)  # 0
    mesh.materials.append(plank_mat)  # 1
    mesh.materials.append(iron_mat)   # 2

    # 1. Massive grounded stone bastion foundation embedded deeply into cliff rock (-14m..0m)
    add_uv_box(bm, uv_layer, (0.0, -7.2, 2.2), (14.5, 14.4, 11.0), 0, 0.22)
    # Upper stone flagstone terrace deck
    add_uv_box(bm, uv_layer, (0.0, -0.35, 1.8), (13.2, 0.7, 9.8), 0, 0.30)

    # 2. Stone parapet battlements on Left, Right, and Back (leaving wide scenic opening in front!)
    # Back wall with low scenic crenellations
    add_uv_box(bm, uv_layer, (0.0, 0.65, 6.2), (13.2, 1.3, 0.9), 0, 0.35)
    for mx in (-5.4, -2.7, 0.0, 2.7, 5.4):
        add_uv_box(bm, uv_layer, (mx, 1.60, 6.2), (1.35, 0.65, 0.95), 0, 0.35)
    # Left & Right stone side walls + corner watchtowers/piers
    add_uv_box(bm, uv_layer, (-6.15, 0.65, 1.6), (0.95, 1.3, 9.2), 0, 0.35)
    add_uv_box(bm, uv_layer, (6.15, 0.65, 1.6), (0.95, 1.3, 9.2), 0, 0.35)
    # Front stone buttresses flanking the timber gangway (open 4.2m wide sea-view portal!)
    add_uv_box(bm, uv_layer, (-4.3, 0.80, -2.85), (3.8, 1.6, 1.05), 0, 0.35)
    add_uv_box(bm, uv_layer, (4.3, 0.80, -2.85), (3.8, 1.6, 1.05), 0, 0.35)
    # Stone pillar lanterns posts flanking the cliff edge
    add_uv_box(bm, uv_layer, (-2.55, 1.45, -2.85), (0.95, 2.9, 0.95), 0, 0.38)
    add_uv_box(bm, uv_layer, (2.55, 1.45, -2.85), (0.95, 2.9, 0.95), 0, 0.38)
    # Stone capstones
    add_uv_box(bm, uv_layer, (-2.55, 3.00, -2.85), (1.18, 0.24, 1.18), 0, 0.38)
    add_uv_box(bm, uv_layer, (2.55, 3.00, -2.85), (1.18, 0.24, 1.18), 0, 0.38)

    # 3. Dramatic Cantilevered Weathered-Timber Cliff Jump Balcony jutting out over the sheer drop (-2.6m to -6.8m)!
    # Heavy under-deck timber beams & angled corbel struts
    for bx in (-1.65, -0.55, 0.55, 1.65):
        add_uv_box(bm, uv_layer, (bx, -0.32, -4.4), (0.28, 0.36, 4.8), 1, 0.45)
    # Individual weathered deck planks with realistic small gaps!
    for i in range(15):
        pz = -2.45 - i * 0.31
        w = 4.1 if i < 9 else (3.3 if i < 12 else 2.5)
        jitter = math.sin(i * 2.1) * 0.012
        add_uv_box(bm, uv_layer, (0.0, -0.05 + jitter, pz), (w, 0.11, 0.27), 1, 0.50)

    # Timber balcony side rails (open at the very front tip for unobstructed leap!)
    for side in (-1.0, 1.0):
        # Posts
        for pz in (-3.2, -4.6, -5.6):
            rx = side * (1.92 if pz > -5.0 else 1.55)
            add_uv_box(bm, uv_layer, (rx, 0.55, pz), (0.16, 1.12, 0.16), 1, 0.6)
        # Top handrail beam
        add_uv_box(bm, uv_layer, (side * 1.92, 1.08, -3.9), (0.18, 0.12, 2.4), 1, 0.5)
        # Mid rail
        add_uv_box(bm, uv_layer, (side * 1.92, 0.56, -3.9), (0.12, 0.09, 2.4), 1, 0.5)
        # Forged iron bracket straps on pillar caps
        add_uv_box(bm, uv_layer, (side * 1.92, 1.04, -3.2), (0.21, 0.06, 0.21), 2, 1.0)
        add_uv_box(bm, uv_layer, (side * 1.92, 1.04, -4.6), (0.21, 0.06, 0.21), 2, 1.0)

    # Timber diagonal support braces anchoring balcony into stone cliff wall below
    for side in (-1.55, 1.55):
        add_uv_box(bm, uv_layer, (side, -1.65, -3.8), (0.34, 2.5, 0.38), 1, 0.45)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("CliffFortressOverlook", mesh)
    bpy.context.collection.objects.link(obj)
    out_path = COVE / "cliff_fortress_overlook.glb"
    bpy.ops.export_scene.gltf(filepath=str(out_path), export_format="GLB", export_yup=True, export_materials="EXPORT")
    print(f"  [OK] Exported {out_path.name} ({out_path.stat().st_size // 1024} KB)")


def build_underwater_life():
    """Builds smooth organic swaying kelp cluster & iridescent reef fish GLBs for underwater cove life."""
    print("\n=== Building Underwater Kelp & Reef Fish ===")
    # 1. Kelp frond cluster
    clear_scene()
    mesh = bpy.data.meshes.new("UnderwaterKelp")
    bm = bmesh.new()
    mat = bpy.data.materials.new("KelpFrond")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.06, 0.34, 0.20, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.42
    mesh.materials.append(mat)

    for stalk in range(5):
        ang = stalk * (math.tau / 5.0) + 0.3
        ox = math.cos(ang) * 0.28
        oy = math.sin(ang) * 0.28
        h_max = 3.2 + (stalk % 3) * 1.1
        segs = 10
        prev = None
        for s in range(segs + 1):
            t = s / float(segs)
            z = t * h_max
            sway = math.sin(t * 4.5 + stalk) * 0.22 * t
            w = (0.16 * (1.0 - t * 0.72)) * (0.8 + 0.35 * math.sin(t * 9.0))
            dx = -math.sin(ang) * w
            dy = math.cos(ang) * w
            vl = bm.verts.new((ox + sway - dx, oy + sway * 0.5 - dy, z))
            vr = bm.verts.new((ox + sway + dx, oy + sway * 0.5 + dy, z))
            if prev is not None:
                f = bm.faces.new((prev[0], prev[1], vr, vl))
                f.smooth = True
            prev = (vl, vr)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("UnderwaterKelp", mesh)
    bpy.context.collection.objects.link(obj)
    out_kelp = COVE / "underwater_kelp.glb"
    bpy.ops.export_scene.gltf(filepath=str(out_kelp), export_format="GLB", export_yup=True, export_materials="EXPORT")
    print(f"  [OK] Exported {out_kelp.name}")

    # 2. Streamlined reef fish
    clear_scene()
    fmesh = bpy.data.meshes.new("ReefFish")
    bm = bmesh.new()
    fmat = bpy.data.materials.new("TropicalFishMat")
    fmat.use_nodes = True
    bsdf = fmat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.14, 0.76, 0.88, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.22
    bsdf.inputs["Metallic"].default_value = 0.32
    fmesh.materials.append(fmat)

    # Fusiform fish body along -Z (Blender +Y)
    prof = [
        (-0.34, 0.005, 0.01),
        (-0.22, 0.048, 0.09),
        (-0.06, 0.062, 0.13),
        (0.10,  0.042, 0.10),
        (0.24,  0.014, 0.03),
        (0.38,  0.006, 0.13),  # forked tail fin flare!
    ]
    rings = []
    segs = 10
    for y_pos, rx, rz in prof:
        ring = []
        for s in range(segs):
            a = (s / segs) * math.tau
            ring.append(bm.verts.new((math.cos(a) * rx, -y_pos, math.sin(a) * rz)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
            f.smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(fmesh)
    bm.free()
    fobj = bpy.data.objects.new("ReefFish", fmesh)
    bpy.context.collection.objects.link(fobj)
    out_fish = COVE / "reef_fish.glb"
    bpy.ops.export_scene.gltf(filepath=str(out_fish), export_format="GLB", export_yup=True, export_materials="EXPORT")
    print(f"  [OK] Exported {out_fish.name}")


if __name__ == "__main__":
    build_flagship_terrain()
    build_cliff_fortress_overlook()
    build_underwater_life()
    print("\nFLAGSHIP COVE ASSETS COMPLETE.")
