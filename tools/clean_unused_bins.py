"""Removes legacy unreferenced .bin files left over after Blender GLTF_SEPARATE optimization."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "assets" / "imported"
removed = 0
saved_bytes = 0
for gltf in ROOT.rglob("*.gltf"):
    try:
        data = json.loads(gltf.read_text(encoding="utf-8"))
    except Exception:
        continue
    referenced = {b.get("uri", "") for b in data.get("buffers", [])}
    for bin_file in gltf.parent.glob("*.bin"):
        if bin_file.name not in referenced:
            saved_bytes += bin_file.stat().st_size
            bin_file.unlink()
            removed += 1
            print(f"Removed unreferenced raw bin: {bin_file.relative_to(ROOT)}")

print(f"Cleaned {removed} unreferenced raw .bin files, freed {saved_bytes / 1024 / 1024:.1f} MB.")
