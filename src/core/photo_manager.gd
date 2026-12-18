extends Node
## Manages landscape photography, album persistence, and scenic landmark discovery.

signal photo_saved(entry: Dictionary)

const PHOTO_DIR := "user://photos"
const INDEX_PATH := "user://photos/album_index.json"

var entries: Array[Dictionary] = []

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(PHOTO_DIR)
	_load_index()

func _load_index() -> void:
	entries.clear()
	if not FileAccess.file_exists(INDEX_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(INDEX_PATH))
	if parsed is Array:
		for item in parsed:
			if item is Dictionary and FileAccess.file_exists(str(item.get("path", ""))):
				entries.append(item)

func _save_index() -> void:
	var f := FileAccess.open(INDEX_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(entries, "\t"))

func capture_photo(world_id: String, world_name: String, weather: String, route_scale: String, note: String = "") -> Dictionary:
	DirAccess.make_dir_recursive_absolute(PHOTO_DIR)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return {}
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var filename := "%s_%s_%s.png" % [world_id, weather, stamp]
	var full_path := PHOTO_DIR.path_join(filename)
	var err := img.save_png(full_path)
	if err != OK:
		push_warning("PhotoManager: Failed to save PNG: " + str(err))
		return {}
	var entry := {
		"id": filename,
		"path": full_path,
		"world_id": world_id,
		"world_name": world_name,
		"weather": weather,
		"route_scale": route_scale,
		"timestamp": Time.get_datetime_string_from_system(),
		"note": note,
	}
	entries.push_front(entry)
	_save_index()
	photo_saved.emit(entry)
	return entry

func get_photos() -> Array[Dictionary]:
	return entries

func delete_photo(photo_id: String) -> void:
	for i in range(entries.size()):
		if entries[i].get("id") == photo_id:
			var p := str(entries[i].get("path", ""))
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)
			entries.remove_at(i)
			_save_index()
			return
