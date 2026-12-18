class_name WorldBridge
extends WorldBase
## World 02: 天空虹桥 · 碧水飞跃 (Sky Arch Bridge → Emerald River & Lake!)
## Leap directly from the cantilevered glass overlook of our 380m Grand Suspension & Arch Bridge
## 195m above a shimmering turquoise river canyon & lake, soar under the steel arch, or plunge straight into the crystal river!

var _water_mesh: MeshInstance3D
var _waterfalls: Array[MeshInstance3D] = []

func build_world_geometry() -> void:
	theme_accent = Color(0.16, 0.90, 0.84)
	# Stand right on the cantilevered Sky-Dive Overlook Balcony of the Grand Bridge!
	use_default_pod = false
	deck_origin = Vector3(0.0, 195.8, -11.5)
	capture_surface_y = 0.0
	capture_center_xz = Vector2(0.0, -45.0)
	safety.min_safe_y = -24.0
	observation_pod.visible = false

	# 1. Sculpted emerald canyon & grand mountain lake terrain
	spawn_asset("res://assets/imported/shared/bridge_gorge_terrain.glb", Vector3(0.0, 0.0, -50.0))

	# 2. Monumental Twin 380m Suspension & Arch Bridges spanning across the gorge!
	# Bridge #1: Launch Balcony at z=0 (Y=195m); Bridge #2: Majestic Arch directly ahead at z=-155m (Y=128m) to dive under & through!
	spawn_asset("res://assets/imported/shared/sky_arch_bridge.glb", Vector3(0.0, 195.0, 0.0))
	spawn_asset("res://assets/imported/shared/sky_arch_bridge.glb", Vector3(0.0, 128.0, -155.0), Vector3(0.0, 180.0, 0.0), Vector3(1.15, 1.0, 1.0))

	# Luminous Sky-Dive Launch Portal right at the front edge of the bridge balcony!
	spawn_protection_ring(Vector3(0.0, 197.4, -15.8), Vector3(0.0, 180.0, -35.0), 2.4, Color(0.18, 0.92, 1.0), Color(1.0, 0.90, 0.52))

	# 3. Crystal Turquoise River & Sprawling Mountain Lake below (Y = 0.0)
	_build_emerald_river()

	# 4. Photogrammetry Cliffs, Pine Canopy & Twin Cascading Canyon Waterfalls!
	var c_root := "res://assets/imported/cove/models/"
	var v_root := "res://assets/imported/valley/models/"
	var cliffs := [
		[c_root + "coastal_cliff_02/coastal_cliff_02_1k.gltf", Vector3(-118.0, 32.0, -45.0), Vector3(0, 75, 0), Vector3(4.8, 7.5, 4.8)],
		[c_root + "coastal_cliff_04/coastal_cliff_04_1k.gltf", Vector3(122.0, 36.0, -60.0), Vector3(0, -102, 0), Vector3(5.0, 7.8, 5.0)],
		[v_root + "mountainside/mountainside_1k.gltf", Vector3(-148.0, 48.0, -190.0), Vector3(0, 45, 0), Vector3(7.5, 8.2, 7.5)],
		[v_root + "mountainside/mountainside_1k.gltf", Vector3(156.0, 44.0, -210.0), Vector3(0, -55, 0), Vector3(7.8, 8.0, 7.8)],
		[v_root + "rock_face_01/rock_face_01_1k.gltf", Vector3(-86.0, 14.0, 35.0), Vector3(0, 62, 0), Vector3(5.2, 6.2, 5.2)],
		[v_root + "rock_face_02/rock_face_02_1k.gltf", Vector3(92.0, 16.0, 28.0), Vector3(0, -110, 0), Vector3(5.4, 6.4, 5.4)],
	]
	for item in cliffs:
		spawn_asset(item[0], item[1], item[2], item[3])

	# Lush alpine pine forest crowning the canyon rims
	var rng := RandomNumberGenerator.new()
	rng.seed = 202699
	for i in range(36):
		var side := -1.0 if (i % 2 == 0) else 1.0
		var z := rng.randf_range(-240.0, 70.0)
		var dist := rng.randf_range(95.0, 165.0)
		var y := rng.randf_range(68.0, 142.0)
		spawn_asset(v_root + "fir_sapling/fir_sapling_1k.gltf", Vector3(side * dist, y, z), Vector3(0, rng.randf_range(0, 360), 0), Vector3.ONE * rng.randf_range(7.0, 11.5))

	# Twin glowing waterfalls pouring down the canyon cliffs into the turquoise lake!
	_build_waterfall(Vector3(-92.0, 62.0, -96.0), Vector3(0, 58, 0), Vector2(18.0, 132.0))
	_build_waterfall(Vector3(96.0, 68.0, -124.0), Vector3(0, -64, 0), Vector2(20.0, 144.0))

	# 5. Exhilarating Dive Guide Rings & Thermal Updrafts (soar back up under the bridge arch with Paraglider!)
	spawn_protection_ring(Vector3(0.0, 125.0, -34.0), Vector3(0.0, 45.0, -52.0), 11.0, Color(0.18, 0.94, 0.90), Color(1.0, 0.92, 0.55))
	spawn_protection_ring(Vector3(0.0, 46.0, -50.0), Vector3(0.0, 0.0, -58.0), 9.5, Color(0.16, 0.96, 1.0), Color(0.85, 1.0, 0.95))
	var splash_ring := spawn_protection_ring(Vector3(0.0, 0.6, -58.0), Vector3(0.0, -10.0, -58.0), 13.0, Color(0.16, 0.96, 1.0), Color(1.0, 1.0, 1.0))
	splash_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)

	spawn_thermal_column(Vector3(-34.0, 10.0, -92.0), 18.0, 190.0, 28.0, Color(0.32, 0.96, 0.82))
	spawn_thermal_column(Vector3(38.0, 10.0, -138.0), 18.0, 190.0, 28.0, Color(0.32, 0.96, 0.82))

	# Luminous underwater canyon light for magical underwater viewing after river splashdown!
	var uw := OmniLight3D.new()
	uw.position = Vector3(0.0, -2.5, -58.0)
	uw.light_color = Color(0.22, 0.96, 0.92)
	uw.light_energy = 4.6
	uw.omni_range = 52.0
	add_child(uw)

func _build_emerald_river() -> void:
	_water_mesh = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3600.0, 3600.0)
	pm.subdivide_width = 110
	pm.subdivide_depth = 110
	_water_mesh.mesh = pm
	_water_mesh.position = Vector3(0.0, 0.0, -400.0)
	var shader := load("res://assets/imported/shaders/ocean_water.gdshader")
	if shader:
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("shallow_color", Color(0.05, 0.78, 0.72))
		sm.set_shader_parameter("deep_color", Color(0.02, 0.24, 0.40))
		sm.set_shader_parameter("wave_amp", 0.30)
		_water_mesh.material_override = sm
	add_child(_water_mesh)

func _build_waterfall(pos: Vector3, rot_deg: Vector3, sz: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	mi.mesh = qm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled, unshaded;
void fragment() {
	float flow = sin(UV.y * 26.0 - TIME * 7.5 + sin(UV.x * 14.0) * 1.4) * 0.5 + 0.5;
	float streaks = sin(UV.x * 38.0 + sin(UV.y * 12.0 - TIME * 4.0)) * 0.5 + 0.5;
	float edge = smoothstep(0.0, 0.36, UV.x) * smoothstep(1.0, 0.64, UV.x);
	float v_soft = smoothstep(0.0, 0.14, UV.y) * smoothstep(1.0, 0.72, UV.y);
	ALBEDO = mix(vec3(0.62, 0.94, 0.98), vec3(0.96, 0.99, 1.0), flow * streaks);
	ALPHA = clamp(edge * v_soft * (0.38 + 0.42 * flow), 0.0, 0.78);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	mi.material_override = sm
	add_child(mi)
	_waterfalls.append(mi)
