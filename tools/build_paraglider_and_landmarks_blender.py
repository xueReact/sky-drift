"""
SKY DRIFT V2.0 - Blender 5.3 Hero 3D Paraglider & Architectural Landmark Builder
Creates high-craft sculpted PBR .glb assets:
1. paraglider_wing.glb: 13-cell arched elliptical ram-air paraglider canopy with sculpted air-cell ribs,
   leading-edge intakes, twin riser suspension lines, and ergonomic brake toggle handles.
2. sky_arch_bridge.glb: Monumental twin-pylon suspension & arch bridge spanning 340m over an emerald river gorge,
   complete with catenary cables, vertical suspenders, roadway deck, lamps, and central sky-dive overlook deck.
3. bridge_canyon_terrain.glb: Dramatic 640m river gorge + turquoise lake basin beneath the Sky Arch Bridge.
4. ice_canyon_terrain.glb: Sculpted glacial fjord & mirror-sea ice valley for Aurora Ice Canyon.
"""
import math
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector, noise

ROOT = Path(__file__).resolve().parent.parent
SHARED = ROOT / "assets" / "imported" / "shared"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, roughness=0.45, metallic=0.0, emission=None, emission_strength=0.0, alpha=1.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
    if emission and emission_strength > 0.0 and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def fbm(x: float, y: float, octaves: int = 5, scale: float = 0.01) -> float:
    val, amp, freq, norm = 0.0, 1.0, scale, 0.0
    for _ in range(octaves):
        val += noise.noise(Vector((x * freq, y * freq, 2.71))) * amp
        norm += amp
        amp *= 0.5
        freq *= 2.05
    return val / max(norm, 1e-6)


# ---------------------------------------------------------------------------
# 1. Sculpted 13-Cell Ram-Air Paraglider Canopy + Suspension Lines + Handles
# ---------------------------------------------------------------------------
def build_paraglider():
    clear_scene()
    mesh = bpy.data.meshes.new("ParagliderCanopy")
    bm = bmesh.new()

    mat_ivory = make_mat("WingIvory", (0.94, 0.96, 0.99), roughness=0.42)
    mat_cyan = make_mat("WingSkyCyan", (0.09, 0.66, 0.88), roughness=0.38)
    mat_gold = make_mat("WingAmberGold", (0.98, 0.68, 0.16), roughness=0.35, emission=(0.98, 0.68, 0.16), emission_strength=0.25)
    mat_navy = make_mat("WingDarkNavy", (0.08, 0.14, 0.24), roughness=0.52)
    mat_line = make_mat("RiserLine", (0.14, 0.17, 0.22), roughness=0.55, metallic=0.3)
    mat_handle = make_mat("BrakeHandle", (0.95, 0.36, 0.18), roughness=0.35)

    for m in (mat_ivory, mat_cyan, mat_gold, mat_navy, mat_line, mat_handle):
        mesh.materials.append(m)

    # Canopy hangs ~3.4m above pilot origin (0, 0, 0 in Godot Y-up; in Blender Z-up -> z=3.4, forward=-Y -> glTF -Z)
    span_half = 4.6
    cells = 13
    span_steps = cells * 4  # 4 subdivisions per inflated air cell!
    chord_steps = 12
    canopy_height = 3.55

    # Generate top and bottom airfoil skins with inflated cell ribs
    top_grid = []
    bot_grid = []
    for ix in range(span_steps + 1):
        u = (ix / span_steps) * 2.0 - 1.0  # -1..+1 across wingspan
        arch_ang = u * 0.88  # Graceful overhead paraglider arc
        x = math.sin(arch_ang) * (span_half / 0.77)
        arch_drop = (1.0 - math.cos(arch_ang)) * 1.85
        # Elliptical chord taper toward wingtips
        chord = 2.35 * math.sqrt(max(0.08, 1.0 - (u * 0.92) ** 2))
        sweep_back = (u * u) * 0.65
        # Cell puff rib bulge (scalloped ram-air pillow shape!)
        cell_phase = (ix % 4) / 4.0
        rib_puff = math.sin(cell_phase * math.pi) * 0.14 * math.sqrt(max(0.1, 1.0 - u * u))

        top_row, bot_row = [], []
        for iz in range(chord_steps + 1):
            v = iz / chord_steps  # 0 = leading edge (-Z in Godot = +Y in Blender), 1 = trailing edge
            # NACA-inspired cambered airfoil thickness
            thick = (0.34 * math.sqrt(max(0.0, v)) - 0.18 * v - 0.15 * v * v) * chord * 0.42
            camber = math.sin(v * math.pi) * 0.16 * chord
            # Blender Y+ -> Godot Z-, so leading edge is +Y, trailing edge is -Y
            y_bl = (0.45 - v) * chord - sweep_back
            z_top = canopy_height - arch_drop + camber + thick + rib_puff * math.sin(v * math.pi)
            z_bot = canopy_height - arch_drop + camber * 0.35 - thick * 0.32 - rib_puff * 0.45 * math.sin(v * math.pi)
            top_row.append(bm.verts.new((x, y_bl, z_top)))
            bot_row.append(bm.verts.new((x, y_bl, z_bot)))
        top_grid.append(top_row)
        bot_grid.append(bot_row)

    # Connect top skin, bottom skin, and trailing/leading edges
    for ix in range(span_steps):
        u_mid = abs(((ix + 0.5) / span_steps) * 2.0 - 1.0)
        cell_idx = ix // 4
        # Racing graphic pattern: bold cyan center & tips, crisp ivory mid, golden chevron accent!
        for iz in range(chord_steps):
            v_mid = (iz + 0.5) / chord_steps
            if u_mid > 0.78:
                mat_i = 1  # Cyan wingtips
            elif abs(v_mid - (0.28 + u_mid * 0.32)) < 0.11:
                mat_i = 2  # Golden aerodynamic chevron stripe
            elif v_mid < 0.22:
                mat_i = 3  # Dark navy leading edge intake accent
            elif cell_idx % 2 == 0 and u_mid < 0.35:
                mat_i = 1  # Sky cyan center cells
            else:
                mat_i = 0  # Luminous ivory sailcloth

            # Top face (normal +Z)
            f1 = bm.faces.new((top_grid[ix][iz], top_grid[ix + 1][iz], top_grid[ix + 1][iz + 1], top_grid[ix][iz + 1]))
            f1.material_index = mat_i
            f1.smooth = True

            # Bottom face (normal -Z, visible when player looks UP in first-person!)
            f2 = bm.faces.new((bot_grid[ix][iz], bot_grid[ix][iz + 1], bot_grid[ix + 1][iz + 1], bot_grid[ix + 1][iz]))
            f2.material_index = mat_i if v_mid > 0.15 else 3
            f2.smooth = True

    # Add crisp thin cylindrical suspension lines (risers) from canopy ribs to left/right pilot risers
    def add_line(p0: Vector, p1: Vector, radius: float = 0.008, mat_idx: int = 4):
        d = p1 - p0
        length = d.length
        if length < 1e-4:
            return
        d_n = d.normalized()
        up = Vector((0, 0, 1)) if abs(d_n.z) < 0.9 else Vector((1, 0, 0))
        u_ax = d_n.cross(up).normalized()
        v_ax = d_n.cross(u_ax).normalized()
        segs = 6
        r0, r1 = [], []
        for s in range(segs):
            a = (s / segs) * math.tau
            off = u_ax * (math.cos(a) * radius) + v_ax * (math.sin(a) * radius)
            r0.append(bm.verts.new(p0 + off))
            r1.append(bm.verts.new(p1 + off))
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_idx
            f.smooth = True

    for side_idx, sign in enumerate((-1.0, 1.0)):
        riser_knot = Vector((sign * 0.42, 0.08, 1.45))
        pilot_anchor = Vector((sign * 0.34, 0.02, 0.55))
        # Main lower riser strap
        add_line(pilot_anchor, riser_knot, 0.016, 3)
        # Brake toggle handle loop hovering neatly within player reach
        handle_pos = Vector((sign * 0.46, 0.24, 1.18))
        add_line(riser_knot, handle_pos, 0.010, 5)
        add_line(handle_pos + Vector((-0.05, 0, 0)), handle_pos + Vector((0.05, 0, 0)), 0.022, 5)

        # Fan of suspension lines to canopy bottom rib nodes
        for rib_i in range(2, span_steps // 2, 4):
            idx = (span_steps // 2 + int(sign * rib_i))
            idx = max(1, min(span_steps - 1, idx))
            for chord_i in (2, 6, 10):
                top_pt = bot_grid[idx][chord_i].co.copy()
                add_line(riser_knot, top_pt, 0.006, 4)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("ParagliderWing", mesh)
    bpy.context.collection.objects.link(obj)
    SHARED.mkdir(parents=True, exist_ok=True)
    out = SHARED / "paraglider_wing.glb"
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", export_yup=True, export_materials="EXPORT")
    print(f"  [OK] Built {out.name} ({out.stat().st_size // 1024} KB)")


# ---------------------------------------------------------------------------
# 2. Monumental Grand Sky Arch & Suspension Bridge (360m span)
# ---------------------------------------------------------------------------
def build_sky_bridge():
    clear_scene()
    mesh = bpy.data.meshes.new("SkyArchBridge")
    bm = bmesh.new()

    mat_steel = make_mat("BridgeSteelWhite", (0.86, 0.89, 0.93), roughness=0.34, metallic=0.58)
    mat_deck = make_mat("BridgeAsphalt", (0.14, 0.16, 0.19), roughness=0.82, metallic=0.05)
    mat_accent = make_mat("BridgeCyanGlow", (0.18, 0.88, 1.0), roughness=0.2, emission=(0.20, 0.88, 1.0), emission_strength=2.6)
    mat_warm = make_mat("BridgeWarmLamp", (1.0, 0.84, 0.52), roughness=0.2, emission=(1.0, 0.82, 0.45), emission_strength=3.5)
    mat_cable = make_mat("BridgeCable", (0.28, 0.32, 0.38), roughness=0.4, metallic=0.85)

    for m in (mat_steel, mat_deck, mat_accent, mat_warm, mat_cable):
        mesh.materials.append(m)

    def add_box(center, size, mat_idx=0, rot_x=0.0, rot_y=0.0):
        ret = bmesh.ops.create_cube(bm, size=1.0)
        verts = ret["verts"]
        for v in verts:
            v.co.x *= size[0]
            v.co.y *= size[1]
            v.co.z *= size[2]
            if rot_y != 0.0:
                ca, sa = math.cos(rot_y), math.sin(rot_y)
                nx = v.co.x * ca + v.co.z * sa
                nz = -v.co.x * sa + v.co.z * ca
                v.co.x, v.co.z = nx, nz
            if rot_x != 0.0:
                ca, sa = math.cos(rot_x), math.sin(rot_x)
                ny = v.co.y * ca - v.co.z * sa
                nz = v.co.y * sa + v.co.z * ca
                v.co.y, v.co.z = ny, nz
            v.co += Vector(center)
        for f in bm.faces:
            if all(v in verts for v in f.verts):
                f.material_index = mat_idx

    # Bridge spans along X axis (-190..+190m), deck at Z=0 (in Blender Z-up -> Godot Y=0)
    # Main roadway deck + side girders
    add_box((0, 0, -1.1), (380.0, 16.0, 2.2), 1)
    add_box((0, -8.4, -0.3), (380.0, 1.2, 2.6), 0)
    add_box((0, 8.4, -0.3), (380.0, 1.2, 2.6), 0)
    # Luminous glowing edge strips along the entire 380m span
    add_box((0, -9.1, 0.2), (380.0, 0.25, 0.35), 2)
    add_box((0, 9.1, 0.2), (380.0, 0.25, 0.35), 2)

    # Twin Monumental Towers at x = -95m and x = +95m (rising +72m above deck, descending -160m into canyon!)
    for tx in (-95.0, 95.0):
        for ty in (-9.2, 9.2):
            add_box((tx, ty, -42.0), (5.2, 4.6, 228.0), 0)
        # Cross beams on tower
        for hz in (24.0, 48.0, 68.0, -35.0, -78.0):
            add_box((tx, 0.0, hz), (4.2, 18.8, 3.8), 0)
        add_box((tx, 0.0, 71.0), (4.6, 20.0, 1.4), 2)

    # Sweeping Under-Deck Steel Arch spanning between towers (-95..+95)
    arch_segs = 28
    for i in range(arch_segs):
        t0 = -1.0 + 2.0 * (i / arch_segs)
        t1 = -1.0 + 2.0 * ((i + 1) / arch_segs)
        x0, x1 = t0 * 95.0, t1 * 95.0
        z0 = -36.0 * (t0 * t0) - 3.5
        z1 = -36.0 * (t1 * t1) - 3.5
        xm, zm = (x0 + x1) * 0.5, (z0 + z1) * 0.5
        dx, dz = x1 - x0, z1 - z0
        seg_len = math.sqrt(dx * dx + dz * dz)
        ang = math.atan2(dz, dx)
        for ty in (-7.2, 7.2):
            add_box((xm, ty, zm), (seg_len + 0.5, 2.2, 2.8), 0, rot_y=-ang)

    # Catenary Main Suspension Cables & Vertical Suspender Hangers
    c_segs = 32
    for i in range(c_segs):
        t0 = -1.0 + 2.0 * (i / c_segs)
        t1 = -1.0 + 2.0 * ((i + 1) / c_segs)
        x0, x1 = t0 * 95.0, t1 * 95.0
        z0 = 12.0 + 56.0 * (t0 * t0)
        z1 = 12.0 + 56.0 * (t1 * t1)
        xm, zm = (x0 + x1) * 0.5, (z0 + z1) * 0.5
        dx, dz = x1 - x0, z1 - z0
        seg_len = math.sqrt(dx * dx + dz * dz)
        ang = math.atan2(dz, dx)
        for ty in (-8.6, 8.6):
            add_box((xm, ty, zm), (seg_len + 0.4, 0.9, 0.9), 4, rot_y=-ang)
            # Vertical hanger every 2 segments
            if i % 2 == 0 and abs(xm) < 88.0:
                h_len = max(2.0, zm)
                add_box((xm, ty, h_len * 0.5), (0.35, 0.35, h_len), 4)

    # Warm bridge street lamps along the span (magical at sunset & night!)
    for lx in range(-160, 161, 24):
        if abs(lx) < 12:
            continue
        for ty in (-7.8, 7.8):
            add_box((lx, ty, 3.8), (0.28, 0.28, 7.2), 0)
            add_box((lx, ty * 0.88, 7.2), (0.9, 1.4, 0.45), 3)

    # Cantilevered Sky-Dive Glass Observation Balcony jutting out toward +Y (Godot -Z) at center x=0!
    add_box((0.0, 12.8, -0.35), (12.0, 9.2, 0.7), 0)
    add_box((0.0, 17.3, 0.08), (12.0, 0.3, 0.22), 2)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("SkyArchBridge", mesh)
    bpy.context.collection.objects.link(obj)
    out = SHARED / "sky_arch_bridge.glb"
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", export_yup=True, export_materials="EXPORT")
    print(f"  [OK] Built {out.name} ({out.stat().st_size // 1024} KB)")


def make_pbr_tex_mat(name: str, tex_dir: Path, prefix: str, uv_scale: float = 24.0, fallback_col=(0.4, 0.5, 0.4), rough=0.82):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (*fallback_col, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (uv_scale, uv_scale, 1.0)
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
        t.image = bpy.data.images.load(str(alb))
        t.image.pack()
        nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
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
        nm.inputs["Strength"].default_value = 0.85
        nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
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
        nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
        nt.links.new(t.outputs["Color"], bsdf.inputs["Roughness"])
    return mat


def build_floating_island_monolith():
    # Solid sculpted Studio-Ghibli / Avatar floating rock island:
    # Lush grassy top plateau (material 0) + craggy tapered rocky underside spire (material 1)
    clear_scene()
    mesh = bpy.data.meshes.new("FloatingIsleMonolith")
    bm = bmesh.new()

    mat_top = make_pbr_tex_mat("IsleTopGrass", ROOT / "assets" / "imported" / "valley" / "textures" / "forest_ground_04", "forest_ground_04", 4.0, (0.22, 0.44, 0.20), 0.88)
    mat_rock = make_pbr_tex_mat("IsleUnderRock", ROOT / "assets" / "imported" / "cove" / "textures" / "coast_land_rocks_01", "coast_land_rocks_01", 4.0, (0.36, 0.34, 0.31), 0.90)
    mesh.materials.append(mat_top)
    mesh.materials.append(mat_rock)

    segs = 28
    rings_spec = [
        (2.4, 0.0, 0),    # Top dome center
        (2.0, 6.2, 0),    # Mid plateau
        (1.0, 12.0, 0),   # Grassy cliff rim
        (-1.8, 12.6, 1),  # Upper rock overhang
        (-7.5, 9.8, 1),   # Craggy mid cliff
        (-15.0, 6.0, 1),  # Tapered spire
        (-23.0, 2.2, 1),  # Lower spire tip
        (-28.0, 0.0, 1),  # Bottom apex
    ]
    uv_layer = bm.loops.layers.uv.new("UVMap")
    ring_verts = []
    for rz, rad, _m in rings_spec:
        if rad == 0.0:
            ring_verts.append([bm.verts.new((0.0, 0.0, rz))])
        else:
            row = []
            for s in range(segs):
                a = (s / segs) * math.tau
                n1 = noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4, rz * 0.12)))
                n2 = noise.noise(Vector((math.cos(a) * 3.0, math.sin(a) * 3.0, rz * 0.25)))
                rr = rad * (1.0 + 0.22 * n1 + 0.09 * n2)
                zz = rz + n1 * (1.1 if rz > 0 else 2.0)
                row.append(bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, zz)))
            ring_verts.append(row)

    # Top fan
    top_c = ring_verts[0][0]
    for s in range(segs):
        sn = (s + 1) % segs
        f = bm.faces.new((top_c, ring_verts[1][s], ring_verts[1][sn]))
        f.material_index = 0
        f.smooth = True
        for lp in f.loops:
            lp[uv_layer].uv = (lp.vert.co.x * 0.08 + 0.5, lp.vert.co.y * 0.08 + 0.5)

    # Middle rings
    for r_i in range(1, len(rings_spec) - 2):
        r0 = ring_verts[r_i]
        r1 = ring_verts[r_i + 1]
        mat_i = 0 if r_i == 1 else 1
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r1[s], r1[sn], r0[sn]))
            f.material_index = mat_i
            f.smooth = True
            for lp in f.loops:
                lp[uv_layer].uv = (lp.vert.co.x * 0.06 + 0.5, lp.vert.co.z * 0.05 + 0.5)

    # Bottom apex fan
    bot_c = ring_verts[-1][0]
    last_r = ring_verts[-2]
    for s in range(segs):
        sn = (s + 1) % segs
        f = bm.faces.new((last_r[s], bot_c, last_r[sn]))
        f.material_index = 1
        f.smooth = True
        for lp in f.loops:
            lp[uv_layer].uv = (lp.vert.co.x * 0.08 + 0.5, lp.vert.co.z * 0.05 + 0.5)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("FloatingIsleMonolith", mesh)
    bpy.context.collection.objects.link(obj)
    out = SHARED / "floating_isle_monolith.glb"
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", export_yup=True, export_materials="EXPORT")
    print(f"  [OK] Built {out.name} ({out.stat().st_size // 1024} KB)")


# ---------------------------------------------------------------------------
# 3. Sculpted PBR-Textured Terrains for Bridge River Gorge & Aurora Ice Canyon
# ---------------------------------------------------------------------------
def build_extra_terrains():
    def create_hf(name, out_path, size, res, h_fn, mat_fn):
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
                y = h_fn(x, z)
                row.append(bm.verts.new((x, -z, y)))
            grid.append(row)
        uv_layer = bm.loops.layers.uv.new("UVMap")
        for iz in range(res):
            for ix in range(res):
                f = bm.faces.new((grid[iz][ix], grid[iz][ix + 1], grid[iz + 1][ix + 1], grid[iz + 1][ix]))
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
        obj.data.materials.append(mat_fn())
        out_path.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=str(out_path), export_format="GLB", export_yup=True, export_materials="EXPORT")
        print(f"  [OK] Built {out_path.name} ({out_path.stat().st_size // 1024} KB)")

    def h_bridge(x, z):
        river_half = 68.0 + max(0.0, (-z - 70.0) * 0.65)
        ax = abs(x)
        wall = 152.0 * (1.0 - math.exp(-max(0.0, (ax - river_half * 0.55) / 62.0) ** 2.2))
        bed = -16.0 * math.exp(-((ax / river_half) ** 2))
        detail = fbm(x, z, 5, 0.009) * 22.0 + fbm(x + 90, z - 40, 3, 0.03) * 4.5
        return bed + wall + detail

    create_hf(
        "BridgeGorgeTerrain",
        SHARED / "bridge_gorge_terrain.glb",
        920.0,
        128,
        h_bridge,
        lambda: make_pbr_tex_mat("BridgeCanyonPBR", ROOT / "assets" / "imported" / "valley" / "textures" / "aerial_grass_rock", "aerial_grass_rock", 34.0, (0.24, 0.34, 0.22), 0.88),
    )

    def h_ice(x, z):
        fjord_w = 72.0 + max(0.0, (-z - 80.0) * 0.85)
        ax = abs(x)
        glacier = 135.0 * (1.0 - math.exp(-max(0.0, (ax - fjord_w * 0.6) / 56.0) ** 2.4))
        bed = -14.0 * math.exp(-((ax / fjord_w) ** 2))
        ridges = abs(fbm(x, z, 5, 0.011)) * 32.0
        return bed + glacier + ridges - 4.0

    create_hf(
        "AuroraIceTerrain",
        SHARED / "aurora_ice_terrain.glb",
        960.0,
        128,
        h_ice,
        lambda: make_pbr_tex_mat("AuroraSnowPBR", ROOT / "assets" / "imported" / "ice" / "textures" / "snow_02", "snow_02", 36.0, (0.72, 0.84, 0.94), 0.32),
    )


if __name__ == "__main__":
    print("=== Building V2.0 Hero Paraglider, Sky Arch Bridge, Floating Monolith & Textured Terrains ===")
    build_paraglider()
    build_sky_bridge()
    build_floating_island_monolith()
    build_extra_terrains()
    print("DONE.")
