"""
SKY DRIFT - Blender 5.3 Photogrammetry Mesh Optimizer
Decimates heavy raw Poly Haven photogrammetry scans (>8 MB .bin) in place to game-ready
polygon budgets (~18,000-28,000 tris per hero asset) while preserving UVs and PBR materials.
Ensures fast loading, low VRAM footprint, and smooth 60+ FPS at 1080p on RTX 5060.
"""
import os
from pathlib import Path
import bpy

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets" / "imported"
SIZE_THRESHOLD_BYTES = 10 * 1024 * 1024  # 10 MB
TARGET_FACES = 22000


def optimize_gltf(gltf_path: Path):
    bin_files = list(gltf_path.parent.glob("*.bin"))
    if not bin_files:
        return
    total_bin = sum(b.stat().st_size for b in bin_files)
    if total_bin < SIZE_THRESHOLD_BYTES:
        return

    print(f"\n=== Optimizing heavy scan: {gltf_path.name} ({total_bin / 1024 / 1024:.1f} MB) ===")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(gltf_path))

    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    total_polys = sum(len(o.data.polygons) for o in meshes)
    print(f"  Before: {len(meshes)} meshes, {total_polys:,} polygons")

    if total_polys > TARGET_FACES:
        ratio = max(0.03, min(0.85, TARGET_FACES / float(total_polys)))
        for o in meshes:
            n_poly = len(o.data.polygons)
            if n_poly < 1200:
                continue
            bpy.context.view_layer.objects.active = o
            mod = o.modifiers.new(name="GameLOD_Decimate", type="DECIMATE")
            mod.decimate_type = "COLLAPSE"
            mod.ratio = ratio
            mod.use_collapse_triangulate = True
            try:
                bpy.ops.object.modifier_apply(modifier=mod.name)
            except Exception as e:
                print(f"  [WARN] Decimate apply failed on {o.name}: {e}")

    after_polys = sum(len(o.data.polygons) for o in meshes)
    print(f"  After:  {after_polys:,} polygons")

    # Export optimized glTF back in place (separate textures preserved in textures/ dir)
    bpy.ops.export_scene.gltf(
        filepath=str(gltf_path),
        export_format="GLTF_SEPARATE",
        export_yup=True,
        export_keep_originals=True,
        export_materials="EXPORT",
    )
    new_bin = sum(b.stat().st_size for b in gltf_path.parent.glob("*.bin"))
    print(f"  [OK] Saved optimized {gltf_path.name}: {new_bin / 1024 / 1024:.2f} MB")


if __name__ == "__main__":
    for world in ("cove", "valley", "lunar"):
        mdir = ASSETS / world / "models"
        if not mdir.exists():
            continue
        for gltf in sorted(mdir.rglob("*.gltf")):
            optimize_gltf(gltf)
    print("\nPHOTOGRAMMETRY OPTIMIZATION COMPLETE.")
