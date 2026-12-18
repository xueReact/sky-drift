class_name WorldCity
extends WorldBase
## World 01 (Featured): 霓虹云城 · 昼夜双景 (Neon Sky City — Day / Sunset / Cyber Night)
## Towering futuristic glass-and-titanium sky-spire metropolis with real-time Day/Sunset/Night facade lighting,
## flying light-traffics, golden thermal updrafts between skyscrapers, and a mid-air Hover-Cushion Portal!

var _facade_mats: Array[ShaderMaterial] = []
var _night_lights: Array[Node3D] = []
var _sky_traffic: Array[Dictionary] = []
var _t: float = 0.0

func build_world_geometry() -> void:
	theme_accent = Color(0.18, 0.88, 1.0)
	deck_origin = Vector3(0.0, 290.0, 48.0)
	capture_surface_y = 32.0
	capture_center_xz = Vector2(0.0, -45.0)
	safety.min_safe_y = -10.0
	observation_pod.build(theme_accent, true)

	_build_city_ground_and_avenues()
	_build_skyscraper_canyon()
	_build_sky_traffic_ribbons()
	_build_midair_hover_sanctuary()

	# Thermal updraft columns weaving up through skyscraper canyons (soar endlessly with Paraglider!)
	spawn_thermal_column(Vector3(-42.0, 45.0, -30.0), 16.0, 210.0, 28.0, Color(0.22, 0.90, 1.0))
	spawn_thermal_column(Vector3(46.0, 45.0, -82.0), 16.0, 210.0, 28.0, Color(1.0, 0.56, 0.82))

	# Dramatic luminous guide rings descending down the central skyscraper boulevard
	spawn_protection_ring(Vector3(0.0, 170.0, -24.0), Vector3(0.0, 90.0, -42.0), 14.0, Color(0.22, 0.90, 1.0), Color(1.0, 0.48, 0.86))
	spawn_protection_ring(Vector3(0.0, 96.0, -40.0), Vector3(0.0, 32.0, -46.0), 12.0, Color(0.22, 0.90, 1.0), Color(0.95, 0.85, 0.45))

	on_weather_changed(current_weather)

func _build_city_ground_and_avenues() -> void:
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400.0, 1400.0)
	floor_mi.mesh = pm
	floor_mi.position = Vector3(0.0, 0.0, -40.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.11, 0.14)
	mat.roughness = 0.24
	mat.metallic = 0.35
	var alb := "res://assets/imported/city/textures/asphalt_04/asphalt_04_albedo.jpg"
	if ResourceLoader.exists(alb):
		mat.albedo_texture = load(alb)
		mat.uv1_scale = Vector3(65, 65, 1)
	floor_mi.material_override = mat
	add_child(floor_mi)

	# Glowing boulevard light strips running along central canyon avenues
	var strip_mat := StandardMaterial3D.new()
	strip_mat.albedo_color = Color(0.25, 0.88, 1.0)
	strip_mat.emission_enabled = true
	strip_mat.emission = Color(0.25, 0.88, 1.0)
	strip_mat.emission_energy_multiplier = 2.4
	for x in [-16.0, 16.0, -95.0, 95.0]:
		var s := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(1.2, 0.3, 860.0)
		s.mesh = bx
		s.material_override = strip_mat
		s.position = Vector3(x, 0.2, -40.0)
		add_child(s)

func _build_skyscraper_canyon() -> void:
	var facade_sh := load("res://assets/imported/shaders/skyscraper_facade.gdshader")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20771218
	var accents := [
		Color(0.16, 0.88, 1.0),
		Color(1.0, 0.42, 0.78),
		Color(1.0, 0.78, 0.28),
		Color(0.45, 0.62, 1.0),
	]

	# Create 68 soaring architectural skyscrapers flanking a wide dramatic central aerial boulevard!
	for i in range(68):
		var ring_band := i % 4
		var x := 0.0
		var z := 0.0
		if ring_band < 2:
			# Hero canyon walls close enough for thrilling high-speed vertical parallax!
			var side := -1.0 if (i % 2 == 0) else 1.0
			x = side * rng.randf_range(38.0, 108.0)
			z = rng.randf_range(-310.0, 140.0)
		else:
			# Outer skyline ring creating a breathtaking 360-degree metropolis horizon!
			var ang := rng.randf_range(0.0, TAU)
			var dist := rng.randf_range(125.0, 340.0)
			x = cos(ang) * dist
			z = -45.0 + sin(ang) * dist

		# Keep clear of launch pod & hover sanctuary center
		if Vector2(x, z - 48.0).length() < 28.0 or Vector2(x, z + 45.0).length() < 34.0:
			continue

		var w := rng.randf_range(18.0, 36.0)
		var d := rng.randf_range(18.0, 36.0)
		var h := rng.randf_range(115.0, 315.0)
		if absf(x) < 75.0:
			h = rng.randf_range(175.0, 330.0) # Extra-tall hero towers flanking the plunge!

		var accent: Color = accents[i % accents.size()]
		var sm := ShaderMaterial.new()
		if facade_sh:
			sm.shader = facade_sh
			sm.set_shader_parameter("neon_accent", accent)
			sm.set_shader_parameter("tile_x", round(w * 1.15))
			sm.set_shader_parameter("tile_y", round(h * 0.45))
			sm.set_shader_parameter("seed", float(i + 1))
			sm.set_shader_parameter("glass_day_color", Color(0.18 + rng.randf() * 0.14, 0.30 + rng.randf() * 0.16, 0.44 + rng.randf() * 0.16))
			_facade_mats.append(sm)

		# Main tower shaft
		var tower := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, d)
		tower.mesh = bm
		tower.material_override = sm
		tower.position = Vector3(x, h * 0.5, z)
		add_child(tower)

		# Stepped architectural crown + glowing antenna spire on taller hero towers
		if h > 195.0:
			var crown := MeshInstance3D.new()
			var cbm := BoxMesh.new()
			cbm.size = Vector3(w * 0.68, h * 0.16, d * 0.68)
			crown.mesh = cbm
			crown.material_override = sm
			crown.position = Vector3(x, h + h * 0.08, z)
			add_child(crown)

			var spire := MeshInstance3D.new()
			var scyl := CylinderMesh.new()
			scyl.top_radius = 0.25
			scyl.bottom_radius = 0.9
			scyl.height = 38.0
			spire.mesh = scyl
			var em := StandardMaterial3D.new()
			em.albedo_color = accent
			em.emission_enabled = true
			em.emission = accent
			em.emission_energy_multiplier = 2.6
			spire.material_override = em
			spire.position = Vector3(x, h + h * 0.16 + 19.0, z)
			add_child(spire)

		# Floating translucent neon sky-ring billboard wrapping select towers
		if i % 7 == 0 and h > 160.0:
			var neon := MeshInstance3D.new()
			var nt := TorusMesh.new()
			nt.inner_radius = maxf(w, d) * 0.72
			nt.outer_radius = maxf(w, d) * 0.78
			neon.mesh = nt
			var nmat := StandardMaterial3D.new()
			nmat.albedo_color = accent
			nmat.emission_enabled = true
			nmat.emission = accent
			nmat.emission_energy_multiplier = 3.2
			neon.material_override = nmat
			neon.position = Vector3(x, h * 0.68, z)
			add_child(neon)
			_night_lights.append(neon)

	# Elevated futuristic sky-bridges connecting left & right hero towers across the canyon!
	var br_mat := StandardMaterial3D.new()
	br_mat.albedo_color = Color(0.75, 0.85, 0.95, 0.45)
	br_mat.metallic = 0.65
	br_mat.roughness = 0.18
	for bz in [-18.0, -96.0, -172.0]:
		var by := 148.0 + sin(bz) * 28.0
		var skb := MeshInstance3D.new()
		var bxm := BoxMesh.new()
		bxm.size = Vector3(92.0, 3.2, 7.5)
		skb.mesh = bxm
		skb.material_override = br_mat
		skb.position = Vector3(0.0, by, bz)
		add_child(skb)

func _build_sky_traffic_ribbons() -> void:
	# Glowing autonomous aerial sky-craft light streaks cruising gracefully along mid-city sky lanes
	for i in range(18):
		var craft := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.8, 0.5, 9.5)
		craft.mesh = bm
		var mat := StandardMaterial3D.new()
		var col := Color(0.25, 0.92, 1.0) if (i % 2 == 0) else Color(1.0, 0.52, 0.78)
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 3.6
		craft.material_override = mat
		var y := 65.0 + (i % 6) * 32.0
		var x := -26.0 + (i % 5) * 13.0
		var z := -240.0 + i * 26.0
		craft.position = Vector3(x, y, z)
		add_child(craft)
		_sky_traffic.append({"node": craft, "speed": (32.0 + (i % 4) * 11.0) * (1.0 if i % 2 == 0 else -1.0)})

func _build_midair_hover_sanctuary() -> void:
	# Gleaming suspended holographic Hover-Cushion Portal at Y=32m (strictly mid-air, zero ground contact!)
	var center := Vector3(0.0, capture_surface_y, -45.0)
	for r in [14.0, 22.0, 30.0]:
		var ring := spawn_protection_ring(center, center + Vector3(0.0, -10.0, 0.0), r, Color(0.20, 0.90, 1.0), Color(1.0, 0.55, 0.88))
		ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var pad_light := OmniLight3D.new()
	pad_light.position = center + Vector3(0.0, 6.0, 0.0)
	pad_light.light_color = Color(0.32, 0.88, 1.0)
	pad_light.light_energy = 4.5
	pad_light.omni_range = 64.0
	add_child(pad_light)

func on_weather_changed(weather_id: String) -> void:
	var nf := 1.0 if weather_id == "night" else (0.55 if weather_id == "sunset" else 0.05)
	for sm in _facade_mats:
		sm.set_shader_parameter("night_factor", nf)
	for nl in _night_lights:
		nl.visible = (weather_id != "day")

func _process(delta: float) -> void:
	super._process(delta)
	_t += delta
	for item in _sky_traffic:
		var n: Node3D = item["node"]
		n.position.z += float(item["speed"]) * delta
		if n.position.z > 220.0:
			n.position.z = -320.0
		elif n.position.z < -320.0:
			n.position.z = 220.0
