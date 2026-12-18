class_name WorldValley
extends WorldBase
## World 02: 绿境深谷 (Verdant Valley)
## Built from Poly Haven CC0 A Verdant Trail photogrammetry rocks, trees, cliffs & blossoms
## with Golden Morning Mist reveal and Floating Flower Canopy safe capture + low-altitude glide.

var _flower_canopy_glow: OmniLight3D

func build_world_geometry() -> void:
	theme_accent = Color(0.45, 0.94, 0.62)
	deck_origin = Vector3(0.0, 94.0, 118.0)
	_reveal_progress_t = 0.32
	safety.min_safe_y = -15.0
	observation_pod.build(theme_accent, false)

	# 1. Sculpted sinuous deep canyon & blossom meadow terrain
	spawn_asset("res://assets/imported/valley/valley_terrain.glb", Vector3.ZERO)

	var m_root := "res://assets/imported/valley/models/"

	# 2. Towering photogrammetry mountainsides & sheer gorge walls flanking the flight corridor
	var cliff_placements := [
		["mountainside/mountainside_1k.gltf", Vector3(-92.0, 22.0, -45.0), Vector3(0, 75, 0), Vector3(6.0, 6.2, 6.0)],
		["mountainside/mountainside_1k.gltf", Vector3(96.0, 24.0, -95.0), Vector3(0, -108, 0), Vector3(6.4, 6.5, 6.4)],
		["mountainside/mountainside_1k.gltf", Vector3(-18.0, 26.0, -250.0), Vector3(0, 15, 0), Vector3(7.5, 6.8, 6.5)],
		["rock_face_01/rock_face_01_1k.gltf", Vector3(-54.0, 16.0, 28.0), Vector3(0, 65, 0), Vector3(4.5, 5.2, 4.5)],
		["rock_face_02/rock_face_02_1k.gltf", Vector3(58.0, 18.0, -10.0), Vector3(0, -112, 0), Vector3(4.8, 5.4, 4.8)],
		["rock_face_01/rock_face_01_1k.gltf", Vector3(-62.0, 14.0, -118.0), Vector3(0, 82, 0), Vector3(5.0, 5.6, 5.0)],
		["rock_face_02/rock_face_02_1k.gltf", Vector3(66.0, 16.0, -155.0), Vector3(0, -86, 0), Vector3(5.2, 5.8, 5.2)],
	]
	for item in cliff_placements:
		spawn_asset(m_root + item[0], item[1], item[2], item[3])

	# 3. Crisp Photogrammetry Forest Canopy (Fir Saplings, Pachira Trees, Lush Shrubs)
	var tree_assets := [
		"fir_sapling/fir_sapling_1k.gltf",
		"pachira_aquatica_01/pachira_aquatica_01_1k.gltf",
		"shrub_01/shrub_01_1k.gltf",
		"fir_sapling/fir_sapling_1k.gltf",
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261218
	for i in range(52):
		var z := rng.randf_range(-215.0, 72.0)
		var spine_x := sin(z * 0.018) * 26.0
		var side := -1.0 if (i % 2 == 0) else 1.0
		var min_dist := 34.0 if absf(z + 185.0) < 38.0 else 24.0
		var dist := rng.randf_range(min_dist, 68.0)
		var x := spine_x + side * dist
		var y := 56.0 * (1.0 - exp(-pow(dist / 58.0, 2.1)))
		var meadow_r := Vector2(x - spine_x, z + 185.0).length()
		var meadow_flat := exp(-pow(meadow_r / 42.0, 2.0))
		y = y * (1.0 - 0.72 * meadow_flat) + 1.0 * meadow_flat - 2.2
		var t_path: String = m_root + tree_assets[i % tree_assets.size()]
		var sc := rng.randf_range(5.5, 9.5)
		spawn_asset(t_path, Vector3(x, maxf(-0.5, y), z), Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0), Vector3.ONE * sc)

	# 4. Mossy Canyon Boulders, Fallen Trunks & Understory Shrubs along the gorge floor
	for i in range(18):
		var z := -20.0 - i * 11.0
		var spine_x := sin(z * 0.018) * 26.0
		var side := -1.0 if (i % 2 == 0) else 1.0
		var bx := spine_x + side * rng.randf_range(9.0, 24.0)
		var b_asset := "boulder_01/boulder_01_1k.gltf" if (i % 2 == 0) else "rock_moss_set_01/rock_moss_set_01_1k.gltf"
		spawn_asset(m_root + b_asset, Vector3(bx, 1.8, z), Vector3(0, i * 47, 0), Vector3.ONE * rng.randf_range(2.4, 4.2))
		var s_asset := "shrub_01/shrub_01_1k.gltf" if (i % 2 == 0) else "shrub_02/shrub_02_1k.gltf"
		spawn_asset(m_root + s_asset, Vector3(bx - side * 3.5, 1.4, z + 2.5), Vector3(0, i * 71, 0), Vector3.ONE * 4.5)
	spawn_asset(m_root + "dead_tree_trunk/dead_tree_trunk_1k.gltf", Vector3(12.0, 2.2, -96.0), Vector3(0, 35, 0), Vector3.ONE * 3.5)

	# 5. Sparkling Valley Stream Ribbon along the gorge floor
	_build_valley_stream()

	# 6. Golden Morning Mist Veil across mid-gorge (parts smoothly at reveal!)
	var mist_col := Color(0.98, 0.93, 0.80)
	var mist_sh := Color(0.68, 0.78, 0.76)
	for i in range(6):
		spawn_cloud_puff(Vector3(-35.0 + i * 14.0, 48.0 + cos(i) * 4.0, 8.0 - i * 6.0), Vector2(52.0, 26.0), mist_col, mist_sh, true)
	for pos in [Vector3(-85, 82, -130), Vector3(88, 86, -155), Vector3(0, 96, -245)]:
		spawn_cloud_puff(pos, Vector2(92.0, 40.0), mist_col, mist_sh, false)

	# 7. Fantasy Floating Flower Canopy Sanctuary at (spine_x(-185), 8.5, -185)
	var meadow_center := Vector3(sin(-185.0 * 0.018) * 26.0, 4.0, -185.0)
	_build_flower_canopy(m_root, meadow_center)

	# 8. Three Virtual Scale Flight Routes smoothly weaving through the gorge to the Floating Flower Canopy
	create_route_path("near_view", [
		Vector3(0.0, 92.0, 110.0),
		Vector3(12.0, 62.0, 48.0),
		Vector3(-14.0, 38.0, -28.0),
		Vector3(-22.0, 24.0, -108.0),
		Vector3(meadow_center.x - 6.0, 14.0, -156.0),
		meadow_center + Vector3(0.0, 5.2, 0.0),
	])
	create_route_path("cloud_pass", [
		Vector3(0.0, 93.0, 110.0),
		Vector3(-18.0, 74.0, 52.0),
		Vector3(16.0, 54.0, -18.0),
		Vector3(-18.0, 34.0, -96.0),
		Vector3(meadow_center.x + 10.0, 18.0, -152.0),
		meadow_center + Vector3(0.0, 5.2, 0.0),
	])
	create_route_path("distant_tour", [
		Vector3(0.0, 94.0, 110.0),
		Vector3(34.0, 86.0, 42.0),
		Vector3(36.0, 68.0, -48.0),
		Vector3(-34.0, 48.0, -124.0),
		Vector3(meadow_center.x - 16.0, 24.0, -162.0),
		meadow_center + Vector3(0.0, 5.2, 0.0),
	])

	# 9. Luminous Emerald-Gold Deceleration Protection Rings before the Flower Canopy
	spawn_protection_ring(meadow_center + Vector3(6.0, 14.0, 34.0), meadow_center + Vector3(0, 6, 0), 7.5, Color(0.45, 0.96, 0.62), Color(1.0, 0.90, 0.45))
	spawn_protection_ring(meadow_center + Vector3(2.0, 8.5, 16.0), meadow_center + Vector3(0, 5, 0), 6.5, Color(0.55, 1.0, 0.72), Color(1.0, 0.88, 0.55))

func _build_valley_stream() -> void:
	var stream := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(22.0, 280.0)
	pm.subdivide_width = 16
	pm.subdivide_depth = 64
	stream.mesh = pm
	stream.position = Vector3(0.0, 1.15, -75.0)
	var shader := load("res://assets/imported/shaders/ocean_water.gdshader")
	if shader:
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("shallow_color", Color(0.14, 0.68, 0.62))
		sm.set_shader_parameter("deep_color", Color(0.05, 0.24, 0.30))
		sm.set_shader_parameter("wave_amp", 0.08)
		sm.set_shader_parameter("foam_depth", 0.6)
		stream.material_override = sm
	add_child(stream)

func _build_flower_canopy(m_root: String, center: Vector3) -> void:
	# Radiant horizontal floating botanical sanctuary rings + abundant Poly Haven wildflowers hovering above the stream
	var aura_ring := spawn_protection_ring(center + Vector3(0.0, 2.6, 0.0), center + Vector3(0.0, 2.6, -20.0), 17.5, Color(0.52, 0.96, 0.64), Color(1.0, 0.92, 0.55))
	aura_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var inner_ring := spawn_protection_ring(center + Vector3(0.0, 3.0, 0.0), center + Vector3(0.0, 3.0, -20.0), 10.5, Color(1.0, 0.90, 0.52), Color(0.62, 1.0, 0.78))
	inner_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)

	var flowers := [
		"flower_gazania/flower_gazania_1k.gltf",
		"flower_heliophila/flower_heliophila_1k.gltf",
		"dandelion_01/dandelion_01_1k.gltf",
		"grass_medium_02/grass_medium_02_1k.gltf",
	]
	for i in range(36):
		var ang := (i / 36.0) * TAU * 3.0
		var rad := 2.4 + (i % 9) * 1.9
		var fp := center + Vector3(cos(ang) * rad, 2.2 + sin(i * 1.3) * 0.6, sin(ang) * rad)
		spawn_asset(m_root + flowers[i % flowers.size()], fp, Vector3(0, i * 33, 0), Vector3.ONE * 9.5)

	_flower_canopy_glow = OmniLight3D.new()
	_flower_canopy_glow.position = center + Vector3(0.0, 7.5, 0.0)
	_flower_canopy_glow.light_color = Color(0.95, 1.0, 0.72)
	_flower_canopy_glow.light_energy = 3.2
	_flower_canopy_glow.omni_range = 42.0
	add_child(_flower_canopy_glow)
