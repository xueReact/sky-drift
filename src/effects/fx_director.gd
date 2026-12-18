class_name FXDirector
extends Node3D
## Manages non-intrusive aerial wind particles, luminous capture sparkles, and underwater light motes.

var _wind_particles: GPUParticles3D
var _capture_particles: GPUParticles3D
var _target_node: Node3D
var _reduced: bool = false

func _ready() -> void:
	_build_wind_particles()
	_build_capture_particles()
	SettingsManager.settings_changed.connect(_on_settings_changed)
	_on_settings_changed()

func bind_target(node: Node3D) -> void:
	_target_node = node

func _on_settings_changed() -> void:
	_reduced = bool(SettingsManager.get_setting("reduce_particles", false))
	var q: int = int(SettingsManager.get_setting("graphics_quality", 2))
	if _wind_particles:
		_wind_particles.amount = 24 if (_reduced or q == 0) else (64 if q == 1 else 110)

func _build_wind_particles() -> void:
	_wind_particles = GPUParticles3D.new()
	_wind_particles.name = "AerialWindMotes"
	_wind_particles.amount = 96
	_wind_particles.lifetime = 1.8
	_wind_particles.emitting = false
	_wind_particles.local_coords = false

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(11.0, 6.0, 12.0)
	pm.direction = Vector3(0, 0, 1)
	pm.spread = 12.0
	pm.initial_velocity_min = 6.0
	pm.initial_velocity_max = 14.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.03
	pm.scale_max = 0.09
	pm.color = Color(0.92, 0.97, 1.0, 0.42)
	_wind_particles.process_material = pm

	var mesh := SphereMesh.new()
	mesh.radius = 0.055
	mesh.height = 0.11
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.95, 0.98, 1.0, 0.42)
	mesh.material = mat
	_wind_particles.draw_pass_1 = mesh
	add_child(_wind_particles)

func _build_capture_particles() -> void:
	_capture_particles = GPUParticles3D.new()
	_capture_particles.name = "CaptureLuminanceMotes"
	_capture_particles.amount = 72
	_capture_particles.lifetime = 3.2
	_capture_particles.emitting = false

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 6.5
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 80.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.6
	pm.gravity = Vector3(0, 0.35, 0)
	pm.scale_min = 0.08
	pm.scale_max = 0.24
	pm.color = Color(0.45, 0.95, 1.0, 0.72)
	_capture_particles.process_material = pm

	var mesh := SphereMesh.new()
	mesh.radius = 0.14
	mesh.height = 0.28
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.65, 0.96, 1.0, 0.75)
	mesh.material = mat
	_capture_particles.draw_pass_1 = mesh
	add_child(_capture_particles)

func update_fx(world_pos: Vector3, forward: Vector3, intensity: float, in_capture: bool, theme_color: Color) -> void:
	global_position = world_pos + forward * 7.5
	if _wind_particles:
		_wind_particles.emitting = intensity > 0.25 and not _reduced
		var pm := _wind_particles.process_material as ParticleProcessMaterial
		if pm:
			pm.direction = -forward
			pm.initial_velocity_min = lerpf(4.0, 14.0, intensity)
			pm.initial_velocity_max = lerpf(8.0, 22.0, intensity)
	if _capture_particles:
		_capture_particles.global_position = world_pos
		_capture_particles.emitting = in_capture
		var pm2 := _capture_particles.process_material as ParticleProcessMaterial
		if pm2:
			pm2.color = theme_color
