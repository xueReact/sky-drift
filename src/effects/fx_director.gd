class_name FXDirector
extends Node3D
## Visceral 3D wind-flow VFX:
## 1. 280 velocity-aligned translucent wind-stream filaments rushing past along -velocity (upward in vertical freefall!).
## 2. Dynamic wingtip / hand aerodynamic vortex ribbon trails (ImmediateMesh).
## 3. Floating mist wisps & glowing capture luminance motes.

var _wind_particles: GPUParticles3D
var _capture_particles: GPUParticles3D
var _trail_left: MeshInstance3D
var _trail_right: MeshInstance3D
var _trail_pts_l: Array[Vector3] = []
var _trail_pts_r: Array[Vector3] = []
var _reduced: bool = false

const MAX_TRAIL_PTS := 28

func _ready() -> void:
	_build_wind_streamlines()
	_build_capture_particles()
	_build_ribbon_trails()
	SettingsManager.settings_changed.connect(_on_settings_changed)
	_on_settings_changed()

func bind_target(_node: Node3D) -> void:
	pass

func _on_settings_changed() -> void:
	_reduced = bool(SettingsManager.get_setting("reduce_particles", false))
	var q: int = int(SettingsManager.get_setting("graphics_quality", 2))
	if _wind_particles:
		_wind_particles.amount = 48 if (_reduced or q == 0) else (160 if q == 1 else 260)

func _build_wind_streamlines() -> void:
	_wind_particles = GPUParticles3D.new()
	_wind_particles.name = "VelocityWindStreamlines"
	_wind_particles.amount = 240
	_wind_particles.lifetime = 0.75
	_wind_particles.emitting = false
	_wind_particles.local_coords = false
	_wind_particles.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(14.0, 10.0, 14.0)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 5.0
	pm.initial_velocity_min = 24.0
	pm.initial_velocity_max = 46.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.65
	pm.scale_max = 1.45
	pm.color = Color(0.92, 0.97, 1.0, 0.36)
	_wind_particles.process_material = pm

	# Razor-sleek velocity-aligned translucent air-stream filament
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.008
	cyl.bottom_radius = 0.024
	cyl.height = 3.8
	cyl.radial_segments = 5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.92, 0.97, 1.0, 0.28)
	cyl.material = mat
	_wind_particles.draw_pass_1 = cyl
	add_child(_wind_particles)

func _build_capture_particles() -> void:
	_capture_particles = GPUParticles3D.new()
	_capture_particles.name = "CaptureLuminanceMotes"
	_capture_particles.amount = 88
	_capture_particles.lifetime = 2.6
	_capture_particles.emitting = false

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 6.5
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 85.0
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 3.5
	pm.gravity = Vector3(0, 0.45, 0)
	pm.scale_min = 0.08
	pm.scale_max = 0.22
	pm.color = Color(0.55, 0.96, 1.0, 0.78)
	_capture_particles.process_material = pm

	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.98, 1.0, 0.78)
	mesh.material = mat
	_capture_particles.draw_pass_1 = mesh
	add_child(_capture_particles)

func _build_ribbon_trails() -> void:
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rmat.vertex_color_use_as_albedo = true
	rmat.albedo_color = Color(0.90, 0.96, 1.0, 0.45)

	_trail_left = MeshInstance3D.new()
	_trail_left.mesh = ImmediateMesh.new()
	_trail_left.material_override = rmat
	add_child(_trail_left)

	_trail_right = MeshInstance3D.new()
	_trail_right.mesh = ImmediateMesh.new()
	_trail_right.material_override = rmat
	add_child(_trail_right)

func clear_trails() -> void:
	_trail_pts_l.clear()
	_trail_pts_r.clear()
	(_trail_left.mesh as ImmediateMesh).clear_surfaces()
	(_trail_right.mesh as ImmediateMesh).clear_surfaces()

func update_fx(world_pos: Vector3, velocity: Vector3, intensity: float, in_capture: bool, theme_color: Color, wingtip_l: Vector3, wingtip_r: Vector3, show_trails: bool) -> void:
	var speed := velocity.length()
	var vel_dir := velocity.normalized() if speed > 0.5 else Vector3.DOWN

	# Emit wind filaments slightly ahead along travel direction so they rush directly past the camera!
	if _wind_particles:
		_wind_particles.global_position = world_pos + vel_dir * clampf(speed * 0.32, 6.0, 26.0)
		_wind_particles.emitting = (speed > 9.0) and (not _reduced)
		var pm := _wind_particles.process_material as ParticleProcessMaterial
		if pm:
			pm.direction = -vel_dir
			pm.initial_velocity_min = maxf(14.0, speed * 0.75)
			pm.initial_velocity_max = maxf(24.0, speed * 1.35)
			var alpha_v := clampf(intensity * 0.55, 0.10, 0.50)
			pm.color = Color(0.92, 0.97, 1.0, alpha_v)

	if _capture_particles:
		_capture_particles.global_position = world_pos
		_capture_particles.emitting = in_capture
		var pm2 := _capture_particles.process_material as ParticleProcessMaterial
		if pm2:
			pm2.color = theme_color

	# Update wingtip / aerodynamic vortex ribbon trails
	if show_trails and not _reduced and speed > 14.0:
		_push_trail(_trail_pts_l, wingtip_l)
		_push_trail(_trail_pts_r, wingtip_r)
		_rebuild_ribbon(_trail_left.mesh as ImmediateMesh, _trail_pts_l, theme_color.lerp(Color.WHITE, 0.65))
		_rebuild_ribbon(_trail_right.mesh as ImmediateMesh, _trail_pts_r, theme_color.lerp(Color.WHITE, 0.65))
	else:
		if not _trail_pts_l.is_empty():
			clear_trails()

func _push_trail(arr: Array[Vector3], pt: Vector3) -> void:
	if arr.is_empty() or arr[arr.size() - 1].distance_to(pt) > 0.45:
		arr.append(pt)
		if arr.size() > MAX_TRAIL_PTS:
			arr.remove_at(0)

func _rebuild_ribbon(im: ImmediateMesh, pts: Array[Vector3], col: Color) -> void:
	im.clear_surfaces()
	if pts.size() < 2:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(pts.size()):
		var t := float(i) / float(pts.size() - 1)
		var w := 0.16 * t
		var a := t * 0.48
		var c := Color(col.r, col.g, col.b, a)
		var side := Vector3(w, 0.0, 0.0)
		im.surface_set_color(c)
		im.surface_add_vertex(pts[i] - side)
		im.surface_set_color(c)
		im.surface_add_vertex(pts[i] + side)
	im.surface_end()
