class_name WorldBase
extends Node3D
## Silky native-refresh-rate World Session Controller.
## All motion, camera, 3D paraglider, wind VFX, and audio run seamlessly in _process(delta) for butter-smooth 240Hz fluidity!

signal hud_message(title: String, subtitle: String, duration: float)
signal state_updated(state: int, label: String, progress: float, speed_mult: float, paraglider_open: bool, intensity: float)

var world_config: Dictionary = {}
var current_weather: String = "clear"
var current_route_scale: String = "cloud_pass"

var env_ctrl: EnvironmentController
var flight: FlightController
var safety: SafetySystem
var player_rig: PlayerRig
var fx_director: FXDirector
var observation_pod: ObservationPod

var routes: Dictionary = {}
var deck_origin: Vector3 = Vector3(0.0, 210.0, 110.0)
var capture_surface_y: float = 0.0
var capture_center_xz: Vector2 = Vector2(0.0, -75.0)
var world_gravity_scale: float = 1.0
var use_default_pod: bool = true
var theme_accent: Color = Color(0.28, 0.88, 1.0)
var reveal_clouds: Array[MeshInstance3D] = []
var reveal_dissolve: float = 0.0
var reveal_active: bool = false
var decel_rings: Array[Node3D] = []
var thermal_ring_visuals: Array[Node3D] = []

var _reveal_progress_t: float = 0.28
var _shutter_cooldown: float = 0.0

func configure_session(cfg: Dictionary, weather: String, route_scale: String) -> void:
	world_config = cfg
	current_weather = weather
	current_route_scale = route_scale

	_setup_core_nodes()
	build_world_geometry()
	_setup_flight_session()

	env_ctrl.configure(str(cfg.get("theme", "ocean")), current_weather)
	AudioDirector.start_world_audio(str(cfg.get("audio_profile", "coastal_layers")))
	hud_message.emit(str(cfg.get("display_name", "")), "", 2.6)

func _setup_core_nodes() -> void:
	env_ctrl = EnvironmentController.new()
	env_ctrl.name = "EnvironmentController"
	add_child(env_ctrl)

	safety = SafetySystem.new()
	safety.name = "SafetySystem"
	safety.world_bounds_radius = 900.0
	add_child(safety)

	flight = FlightController.new()
	flight.name = "FlightController"
	add_child(flight)
	flight.state_changed.connect(_on_flight_state_changed)
	flight.reveal_triggered.connect(_on_reveal_triggered)
	flight.capture_entered.connect(_on_capture_entered)
	flight.flight_completed.connect(_on_flight_completed)
	flight.paraglider_toggled.connect(_on_paraglider_toggled)
	flight.speed_scale_changed.connect(_on_speed_scale_changed)

	player_rig = PlayerRig.new()
	player_rig.name = "PlayerRig"
	add_child(player_rig)

	fx_director = FXDirector.new()
	fx_director.name = "FXDirector"
	add_child(fx_director)

	observation_pod = ObservationPod.new()
	observation_pod.name = "ObservationPod"
	add_child(observation_pod)

func build_world_geometry() -> void:
	pass

func _setup_flight_session() -> void:
	var gentle := bool(SettingsManager.get_setting("gentle_tour_speed", false))
	var profile := MotionProfile.create_for(str(world_config.get("flight_profile", "coastal_virtual_tour")), current_route_scale, gentle)
	flight.capture_surface_y = capture_surface_y
	flight.capture_center_xz = capture_center_xz
	flight.gravity_scale = world_gravity_scale
	# Route scale maps to exhilarating jump altitude tier!
	var alt_scale := 0.72 if current_route_scale == "near_view" else (1.32 if current_route_scale == "distant_tour" else 1.0)
	var scaled_origin := Vector3(deck_origin.x, capture_surface_y + (deck_origin.y - capture_surface_y) * alt_scale, deck_origin.z)
	if not use_default_pod:
		scaled_origin = deck_origin # Fixed bridge balcony stays anchored to the bridge!
	flight.setup(null, scaled_origin, profile, safety, str(world_config.get("capture_type", "protected_water_portal")), _reveal_progress_t)
	flight.sightseeing_auto = (GameManager.play_mode == GameManager.PlayMode.SIGHTSEEING)
	observation_pod.visible = use_default_pod
	observation_pod.position = scaled_origin
	observation_pod.set_gate_open(false)
	player_rig.global_position = flight.current_world_pos
	player_rig.set_look_angles(0.0, -0.26)
	fx_director.clear_trails()
	reveal_active = false
	reveal_dissolve = 0.0
	_update_reveal_clouds(0.0)
	env_ctrl.set_underwater(false)
	AudioDirector.set_underwater(false)

func reset_to_observation_deck() -> void:
	_setup_flight_session()

func apply_weather(weather_id: String) -> void:
	current_weather = weather_id
	env_ctrl.configure(str(world_config.get("theme", "ocean")), weather_id)
	on_weather_changed(weather_id)
	var labels: Dictionary = world_config.get("weather_labels", {})
	hud_message.emit(str(labels.get(weather_id, weather_id)), "", 1.8)

func on_weather_changed(_weather_id: String) -> void:
	pass

func apply_route_scale(route_id: String) -> void:
	current_route_scale = route_id
	_setup_flight_session()

func _unhandled_input(event: InputEvent) -> void:
	if GameManager.is_paused:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player_rig.handle_mouse_motion(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if GameManager.is_photo_mode and event.button_index == MOUSE_BUTTON_LEFT and _shutter_cooldown <= 0.0:
			_trigger_photo_shutter()
			return
		# Mouse wheel adjusts freefall / glide speed multiplier smoothly on the fly!
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			flight.adjust_speed_multiplier(0.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			flight.adjust_speed_multiplier(-0.1)
	elif event.is_action_pressed("interact_depart"):
		if flight.state == FlightController.State.IDLE_OBSERVE:
			if flight.request_depart(player_rig.yaw):
				observation_pod.set_gate_open(true)
				AudioDirector.play_depart_whoosh()
		elif flight.state == FlightController.State.COMPLETED:
			GameManager.travel_to_next_world()
	elif event.is_action_pressed("toggle_paraglider"):
		if GameManager.is_photo_mode and _shutter_cooldown <= 0.0:
			_trigger_photo_shutter()
			return
		if flight.state == FlightController.State.IDLE_OBSERVE:
			# Space on deck also leaps straight off!
			if flight.request_depart(player_rig.yaw):
				observation_pod.set_gate_open(true)
				AudioDirector.play_depart_whoosh()
		else:
			flight.toggle_paraglider()
	elif event.is_action_pressed("cycle_weather"):
		var weathers: Array = world_config.get("weather_presets", ["clear"])
		if weathers.size() > 1:
			var idx := weathers.find(current_weather)
			var next_w := str(weathers[(idx + 1) % weathers.size()])
			GameManager.change_weather(next_w)
	elif event.is_action_pressed("toggle_view"):
		player_rig.toggle_perspective()
	elif event.is_action_pressed("toggle_hands"):
		player_rig.toggle_hands_visible()
	elif event.is_action_pressed("toggle_tour"):
		flight.sightseeing_auto = not flight.sightseeing_auto
		GameManager.set_play_mode(GameManager.PlayMode.SIGHTSEEING if flight.sightseeing_auto else GameManager.PlayMode.EXPLORE)
	elif event.is_action_pressed("photo_mode"):
		GameManager.set_photo_mode(not GameManager.is_photo_mode)
	elif event.is_action_pressed("return_deck"):
		reset_to_observation_deck()

func _trigger_photo_shutter() -> void:
	_shutter_cooldown = 0.7
	var entry := await PhotoManager.capture_photo(
		str(world_config.get("id", "world")),
		str(world_config.get("display_name", "风景")),
		current_weather,
		current_route_scale,
		flight.get_state_label()
	)
	if not entry.is_empty():
		AudioDirector.play_reveal_chime()
		hud_message.emit("已收入图鉴", "", 1.8)

func _process(delta: float) -> void:
	if _shutter_cooldown > 0.0:
		_shutter_cooldown = maxf(0.0, _shutter_cooldown - delta)

	var move_vec := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	var dive_held := Input.is_action_pressed("dive_boost")
	var brake_held := Input.is_action_pressed("air_brake")

	# Native render-rate silky integration & camera update (zero 60Hz stutter!)
	flight.step_smooth(delta, move_vec, player_rig.yaw, dive_held, brake_held)
	player_rig.update_visuals(delta, flight, move_vec)
	AudioDirector.update_flight_intensity(flight.normalized_intensity, flight.paraglider_open, delta)

	var is_capture := flight.state in [FlightController.State.DECELERATING, FlightController.State.SAFE_CAPTURE, FlightController.State.COMPLETED]
	var tips := player_rig.get_wingtip_positions(flight)
	var show_trails := (flight.state == FlightController.State.CRUISING) and (flight.paraglider_open or flight.normalized_intensity > 0.55)
	fx_director.update_fx(flight.current_world_pos, flight.velocity, flight.normalized_intensity, is_capture, theme_accent, tips[0], tips[1], show_trails)

	env_ctrl.set_underwater(flight.underwater_mode)
	AudioDirector.set_underwater(flight.underwater_mode)

	if reveal_active and reveal_dissolve < 1.0:
		reveal_dissolve = minf(1.0, reveal_dissolve + delta * 0.28)
		_update_reveal_clouds(reveal_dissolve)

	for ring in decel_rings:
		if is_instance_valid(ring):
			ring.rotate_z(delta * 0.7)
	for tr in thermal_ring_visuals:
		if is_instance_valid(tr):
			tr.rotate_y(delta * 1.1)

	state_updated.emit(flight.state, flight.get_state_label(), flight.progress_t, flight.speed_multiplier, flight.paraglider_open, flight.normalized_intensity)

func _on_flight_state_changed(_old_state: int, _new_state: int) -> void:
	pass

func _on_paraglider_toggled(deployed: bool) -> void:
	AudioDirector.play_paraglider_open(deployed)
	hud_message.emit("滑翔伞展开" if deployed else "收伞 · 自由速降", "", 1.5)

func _on_speed_scale_changed(sm: float) -> void:
	hud_message.emit("速降倍率 %.1f×" % sm, "", 1.2)

func _on_reveal_triggered() -> void:
	reveal_active = true
	AudioDirector.play_reveal_chime()
	on_world_reveal_hook()

func on_world_reveal_hook() -> void:
	pass

func _on_capture_entered(cap_type: String) -> void:
	AudioDirector.play_capture_effect(cap_type)

func _on_flight_completed() -> void:
	pass

func _update_reveal_clouds(dissolve_val: float) -> void:
	for cm in reveal_clouds:
		if is_instance_valid(cm) and cm.material_override is ShaderMaterial:
			(cm.material_override as ShaderMaterial).set_shader_parameter("dissolve", dissolve_val)

# ---------------------------------------------------------------------------
# Shared Scene Building Helpers
# ---------------------------------------------------------------------------
func spawn_asset(res_path: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, parent: Node3D = null) -> Node3D:
	if not ResourceLoader.exists(res_path):
		return null
	var packed: PackedScene = load(res_path)
	if packed == null:
		return null
	var inst := packed.instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return null
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scl
	(parent if parent else self).add_child(inst)
	return inst

func spawn_protection_ring(pos: Vector3, look_target: Vector3, radius: float, color_a: Color, color_b: Color) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	var dir := (look_target - pos).normalized()
	var up_vec := Vector3.FORWARD if absf(dir.y) > 0.96 else Vector3.UP
	if (look_target - pos).length() > 0.01:
		holder.look_at(look_target, up_vec)

	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.91
	torus.outer_radius = radius
	mi.mesh = torus
	mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var shader := load("res://assets/imported/shaders/portal_ring.gdshader")
	if shader:
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("primary_color", color_a)
		sm.set_shader_parameter("accent_color", color_b)
		sm.set_shader_parameter("intensity", 1.8)
		mi.material_override = sm
	holder.add_child(mi)
	decel_rings.append(holder)
	return holder

func spawn_thermal_column(base_pos: Vector3, radius: float = 16.0, height: float = 140.0, lift: float = 26.0, col: Color = Color(0.45, 0.96, 1.0)) -> void:
	flight.thermal_columns.append({"pos": base_pos, "radius": radius, "height": height, "lift": lift})
	var group := Node3D.new()
	group.position = base_pos
	add_child(group)
	var shader := load("res://assets/imported/shaders/portal_ring.gdshader")
	for i in range(4):
		var mi := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = radius * 0.94
		torus.outer_radius = radius * 0.98
		mi.mesh = torus
		mi.position = Vector3(0.0, 14.0 + i * (height * 0.24), 0.0)
		if shader:
			var sm := ShaderMaterial.new()
			sm.shader = shader
			sm.set_shader_parameter("primary_color", col)
			sm.set_shader_parameter("accent_color", Color(1.0, 0.94, 0.65))
			sm.set_shader_parameter("intensity", 0.65)
			mi.material_override = sm
		group.add_child(mi)
	thermal_ring_visuals.append(group)

func spawn_cloud_puff(pos: Vector3, size_xy: Vector2, col: Color, shadow_col: Color, is_reveal_veil: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size_xy
	mi.mesh = quad
	mi.position = pos
	mi.rotation_degrees = Vector3(randf_range(-10.0, 10.0), randf_range(-35.0, 35.0), 0.0)
	var shader := load("res://assets/imported/shaders/cloud_layer.gdshader")
	if shader:
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("cloud_color", col)
		sm.set_shader_parameter("shadow_color", shadow_col)
		sm.set_shader_parameter("opacity", 0.72 if is_reveal_veil else 0.50)
		sm.set_shader_parameter("dissolve", 0.0)
		mi.material_override = sm
	add_child(mi)
	if is_reveal_veil:
		reveal_clouds.append(mi)
	return mi
