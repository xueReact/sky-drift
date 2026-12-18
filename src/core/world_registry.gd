extends Node
## Data-driven world registry validating manifests, safety_required, and scene existence.

const MANIFEST_DIR := "res://manifests"

var worlds: Array[Dictionary] = []
var worlds_by_id: Dictionary = {}

func _ready() -> void:
	reload_manifests()

func reload_manifests() -> void:
	worlds.clear()
	worlds_by_id.clear()
	var dir := DirAccess.open(MANIFEST_DIR)
	if dir == null:
		push_error("WorldRegistry: Cannot open manifests directory: " + MANIFEST_DIR)
		return
	var files: Array[String] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			files.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	files.sort()

	for f in files:
		var path := MANIFEST_DIR.path_join(f)
		var txt := FileAccess.get_file_as_string(path)
		var parsed = JSON.parse_string(txt)
		if typeof(parsed) != TYPE_DICTIONARY:
			push_error("WorldRegistry: Invalid JSON in " + path)
			continue
		var validation := validate_world_config(parsed)
		if not validation.ok:
			push_error("WorldRegistry: Rejected world manifest %s: %s" % [path, validation.error])
			continue
		worlds.append(parsed)
		worlds_by_id[parsed["id"]] = parsed

	worlds.sort_custom(func(a, b): return int(a.get("order", 99)) < int(b.get("order", 99)))

func validate_world_config(cfg: Dictionary) -> Dictionary:
	var required_keys := [
		"id", "display_name", "subtitle", "scene", "theme",
		"route_profiles", "weather_presets", "flight_profile",
		"reveal_event", "capture_type", "safety_required", "audio_profile"
	]
	for k in required_keys:
		if not cfg.has(k):
			return {"ok": false, "error": "Missing required key: " + k}
	if not bool(cfg["safety_required"]):
		return {"ok": false, "error": "safety_required MUST be true (non-negotiable safety rule)"}
	var scene_path: String = str(cfg["scene"])
	if not ResourceLoader.exists(scene_path) and not FileAccess.file_exists(scene_path):
		return {"ok": false, "error": "Scene file not found: " + scene_path}
	if not (cfg["route_profiles"] is Array) or cfg["route_profiles"].is_empty():
		return {"ok": false, "error": "route_profiles must be a non-empty array"}
	if not (cfg["weather_presets"] is Array) or cfg["weather_presets"].is_empty():
		return {"ok": false, "error": "weather_presets must be a non-empty array"}
	return {"ok": true, "error": ""}

func get_world(world_id: String) -> Dictionary:
	return worlds_by_id.get(world_id, {})

func get_next_world_id(current_id: String) -> String:
	if worlds.is_empty():
		return ""
	for i in range(worlds.size()):
		if worlds[i]["id"] == current_id:
			return worlds[(i + 1) % worlds.size()]["id"]
	return worlds[0]["id"]
