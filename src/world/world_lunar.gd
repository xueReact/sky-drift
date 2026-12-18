class_name WorldLunar
extends WorldBase
## World 03: 月面静海 (Lunar Tranquility)
## Built from Poly Haven CC0 Lunar Landscape photogrammetry rocks & regolith + displaced impact craters,
## rising luminous Planet Earth, Orbital Observation Station, and Starlight Protection Rings.

var _earth_node: MeshInstance3D
var _earth_base_y: float = 115.0
var _earth_target_y: float = 115.0
var _star_ring_group: Node3D
var _t: float = 0.0

func build_world_geometry() -> void:
	theme_accent = Color(0.55, 0.78, 1.0)
	deck_origin = Vector3(0.0, 108.0, 112.0)
	_reveal_progress_t = 0.34
	safety.min_safe_y = -45.0
	observation_pod.build(theme_accent, true)

	# 1. Sculpted multi-crater lunar landscape terrain
	spawn_asset("res://assets/imported/lunar/lunar_terrain.glb", Vector3.ZERO)

	# 2. All 7 Poly Haven CC0 photogrammetry moon rocks scattered along crater rims, ridges & central peak
	var m_root := "res://assets/imported/lunar/models/"
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260720
	for i in range(42):
		var rock_idx := (i % 7) + 1
		var ang := rng.randf_range(0.0, TAU)
		var ring_r := rng.randf_range(14.0, 118.0)
		var cx := cos(ang) * ring_r
		var cz := -165.0 + sin(ang) * ring_r
		# Sit on crater bowl or rim
		var norm_r := ring_r / 74.0
		var y := -20.0 * pow(maxf(0.0, 1.0 - norm_r * norm_r), 1.25) + 9.0 * exp(-pow((norm_r - 1.04) / 0.24, 2.0))
		if norm_r < 0.22:
			y += 7.0
		var sc := rng.randf_range(2.8, 8.5)
		spawn_asset(
			"%smoon_rock_0%d/moon_rock_0%d_1k.gltf" % [m_root, rock_idx, rock_idx],
			Vector3(cx, y - 0.6, cz),
			Vector3(rng.randf_range(-10, 10), rng.randf_range(0, 360), rng.randf_range(-10, 10)),
			Vector3.ONE * sc
		)

	# Foreground approach boulders near flight path for strong parallax
	for i in range(12):
		var rock_idx := (i % 7) + 1
		var side := -1.0 if (i % 2 == 0) else 1.0
		var z := 55.0 - i * 14.0
		var x := side * rng.randf_range(26.0, 68.0)
		spawn_asset(
			"%smoon_rock_0%d/moon_rock_0%d_1k.gltf" % [m_root, rock_idx, rock_idx],
			Vector3(x, rng.randf_range(-2.0, 10.0), z),
			Vector3(0, i * 51, 0),
			Vector3.ONE * rng.randf_range(4.0, 10.0)
		)

	# 3. Luminous Blue Planet Earth rising above the lunar horizon
	_build_earth_backdrop()

	# 4. Luminous Starlight Crater Sanctuary at hero crater center (0, -8.0, -165)
	var sanctuary := Vector3(0.0, -7.5, -165.0)
	_build_starlight_sanctuary(sanctuary)

	# 5. Three Virtual Scale Flight Routes gliding weightlessly over crater rims into the Starlight Rings
	create_route_path("near_view", [
		Vector3(0.0, 106.0, 104.0),
		Vector3(-18.0, 74.0, 34.0),
		Vector3(-24.0, 44.0, -44.0),
		Vector3(-12.0, 18.0, -118.0),
		sanctuary + Vector3(0.0, 7.5, 0.0),
	])
	create_route_path("cloud_pass", [
		Vector3(0.0, 107.0, 104.0),
		Vector3(24.0, 82.0, 42.0),
		Vector3(34.0, 56.0, -38.0),
		Vector3(14.0, 28.0, -110.0),
		Vector3(-4.0, 11.0, -146.0),
		sanctuary + Vector3(0.0, 7.5, 0.0),
	])
	create_route_path("distant_tour", [
		Vector3(0.0, 108.0, 104.0),
		Vector3(-48.0, 96.0, 28.0),
		Vector3(-64.0, 72.0, -76.0),
		Vector3(-36.0, 44.0, -162.0),
		Vector3(24.0, 22.0, -182.0),
		sanctuary + Vector3(0.0, 7.5, 0.0),
	])

	# 6. Starlight Protection Rings guiding gentle deceleration into the crater
	spawn_protection_ring(sanctuary + Vector3(6.0, 24.0, 42.0), sanctuary + Vector3(0, 8, 0), 8.5, Color(0.45, 0.78, 1.0), Color(0.95, 0.88, 1.0))
	spawn_protection_ring(sanctuary + Vector3(0.0, 14.0, 20.0), sanctuary + Vector3(0, 7, 0), 7.2, Color(0.55, 0.88, 1.0), Color(1.0, 0.96, 0.80))

func _build_earth_backdrop() -> void:
	_earth_node = MeshInstance3D.new()
	_earth_node.name = "PlanetEarth"
	var sphere := SphereMesh.new()
	sphere.radius = 68.0
	sphere.height = 136.0
	sphere.radial_segments = 48
	sphere.rings = 32
	_earth_node.mesh = sphere

	# Realistic multi-octave orbital Earth shader (continents, swirling clouds, deep oceans, Rayleigh atmosphere)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded;
float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i + vec3(0,0,0)), hash(i + vec3(1,0,0)), f.x),
			mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x),
			mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y),
		f.z
	);
}
float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise3(p);
		p *= 2.08;
		a *= 0.5;
	}
	return v;
}
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 p = n * 2.4 + vec3(TIME * 0.005, 0.3, -0.4);
	float cont = fbm(p);
	float detail = fbm(p * 3.1 + 4.2);
	vec3 swirl = vec3(fbm(p * 1.6), fbm(p * 1.6 + 5.1), 0.0);
	float clouds = smoothstep(0.49, 0.74, fbm(p * 2.2 + swirl * 0.8 + vec3(TIME * 0.009, 0.0, 0.0)));
	vec3 ocean = mix(vec3(0.02, 0.12, 0.38), vec3(0.05, 0.28, 0.58), detail);
	vec3 land = mix(vec3(0.14, 0.36, 0.20), vec3(0.56, 0.48, 0.34), smoothstep(0.45, 0.72, detail));
	vec3 surface = mix(ocean, land, smoothstep(0.51, 0.56, cont));
	// Polar ice caps
	surface = mix(surface, vec3(0.92, 0.96, 1.0), smoothstep(0.76, 0.90, abs(n.y)));
	surface = mix(surface, vec3(0.96, 0.98, 1.0), clouds * 0.86);
	vec3 sun_dir = normalize(vec3(0.62, 0.34, 0.71));
	float ndl = dot(n, sun_dir);
	float sun_lit = smoothstep(-0.18, 0.32, ndl);
	float fresnel = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 3.4);
	vec3 atmo = vec3(0.24, 0.62, 1.0) * fresnel * (0.25 + 1.15 * max(0.0, ndl + 0.2));
	ALBEDO = surface * (0.03 + 0.97 * sun_lit) + atmo;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_earth_node.material_override = sm
	_earth_node.position = Vector3(-82.0, _earth_base_y, -460.0)
	add_child(_earth_node)

func _build_starlight_sanctuary(center: Vector3) -> void:
	_star_ring_group = Node3D.new()
	_star_ring_group.position = center + Vector3(0.0, 6.5, 0.0)
	add_child(_star_ring_group)

	for i in range(3):
		var mi := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 9.0 + i * 3.8
		torus.outer_radius = 9.35 + i * 3.8
		mi.mesh = torus
		mi.rotation_degrees = Vector3(i * 18.0, i * 45.0, i * 12.0)
		var shader := load("res://assets/imported/shaders/portal_ring.gdshader")
		if shader:
			var sm := ShaderMaterial.new()
			sm.shader = shader
			sm.set_shader_parameter("primary_color", Color(0.52, 0.82, 1.0))
			sm.set_shader_parameter("accent_color", Color(0.95, 0.90, 1.0))
			sm.set_shader_parameter("intensity", 1.7)
			mi.material_override = sm
		_star_ring_group.add_child(mi)

	var l := OmniLight3D.new()
	l.position = center + Vector3(0.0, 9.0, 0.0)
	l.light_color = Color(0.62, 0.84, 1.0)
	l.light_energy = 3.0
	l.omni_range = 42.0
	add_child(l)

func on_world_reveal_hook() -> void:
	# Earthrise reveal: gently elevate luminous Earth above the crater ridge!
	_earth_target_y = _earth_base_y + 38.0

func _process(delta: float) -> void:
	_t += delta
	if _earth_node and is_instance_valid(_earth_node):
		_earth_node.position.y = lerpf(_earth_node.position.y, _earth_target_y, clampf(delta * 0.45, 0.0, 1.0))
	if _star_ring_group and is_instance_valid(_star_ring_group):
		_star_ring_group.rotation.y = _t * 0.18
