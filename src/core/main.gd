extends Node
## SKY DRIFT V4.0 Main application root:
## Keeps our living hand-painted 2D Glass Cove diorama alive right behind the transparent Main Menu,
## transitioning seamlessly into gameplay with ZERO loading cut!

var world_container: Node
var ui_layer: CanvasLayer
var main_menu: MainMenu
var hud: GameHUD
var pause_menu: PauseMenu
var settings_panel: SettingsPanel
var photo_album: PhotoAlbumPanel

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	world_container = Node.new()
	world_container.name = "WorldContainer"
	world_container.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world_container)

	ui_layer = CanvasLayer.new()
	ui_layer.name = "UILayer"
	ui_layer.layer = 10
	add_child(ui_layer)

	main_menu = MainMenu.new()
	main_menu.open_settings_requested.connect(_open_settings)
	main_menu.open_album_requested.connect(_open_album)
	main_menu.weather_preview_changed.connect(_on_menu_weather_preview)
	main_menu.world_preview_changed.connect(_on_menu_world_preview)
	ui_layer.add_child(main_menu)

	hud = GameHUD.new()
	hud.visible = false
	ui_layer.add_child(hud)

	pause_menu = PauseMenu.new()
	pause_menu.visible = false
	pause_menu.open_settings_requested.connect(_open_settings)
	ui_layer.add_child(pause_menu)

	settings_panel = SettingsPanel.new()
	settings_panel.visible = false
	settings_panel.closed.connect(func(): settings_panel.visible = false)
	ui_layer.add_child(settings_panel)

	photo_album = PhotoAlbumPanel.new()
	photo_album.visible = false
	photo_album.closed.connect(func(): photo_album.visible = false)
	ui_layer.add_child(photo_album)

	GameManager.register_main(self, world_container)
	GameManager.session_state_changed.connect(_on_session_state_changed)
	GameManager.world_loaded.connect(_on_world_loaded)
	GameManager.pause_toggled.connect(_on_pause_toggled)

	# Mount the living 2D Glass Cove diorama immediately behind the gallery Main Menu!
	GameManager.mount_title_diorama("glass_cove", "clear")

func _on_menu_weather_preview(weather_id: String) -> void:
	if GameManager.current_world_node and GameManager.current_world_node.has_method("apply_weather"):
		GameManager.current_world_node.apply_weather(weather_id, false)

func _on_menu_world_preview(world_id: String, weather_id: String) -> void:
	GameManager.mount_title_diorama(world_id, weather_id)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu"):
		if settings_panel.visible:
			settings_panel.visible = false
			return
		if photo_album.visible:
			photo_album.visible = false
			return
		if GameManager.app_state == GameManager.AppState.IN_WORLD:
			GameManager.set_paused(not GameManager.is_paused)

func _on_session_state_changed(state: int) -> void:
	main_menu.visible = (state == GameManager.AppState.MENU)
	hud.visible = (state == GameManager.AppState.IN_WORLD)
	pause_menu.visible = false
	if state == GameManager.AppState.MENU:
		settings_panel.visible = false
		photo_album.visible = false

func _on_world_loaded(world_id: String) -> void:
	var w := GameManager.current_world_node
	if w:
		if w.has_signal("hud_message") and not w.hud_message.is_connected(hud.show_message):
			w.hud_message.connect(hud.show_message)
		if w.has_signal("state_updated") and not w.state_updated.is_connected(hud.update_flight_state):
			w.state_updated.connect(hud.update_flight_state)
	var cfg := WorldRegistry.get_world(world_id)
	if not cfg.is_empty():
		hud.show_message(str(cfg.get("display_name", "")), "", 2.4)

func _on_pause_toggled(paused: bool) -> void:
	pause_menu.visible = paused
	if paused:
		pause_menu.refresh_world_options()
	else:
		settings_panel.visible = false

func _open_settings() -> void:
	settings_panel.visible = true

func _open_album() -> void:
	photo_album.refresh()
	photo_album.visible = true
