class_name WorldFlagshipCove
extends Node3D
## SKY DRIFT V3.0 Flagship Demonstration Map: 琉璃海湾 (Glass Cove — Smuggler's Cove)
## Systemically refactored architecture built on 5 independent production subsystems:
##   1. MotionSystem (cliff walk, leap, adjustable freefall, paraglider, safe water entry, 3D underwater swim)
##   2. CameraSystem (native refresh-rate damped cinema camera, head-bob, aero-buffet, adaptive 3P framing)
##   3. CharacterAnimationSystem (detailed denim-sleeved 5-finger hands + 3P AnimationTree state machine + 13-cell glider)
##   4. WaterSystem (Gerstner refracted PBR ocean, Snell's Window, underwater god-rays, kelp forest, fish schools, splashes)
##   5. EnvironmentSystem & SpatialAudioSystem (Poly Haven HDRIs, SSIL/SSAO/SSR, 3D spatial surf/seagulls/canopy/underwater audio)
## ZERO floating rings / ZERO torus hoops / ZERO primitive sci-fi pods.

signal hud_message(title: String, subtitle: String, duration: float)
signal state_updated(state: int, label: String, progress: float, speed_mult: float, paraglider_open: bool, intensity: float)

const COVE_ROOT := "res://assets/imported/cove/"
const MODEL_ROOT := "res://assets/imported/cove/models/"

var world_config: Dictionary = {}
var current_weather: String = "clear"
var current_route_scale: String = "cloud_pass"

# The 5 Independent Production Subsystems + Safety & Wind FX
var motion: MotionSystem
var cam_sys: CameraSystem
var anim_sys: CharacterAnimationSystem
var water_sys: WaterSystem
var env_sys: EnvironmentSystem
var audio_sys: SpatialAudioSystem
var safety: SafetySystem
var fx_director: FXDirector

# World Hero References for Live Swell Animation & Lantern Warmth
var _galleon_node: Node3D
var _pinnace_node: Node3D
var _lantern_lights: Array[OmniLight3D] = []
var _shutter_cooldown: float = 0.0
var _world_time: float = 0.0

# Cliff Fortress Overlook world anchor (matches cove_flagship_terrain.glb summit pad!)
var cliff_origin: Vector3 = Vector3(0.0, 104.0, 94.0)

func configure_session(cfg: Dictionary, weather: String, route_scale: String) -> void:
	world_config = cfg
	current_weather = weather
	current_route_scale = route_scale

	_setup_subsystems()
	_build_flagship_cove_world()
	_apply_weather_and_lighting(current_weather)
	reset_to_observation_deck()
	audio_sys.setup_cove_soundscape(anim_sys.glider_pivot)
	hud_message.emit(str(cfg.get("display_name", "琉璃海湾")), "", 2.4)

func _exit_tree() -> void:
	if audio_sys:
		audio_sys.stop_all()

func _setup_subsystems() -> void:
	safety = SafetySystem.new()
	safety.name = "SafetySystem"
	safety.world_bounds_radius = 950.0
	safety.min_safe_y = -24.0
	add_child(safety)

	env_sys = EnvironmentSystem.new()
	env_sys.name = "EnvironmentSystem"
	add_child(env_sys)

	water_sys = WaterSystem.new()
	water_sys.name = "WaterSystem"
	add_child(water_sys)

	motion = MotionSystem.new()
	motion.name = "MotionSystem"
	add_child(motion)
	motion.paraglider_toggled.connect(func(deployed: bool):
		audio_sys.play_paraglider_deploy(deployed)
		hud_message.emit("滑翔伞展开" if deployed else "收伞 · 自由速降", "", 1.5)
	)
	motion.speed_scale_changed.connect(func(sm: float):
		hud_message.emit("速降倍率 %.1f×" % sm, "", 1.2)
	)
	motion.water_crossed.connect(func(entered: bool, _spd: float, pos: Vector3):
		water_sys.trigger_surface_splash(pos, entered)
		audio_sys.play_water_crossing(entered)
		if entered:
			hud_message.emit("水下潜游  ·  Space 上浮 · Ctrl 下潜", "", 2.4)
	)
	motion.reveal_triggered.connect(func():
		audio_sys.play_subtle_chime()
	)

	cam_sys = CameraSystem.new()
	cam_sys.name = "CameraSystem"
	add_child(cam_sys)

	anim_sys = CharacterAnimationSystem.new()
	anim_sys.name = "CharacterAnimationSystem"
	add_child(anim_sys)
	anim_sys.initialize(cam_sys.fp_camera)

	cam_sys.perspective_changed.connect(func(tp: bool):
		anim_sys.set_third_person(tp)
	)

	fx_director = FXDirector.new()
	fx_director.name = "FXDirector"
	add_child(fx_director)

	audio_sys = SpatialAudioSystem.new()
	audio_sys.name = "SpatialAudioSystem"
	add_child(audio_sys)

func _build_flagship_cove_world() -> void:
	# 1. High-resolution 180x180 sculpted coastal island, 104m launch sea-cliff & lagoon reef basin
	_spawn_asset(COVE_ROOT + "cove_flagship_terrain.glb", Vector3.ZERO)

	# 2. Grounded Stone Bastion & Cantilevered Weathered Timber Cliff Jump-Balcony at summit (Y = 104m)
	# Completely replaces the primitive sci-fi ObservationPod — ZERO floating rings!
	_spawn_asset(COVE_ROOT + "cliff_fortress_overlook.glb", cliff_origin)

	# Dress the cliff fortress summit with real Poly Haven CC0 Smuggler's Cove architecture & props!
	_spawn_asset(MODEL_ROOT + "wooden_barrels_01/wooden_barrels_01_1k.gltf", cliff_origin + Vector3(-4.4, 0.0, 2.2), Vector3(0, 28, 0), Vector3.ONE * 1.35)
	_spawn_asset(MODEL_ROOT + "wooden_crate_01/wooden_crate_01_1k.gltf", cliff_origin + Vector3(4.3, 0.0, 2.8), Vector3(0, -18, 0), Vector3.ONE * 1.45)
	_spawn_asset(MODEL_ROOT + "treasure_chest/treasure_chest_1k.gltf", cliff_origin + Vector3(4.2, 0.0, 0.6), Vector3(0, -64, 0), Vector3.ONE * 1.35)

	# Warm iron-and-wood lanterns crowning the cliff-edge stone pillars!
	for side in [-1.0, 1.0]:
		var lp := cliff_origin + Vector3(side * 2.55, 3.12, -2.85)
		_spawn_asset(MODEL_ROOT + "wooden_lantern_01/wooden_lantern_01_1k.gltf", lp, Vector3(0, side * 15.0, 0), Vector3.ONE * 1.35)
		var lgt := OmniLight3D.new()
		lgt.position = lp + Vector3(0.0, 0.45, 0.0)
		lgt.light_color = Color(1.0, 0.78, 0.46)
		lgt.light_energy = 1.8
		lgt.omni_range = 16.0
		add_child(lgt)
		_lantern_lights.append(lgt)

	# Lush coastal tropical foliage tucked neatly in stone parapet corners (zero leaves clipping floor!)
	_spawn_asset(MODEL_ROOT + "anthurium_botany_01/anthurium_botany_01_1k.gltf", cliff_origin + Vector3(-5.15, 0.02, 4.75), Vector3(0, 35, 0), Vector3.ONE * 1.9)
	_spawn_asset(MODEL_ROOT + "calathea_orbifolia_01/calathea_orbifolia_01_1k.gltf", cliff_origin + Vector3(5.15, 0.02, 4.75), Vector3(0, -42, 0), Vector3.ONE * 2.1)
	_spawn_asset(MODEL_ROOT + "fern_02/fern_02_1k.gltf", cliff_origin + Vector3(-7.4, -0.6, -2.5), Vector3(0, 18, 0), Vector3.ONE * 3.5)
	_spawn_asset(MODEL_ROOT + "fern_02/fern_02_1k.gltf", cliff_origin + Vector3(7.4, -0.6, -2.2), Vector3(0, -24, 0), Vector3.ONE * 3.5)

	# 3. Dramatic Vertical Sea-Cliff Photogrammetry Buttresses FLANKING the launch canyon (wide clear center dive!)
	# Grounded deeply into seabed (Y = -8m) so cliff bases NEVER float or overhang awkwardly above water!
	var launch_cliff_faces := [
		["coastal_cliff_01/coastal_cliff_01_1k.gltf", Vector3(-84.0, -4.0, 82.0), Vector3(0, -18, 0), Vector3(2.4, 3.6, 2.4)],
		["coastal_cliff_04/coastal_cliff_04_1k.gltf", Vector3(86.0, -4.0, 80.0), Vector3(0, 196, 0), Vector3(2.5, 3.8, 2.4)],
		["coast_land_rocks_03/coast_land_rocks_03_1k.gltf", Vector3(-78.0, -5.0, 30.0), Vector3(0, 22, 0), Vector3(2.0, 2.2, 2.0)],
		["coast_land_rocks_04/coast_land_rocks_04_1k.gltf", Vector3(80.0, -5.0, 28.0), Vector3(0, -34, 0), Vector3(2.0, 2.2, 2.0)],
	]
	for item in launch_cliff_faces:
		_spawn_asset(MODEL_ROOT + item[0], item[1], item[2], item[3])

	# 4. Midground Horseshoe Bay Headlands, Ancient Coastal Citadel & Pier (all cliffs deeply grounded at Y = -6m!)
	_spawn_asset(MODEL_ROOT + "modular_fort_01/modular_fort_01_1k.gltf", Vector3(-104.0, 14.0, -96.0), Vector3(0.0, 34.0, 0.0), Vector3.ONE * 1.35)
	_spawn_asset(MODEL_ROOT + "modular_wooden_pier/modular_wooden_pier_1k.gltf", Vector3(-76.0, 0.9, -86.0), Vector3(0.0, 26.0, 0.0), Vector3.ONE * 2.5)
	_spawn_asset(MODEL_ROOT + "wooden_lantern_01/wooden_lantern_01_1k.gltf", Vector3(-68.0, 3.1, -82.0), Vector3.ZERO, Vector3.ONE * 2.2)
	var pier_lgt := OmniLight3D.new()
	pier_lgt.position = Vector3(-68.0, 3.8, -82.0)
	pier_lgt.light_color = Color(1.0, 0.78, 0.44)
	pier_lgt.light_energy = 2.4
	pier_lgt.omni_range = 24.0
	add_child(pier_lgt)
	_lantern_lights.append(pier_lgt)

	var bay_cliffs := [
		["coastal_cliff_01/coastal_cliff_01_1k.gltf", Vector3(-156.0, -6.0, -30.0), Vector3(0, 28, 0), Vector3(3.2, 3.8, 3.2)],
		["coastal_cliff_02/coastal_cliff_02_1k.gltf", Vector3(-162.0, -6.0, -138.0), Vector3(0, -18, 0), Vector3(3.6, 4.2, 3.4)],
		["coastal_cliff_04/coastal_cliff_04_1k.gltf", Vector3(156.0, -6.0, -44.0), Vector3(0, 146, 0), Vector3(3.2, 3.8, 3.2)],
		["coastal_cliff_01/coastal_cliff_01_1k.gltf", Vector3(164.0, -6.0, -142.0), Vector3(0, 198, 0), Vector3(3.6, 4.2, 3.4)],
		["coastal_cliff_02/coastal_cliff_02_1k.gltf", Vector3(16.0, -8.0, -242.0), Vector3(0, 88, 0), Vector3(4.2, 4.4, 4.0)],
		["coastal_cliff_04/coastal_cliff_04_1k.gltf", Vector3(-76.0, -8.0, -234.0), Vector3(0, 48, 0), Vector3(3.8, 4.0, 3.8)],
		# Distant outer archipelago sea stacks for atmospheric depth parallax!
		["coast_land_rocks_04/coast_land_rocks_04_1k.gltf", Vector3(-235.0, -8.0, -320.0), Vector3(0, 112, 0), Vector3(5.2, 6.2, 5.2)],
		["coastal_cliff_02/coastal_cliff_02_1k.gltf", Vector3(230.0, -8.0, -340.0), Vector3(0, -64, 0), Vector3(5.6, 6.4, 5.4)],
	]
	for item in bay_cliffs:
		_spawn_asset(MODEL_ROOT + item[0], item[1], item[2], item[3])

	# 5. Shoreline Rocks along perimeter headlands + Seabed-Grounded Underwater Reef Boulders!
	# (All underwater reefs sit firmly ON the -15m seabed — NEVER floating hollow overhead!)
	var reef_and_shore_rocks := [
		["coast_line_01/coast_line_01_1k.gltf", Vector3(-106.0, -1.5, -158.0), Vector3(0, 22, 0), Vector3.ONE * 3.0],
		["coast_line_02/coast_line_02_1k.gltf", Vector3(108.0, -1.5, -148.0), Vector3(0, -68, 0), Vector3.ONE * 3.0],
		["coast_land_rocks_02/coast_land_rocks_02_1k.gltf", Vector3(-94.0, -0.5, -24.0), Vector3(0, 40, 0), Vector3.ONE * 2.4],
		["coast_rocks_01/coast_rocks_01_1k.gltf", Vector3(96.0, -0.5, -26.0), Vector3(0, -25, 0), Vector3.ONE * 2.4],
		# Grounded seabed reef formations at Y = -14.8m surrounding the sunlit lagoon swim zone!
		["coast_rocks_03/coast_rocks_03_1k.gltf", Vector3(-24.0, -14.8, -68.0), Vector3(0, 15, 0), Vector3(1.6, 1.3, 1.6)],
		["coast_rocks_01/coast_rocks_01_1k.gltf", Vector3(26.0, -14.8, -82.0), Vector3(0, 110, 0), Vector3(1.6, 1.4, 1.6)],
		["coast_rocks_03/coast_rocks_03_1k.gltf", Vector3(-10.0, -15.2, -98.0), Vector3(0, 52, 0), Vector3(1.5, 1.3, 1.5)],
		["coast_rocks_01/coast_rocks_01_1k.gltf", Vector3(16.0, -15.0, -52.0), Vector3(0, -44, 0), Vector3(1.5, 1.2, 1.5)],
	]
	for item in reef_and_shore_rocks:
		_spawn_asset(MODEL_ROOT + item[0], item[1], item[2], item[3])

	# 6. Two Real Poly Haven Tall Sailing Ships anchored cleanly in DEEP OPEN TURQUOISE WATER!
	_galleon_node = _spawn_asset(MODEL_ROOT + "dutch_ship_large_01/dutch_ship_large_01_1k.gltf", Vector3(44.0, 0.15, -104.0), Vector3(0.0, -52.0, 0.0), Vector3.ONE * 1.05)
	_pinnace_node = _spawn_asset(MODEL_ROOT + "ship_pinnace/ship_pinnace_1k.gltf", Vector3(-38.0, 0.25, -56.0), Vector3(0.0, 36.0, 0.0), Vector3.ONE * 1.95)

	# 7. Coastal Vegetation crowning cliff terraces
	var veg_spots := [
		Vector3(-74.0, 16.0, -86.0), Vector3(-82.0, 15.0, -112.0), Vector3(84.0, 16.0, -68.0),
		Vector3(90.0, 15.0, -102.0), Vector3(-56.0, 13.0, -162.0), Vector3(32.0, 14.0, -172.0),
	]
	for i in range(veg_spots.size()):
		var p: Vector3 = veg_spots[i]
		_spawn_asset(MODEL_ROOT + "fern_02/fern_02_1k.gltf", p, Vector3(0, i * 55, 0), Vector3.ONE * 5.2)
		_spawn_asset(MODEL_ROOT + "shrub_sorrel_01/shrub_sorrel_01_1k.gltf", p + Vector3(5.0, -0.5, 4.0), Vector3(0, i * 80, 0), Vector3.ONE * 5.8)
		_spawn_asset(MODEL_ROOT + "grass_bermuda_01/grass_bermuda_01_1k.gltf", p + Vector3(-4.0, -0.4, -3.0), Vector3(0, i * 42, 0), Vector3.ONE * 6.5)

	# 8. Natural INVISIBLE sea-cliff ridge-lift zones for realistic paragliding (ZERO visible rings!)
	motion.ridge_lift_zones = [
		{"pos": Vector3(-58.0, 12.0, -76.0), "radius": 28.0, "height": 115.0, "lift": 15.0},
		{"pos": Vector3(62.0, 12.0, -72.0), "radius": 28.0, "height": 115.0, "lift": 15.0},
	]

func _spawn_asset(res_path: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Node3D:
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
	add_child(inst)
	return inst

func reset_to_observation_deck() -> void:
	motion.setup(cliff_origin, safety)
	motion.sightseeing_auto = (GameManager.play_mode == GameManager.PlayMode.SIGHTSEEING)
	cam_sys.global_position = motion.world_pos
	cam_sys.set_look_angles(0.0, -0.22)
	anim_sys.global_position = motion.world_pos
	fx_director.clear_trails()
	env_sys.set_underwater(false)

func apply_weather(weather_id: String) -> void:
	current_weather = weather_id
	_apply_weather_and_lighting(weather_id)
	var labels: Dictionary = world_config.get("weather_labels", {})
	hud_message.emit(str(labels.get(weather_id, weather_id)), "", 1.8)

func apply_route_scale(route_id: String) -> void:
	current_route_scale = route_id
	reset_to_observation_deck()

func _apply_weather_and_lighting(weather_id: String) -> void:
	env_sys.configure_cove_weather(weather_id)
	water_sys.apply_weather_palette(weather_id, env_sys.current_sun_dir, env_sys.current_sky_horizon)
	var lantern_boost := 3.6 if weather_id == "night" else (2.4 if weather_id == "sunset" else 1.2)
	for lgt in _lantern_lights:
		if is_instance_valid(lgt):
			lgt.light_energy = lantern_boost

func _unhandled_input(event: InputEvent) -> void:
	if GameManager.is_paused:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_sys.handle_mouse_motion(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if GameManager.is_photo_mode and event.button_index == MOUSE_BUTTON_LEFT and _shutter_cooldown <= 0.0:
			_trigger_photo_shutter()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			motion.adjust_speed_multiplier(0.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			motion.adjust_speed_multiplier(-0.1)
	elif event.is_action_pressed("interact_depart"):
		if motion.state == MotionSystem.State.CLIFF_WALK:
			motion.request_leap(cam_sys.yaw)
	elif event.is_action_pressed("toggle_paraglider"):
		if GameManager.is_photo_mode and _shutter_cooldown <= 0.0:
			_trigger_photo_shutter()
			return
		if motion.state == MotionSystem.State.CLIFF_WALK:
			motion.request_leap(cam_sys.yaw)
		elif motion.state in [MotionSystem.State.FREEFALL, MotionSystem.State.PARAGLIDER, MotionSystem.State.EDGE_LEAP, MotionSystem.State.WATER_ENTRY_CUSHION]:
			motion.toggle_paraglider()
	elif event.is_action_pressed("cycle_weather"):
		var weathers: Array = world_config.get("weather_presets", ["clear", "sunset", "night"])
		var idx := weathers.find(current_weather)
		var next_w := str(weathers[(idx + 1) % weathers.size()])
		GameManager.change_weather(next_w)
	elif event.is_action_pressed("toggle_view"):
		cam_sys.toggle_perspective()
	elif event.is_action_pressed("toggle_hands"):
		anim_sys.toggle_hands_visible()
	elif event.is_action_pressed("toggle_tour"):
		motion.sightseeing_auto = not motion.sightseeing_auto
		GameManager.set_play_mode(GameManager.PlayMode.SIGHTSEEING if motion.sightseeing_auto else GameManager.PlayMode.EXPLORE)
	elif event.is_action_pressed("photo_mode"):
		GameManager.set_photo_mode(not GameManager.is_photo_mode)
	elif event.is_action_pressed("return_deck"):
		reset_to_observation_deck()

func _trigger_photo_shutter() -> void:
	_shutter_cooldown = 0.7
	var entry := await PhotoManager.capture_photo(
		str(world_config.get("id", "glass_cove")),
		str(world_config.get("display_name", "琉璃海湾")),
		current_weather,
		current_route_scale,
		motion.get_state_label()
	)
	if not entry.is_empty():
		audio_sys.play_subtle_chime()
		hud_message.emit("已收入图鉴", "", 1.8)

func _process(delta: float) -> void:
	_world_time += delta
	if _shutter_cooldown > 0.0:
		_shutter_cooldown = maxf(0.0, _shutter_cooldown - delta)

	var move_vec := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	var dive_held := Input.is_action_pressed("dive_boost")
	var brake_held := Input.is_action_pressed("air_brake")
	var rise_held := Input.is_action_pressed("toggle_paraglider") # Space rises smoothly underwater!

	# 1. Step MotionSystem -> CameraSystem -> CharacterAnimationSystem
	motion.step(delta, move_vec, cam_sys.yaw, cam_sys.pitch, dive_held, brake_held, rise_held)
	cam_sys.update_camera(delta, motion)
	anim_sys.update_animations(delta, motion, cam_sys, move_vec)

	# 2. Update WaterSystem, EnvironmentSystem, SpatialAudioSystem & Wind FX
	water_sys.update_water(delta, motion.world_pos, motion.is_underwater)
	env_sys.set_underwater(motion.is_underwater)
	audio_sys.update_audio(delta, motion)

	var tips := anim_sys.get_wingtip_positions(motion, cam_sys)
	var in_air := motion.state in [MotionSystem.State.FREEFALL, MotionSystem.State.PARAGLIDER]
	var show_trails := in_air and (motion.paraglider_open or motion.normalized_air_intensity > 0.52)
	fx_director.update_fx(
		motion.world_pos,
		motion.velocity if in_air else Vector3.ZERO,
		motion.normalized_air_intensity if in_air else 0.0,
		false, # No glowing capture orbs — real splashes & bubbles handled by WaterSystem!
		Color(0.55, 0.90, 0.98),
		tips[0],
		tips[1],
		show_trails
	)

	# 3. Synchronize tall ships bobbing & rolling smoothly with Gerstner ocean swells!
	if _galleon_node and is_instance_valid(_galleon_node):
		var h1 := water_sys.sample_wave_height(Vector2(_galleon_node.position.x, _galleon_node.position.z))
		_galleon_node.position.y = 0.15 + h1 * 0.72
		_galleon_node.rotation_degrees.z = sin(_world_time * 0.72) * 1.4
		_galleon_node.rotation_degrees.x = cos(_world_time * 0.58) * 0.9
	if _pinnace_node and is_instance_valid(_pinnace_node):
		var h2 := water_sys.sample_wave_height(Vector2(_pinnace_node.position.x, _pinnace_node.position.z))
		_pinnace_node.position.y = 0.25 + h2 * 0.88
		_pinnace_node.rotation_degrees.z = sin(_world_time * 0.95 + 1.1) * 2.1
		_pinnace_node.rotation_degrees.x = cos(_world_time * 0.82) * 1.2

	# 4. Subtle warm flame flicker on coastal fortress & pier lanterns
	for i in range(_lantern_lights.size()):
		var lgt := _lantern_lights[i]
		if is_instance_valid(lgt):
			var base_e := 3.6 if current_weather == "night" else (2.4 if current_weather == "sunset" else 1.2)
			lgt.light_energy = base_e + sin(_world_time * 7.5 + float(i) * 2.1) * 0.18

	state_updated.emit(
		motion.state,
		motion.get_state_label(),
		motion.descent_progress,
		motion.speed_multiplier,
		motion.paraglider_open,
		motion.normalized_air_intensity
	)
