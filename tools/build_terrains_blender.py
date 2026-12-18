"""
SKY DRIFT - Blender 5.x Sculpted 3D Terrain Builder
Builds genuine high-resolution, UV-mapped, PBR-textured 3D terrain meshes (.glb)
for our 3 worlds using Poly Haven CC0 PBR terrain maps, providing authentic multi-layer
topography (cove seabed & coastal headlands, verdant mountain gorge, lunar impact craters)
upon which all Poly Haven photogrammetry rocks, cliffs, castles, and trees sit naturally.
"""
import math
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector, noise

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets" / "imported"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_terrain_material(name: str, tex_dir: Path, prefix: str, uv_scale: float = 18.0, roughness_bias: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (uv_scale, uv_scale, 1.0)
    nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    def _find(suffix):
        for ext in ("jpg", "png"):
            p = tex_dir / f"{prefix}_{suffix}.{ext}"
            if p.exists():
                return p
        return None

    alb = _find("albedo")
    if alb:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(str(alb))
        t.image.pack()
        nt.links.new(mapping.outputs["Vector"], t.inputs["Vector"])
        nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])

    nrm = _find("normal")
    if nrm:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(str(nrm))
        try:
            t.image.colorspace_settings.name = "Non-Color"
        except Exception:
            pass
        t.image.pack()
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = 0.9
        nt.links.new(mapping.outputs["Vector"], t.inputs["Vector"])
        nt.links.new(t.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    rgh = _find("roughness")
    if rgh:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(str(rgh))
        try:
            t.image.colorspace_settings.name = "Non-Color"
        except Exception:
            pass
        t.image.pack()
        nt.links.new(mapping.outputs["Vector"], t.inputs["Vector"])
        nt.links.new(t.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = 0.85 + roughness_bias

    return mat


def fbm(x: float, y: float, octaves: int = 5, scale: float = 0.01) -> float:
    val = 0.0
    amp = 1.0
    freq = scale
    norm = 0.0
    for _ in range(octaves):
        val += noise.noise(Vector((x * freq, y * freq, 1.37))) * amp
        norm += amp
        amp *= 0.5
        freq *= 2.05
    return val / max(norm, 1e-6)


def create_heightfield_glb(name: str, out_path: Path, size: float, res: int, height_fn, mat_fn):
    clear_scene()
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()

    half = size * 0.5
    step = size / res
    grid = []
    for iz in range(res + 1):
        row = []
        z = -half + iz * step
        for ix in range(res + 1):
            x = -half + ix * step
            y = height_fn(x, z)
            # Blender Z-up -> glTF Y-up: map (x, -z, y) so in Godot it becomes (x, y, z)
            v = bm.verts.new((x, -z, y))
            row.append(v)
        grid.append(row)

    uv_layer = bm.loops.layers.uv.new("UVMap")
    for iz in range(res):
        for ix in range(res):
            v00 = grid[iz][ix]
            v10 = grid[iz][ix + 1]
            v11 = grid[iz + 1][ix + 1]
            v01 = grid[iz + 1][ix]
            f = bm.faces.new((v00, v10, v11, v01))
            f.smooth = True
            u0, u1 = ix / res, (ix + 1) / res
            w0, w1 = iz / res, (iz + 1) / res
            f.loops[0][uv_layer].uv = (u0, w0)
            f.loops[1][uv_layer].uv = (u1, w0)
            f.loops[2][uv_layer].uv = (u1, w1)
            f.loops[3][uv_layer].uv = (u0, w1)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mat = mat_fn()
    obj.data.materials.append(mat)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        export_yup=True,
        export_materials="EXPORT",
    )
    print(f"  [OK] Built terrain {out_path.name} ({res}x{res}, {out_path.stat().st_size // 1024} KB)")


def build_cove_terrain():
    # Wide, expansive gleaming turquoise lagoon (y = -14m across central bay & southern ocean approach)
    # framed by dramatic coastal headlands (+18m..+46m) on west, north, and east!
    def h(x, z):
        dx = x / 118.0
        dz = (z + 82.0) / 105.0
        r = math.sqrt(dx * dx + dz * dz)
        # Wide underwater basin in center & southern approach (z > -20)
        if z > -15.0 and abs(x) < 75.0:
            base_sea = -13.0
        else:
            base_sea = -14.5 * math.exp(-r * r * 0.95)
        # Horseshoe rim rising steeply ONLY outside r > 0.85 on west/north/east
        south_open = 1.0 - max(0.0, min(1.0, (z + 18.0) / 68.0))
        rim = max(0.0, (r - 0.78)) * 42.0 * math.exp(-max(0.0, r - 1.50) * 0.45) * south_open
        # Dedicated rocky plateau for the ancient coastal fortress on western headland (-82, -108)
        fort_plateau = 22.0 * math.exp(-((x + 86.0) ** 2 + (z + 108.0) ** 2) / (34.0 ** 2))
        east_headland = 26.0 * math.exp(-((x - 94.0) ** 2 + (z + 82.0) ** 2) / (40.0 ** 2))
        detail = fbm(x, z, 5, 0.015) * 6.5
        raw = base_sea + rim + fort_plateau + east_headland + detail - 3.5
        # Smooth organic island falloff to -18m underwater near mesh boundary (zero square sand borders!)
        edge_r = math.sqrt(x * x + z * z) / 215.0
        island_mask = max(0.0, min(1.0, 1.0 - max(0.0, (edge_r - 0.68) / 0.28)))
        return raw * island_mask - 18.0 * (1.0 - island_mask)

    create_heightfield_glb(
        "GlassCoveTerrain",
        ASSETS / "cove" / "cove_terrain.glb",
        size=460.0,
        res=120,
        height_fn=h,
        mat_fn=lambda: make_terrain_material(
            "CoveTerrainMat", ASSETS / "cove" / "textures" / "coast_sand_02", "coast_sand_02", uv_scale=28.0
        ),
    )


def build_valley_terrain():
    # Deep sinuous emerald canyon running along -Z with terraced ridges on left/right
    # and a serene blossom basin at (0, -210)
    def h(x, z):
        # Sinuous valley spine x_center(z)
        spine_x = math.sin(z * 0.018) * 26.0
        dist_from_spine = abs(x - spine_x)
        # Canyon floor at y ~ 0..4, rising steeply into forested ridges (+35..+78m)
        canyon_walls = 56.0 * (1.0 - math.exp(-(dist_from_spine / 58.0) ** 2.1))
        # Distant alpine amphitheater behind z < -240
        back_range = 65.0 * max(0.0, (-z - 220.0) / 110.0)
        # Gentle blossom meadow bowl near (0, -185)
        meadow_r = math.sqrt((x - spine_x) ** 2 + (z + 185.0) ** 2)
        meadow_flat = math.exp(-(meadow_r / 42.0) ** 2)
        undulation = fbm(x, z, 5, 0.012) * 14.0 + fbm(x + 120, z - 80, 4, 0.035) * 3.5
        base = canyon_walls + back_range + undulation
        return base * (1.0 - 0.72 * meadow_flat) + 1.5 * meadow_flat

    create_heightfield_glb(
        "VerdantValleyTerrain",
        ASSETS / "valley" / "valley_terrain.glb",
        size=520.0,
        res=128,
        height_fn=h,
        mat_fn=lambda: make_terrain_material(
            "ValleyTerrainMat", ASSETS / "valley" / "textures" / "aerial_grass_rock", "aerial_grass_rock", uv_scale=30.0
        ),
    )


def build_lunar_terrain():
    # Authentic multi-scale lunar impact craters + central peak + terraced rim
    craters = [
        (0.0, -165.0, 74.0, 22.0, True),    # Hero crater sanctuary
        (-85.0, -90.0, 42.0, 13.0, False),
        (92.0, -110.0, 48.0, 15.0, False),
        (-45.0, -245.0, 55.0, 16.0, False),
        (68.0, -250.0, 38.0, 11.0, False),
        (-120.0, -185.0, 50.0, 14.0, False),
        (130.0, -200.0, 52.0, 15.0, False),
        (20.0, -60.0, 28.0, 7.5, False),
    ]

    def h(x, z):
        y = fbm(x, z, 5, 0.008) * 16.0 + fbm(x + 70, z + 40, 4, 0.03) * 2.8
        for cx, cz, rad, depth, has_peak in craters:
            r = math.sqrt((x - cx) ** 2 + (z - cz) ** 2) / rad
            if r < 1.8:
                # Parabolic bowl inside r < 1, raised ejecta rim around r ~ 1.05
                bowl = -depth * max(0.0, 1.0 - r * r) ** 1.25
                rim = depth * 0.42 * math.exp(-((r - 1.04) / 0.24) ** 2)
                peak = (depth * 0.35 * math.exp(-(r / 0.18) ** 2)) if has_peak else 0.0
                y += bowl + rim + peak
        return y

    create_heightfield_glb(
        "LunarTranquilityTerrain",
        ASSETS / "lunar" / "lunar_terrain.glb",
        size=1080.0,
        res=144,
        height_fn=h,
        mat_fn=lambda: make_terrain_material(
            "LunarTerrainMat", ASSETS / "lunar" / "textures" / "moon_01", "moon_01", uv_scale=46.0
        ),
    )


if __name__ == "__main__":
    print("=== Building Sculpted PBR 3D Terrains ===")
    build_cove_terrain()
    build_valley_terrain()
    build_lunar_terrain()
    print("ALL TERRAINS BUILT.")
