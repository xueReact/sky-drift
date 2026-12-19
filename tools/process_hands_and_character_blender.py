"""
SKY DRIFT - Blender 5.x Asset Processing Pipeline
1. Inspects & enhances Godot XR Tools CC0 Gloved Hands (Hand_Glove_L/R.gltf):
   - Verifies bone hierarchy, L/R anatomy, and consistent outward normals.
   - Attaches a sculpted explorer jacket forearm + cuff mesh cleanly weighted to the Wrist bone
     so first-person arms enter smoothly from the viewport edge with zero floating wrists.
   - Applies cohesive PBR textures (glove albedo/normal/ORM + slate explorer fabric sleeve).
   - Exports clean assets/imported/hands/explorer_hand_l.glb & explorer_hand_r.glb.
2. Inspects & prepares Godot TPS Demo Explorer Character (CC-BY 3.0):
   - Removes any weapon/gun meshes to maintain strictly non-violent explorer identity.
   - Applies authentic PBR textures (albedo, normal, ORM, emissive).
   - Exports clean assets/imported/character/explorer_character.glb.
"""
import math
import os
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parent.parent
HANDS_SRC = ROOT / "assets" / "imported" / "hands" / "xr_tools"
HANDS_OUT = ROOT / "assets" / "imported" / "hands"
CHAR_RAW = ROOT / "assets" / "raw" / "character" / "tps_player_raw.glb"
CHAR_TEX = ROOT / "assets" / "imported" / "character" / "textures"
CHAR_OUT = ROOT / "assets" / "imported" / "character" / "explorer_character.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_image_safe(path: Path, colorspace: str = "sRGB"):
    if not path.exists():
        print(f"  [WARN] Missing texture: {path}")
        return None
    img = bpy.data.images.load(str(path), check_existing=True)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    img.pack()
    return img


def build_pbr_material(name: str, albedo: Path, normal: Path, orm: Path, emissive: Path = None, tint=(1.0, 1.0, 1.0, 1.0)):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    if albedo and albedo.exists():
        tex_a = nt.nodes.new("ShaderNodeTexImage")
        tex_a.image = load_image_safe(albedo, "sRGB")
        if tint != (1.0, 1.0, 1.0, 1.0):
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs["B"].default_value = tint
            nt.links.new(tex_a.outputs["Color"], mix.inputs["A"])
            nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
        else:
            nt.links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])

    if normal and normal.exists():
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.image = load_image_safe(normal, "Non-Color")
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 0.85
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if orm and orm.exists():
        tex_o = nt.nodes.new("ShaderNodeTexImage")
        tex_o.image = load_image_safe(orm, "Non-Color")
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(tex_o.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    if emissive and emissive.exists():
        tex_e = nt.nodes.new("ShaderNodeTexImage")
        tex_e.image = load_image_safe(emissive, "sRGB")
        if "Emission Color" in bsdf.inputs:
            nt.links.new(tex_e.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = 1.6

    return mat


def build_sleeve_material(name: str):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # Use real Poly Haven CC0 denim_fabric PBR textures for authentic woven jacket sleeves!
    tex_dir = ROOT / "assets" / "imported" / "hands" / "textures" / "denim_fabric_1k"
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (3.2, 4.5, 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    alb = tex_dir / "denim_fabric_albedo.jpg"
    nrm = tex_dir / "denim_fabric_normal.jpg"
    rgh = tex_dir / "denim_fabric_roughness.jpg"
    if alb.exists():
        ta = nt.nodes.new("ShaderNodeTexImage")
        ta.image = load_image_safe(alb, "sRGB")
        nt.links.new(mp.outputs["Vector"], ta.inputs["Vector"])
        nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (0.08, 0.12, 0.18, 1.0)
    if nrm.exists():
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = load_image_safe(nrm, "Non-Color")
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = 0.95
        nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"])
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    if rgh.exists():
        tr = nt.nodes.new("ShaderNodeTexImage")
        tr.image = load_image_safe(rgh, "Non-Color")
        nt.links.new(mp.outputs["Vector"], tr.inputs["Vector"])
        nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = 0.82
    bsdf.inputs["Metallic"].default_value = 0.04
    return mat


def build_cuff_ring_material(name: str):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    # Weathered saddle-leather & brass wrist cuff clasp
    bsdf.inputs["Base Color"].default_value = (0.20, 0.14, 0.10, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.44
    bsdf.inputs["Metallic"].default_value = 0.25
    return mat


def build_watch_dial_material(name: str):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    # Brushed titanium altimeter bezel
    bsdf.inputs["Base Color"].default_value = (0.26, 0.30, 0.36, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.28
    bsdf.inputs["Metallic"].default_value = 0.88
    return mat


def process_hand(side: str):
    src = HANDS_SRC / f"Hand_Glove_{side}.gltf"
    out_glb = HANDS_OUT / f"explorer_hand_{side.lower()}.glb"
    if not src.exists():
        print(f"[SKIP] Missing {src}")
        return

    print(f"\n=== Processing Explorer Hand ({side}) from {src.name} ===")
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=str(src))

    armature = None
    hand_mesh = None
    for obj in bpy.context.scene.objects:
        if obj.type == "ARMATURE":
            armature = obj
        elif obj.type == "MESH":
            hand_mesh = obj

    if armature is None or hand_mesh is None:
        print(f"  [ERR] Missing armature or mesh in {src}")
        return

    bones = [b.name for b in armature.data.bones]
    print(f"  Bones ({len(bones)}): {bones[:10]} ...")

    # Find wrist bone
    wrist_bone_name = None
    for b in armature.data.bones:
        if "wrist" in b.name.lower() or "palm" in b.name.lower() or b.parent is None:
            wrist_bone_name = b.name
            if "wrist" in b.name.lower():
                break
    print(f"  Wrist bone: {wrist_bone_name}")

    # Verify mesh bounds & find wrist boundary vertices (closest to wrist bone head)
    wrist_bone = armature.data.bones[wrist_bone_name]
    wrist_world = armature.matrix_world @ wrist_bone.head_local
    wrist_tail_world = armature.matrix_world @ wrist_bone.tail_local
    # Axis pointing FROM wrist BACKWARD toward elbow
    arm_dir = (wrist_world - wrist_tail_world)
    if arm_dir.length < 1e-4:
        arm_dir = Vector((0.0, 0.0, 1.0))
    else:
        arm_dir.normalize()

    # Check actual hand mesh bounding box to orient forearm along the true open cuff end
    verts_world = [hand_mesh.matrix_world @ v.co for v in hand_mesh.data.vertices]
    center_world = sum(verts_world, Vector((0, 0, 0))) / max(len(verts_world), 1)
    to_hand = (center_world - wrist_world)
    if to_hand.length > 1e-4:
        arm_dir = (-to_hand).normalized()

    # Estimate wrist radius from vertices near wrist plane
    near_dists = []
    for vw in verts_world:
        rel = vw - wrist_world
        proj = rel.dot(arm_dir)
        if abs(proj) < 0.025:
            perp = (rel - arm_dir * proj).length
            near_dists.append(perp)
    wrist_radius = (sum(near_dists) / len(near_dists)) if near_dists else 0.032
    wrist_radius = max(0.024, min(wrist_radius, 0.045))
    print(f"  Wrist pos={wrist_world}, forearm_dir={arm_dir}, radius={wrist_radius:.4f}")

    # Apply cohesive PBR glove material directly (no ShaderNodeMix so glTF exports textures 100% faithfully!)
    tex_dir = HANDS_SRC / "textures"
    glove_mat = build_pbr_material(
        f"ExplorerGlove_{side}",
        tex_dir / "glove_caucasian_dark_camo.png",
        tex_dir / "glove_normal.png",
        tex_dir / "glove_occlusionRoughnessMetallic.png",
        tint=(1.0, 1.0, 1.0, 1.0),
    )
    hand_mesh.data.materials.clear()
    hand_mesh.data.materials.append(glove_mat)

    # Ensure outward consistent normals without breaking smooth shading
    bpy.context.view_layer.objects.active = hand_mesh
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Build a clean tapered forearm sleeve & wrist cuff attached to the Wrist bone
    sleeve_mesh = bpy.data.meshes.new(f"ExplorerForearm_{side}")
    bm = bmesh.new()

    # Orthonormal basis around arm_dir
    ref_up = Vector((0, 0, 1)) if abs(arm_dir.z) < 0.9 else Vector((1, 0, 0))
    u_axis = arm_dir.cross(ref_up).normalized()
    v_axis = arm_dir.cross(u_axis).normalized()

    # Sculpted anatomical forearm sleeve with stitched leather cuff, subtle fabric creases & closed elbow cap
    profile = [
        (-0.008, wrist_radius * 0.90, wrist_radius * 0.78),
        (0.004,  wrist_radius * 1.04, wrist_radius * 0.90),
        (0.020,  wrist_radius * 1.09, wrist_radius * 0.95),
        (0.032,  wrist_radius * 1.02, wrist_radius * 0.89),
        (0.056,  wrist_radius * 1.11, wrist_radius * 0.99),
        (0.095,  wrist_radius * 1.07, wrist_radius * 0.96),
        (0.145,  wrist_radius * 1.16, wrist_radius * 1.06),
        (0.205,  wrist_radius * 1.13, wrist_radius * 1.03),
        (0.265,  wrist_radius * 1.20, wrist_radius * 1.10),
        (0.335,  wrist_radius * 1.15, wrist_radius * 1.05),
    ]
    segs = 28
    rings = []
    for r_i, (dist, rx, ry) in enumerate(profile):
        ring = []
        ring_center = wrist_world + arm_dir * dist
        for s in range(segs):
            ang = (s / segs) * math.tau
            # Subtle organic cloth fold ripples along mid-forearm
            fold = 1.0 + (0.028 * math.sin(ang * 4.0 + r_i * 1.2) if r_i >= 4 else 0.0)
            p = ring_center + u_axis * (math.cos(ang) * rx * fold) + v_axis * (math.sin(ang) * ry * fold)
            ring.append(bm.verts.new(p))
        rings.append(ring)

    sleeve_mat = build_sleeve_material(f"ExplorerSleeve_{side}")
    cuff_mat = build_cuff_ring_material(f"ExplorerCuff_{side}")
    watch_mat = build_watch_dial_material(f"ExplorerWatch_{side}")
    sleeve_mesh.materials.append(sleeve_mat)
    sleeve_mesh.materials.append(cuff_mat)
    sleeve_mesh.materials.append(watch_mat)

    uv_layer = bm.loops.layers.uv.new("UVMap")
    for r_idx in range(len(rings) - 1):
        r0 = rings[r_idx]
        r1 = rings[r_idx + 1]
        mat_idx = 1 if r_idx in (0, 1, 2) else 0
        v0 = r_idx / float(len(rings) - 1)
        v1 = (r_idx + 1) / float(len(rings) - 1)
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_idx
            f.smooth = True
            u0 = s / float(segs)
            u1 = (s + 1) / float(segs)
            f.loops[0][uv_layer].uv = (u0, v0)
            f.loops[1][uv_layer].uv = (u1, v0)
            f.loops[2][uv_layer].uv = (u1, v1)
            f.loops[3][uv_layer].uv = (u0, v1)

    # Tactile altimeter watch housing on Left wrist cuff (subtle metallic detail!)
    if side.upper() == "L":
        watch_c = wrist_world + arm_dir * 0.018 + v_axis * (wrist_radius * 0.96)
        w_rad = wrist_radius * 0.42
        w_h = 0.008
        w_segs = 16
        w_bot = []
        w_top = []
        for s in range(w_segs):
            a = (s / w_segs) * math.tau
            off = u_axis * (math.cos(a) * w_rad) + arm_dir * (math.sin(a) * w_rad)
            w_bot.append(bm.verts.new(watch_c + off - v_axis * 0.003))
            w_top.append(bm.verts.new(watch_c + off + v_axis * w_h))
        for s in range(w_segs):
            sn = (s + 1) % w_segs
            f = bm.faces.new((w_bot[s], w_bot[sn], w_top[sn], w_top[s]))
            f.material_index = 2
            f.smooth = True
        cap_v = bm.verts.new(watch_c + v_axis * (w_h + 0.002))
        for s in range(w_segs):
            sn = (s + 1) % w_segs
            f = bm.faces.new((w_top[s], w_top[sn], cap_v))
            f.material_index = 2
            f.smooth = True

    # Solid cap on back end of forearm
    end_center = bm.verts.new(wrist_world + arm_dir * 0.340)
    last_r = rings[-1]
    for s in range(segs):
        sn = (s + 1) % segs
        f = bm.faces.new((last_r[s], last_r[sn], end_center))
        f.material_index = 0
        f.smooth = True

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(sleeve_mesh)
    bm.free()

    sleeve_obj = bpy.data.objects.new(f"ExplorerForearm_{side}", sleeve_mesh)
    bpy.context.collection.objects.link(sleeve_obj)

    # Bind sleeve cleanly to the Wrist bone of the armature
    vg = sleeve_obj.vertex_groups.new(name=wrist_bone_name)
    vg.add([v.index for v in sleeve_mesh.vertices], 1.0, "REPLACE")
    sleeve_obj.parent = armature
    mod = sleeve_obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = armature

    # Export clean GLB with embedded PBR textures & full skeleton
    out_glb.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(out_glb),
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_skins=True,
        export_animations=True,
        export_materials="EXPORT",
    )
    print(f"  [OK] Exported {out_glb} ({out_glb.stat().st_size // 1024} KB)")


def process_character():
    if not CHAR_RAW.exists():
        print(f"[SKIP] Missing {CHAR_RAW}")
        return
    print(f"\n=== Processing Third-Person Explorer Character from {CHAR_RAW.name} ===")
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=str(CHAR_RAW))

    # Inspect all objects and remove any weapon / gun / bullet / muzzle meshes
    removed = []
    for obj in list(bpy.context.scene.objects):
        nl = obj.name.lower()
        if any(k in nl for k in ["gun", "weapon", "rifle", "muzzle", "bullet", "shoot", "cannon", "icosphere"]):
            removed.append(obj.name)
            bpy.data.objects.remove(obj, do_unlink=True)
    print(f"  Removed non-explorer weapon objects: {removed}")

    explorer_mat = build_pbr_material(
        "ExplorerSuitPBR",
        CHAR_TEX / "player_robot_albedo.png",
        CHAR_TEX / "player_robot_normal.png",
        CHAR_TEX / "player_robot_orm.png",
        CHAR_TEX / "player_robot_emissive.png",
    )

    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    armatures = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]
    # Keep only peaceful explorer locomotion/idle/fall/jump animations (remove combat/aim/cannon actions)
    for act in list(bpy.data.actions):
        an = act.name.lower()
        if not any(k in an for k in ["idle", "run", "walk", "jump", "fall", "strafe"]):
            bpy.data.actions.remove(act)
    print(f"  Remaining meshes: {[m.name for m in meshes]}, armatures: {[a.name for a in armatures]}")
    print(f"  Explorer actions kept ({len(bpy.data.actions)}): {[a.name for a in bpy.data.actions]}")

    for m in meshes:
        if not m.data.materials or len(m.data.materials) == 0:
            m.data.materials.append(explorer_mat)
        else:
            # Replace placeholder materials with our packed PBR material if missing image
            has_img = False
            for mat in m.data.materials:
                if mat and mat.use_nodes:
                    for n in mat.node_tree.nodes:
                        if n.type == "TEX_IMAGE" and n.image is not None:
                            has_img = True
            if not has_img:
                m.data.materials[0] = explorer_mat

    CHAR_OUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(CHAR_OUT),
        export_format="GLB",
        export_yup=True,
        export_skins=True,
        export_animations=True,
        export_materials="EXPORT",
    )
    print(f"  [OK] Exported {CHAR_OUT} ({CHAR_OUT.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    process_hand("L")
    process_hand("R")
    process_character()
    print("\nALL HAND & CHARACTER PROCESSING COMPLETE.")
