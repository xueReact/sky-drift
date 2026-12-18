class_name WorldSkyIsles
extends WorldBase
## World 03: 浮空云岛 · 瀑落天境 (Floating Sky Isles & Cloud Waterfall)
## 24 surreal floating photogrammetry rock islands crowned with ancient sky ruins & lush trees,
## cascading sky waterfalls, golden rose cloud sea, and elastic Soft Cloud Bed Bounce capture!

var _floating_isles: Array[Dictionary] = []
var _t: float = 0.0

func build_world_geometry() -> void:
	theme_accent = Color(1.0, 0.76, 0.48)
	deck_origin = Vector3(0.0, 265.0, 108.0)
	capture_surface_y = 24.0
	capture_center_xz = Vector2(0.0, -70.0)
	safety.min_safe_y = -20.0
	observation_pod.build(theme_accent, false)

	var c_root := "res://assets/imported/cove/models/"
	var v_root := "res://assets/imported/valley/models/"
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026888

	# 1. Endless Luminous Sea of Golden-Rose Clouds below at Y = 18..28m (our Soft Cloud Bed!)
	var c_col := Color(1.0, 0.94, 0.90)
	var c_sh := Color(0.84, 0.64, 0.72)
	for gx in range(-4, 5):
		for gz in range(-4, 4):
			var cp := Vector3(gx * 92.0 + rng.randf_range(-18, 18), 20.0 + rng.randf_range(-4, 5), -60.0 + gz * 92.0 + rng.randf_range(-18, 18))
			var cm := spawn_cloud_puff(cp, Vector2(155.0, 155.0), c_col, c_sh, false)
			cm.rotation_degrees = Vector3(-90.0, rng.randf_range(0, 360), 0.0)

	# 2. Hero Central Floating Island Fortress suspended at (0, 142, -96) with Sky Waterfall!
	var hero_isle := Node3D.new()
	hero_isle.position = Vector3(0.0, 142.0, -96.0)
	add_child(hero_isle)
	spawn_asset("res://assets/imported/shared/floating_isle_monolith.glb", Vector3(0, 0, 0), Vector3(0, 20, 0), Vector3(2.8, 2.6, 2.8), hero_isle)
	spawn_asset(c_root + "modular_fort_01/modular_fort_01_1k.gltf", Vector3(-4, 6.0, -4), Vector3(0, 32, 0), Vector3.ONE * 1.15, hero_isle)
	spawn_asset(v_root + "fir_sapling/fir_sapling_1k.gltf", Vector3(16, 4.5, 10), Vector3(0, 45, 0), Vector3.ONE * 8.0, hero_isle)
	spawn_asset(v_root + "pachira_aquatica_01/pachira_aquatica_01_1k.gltf", Vector3(-18, 4.5, 12), Vector3(0, 120, 0), Vector3.ONE * 7.5, hero_isle)
	_add_sky_waterfall(Vector3(12.0, -56.0, 26.0), Vector2(12.0, 126.0), hero_isle)
	_floating_isles.append({"node": hero_isle, "base_y": 142.0, "phase": 0.0, "amp": 1.6})

	# 3. Cascading Archipelago of 22 Solid Sculpted Floating Sky Island Monoliths!
	for i in range(22):
		var side := -1.0 if (i % 2 == 0) else 1.0
		var z := rng.randf_range(-240.0, 75.0)
		var x := side * rng.randf_range(42.0, 165.0)
		var y := rng.randf_range(64.0, 232.0)
		var isle := Node3D.new()
		isle.position = Vector3(x, y, z)
		add_child(isle)

		var sc := rng.randf_range(1.4, 2.7)
		spawn_asset("res://assets/imported/shared/floating_isle_monolith.glb", Vector3.ZERO, Vector3(0, rng.randf_range(0, 360), 0), Vector3(sc, sc * rng.randf_range(0.9, 1.3), sc), isle)
		spawn_asset(v_root + ("fir_sapling/fir_sapling_1k.gltf" if i % 2 == 0 else "pachira_aquatica_01/pachira_aquatica_01_1k.gltf"), Vector3(0, sc * 2.0, 0), Vector3(0, i * 45, 0), Vector3.ONE * rng.randf_range(5.5, 9.0), isle)
		if i % 4 == 0:
			_add_sky_waterfall(Vector3(0, -42.0, sc * 9.0), Vector2(8.0, 88.0), isle)
		_floating_isles.append({"node": isle, "base_y": y, "phase": rng.randf_range(0, TAU), "amp": rng.randf_range(1.2, 2.8)})

	# 4. Thermal Updrafts & Luminous Cloud Bed Sanctuary Rings
	spawn_thermal_column(Vector3(-38.0, 30.0, -35.0), 18.0, 210.0, 30.0, Color(1.0, 0.82, 0.45))
	spawn_thermal_column(Vector3(44.0, 30.0, -110.0), 18.0, 210.0, 30.0, Color(1.0, 0.65, 0.78))

	spawn_protection_ring(Vector3(0.0, 165.0, 18.0), Vector3(0.0, 70.0, -52.0), 12.0, Color(1.0, 0.80, 0.46), Color(1.0, 0.56, 0.72))
	var cloud_ring := spawn_protection_ring(Vector3(0.0, 26.0, -55.0), Vector3(0.0, 0.0, -55.0), 22.0, Color(1.0, 0.86, 0.58), Color(1.0, 0.68, 0.82))
	cloud_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)

func _add_sky_waterfall(local_pos: Vector3, sz: Vector2, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	mi.mesh = qm
	mi.position = local_pos
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_add, cull_disabled, unshaded;
void fragment() {
	float f = sin(UV.y * 22.0 - TIME * 6.5) * 0.5 + 0.5;
	float edge = smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x) * smoothstep(1.0, 0.65, UV.y);
	ALBEDO = mix(vec3(0.58, 0.92, 1.0), vec3(1.0, 0.96, 0.88), f) * 1.15;
	ALPHA = edge * (0.35 + 0.45 * f);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	mi.material_override = sm
	parent.add_child(mi)

func _process(delta: float) -> void:
	super._process(delta)
	_t += delta
	for item in _floating_isles:
		var n: Node3D = item["node"]
		n.position.y = float(item["base_y"]) + sin(_t * 0.65 + float(item["phase"])) * float(item["amp"])
