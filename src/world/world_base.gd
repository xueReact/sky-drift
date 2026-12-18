class_name WorldBase
extends Node3D
## Base runtime for every SKY DRIFT world.
## Integrates ObservationPod, 3 virtual scale flight paths, FlightController, SafetySystem,
## PlayerRig (1st & 3rd person + rigged hands), EnvironmentController, AudioDirector, FXDirector,
## landscape reveal events, and world-specific fantasy safe capture zones.

signal hud_message(title: String, subtitle: String, duration: float)
signal state_updated(state: int, label: String, progress: float, near_gate: bool)

var world_config: Dictionary = {}
var current_weather: String = "clear"
var current_route_scale: String = "cloud_pass"

var env_ctrl: EnvironmentController
var flight: FlightController
var safety: SafetySystem
var player_rig: PlayerRig
var fx_director: FXDirector
var observation_pod: ObservationPod

var routes: Dictionary = {} # route_id -> Path3D
var active_path: Path3D
var deck_origin: Vector3 = Vector3(0.0, 92.0, 95.0)
var theme_accent: Color = Color(0.28, 0.88, 1.0)
var reveal_clouds: Array[MeshInstance3D] = []
var reveal_dissolve: float = 0.0
var reveal_active: bool = false
var decel_rings: Array[Node3D] = []

var _reveal_progress_t: float = 0.34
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
	hud_message.emit(str(cfg.get("display_name", "")), str(cfg.get("subtitle", "")), 4.2)

func _setup_core_nodes() -> void:
	env_ctrl = EnvironmentController.new()
	env_ctrl.name = "EnvironmentController"
	add_child(env_ctrl)

	safety = SafetySystem.new()
	safety.name = "SafetySystem"
	add_child(safety)

	flight = FlightController.new()
	flight.name = "FlightController"
	add_child(flight)
	flight.state_changed.connect(_on_flight_state_changed)
	flight.reveal_triggered.connect(_on_reveal_triggered)
	flight.capture_entered.connect(_on_capture_entered)
	flight.flight_completed.connect(_on_flight_completed)

	player_rig = PlayerRig.new()
	player_rig.name = "PlayerRig"
	add_child(player_rig)

	fx_director = FXDirector.new()
	fx_director.name = "FXDirector"
	add_child(fx_director)
	fx_director.bind_target(player_rig)

	observation_pod = ObservationPod.new()
	observation_pod.name = "ObservationPod"
	add_child(observation_pod)

# Overridden by each world subclass (Glass Cove, Verdant Valley, Lunar Tranquility)
func build_world_geometry() -> void:
	pass

func _setup_flight_session() -> void:
	active_path = routes.get(current_route_scale, routes.values()[0] if not routes.is_empty() else null)
	var gentle := bool(SettingsManager.get_setting("gentle_tour_speed", false))
	var profile := MotionProfile.create_for(str(world_config.get("flight_profile", "coastal_virtual_tour")), current_route_scale, gentle)
	flight.setup(active_path, deck_origin, profile, safety, str(world_config.get("capture_type", "protected_water_portal")), _reveal_progress_t)
	flight.sightseeing_auto = (GameManager.play_mode == GameManager.PlayMode.SIGHTSEEING)
	observation_pod.position = deck_origin
	observation_pod.set_gate_open(false)
	player_rig.global_position = flight.current_world_pos
	player_rig.set_look_angles(0.0, -0.16)
	reveal_active = false
	reveal_dissolve = 0.0
	_update_reveal_clouds(0.0)
	env_ctrl.set_underwater(false)
	AudioDirector.set_underwater(false)

func reset_to_observation_deck() -> void:
	_setup_flight_session()
	hud_message.emit("已返回观景舱", "自由观察风景 · 按 [F] 再次进入云端漫游", 3.0)

func apply_weather(weather_id: String) -> void:
	current_weather = weather_id
	env_ctrl.configure(str(world_config.get("theme", "ocean")), weather_id)
	var labels: Dictionary = world_config.get("weather_labels", {})
	hud_message.emit("气候切换", str(labels.get(weather_id, weather_id)), 2.4)

func apply_route_scale(route_id: String) -> void:
	if not routes.has(route_id):
		return
	current_route_scale = route_id
	_setup_flight_session()
	var names := {"near_view": "近景巡游", "cloud_pass": "云层穿行", "distant_tour": "远端漫游"}
	hud_message.emit("虚拟尺度已切换", str(names.get(route_id, route_id)), 2.5)

func _unhandled_input(event: InputEvent) -> void:
	if GameManager.is_paused:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player_rig.handle_mouse_motion(event.relative)
	elif event.is_action_pressed("interact_depart"):
		if flight.state == FlightController.State.IDLE_OBSERVE:
			if flight.request_depart():
				observation_pod.set_gate_open(true)
				AudioDirector.play_depart_whoosh()
				hud_message.emit("云端通道已开启", "自由环顾风景 · WASD 平滑调整方向", 3.0)
		elif flight.state == FlightController.State.COMPLETED:
			GameManager.travel_to_next_world()
	elif event.is_action_pressed("toggle_view"):
		player_rig.toggle_perspective()
		hud_message.emit("视角切换", "第三人称探索者" if player_rig.is_third_person else "第一人称沉浸视角", 1.8)
	elif event.is_action_pressed("toggle_hands"):
		player_rig.toggle_hands_visible()
	elif event.is_action_pressed("toggle_tour"):
		var next_tour := not flight.sightseeing_auto
		flight.sightseeing_auto = next_tour
		GameManager.set_play_mode(GameManager.PlayMode.SIGHTSEEING if next_tour else GameManager.PlayMode.EXPLORE)
		hud_message.emit("模式切换", "观光自动巡航模式（免操作纯看景）" if next_tour else "自由探索模式", 2.4)
	elif event.is_action_pressed("photo_mode"):
		if not GameManager.is_photo_mode:
			GameManager.set_photo_mode(true)
			hud_message.emit("创意摄影模式", "按 [Space / 左键] 拍照保存至图鉴 · 再按 [C] 退出", 2.8)
		else:
			GameManager.set_photo_mode(false)
	elif event.is_action_pressed("return_deck"):
		reset_to_observation_deck()
	elif GameManager.is_photo_mode and _shutter_cooldown <= 0.0:
		if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventKey and event.pressed and event.keycode == KEY_SPACE):
			_trigger_photo_shutter()

func _trigger_photo_shutter() -> void:
	_shutter_cooldown = 0.8
	var entry := await PhotoManager.capture_photo(
		str(world_config.get("id", "world")),
		str(world_config.get("display_name", "风景")),
		current_weather,
		current_route_scale,
		flight.get_state_label()
	)
	if not entry.is_empty():
		AudioDirector.play_reveal_chime()
		hud_message.emit("已收入风景图鉴", "%s · %s" % [entry["world_name"], entry["note"]], 2.4)

func _physics_process(delta: float) -> void:
	if _shutter_cooldown > 0.0:
		_shutter_cooldown = maxf(0.0, _shutter_cooldown - delta)

	var move_vec := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	flight.step_physics(delta, move_vec, player_rig.yaw)
	player_rig.update_visuals(delta, flight, move_vec)
	AudioDirector.update_flight_intensity(flight.normalized_intensity, delta)

	var is_capture := flight.state in [FlightController.State.DECELERATING, FlightController.State.SAFE_CAPTURE, FlightController.State.COMPLETED]
	fx_director.update_fx(flight.current_world_pos, flight.current_forward, flight.normalized_intensity, is_capture, theme_accent)

	env_ctrl.set_underwater(flight.underwater_mode)
	AudioDirector.set_underwater(flight.underwater_mode)

	if reveal_active and reveal_dissolve < 1.0:
		reveal_dissolve = minf(1.0, reveal_dissolve + delta * 0.22)
		_update_reveal_clouds(reveal_dissolve)

	# Gently rotate luminous protection rings
	for ring in decel_rings:
		if is_instance_valid(ring):
			ring.rotate_z(delta * 0.65)

	state_updated.emit(flight.state, flight.get_state_label(), flight.progress_t, flight.near_departure_gate)

func _on_flight_state_changed(_old_state: int, new_state: int) -> void:
	if new_state == FlightController.State.DECELERATING:
		hud_message.emit("保护气流已启动", "正在平滑减速进入奇幻安全承接区", 2.8)

func _on_reveal_triggered() -> void:
	reveal_active = true
	AudioDirector.play_reveal_chime()
	hud_message.emit("景观揭幕", str(world_config.get("reveal_caption", "绝美全景展开")), 3.8)
	on_world_reveal_hook()

func on_world_reveal_hook() -> void:
	pass

func _on_capture_entered(cap_type: String) -> void:
	AudioDirector.play_capture_effect(cap_type)
	hud_message.emit("奇幻安全承接", str(world_config.get("capture_caption", "已平稳承接")), 3.8)

func _on_flight_completed() -> void:
	hud_message.emit("漫游完成", "按 [C] 摄影留念 · [R] 返回观景舱 · [F] 前往下一世界", 6.0)

func _update_reveal_clouds(dissolve_val: float) -> void:
	for cm in reveal_clouds:
		if is_instance_valid(cm) and cm.material_override is ShaderMaterial:
			(cm.material_override as ShaderMaterial).set_shader_parameter("dissolve", dissolve_val)

# ---------------------------------------------------------------------------
# Shared Scene Building Helpers for Subclasses (Real Photogrammetry Placement)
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

func create_route_path(route_name: String, pts: Array[Vector3]) -> Path3D:
	var p := Path3D.new()
	p.name = "Route_" + route_name
	var curve := Curve3D.new()
	for i in range(pts.size()):
		var prev_p := pts[max(0, i - 1)]
		var next_p := pts[min(pts.size() - 1, i + 1)]
		var tang := (next_p - prev_p) * 0.28
		curve.add_point(pts[i], -tang, tang)
	p.curve = curve
	add_child(p)
	routes[route_name] = p
	return p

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
	torus.inner_radius = radius * 0.90
	torus.outer_radius = radius
	mi.mesh = torus
	mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var shader := load("res://assets/imported/shaders/portal_ring.gdshader")
	if shader:
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("primary_color", color_a)
		sm.set_shader_parameter("accent_color", color_b)
		sm.set_shader_parameter("intensity", 1.9)
		mi.material_override = sm
	holder.add_child(mi)
	decel_rings.append(holder)
	return holder

func spawn_cloud_puff(pos: Vector3, size_xy: Vector2, col: Color, shadow_col: Color, is_reveal_veil: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size_xy
	mi.mesh = quad
	mi.position = pos
	mi.rotation_degrees = Vector3(randf_range(-12.0, 12.0), randf_range(-35.0, 35.0), 0.0)
	var shader := load("res://assets/imported/shaders/cloud_layer.gdshader")
	if shader:
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("cloud_color", col)
		sm.set_shader_parameter("shadow_color", shadow_col)
		sm.set_shader_parameter("opacity", 0.78 if is_reveal_veil else 0.56)
		sm.set_shader_parameter("dissolve", 0.0)
		mi.material_override = sm
	add_child(mi)
	if is_reveal_veil:
		reveal_clouds.append(mi)
	return mi
