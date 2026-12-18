class_name WorldCove
extends WorldBase
## World 01: 琉璃海湾 (Glass Cove)
## Built from Poly Haven CC0 Smuggler's Cove photogrammetry assets + animated Gerstner/depth ocean + Protected Water Portal.

var _ocean_mesh: MeshInstance3D
var _ship_node: Node3D
var _bob_time: float = 0.0

func build_world_geometry() -> void:
	theme_accent = Color(0.22, 0.88, 0.96)
	deck_origin = Vector3(0.0, 74.0, 102.0)
	_reveal_progress_t = 0.30
	safety.min_safe_y = -28.0
	observation_pod.build(theme_accent, false)

	# 1. Sculpted horseshoe bay seabed & headlands terrain
	spawn_asset("res://assets/imported/cove/cove_terrain.glb", Vector3.ZERO)

	# 2. Animated turquoise-to-sapphire Ocean Surface (y = 0.0)
	_build_ocean()

	# 3. Ancient Coastal Fortress grounded solidly on western cliff plateau (-86, 10.5, -108)
	var m_root := "res://assets/imported/cove/models/"
	spawn_asset(m_root + "modular_fort_01/modular_fort_01_1k.gltf", Vector3(-84.0, 10.2, -108.0), Vector3(0.0, 34.0, 0.0), Vector3.ONE * 1.25)

	# 4. Photogrammetry Sea Cliffs framing outer arms of the wide gleaming turquoise bay
	var cliff_placements := [
		["coastal_cliff_01/coastal_cliff_01_1k.gltf", Vector3(-112.0, 2.0, -52.0), Vector3(0, 28, 0), Vector3(3.4, 3.6, 3.4)],
		["coastal_cliff_02/coastal_cliff_02_1k.gltf", Vector3(-118.0, 5.0, -132.0), Vector3(0, -18, 0), Vector3(4.0, 4.2, 3.8)],
		["coastal_cliff_04/coastal_cliff_04_1k.gltf", Vector3(110.0, 4.0, -68.0), Vector3(0, 142, 0), Vector3(3.6, 4.0, 3.6)],
		["coastal_cliff_01/coastal_cliff_01_1k.gltf", Vector3(118.0, 6.0, -140.0), Vector3(0, 195, 0), Vector3(4.0, 4.0, 4.0)],
		["coastal_cliff_02/coastal_cliff_02_1k.gltf", Vector3(14.0, 7.0, -206.0), Vector3(0, 88, 0), Vector3(4.6, 4.4, 4.4)],
		["coastal_cliff_04/coastal_cliff_04_1k.gltf", Vector3(-56.0, 6.0, -196.0), Vector3(0, 48, 0), Vector3(4.2, 4.0, 4.2)],
	]
	for item in cliff_placements:
		spawn_asset(m_root + item[0], item[1], item[2], item[3])

	# 5. Natural Coastlines, Sea Stacks & Submerged Reef Boulders framing the crystal lagoon
	var rock_placements := [
		["coast_line_01/coast_line_01_1k.gltf", Vector3(-72.0, -2.5, -152.0), Vector3(0, 22, 0), Vector3.ONE * 3.0],
		["coast_line_02/coast_line_02_1k.gltf", Vector3(76.0, -2.0, -142.0), Vector3(0, -68, 0), Vector3.ONE * 3.2],
		["coast_land_rocks_02/coast_land_rocks_02_1k.gltf", Vector3(-62.0, -0.5, -36.0), Vector3(0, 40, 0), Vector3.ONE * 2.4],
		["coast_rocks_01/coast_rocks_01_1k.gltf", Vector3(68.0, -0.5, -32.0), Vector3(0, -25, 0), Vector3.ONE * 2.6],
		["coast_rocks_03/coast_rocks_03_1k.gltf", Vector3(-24.0, -10.5, -94.0), Vector3(0, 15, 0), Vector3.ONE * 2.2],
		["coast_rocks_01/coast_rocks_01_1k.gltf", Vector3(24.0, -11.0, -104.0), Vector3(0, 110, 0), Vector3.ONE * 2.4],
	]
	for item in rock_placements:
		spawn_asset(m_root + item[0], item[1], item[2], item[3])

	# 6. Anchored Sailing Ship & Wooden Cove Pier + Warm Lanterns in open turquoise lagoon
	_ship_node = spawn_asset(m_root + "ship_pinnace/ship_pinnace_1k.gltf", Vector3(28.0, 0.35, -72.0), Vector3(0.0, -38.0, 0.0), Vector3.ONE * 2.6)
	spawn_asset(m_root + "modular_wooden_pier/modular_wooden_pier_1k.gltf", Vector3(-56.0, 0.8, -94.0), Vector3(0.0, 24.0, 0.0), Vector3.ONE * 2.4)
	spawn_asset(m_root + "wooden_lantern_01/wooden_lantern_01_1k.gltf", Vector3(-50.0, 2.8, -90.0), Vector3.ZERO, Vector3.ONE * 2.4)

	# 7. Coastal Vegetation crowning cliff terraces
	var veg_spots := [
		Vector3(-68.0, 15.0, -92.0), Vector3(-78.0, 14.0, -118.0), Vector3(78.0, 14.0, -78.0),
		Vector3(84.0, 14.0, -108.0), Vector3(-52.0, 12.0, -162.0), Vector3(28.0, 13.0, -172.0),
	]
	for i in range(veg_spots.size()):
		var p: Vector3 = veg_spots[i]
		spawn_asset(m_root + "fern_02/fern_02_1k.gltf", p, Vector3(0, i * 55, 0), Vector3.ONE * 5.2)
		spawn_asset(m_root + "shrub_sorrel_01/shrub_sorrel_01_1k.gltf", p + Vector3(5.0, -0.5, 4.0), Vector3(0, i * 80, 0), Vector3.ONE * 5.8)
		spawn_asset(m_root + "grass_bermuda_01/grass_bermuda_01_1k.gltf", p + Vector3(-4.0, -0.4, -3.0), Vector3(0, i * 42, 0), Vector3.ONE * 6.5)

	# 8. Reveal Cloud Veil suspended above the cove entrance (parts smoothly at progress_t = 0.30!)
	var cloud_col := Color(0.98, 0.97, 0.95)
	var cloud_sh := Color(0.62, 0.74, 0.88)
	for i in range(7):
		var offset_x := -42.0 + i * 14.0
		spawn_cloud_puff(Vector3(offset_x, 46.0 + sin(i) * 5.0, 18.0 - absf(offset_x) * 0.25), Vector2(46.0, 26.0), cloud_col, cloud_sh, true)
	for pos in [Vector3(-120, 96, -80), Vector3(130, 102, -95), Vector3(-35, 118, -210), Vector3(75, 112, -220)]:
		spawn_cloud_puff(pos, Vector2(88.0, 42.0), cloud_col, cloud_sh, false)

	# 9. Three Virtual Scale Flight Routes ending cleanly in the open turquoise Protected Water Portal at (0, -2.2, -80)
	create_route_path("near_view", [
		Vector3(0.0, 72.0, 94.0),
		Vector3(-14.0, 50.0, 40.0),
		Vector3(-22.0, 30.0, -14.0),
		Vector3(-10.0, 16.0, -52.0),
		Vector3(0.0, 6.0, -70.0),
		Vector3(0.0, -2.2, -80.0),
	])
	create_route_path("cloud_pass", [
		Vector3(0.0, 73.0, 94.0),
		Vector3(12.0, 60.0, 46.0),
		Vector3(-16.0, 44.0, -4.0),
		Vector3(-24.0, 28.0, -46.0),
		Vector3(-8.0, 13.0, -68.0),
		Vector3(0.0, 4.2, -76.0),
		Vector3(0.0, -2.2, -80.0),
	])
	create_route_path("distant_tour", [
		Vector3(0.0, 74.0, 94.0),
		Vector3(38.0, 70.0, 38.0),
		Vector3(44.0, 56.0, -42.0),
		Vector3(16.0, 42.0, -118.0),
		Vector3(-24.0, 26.0, -108.0),
		Vector3(-10.0, 12.0, -86.0),
		Vector3(0.0, -2.2, -80.0),
	])

	# 10. Luminous Deceleration Protection Rings + Underwater Sanctuary Light
	spawn_protection_ring(Vector3(-6.0, 13.0, -66.0), Vector3(0.0, 3.0, -78.0), 7.2, Color(0.20, 0.92, 1.0), Color(0.95, 0.92, 0.65))
	spawn_protection_ring(Vector3(0.0, 4.2, -75.0), Vector3(0.0, -2.2, -80.0), 6.2, Color(0.18, 0.96, 0.88), Color(0.75, 1.0, 0.95))
	var water_ring := spawn_protection_ring(Vector3(0.0, 0.55, -80.0), Vector3(0.0, -10.0, -80.0), 9.2, Color(0.15, 0.95, 1.0), Color(0.95, 0.98, 1.0))
	water_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)

	var uw_light := OmniLight3D.new()
	uw_light.position = Vector3(0.0, -1.8, -82.0)
	uw_light.light_color = Color(0.28, 0.95, 1.0)
	uw_light.light_energy = 4.2
	uw_light.omni_range = 42.0
	add_child(uw_light)

func _build_ocean() -> void:
	_ocean_mesh = MeshInstance3D.new()
	_ocean_mesh.name = "GlassCoveOcean"
	var plane := PlaneMesh.new()
	plane.size = Vector2(900.0, 900.0)
	plane.subdivide_width = 120
	plane.subdivide_depth = 120
	_ocean_mesh.mesh = plane
	_ocean_mesh.position = Vector3(0.0, 0.0, -60.0)
	var shader := load("res://assets/imported/shaders/ocean_water.gdshader")
	if shader:
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("shallow_color", Color(0.07, 0.74, 0.76))
		sm.set_shader_parameter("deep_color", Color(0.02, 0.14, 0.30))
		sm.set_shader_parameter("wave_amp", 0.44)
		_ocean_mesh.material_override = sm
	add_child(_ocean_mesh)

func _process(delta: float) -> void:
	_bob_time += delta
	if _ship_node and is_instance_valid(_ship_node):
		_ship_node.position.y = 0.4 + sin(_bob_time * 1.1) * 0.28
		_ship_node.rotation_degrees.z = sin(_bob_time * 0.85) * 1.8
