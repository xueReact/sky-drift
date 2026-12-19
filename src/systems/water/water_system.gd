class_name WaterSystem
extends Node3D
## Independent Photorealistic Ocean & Underwater Ecosystem System (V3.0 Flagship Architecture).
## Manages:
## - 4600m Gerstner-displaced PBR ocean with real screen-space refraction, Beer-Lambert depth absorption,
##   emerald subsurface scattering, shore foam, and underside Snell's Window!
## - Volumetric underwater sun-shafts (god rays) piercing the turquoise cove
## - MultiMesh swaying kelp forest & animated schooling reef fish (72 fish gliding around submerged rocks)
## - Dynamic surface-crossing splash burst + underwater rising bubble stream VFX
## - Subtle screen-space underwater caustic vignette + wet-lens droplet fade

const OCEAN_SHADER := "res://assets/imported/shaders/flagship_ocean.gdshader"
const GODRAY_SHADER := "res://assets/imported/shaders/underwater_godray.gdshader"
const OVERLAY_SHADER := "res://assets/imported/shaders/water_overlay.gdshader"
const KELP_GLB := "res://assets/imported/cove/underwater_kelp.glb"
const FISH_GLB := "res://assets/imported/cove/reef_fish.glb"

var ocean_mesh: MeshInstance3D
var outer_ocean_mesh: MeshInstance3D
var ocean_mat: ShaderMaterial
var outer_ocean_mat: ShaderMaterial
var godrays_root: Node3D
var _godray_mat: ShaderMaterial
var kelp_multimesh: MultiMeshInstance3D
var fish_multimesh: MultiMeshInstance3D
var splash_particles: GPUParticles3D
var bubble_particles: GPUParticles3D
var underwater_caustic_light: OmniLight3D

var _overlay_layer: CanvasLayer
var _overlay_rect: ColorRect
var _overlay_mat: ShaderMaterial

var _time: float = 0.0
var _underwater_blend: float = 0.0
var _target_underwater: float = 0.0
var _wet_lens: float = 0.0

var _fish_orbit_data: Array[Dictionary] = []
var _kelp_base_xforms: Array[Transform3D] = []

func _ready() -> void:
	_build_ocean_surface()
	_build_underwater_godrays()
	_build_kelp_forest()
	_build_fish_schools()
	_build_splash_and_bubbles()
	_build_screen_overlay()

func _build_ocean_surface() -> void:
	# 1. High-density Inner Glass Cove Lagoon Mesh (380x380m, 160x160 = 2.3m silky quads for close waves & smooth Snell's Window!)
	ocean_mesh = MeshInstance3D.new()
	ocean_mesh.name = "FlagshipInnerCoveOcean"
	var inner_plane := PlaneMesh.new()
	inner_plane.size = Vector2(380.0, 380.0)
	inner_plane.subdivide_width = 160
	inner_plane.subdivide_depth = 160
	ocean_mesh.mesh = inner_plane
	ocean_mesh.position = Vector3(0.0, 0.0, -60.0)
	ocean_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 2. Infinite Horizon Outer Ocean Mesh (4600x4600m, cleanly discards inner 378m box so zero Z-fighting!)
	outer_ocean_mesh = MeshInstance3D.new()
	outer_ocean_mesh.name = "FlagshipOuterHorizonOcean"
	var outer_plane := PlaneMesh.new()
	outer_plane.size = Vector2(4600.0, 4600.0)
	outer_plane.subdivide_width = 120
	outer_plane.subdivide_depth = 120
	outer_ocean_mesh.mesh = outer_plane
	outer_ocean_mesh.position = Vector3(0.0, 0.0, -60.0)
	outer_ocean_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if ResourceLoader.exists(OCEAN_SHADER):
		var sh := load(OCEAN_SHADER)
		ocean_mat = ShaderMaterial.new()
		ocean_mat.shader = sh
		ocean_mat.set_shader_parameter("shallow_color", Color(0.05, 0.74, 0.76))
		ocean_mat.set_shader_parameter("deep_color", Color(0.014, 0.14, 0.30))
		ocean_mat.set_shader_parameter("sss_color", Color(0.10, 0.88, 0.78))
		ocean_mat.set_shader_parameter("wave_amp", 0.40)
		ocean_mat.set_shader_parameter("wave_speed", 0.90)
		ocean_mat.set_shader_parameter("inner_cutout_radius", 0.0)
		ocean_mesh.material_override = ocean_mat

		outer_ocean_mat = ocean_mat.duplicate()
		outer_ocean_mat.set_shader_parameter("inner_cutout_radius", 189.0)
		outer_ocean_mesh.material_override = outer_ocean_mat

	add_child(ocean_mesh)
	add_child(outer_ocean_mesh)

func _build_underwater_godrays() -> void:
	godrays_root = Node3D.new()
	godrays_root.name = "UnderwaterGodRays"
	add_child(godrays_root)

	var gmat: ShaderMaterial = null
	if ResourceLoader.exists(GODRAY_SHADER):
		gmat = ShaderMaterial.new()
		gmat.shader = load(GODRAY_SHADER)
		gmat.set_shader_parameter("ray_color", Color(0.32, 0.92, 0.98))
		gmat.set_shader_parameter("intensity", 0.0)
		_godray_mat = gmat
	godrays_root.visible = false

	var ray_spots := [
		Vector3(0.0, -7.2, -64.0),
		Vector3(-12.0, -7.0, -58.0),
		Vector3(12.0, -7.4, -70.0),
		Vector3(-18.0, -7.6, -78.0),
		Vector3(18.0, -7.2, -62.0),
		Vector3(-6.0, -7.8, -86.0),
		Vector3(8.0, -7.0, -50.0),
		Vector3(24.0, -7.4, -80.0),
		Vector3(-24.0, -7.2, -68.0),
		Vector3(2.0, -8.0, -96.0),
	]
	for i in range(ray_spots.size()):
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.4 + (i % 3) * 0.55
		cyl.bottom_radius = 4.6 + (i % 3) * 1.1
		cyl.height = 17.0
		cyl.radial_segments = 16
		cyl.cap_top = false
		cyl.cap_bottom = false
		mi.mesh = cyl
		mi.position = ray_spots[i]
		mi.rotation_degrees = Vector3(14.0, float(i) * 29.0, -10.0)
		if gmat:
			mi.material_override = gmat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		godrays_root.add_child(mi)

	underwater_caustic_light = OmniLight3D.new()
	underwater_caustic_light.name = "LagoonSunBounceLight"
	underwater_caustic_light.position = Vector3(0.0, -3.5, -74.0)
	underwater_caustic_light.light_color = Color(0.24, 0.88, 0.96)
	underwater_caustic_light.light_energy = 2.6
	underwater_caustic_light.omni_range = 68.0
	add_child(underwater_caustic_light)

func _extract_first_mesh(glb_path: String) -> Mesh:
	if not ResourceLoader.exists(glb_path):
		return null
	var packed: PackedScene = load(glb_path)
	if packed == null:
		return null
	var inst := packed.instantiate()
	var found := _find_mesh_rec(inst)
	inst.free()
	return found

func _find_mesh_rec(node: Node) -> Mesh:
	if node is MeshInstance3D and node.mesh != null:
		return node.mesh
	for c in node.get_children():
		var m := _find_mesh_rec(c)
		if m != null:
			return m
	return null

func _build_kelp_forest() -> void:
	var kmesh := _extract_first_mesh(KELP_GLB)
	if kmesh == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = kmesh

	var rng := RandomNumberGenerator.new()
	rng.seed = 202607
	var count := 115
	mm.instance_count = count
	_kelp_base_xforms.clear()

	for i in range(count):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(12.0, 74.0)
		var px := cos(ang) * rad
		var pz := -74.0 + sin(ang) * rad * 0.88
		# Sit naturally on the submerged sand & coral reef ledges (-13.5m..-6.8m)
		var py := -14.2 + clampf((rad - 24.0) * 0.11, 0.0, 5.5) + rng.randf_range(-1.2, 1.0)
		var scl := rng.randf_range(0.85, 1.85)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0.0, TAU), rng.randf_range(-0.08, 0.08)))
		b = b.scaled(Vector3(scl, scl * rng.randf_range(0.9, 1.4), scl))
		var xf := Transform3D(b, Vector3(px, py, pz))
		_kelp_base_xforms.append(xf)
		mm.set_instance_transform(i, xf)

	kelp_multimesh = MultiMeshInstance3D.new()
	kelp_multimesh.name = "UnderwaterKelpForest"
	kelp_multimesh.multimesh = mm
	kelp_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(kelp_multimesh)

func _build_fish_schools() -> void:
	var fmesh := _extract_first_mesh(FISH_GLB)
	if fmesh == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = fmesh

	var rng := RandomNumberGenerator.new()
	rng.seed = 202608
	var total_fish := 72
	mm.instance_count = total_fish
	_fish_orbit_data.clear()

	# 3 lively tropical reef fish schools circling submerged arches & kelp groves
	var school_centers := [
		Vector3(-14.0, -5.8, -68.0),
		Vector3(18.0, -7.2, -84.0),
		Vector3(-4.0, -4.6, -96.0),
	]
	for i in range(total_fish):
		var sc: Vector3 = school_centers[i % school_centers.size()]
		_fish_orbit_data.append({
			"center": sc + Vector3(rng.randf_range(-4.0, 4.0), rng.randf_range(-1.8, 1.8), rng.randf_range(-4.0, 4.0)),
			"radius": rng.randf_range(5.5, 15.0),
			"speed": rng.randf_range(0.24, 0.44) * (1.0 if (i % 2 == 0) else -1.0),
			"phase": rng.randf_range(0.0, TAU),
			"scale": rng.randf_range(0.75, 1.45),
			"bob_amp": rng.randf_range(0.25, 0.75),
		})

	fish_multimesh = MultiMeshInstance3D.new()
	fish_multimesh.name = "LagoonReefFishSchools"
	fish_multimesh.multimesh = mm
	fish_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fish_multimesh)

func _build_splash_and_bubbles() -> void:
	# 1. Surface plunge white spray burst (one-shot bursts on entry/exit!)
	splash_particles = GPUParticles3D.new()
	splash_particles.name = "WaterEntrySplash"
	splash_particles.amount = 110
	splash_particles.lifetime = 1.35
	splash_particles.one_shot = true
	splash_particles.explosiveness = 0.85
	splash_particles.emitting = false

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_radius = 1.6
	pm.emission_ring_inner_radius = 0.3
	pm.emission_ring_height = 0.2
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 38.0
	pm.initial_velocity_min = 4.5
	pm.initial_velocity_max = 10.5
	pm.gravity = Vector3(0.0, -14.0, 0.0)
	pm.scale_min = 0.14
	pm.scale_max = 0.42
	pm.color = Color(0.92, 0.98, 1.0, 0.82)
	splash_particles.process_material = pm

	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.94, 0.99, 1.0, 0.72)
	smat.roughness = 0.25
	sm.material = smat
	splash_particles.draw_pass_1 = sm
	add_child(splash_particles)

	# 2. Delicate sparkling underwater micro-bubble trail (never giant white spheres blocking the camera!)
	bubble_particles = GPUParticles3D.new()
	bubble_particles.name = "UnderwaterBubbleStream"
	bubble_particles.amount = 72
	bubble_particles.lifetime = 2.4
	bubble_particles.emitting = false
	bubble_particles.local_coords = false

	var bpm := ParticleProcessMaterial.new()
	bpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	bpm.emission_ring_radius = 1.6
	bpm.emission_ring_inner_radius = 0.75
	bpm.emission_ring_height = 0.6
	bpm.direction = Vector3(0.0, 1.0, 0.0)
	bpm.spread = 22.0
	bpm.initial_velocity_min = 0.7
	bpm.initial_velocity_max = 1.9
	bpm.gravity = Vector3(0.0, 1.2, 0.0)
	bpm.scale_min = 0.40
	bpm.scale_max = 1.10
	bpm.color = Color(0.76, 0.96, 1.0, 0.42)
	bubble_particles.process_material = bpm

	var bmesh := SphereMesh.new()
	bmesh.radius = 0.022
	bmesh.height = 0.044
	bmesh.radial_segments = 8
	bmesh.rings = 6
	var bmat := StandardMaterial3D.new()
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(0.84, 0.98, 1.0, 0.34)
	bmat.roughness = 0.04
	bmat.metallic = 0.18
	bmesh.material = bmat
	bubble_particles.draw_pass_1 = bmesh
	add_child(bubble_particles)

func _build_screen_overlay() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "WaterScreenOverlay"
	_overlay_layer.layer = 5
	add_child(_overlay_layer)

	_overlay_rect = ColorRect.new()
	_overlay_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(OVERLAY_SHADER):
		_overlay_mat = ShaderMaterial.new()
		_overlay_mat.shader = load(OVERLAY_SHADER)
		_overlay_mat.set_shader_parameter("underwater_amount", 0.0)
		_overlay_mat.set_shader_parameter("wet_lens", 0.0)
		_overlay_rect.material = _overlay_mat
	else:
		_overlay_rect.color = Color(0, 0, 0, 0)
	_overlay_layer.add_child(_overlay_rect)

func apply_weather_palette(weather: String, sun_dir: Vector3, sky_horizon: Color) -> void:
	if ocean_mat == null:
		return
	var mats: Array[ShaderMaterial] = [ocean_mat]
	if outer_ocean_mat != null:
		mats.append(outer_ocean_mat)
	for m in mats:
		m.set_shader_parameter("sun_direction", sun_dir.normalized())
		m.set_shader_parameter("sky_horizon_color", sky_horizon)
		match weather:
			"sunset":
				m.set_shader_parameter("shallow_color", Color(0.08, 0.64, 0.68))
				m.set_shader_parameter("deep_color", Color(0.03, 0.11, 0.24))
				m.set_shader_parameter("sss_color", Color(0.28, 0.78, 0.72))
			"night":
				m.set_shader_parameter("shallow_color", Color(0.03, 0.28, 0.42))
				m.set_shader_parameter("deep_color", Color(0.008, 0.04, 0.12))
				m.set_shader_parameter("sss_color", Color(0.08, 0.46, 0.62))
			_:
				m.set_shader_parameter("shallow_color", Color(0.05, 0.74, 0.76))
				m.set_shader_parameter("deep_color", Color(0.014, 0.14, 0.30))
				m.set_shader_parameter("sss_color", Color(0.10, 0.88, 0.78))
	if underwater_caustic_light:
		if weather == "sunset":
			underwater_caustic_light.light_color = Color(0.45, 0.80, 0.86)
			underwater_caustic_light.light_energy = 2.2
		elif weather == "night":
			underwater_caustic_light.light_color = Color(0.18, 0.56, 0.84)
			underwater_caustic_light.light_energy = 1.6
		else:
			underwater_caustic_light.light_color = Color(0.24, 0.88, 0.96)
			underwater_caustic_light.light_energy = 2.6

func trigger_surface_splash(pos: Vector3, entered_water: bool) -> void:
	if splash_particles:
		splash_particles.global_position = Vector3(pos.x, 0.15, pos.z)
		splash_particles.restart()
		splash_particles.emitting = true
	if not entered_water:
		_wet_lens = 1.0 # Emerging from sea leaves subtle glistening droplets that fade over ~3.5s!

func sample_wave_height(xz: Vector2) -> float:
	# Synchronized lightweight wave sampler so ships & buoys pitch realistically with ocean swells
	var t := _time * 0.90
	var h := 0.0
	h += sin(xz.dot(Vector2(0.82, 0.56)) * 0.136 - t * 1.15) * 0.34
	h += sin(xz.dot(Vector2(-0.46, 0.88)) * 0.216 - t * 1.42) * 0.20
	return h

func update_water(delta: float, player_pos: Vector3, is_underwater: bool) -> void:
	_time += delta
	_target_underwater = 1.0 if is_underwater else 0.0
	_underwater_blend = lerpf(_underwater_blend, _target_underwater, 1.0 - exp(-6.0 * delta))
	if _wet_lens > 0.001:
		_wet_lens = maxf(0.0, _wet_lens - delta * 0.26)

	if _overlay_mat:
		_overlay_mat.set_shader_parameter("underwater_amount", _underwater_blend)
		_overlay_mat.set_shader_parameter("wet_lens", _wet_lens)

	# Only illuminate volumetric underwater god-rays when beneath the waves (keeps ocean crystal-clean from above!)
	if godrays_root:
		godrays_root.visible = _underwater_blend > 0.03
	if _godray_mat:
		_godray_mat.set_shader_parameter("intensity", 0.56 * _underwater_blend)

	if bubble_particles:
		bubble_particles.global_position = player_pos + Vector3(0.0, -0.85, 0.0)
		bubble_particles.emitting = is_underwater

	# Animate schooling reef fish smoothly around submerged cove rocks
	if fish_multimesh and fish_multimesh.multimesh:
		var mm := fish_multimesh.multimesh
		for i in range(_fish_orbit_data.size()):
			var d: Dictionary = _fish_orbit_data[i]
			var ang: float = float(d["phase"]) + _time * float(d["speed"])
			var rad: float = float(d["radius"])
			var c: Vector3 = d["center"]
			var px := c.x + cos(ang) * rad
			var pz := c.z + sin(ang) * rad
			var py := c.y + sin(_time * 1.5 + float(d["phase"])) * float(d["bob_amp"])
			# Tangent swim direction
			var sgn := 1.0 if float(d["speed"]) >= 0.0 else -1.0
			var yaw := atan2(-sin(ang) * sgn, cos(ang) * sgn) + sin(_time * 7.5 + float(i)) * 0.08
			var scl: float = float(d["scale"])
			var xf := Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3.ONE * scl), Vector3(px, py, pz))
			mm.set_instance_transform(i, xf)

	# Gentle underwater current sway on kelp forest
	if kelp_multimesh and kelp_multimesh.multimesh:
		var kmm := kelp_multimesh.multimesh
		for i in range(_kelp_base_xforms.size()):
			var base_xf: Transform3D = _kelp_base_xforms[i]
			var sway_x := sin(_time * 1.15 + float(i) * 0.7) * 0.08
			var sway_z := cos(_time * 0.92 + float(i) * 0.5) * 0.06
			var rot_b := Basis.from_euler(Vector3(sway_x, 0.0, sway_z))
			kmm.set_instance_transform(i, Transform3D(rot_b * base_xf.basis, base_xf.origin))
