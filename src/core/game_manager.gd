extends Node
## Global session coordinator: World Atlas -> World Session -> Pause -> Return / Switch World.

signal session_state_changed(state: int)
signal world_loaded(world_id: String)
signal pause_toggled(is_paused: bool)
signal photo_mode_toggled(active: bool)
signal mode_changed(mode: int)

enum AppState { MENU, LOADING, IN_WORLD }
enum PlayMode { EXPLORE, SIGHTSEEING, DIRECTOR }

var app_state: int = AppState.MENU
var play_mode: int = PlayMode.EXPLORE
var is_paused: bool = false
var is_photo_mode: bool = false

var active_world_id: String = ""
var active_weather: String = "clear"
var active_route_scale: String = "cloud_pass"

var world_container: Node3D = null
var current_world_node: Node = null
var main_scene_ref: Node = null

func register_main(main_node: Node, container: Node3D) -> void:
	main_scene_ref = main_node
	world_container = container

func enter_world(world_id: String, weather: String = "", route_scale: String = "") -> bool:
	var cfg := WorldRegistry.get_world(world_id)
	if cfg.is_empty():
		push_error("GameManager: Unknown or invalid world id: " + world_id)
		return false

	set_paused(false)
	set_photo_mode(false)
	unload_current_world()

	app_state = AppState.LOADING
	session_state_changed.emit(app_state)

	active_world_id = world_id
	var weathers: Array = cfg.get("weather_presets", ["clear"])
	active_weather = weather if weather in weathers else str(weathers[0])
	var routes: Array = cfg.get("route_profiles", ["cloud_pass"])
	active_route_scale = route_scale if route_scale in routes else str(routes[min(1, routes.size() - 1)])

	var packed: PackedScene = load(str(cfg["scene"]))
	if packed == null:
		push_error("GameManager: Failed to load world scene: " + str(cfg["scene"]))
		return_to_menu()
		return false

	current_world_node = packed.instantiate()
	if world_container:
		world_container.add_child(current_world_node)
	else:
		get_tree().root.add_child(current_world_node)

	if current_world_node.has_method("configure_session"):
		current_world_node.configure_session(cfg, active_weather, active_route_scale)

	app_state = AppState.IN_WORLD
	play_mode = PlayMode.EXPLORE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	session_state_changed.emit(app_state)
	world_loaded.emit(world_id)
	return true

func unload_current_world() -> void:
	if current_world_node and is_instance_valid(current_world_node):
		current_world_node.queue_free()
		current_world_node = null
	AudioDirector.stop_world_audio()

func return_to_menu() -> void:
	set_paused(false)
	set_photo_mode(false)
	unload_current_world()
	app_state = AppState.MENU
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	session_state_changed.emit(app_state)

func return_to_observation_deck() -> void:
	if app_state != AppState.IN_WORLD or current_world_node == null:
		return
	set_paused(false)
	set_photo_mode(false)
	if current_world_node.has_method("reset_to_observation_deck"):
		current_world_node.reset_to_observation_deck()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func travel_to_next_world() -> void:
	var next_id := WorldRegistry.get_next_world_id(active_world_id)
	if next_id != "":
		enter_world(next_id)

func set_paused(paused: bool) -> void:
	if app_state != AppState.IN_WORLD:
		is_paused = false
		get_tree().paused = false
		return
	is_paused = paused
	get_tree().paused = is_paused
	if is_paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_photo_mode else Input.MOUSE_MODE_CAPTURED
	pause_toggled.emit(is_paused)

func set_photo_mode(active: bool) -> void:
	if app_state != AppState.IN_WORLD:
		return
	is_photo_mode = active
	if active:
		play_mode = PlayMode.DIRECTOR
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		play_mode = PlayMode.EXPLORE
		if not is_paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	photo_mode_toggled.emit(is_photo_mode)
	mode_changed.emit(play_mode)

func set_play_mode(mode: int) -> void:
	play_mode = mode
	mode_changed.emit(play_mode)

func change_weather(weather_id: String) -> void:
	active_weather = weather_id
	if current_world_node and current_world_node.has_method("apply_weather"):
		current_world_node.apply_weather(weather_id)

func change_route_scale(route_id: String) -> void:
	active_route_scale = route_id
	if current_world_node and current_world_node.has_method("apply_route_scale"):
		current_world_node.apply_route_scale(route_id)
