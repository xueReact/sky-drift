extends Node3D
## Standalone Hand Quality Lab (Spec 6.1 & 6.3)
## Compares Candidate A (XR Tools Gloved + Forearm Sleeve, CC0), Candidate B (W3C WebXR 25-joint Hand),
## and Candidate C (XR Tools Bare Nails Hand, CC0) across Daylight, Backlight, and Dark lighting presets.

@export var auto_capture_path: String = ""

var _env: WorldEnvironment
var _sun: DirectionalLight3D
var _fill: OmniLight3D
var _cam: Camera3D
var _stage_nodes: Array[Node3D] = []

func _ready() -> void:
	_setup_studio()
	_spawn_candidates()

func _setup_studio() -> void:
	_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.20, 0.45, 0.78)
	smat.sky_horizon_color = Color(0.75, 0.85, 0.94)
	sky.sky_material = smat
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	_env.environment = env
	add_child(_env)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
	_sun.light_energy = 2.2
	_sun.shadow_enabled = true
	add_child(_sun)

	_fill = OmniLight3D.new()
	_fill.position = Vector3(-1.2, 0.8, 1.5)
	_fill.light_energy = 0.8
	_fill.light_color = Color(0.78, 0.88, 1.0)
	add_child(_fill)

	_cam = Camera3D.new()
	_cam.position = Vector3(0.0, 0.25, 0.82)
	_cam.fov = 46.0
	_cam.near = 0.03
	_cam.current = true
	add_child(_cam)
	_cam.look_at(Vector3(0.0, 0.06, 0.0), Vector3.UP)

func _spawn_candidates() -> void:
	var specs := [
		["res://assets/imported/hands/explorer_hand_l.glb", Vector3(-0.34, 0.02, 0.0), Vector3(14, 24, -72), "Candidate A (Selected): XR Tools Gloved + Forearm (L)"],
		["res://assets/imported/hands/explorer_hand_r.glb", Vector3(-0.10, 0.02, 0.0), Vector3(14, -24, 72), "Candidate A (Selected): XR Tools Gloved + Forearm (R)"],
		["res://assets/imported/hands/webxr/left.glb", Vector3(0.18, 0.04, 0.0), Vector3(-15, 25, 0), "Candidate B: W3C WebXR Generic Hand (L)"],
		["res://assets/imported/hands/webxr/right.glb", Vector3(0.36, 0.04, 0.0), Vector3(-15, -25, 0), "Candidate B: W3C WebXR Generic Hand (R)"],
	]
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.68, 0.74, 0.80)
	gmat.roughness = 0.62
	gmat.metallic = 0.12
	if ResourceLoader.exists("res://assets/imported/hands/xr_tools/textures/glove_caucasian_dark_camo.png"):
		gmat.albedo_texture = load("res://assets/imported/hands/xr_tools/textures/glove_caucasian_dark_camo.png")
	if ResourceLoader.exists("res://assets/imported/hands/xr_tools/textures/glove_normal.png"):
		gmat.normal_enabled = true
		gmat.normal_texture = load("res://assets/imported/hands/xr_tools/textures/glove_normal.png")

	for item in specs:
		var path: String = item[0]
		if not ResourceLoader.exists(path):
			continue
		var packed: PackedScene = load(path)
		if packed == null:
			continue
		var holder := Node3D.new()
		holder.position = item[1]
		holder.rotation_degrees = item[2]
		add_child(holder)
		var inst := packed.instantiate()
		holder.add_child(inst)
		if "explorer_hand" in path:
			_apply_glove_mat(inst, gmat)
		_stage_nodes.append(holder)

func _apply_glove_mat(node: Node, mat: Material) -> void:
	if node is MeshInstance3D and "glove" in node.name.to_lower():
		node.material_override = mat
	for c in node.get_children():
		_apply_glove_mat(c, mat)

func set_lighting_mode(mode: String) -> void:
	match mode:
		"daylight":
			_sun.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
			_sun.light_energy = 2.2
			_sun.light_color = Color(1.0, 0.97, 0.92)
			_env.environment.ambient_light_energy = 0.8
		"backlight":
			_sun.rotation_degrees = Vector3(-16.0, 175.0, 0.0)
			_sun.light_energy = 3.2
			_sun.light_color = Color(1.0, 0.78, 0.55)
			_env.environment.ambient_light_energy = 0.45
		"dark":
			_sun.rotation_degrees = Vector3(-55.0, -40.0, 0.0)
			_sun.light_energy = 0.65
			_sun.light_color = Color(0.55, 0.72, 1.0)
			_env.environment.ambient_light_energy = 0.25
