class_name WorldAurora
extends WorldBase
## World 04: 极光冰渊 · 镜海星穹 (Aurora Ice Canyon & Mirror Sea)
## Sculpted sapphire glacial fjord, translucent ice monolith spires, animated dancing 3D Aurora Borealis curtains,
## and a mirror-calm Starlight Arctic Sea with glowing water portal!

var _aurora_mats: Array[ShaderMaterial] = []

func build_world_geometry() -> void:
	theme_accent = Color(0.22, 0.98, 0.72)
	deck_origin = Vector3(0.0, 225.0, 104.0)
	capture_surface_y = 0.0
	capture_center_xz = Vector2(0.0, -68.0)
	safety.min_safe_y = -24.0
	observation_pod.build(theme_accent, true)

	# 1. Glacial Fjord Terrain
	spawn_asset("res://assets/imported/shared/aurora_ice_terrain.glb", Vector3(0.0, 0.0, -60.0))

	# 2. Infinite Mirror Arctic Sea reflecting the dancing Aurora & stars!
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1300.0, 1300.0)
	pm.subdivide_width = 96
	pm.subdivide_depth = 96
	sea.mesh = pm
	sea.position = Vector3(0.0, 0.0, -140.0)
	var wsh := load("res://assets/imported/shaders/ocean_water.gdshader")
	if wsh:
		var sm := ShaderMaterial.new()
		sm.shader = wsh
		sm.set_shader_parameter("shallow_color", Color(0.08, 0.56, 0.68))
		sm.set_shader_parameter("deep_color", Color(0.02, 0.08, 0.22))
		sm.set_shader_parameter("wave_amp", 0.12)
		sm.set_shader_parameter("roughness_val", 0.025)
		sm.set_shader_parameter("metallic_val", 0.35)
		sea.material_override = sm
	add_child(sea)

	# 3. Towering Translucent Sapphire Crystalline Ice Monolith Spires along the fjord!
	var ice_mat := StandardMaterial3D.new()
	ice_mat.albedo_color = Color(0.45, 0.84, 0.98, 0.82)
	ice_mat.roughness = 0.12
	ice_mat.metallic = 0.18
	ice_mat.emission_enabled = true
	ice_mat.emission = Color(0.10, 0.44, 0.64)
	ice_mat.emission_energy_multiplier = 0.55
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026001
	for i in range(28):
		var side := -1.0 if (i % 2 == 0) else 1.0
		var z := rng.randf_range(-270.0, 65.0)
		var x := side * rng.randf_range(46.0, 128.0)
		var h := rng.randf_range(58.0, 165.0)
		var rad := rng.randf_range(8.0, 22.0)

		var spire := MeshInstance3D.new()
		var prism := CylinderMesh.new()
		prism.top_radius = rad * 0.12
		prism.bottom_radius = rad
		prism.height = h
		prism.radial_segments = 6 # Sharp faceted glacial crystal spire!
		spire.mesh = prism
		spire.material_override = ice_mat
		spire.position = Vector3(x, h * 0.38, z)
		spire.rotation_degrees = Vector3(rng.randf_range(-12, 12), rng.randf_range(0, 360), side * rng.randf_range(-16, -4))
		add_child(spire)

	# 4. Sweeping Animated 3D Volumetric Aurora Borealis Ribbons across the polar sky!
	var aur_sh := load("res://assets/imported/shaders/aurora_curtain.gdshader")
	var ribbon_specs := [
		[Vector3(-80.0, 260.0, -340.0), Vector3(0.0, 16.0, 0.0), Vector2(640.0, 165.0)],
		[Vector3(110.0, 295.0, -420.0), Vector3(0.0, -24.0, 0.0), Vector2(720.0, 190.0)],
		[Vector3(0.0, 340.0, -220.0), Vector3(22.0, 4.0, 0.0), Vector2(580.0, 145.0)],
	]
	for spec in ribbon_specs:
		var mi := MeshInstance3D.new()
		var qm := PlaneMesh.new()
		qm.size = spec[2]
		qm.subdivide_width = 48
		qm.subdivide_depth = 8
		mi.mesh = qm
		mi.position = spec[0]
		mi.rotation_degrees = Vector3(90.0, spec[1].y, 0.0)
		if aur_sh:
			var asm := ShaderMaterial.new()
			asm.shader = aur_sh
			mi.material_override = asm
			_aurora_mats.append(asm)
		add_child(mi)

	# 5. Glowing Polar Thermal Updrafts & Mirror Sea Portal
	spawn_thermal_column(Vector3(-36.0, 12.0, -55.0), 18.0, 195.0, 28.0, Color(0.22, 0.98, 0.72))
	spawn_thermal_column(Vector3(42.0, 12.0, -115.0), 18.0, 195.0, 28.0, Color(0.62, 0.45, 1.0))

	spawn_protection_ring(Vector3(0.0, 118.0, -25.0), Vector3(0.0, 20.0, -64.0), 12.0, Color(0.20, 0.98, 0.72), Color(0.62, 0.42, 1.0))
	var pool := spawn_protection_ring(Vector3(0.0, 0.55, -68.0), Vector3(0.0, -10.0, -68.0), 15.0, Color(0.22, 0.98, 0.78), Color(0.75, 0.96, 1.0))
	pool.rotation_degrees = Vector3(90.0, 0.0, 0.0)

	var uw := OmniLight3D.new()
	uw.position = Vector3(0.0, -2.5, -68.0)
	uw.light_color = Color(0.24, 0.98, 0.84)
	uw.light_energy = 4.2
	uw.omni_range = 48.0
	add_child(uw)
	on_weather_changed(current_weather)

func on_weather_changed(weather_id: String) -> void:
	for sm in _aurora_mats:
		if weather_id == "violet":
			sm.set_shader_parameter("color_low", Color(0.95, 0.30, 0.85))
			sm.set_shader_parameter("color_high", Color(0.32, 0.55, 1.0))
		elif weather_id == "dawn":
			sm.set_shader_parameter("color_low", Color(1.0, 0.68, 0.52))
			sm.set_shader_parameter("color_high", Color(0.65, 0.48, 0.98))
		else:
			sm.set_shader_parameter("color_low", Color(0.10, 0.98, 0.60))
			sm.set_shader_parameter("color_high", Color(0.52, 0.28, 0.98))
