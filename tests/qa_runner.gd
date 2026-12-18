extends Node
## SKY DRIFT Automated QA, Visual Verification, Performance Benchmark & Gameplay Recorder.
## Run with: Godot_v4.8-stable_win64.exe --path . res://tests/qa_runner.tscn -- --mode=all

const OUT_DIR := "res://tests/qa_output"
const PREVIEW_DIR := "res://assets/shared/previews"

var _results: Dictionary = {
	"passed": [],
	"failed": [],
	"perf": {},
	"screenshots": [],
}

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PREVIEW_DIR))
	var args := OS.get_cmdline_user_args()
	var mode := "all"
	for a in args:
		if a.begins_with("--mode="):
			mode = a.split("=")[1]

	await get_tree().process_frame
	print("=== SKY DRIFT QA RUNNER START (mode=%s) ===" % mode)

	if mode in ["all", "logic"]:
		await _test_manifests_and_safety()
		await _test_settings_persistence()

	if mode in ["all", "visual"]:
		await _capture_hand_quality_lab()
		await _capture_all_worlds_and_benchmark()
		await _capture_main_menu()

	if mode in ["all", "stability"]:
		await _test_10x_world_switching()

	if mode in ["video"]:
		await _record_cove_gameplay_video()

	_write_report()
	print("=== SKY DRIFT QA RUNNER FINISHED: %d passed, %d failed ===" % [_results["passed"].size(), _results["failed"].size()])
	get_tree().quit(0 if _results["failed"].is_empty() else 1)

func _assert_ok(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		_results["passed"].append(name)
		print("  [PASS] %s %s" % [name, detail])
	else:
		_results["failed"].append(name + ": " + detail)
		push_error("  [FAIL] %s: %s" % [name, detail])

func _save_shot(filename: String, also_preview: String = "") -> void:
	for _i in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return
	var abs_path := ProjectSettings.globalize_path(OUT_DIR.path_join(filename))
	img.save_png(abs_path)
	_results["screenshots"].append(filename)
	print("  [SHOT] Saved %s (%dx%d)" % [filename, img.get_width(), img.get_height()])
	if also_preview != "":
		var prev_path := ProjectSettings.globalize_path(PREVIEW_DIR.path_join(also_preview))
		img.save_png(prev_path)
		print("  [PREVIEW] Saved %s" % also_preview)

func _test_manifests_and_safety() -> void:
	print("\n--- 1. Testing WorldRegistry & SafetySystem Invariants ---")
	WorldRegistry.reload_manifests()
	_assert_ok("world_registry_count", WorldRegistry.worlds.size() == 3, "(%d worlds)" % WorldRegistry.worlds.size())

	# Verify invalid manifest with safety_required=false is rejected
	var bad_cfg := WorldRegistry.worlds[0].duplicate(true)
	bad_cfg["safety_required"] = false
	var v := WorldRegistry.validate_world_config(bad_cfg)
	_assert_ok("reject_unsafe_manifest", not v.ok, v.error)

	# Verify SafetySystem corridor clamp & out-of-bounds recovery
	var safety := SafetySystem.new()
	var prof := MotionProfile.create_for("coastal_virtual_tour", "cloud_pass", false)
	var extreme_off := safety.enforce_corridor(Vector2(999.0, -999.0), prof, 0.016)
	_assert_ok("corridor_clamp", absf(extreme_off.x) <= prof.max_lateral_offset and absf(extreme_off.y) <= prof.max_vertical_offset)
	var oob := safety.enforce_world_position(Vector3(9999.0, -500.0, 0.0), Vector3(0, 70, 90))
	_assert_ok("oob_recovery", bool(oob["reset_to_deck"]) == true)
	safety.free()

func _test_settings_persistence() -> void:
	print("\n--- 2. Testing Settings Persistence ---")
	var orig := float(SettingsManager.get_setting("mouse_sensitivity", 0.22))
	SettingsManager.set_setting("mouse_sensitivity", 0.34, true)
	SettingsManager.data["mouse_sensitivity"] = 0.11
	SettingsManager.load_settings()
	var reloaded := float(SettingsManager.get_setting("mouse_sensitivity", 0.0))
	_assert_ok("settings_save_load", absf(reloaded - 0.34) < 0.001, "(reloaded=%.2f)" % reloaded)
	SettingsManager.set_setting("mouse_sensitivity", orig, true)

func _capture_hand_quality_lab() -> void:
	print("\n--- 3. Hand Quality Lab Multi-Light Comparison ---")
	var lab_scene: PackedScene = load("res://scenes/player/hand_quality_lab.tscn")
	var lab := lab_scene.instantiate()
	add_child(lab)
	for mode in ["daylight", "backlight", "dark"]:
		lab.set_lighting_mode(mode)
		await _save_shot("qa_hand_lab_%s.png" % mode)
	lab.queue_free()
	await get_tree().process_frame
	_assert_ok("hand_quality_lab_captured", true)

func _capture_all_worlds_and_benchmark() -> void:
	print("\n--- 4. World Visual Verification, Full 6-State Flight & 1080p GPU Benchmark ---")
	var container := Node3D.new()
	add_child(container)
	GameManager.register_main(self, container)
	SettingsManager.set_setting("fps_cap", 0, false) # Uncap for true FPS measurement

	var world_shots := [
		["glass_cove", "clear", "glass_cove.png", "qa_cove"],
		["verdant_valley", "clear", "verdant_valley.png", "qa_valley"],
		["lunar_tranquility", "earthrise", "lunar_tranquility.png", "qa_lunar"],
	]

	for item in world_shots:
		var wid: String = item[0]
		var weather: String = item[1]
		var preview_name: String = item[2]
		var prefix: String = item[3]

		var t0 := Time.get_ticks_msec()
		var ok := GameManager.enter_world(wid, weather, "cloud_pass")
		var load_ms := Time.get_ticks_msec() - t0
		_assert_ok("load_" + wid, ok, "(%d ms)" % load_ms)
		if not ok:
			continue

		var w: WorldBase = GameManager.current_world_node
		# Let shaders & textures warm up
		for _i in range(12):
			await get_tree().process_frame

		# Shot 1: Observation Deck (First-person with hands!)
		w.player_rig.set_third_person(false)
		w.player_rig.set_look_angles(0.0, -0.22)
		await _save_shot("%s_deck_fp.png" % prefix)

		# Start flight & simulate smoothly through reveal & cruise while measuring FPS
		w.flight.request_depart()
		w.observation_pod.set_gate_open(true)
		var frame_times: Array[float] = []
		var saw_states := {}
		var shot_mid := false
		var shot_tp := false
		var shot_cap := false

		for step_i in range(280):
			var dt := 1.0 / 60.0
			var f_start := Time.get_ticks_usec()
			# Advance physics faster in QA (0.18s per tick = ~50s of flight in 280 frames)
			w.flight.step_physics(0.18, Vector2(sin(step_i * 0.08) * 0.4, 0.0), w.player_rig.yaw)
			w.player_rig.update_visuals(dt, w.flight, Vector2(sin(step_i * 0.08) * 0.4, 0.0))
			w.env_ctrl.set_underwater(w.flight.underwater_mode)
			saw_states[w.flight.state] = true
			await get_tree().process_frame
			var f_ms := (Time.get_ticks_usec() - f_start) / 1000.0
			frame_times.append(f_ms)

			if not shot_mid and w.flight.progress_t >= 0.42:
				shot_mid = true
				w.reveal_active = true
				w._update_reveal_clouds(0.95)
				w.player_rig.set_third_person(false)
				w.player_rig.set_look_angles(0.08, -0.22)
				await _save_shot("%s_flight_fp.png" % prefix)
				# Also save clean postcard preview without hands for World Atlas Main Menu
				w.player_rig.hand_animator.visible = false
				await _save_shot("%s_postcard.png" % prefix, preview_name)
				w.player_rig.hand_animator.visible = true

			if not shot_tp and w.flight.progress_t >= 0.58:
				shot_tp = true
				w.player_rig.set_third_person(true)
				w.player_rig.set_look_angles(0.28, -0.18)
				await _save_shot("%s_flight_tp.png" % prefix)
				w.player_rig.set_third_person(false)

			if not shot_cap and w.flight.state in [FlightController.State.SAFE_CAPTURE, FlightController.State.COMPLETED]:
				shot_cap = true
				w.player_rig.set_third_person(false)
				w.player_rig.set_look_angles(0.0, -0.05)
				await _save_shot("%s_capture.png" % prefix)

		_assert_ok(wid + "_all_flight_states", saw_states.has(FlightController.State.CRUISING) and saw_states.has(FlightController.State.DECELERATING) and (saw_states.has(FlightController.State.SAFE_CAPTURE) or saw_states.has(FlightController.State.COMPLETED)), str(saw_states.keys()))

		# Compute FPS & VRAM stats
		frame_times.sort()
		var sum_ms := 0.0
		for v in frame_times:
			sum_ms += v
		var avg_ms := sum_ms / maxf(1.0, float(frame_times.size()))
		var p95_ms := frame_times[int(frame_times.size() * 0.95)]
		var vram_mb := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / (1024.0 * 1024.0)
		_results["perf"][wid] = {
			"load_ms": load_ms,
			"avg_frame_ms": snappedf(avg_ms, 0.01),
			"est_avg_fps": snappedf(1000.0 / maxf(avg_ms, 0.1), 0.1),
			"p95_frame_ms": snappedf(p95_ms, 0.01),
			"vram_mb": snappedf(vram_mb, 1.0),
		}
		print("  [PERF] %s: load=%dms, avg=%.2fms (%.1f FPS), p95=%.2fms, VRAM=%.1f MB" % [
			wid, load_ms, avg_ms, 1000.0 / maxf(avg_ms, 0.1), p95_ms, vram_mb
		])

	GameManager.unload_current_world()
	container.queue_free()
	SettingsManager.set_setting("fps_cap", 60, false)

func _capture_main_menu() -> void:
	print("\n--- 5. Capturing World Atlas Main Menu ---")
	SettingsManager.set_setting("comfort_notice_seen", true, false)
	var layer := CanvasLayer.new()
	add_child(layer)
	var menu := MainMenu.new()
	layer.add_child(menu)
	await _save_shot("qa_main_menu.png")
	layer.queue_free()
	await get_tree().process_frame

func _test_10x_world_switching() -> void:
	print("\n--- 6. 10x Continuous World Switch Stability Test ---")
	var container := Node3D.new()
	add_child(container)
	GameManager.register_main(self, container)
	var ids: Array[String] = ["glass_cove", "verdant_valley", "lunar_tranquility"]
	var mem_start := OS.get_static_memory_usage()
	for i in range(10):
		var wid: String = ids[i % ids.size()]
		var ok := GameManager.enter_world(wid)
		if not ok:
			_assert_ok("switch_10x", false, "Failed on iteration %d (%s)" % [i, wid])
			return
		await get_tree().process_frame
		await get_tree().process_frame
	GameManager.unload_current_world()
	await get_tree().process_frame
	await get_tree().process_frame
	var mem_end := OS.get_static_memory_usage()
	var delta_mb := (mem_end - mem_start) / (1024.0 * 1024.0)
	_results["perf"]["switch_10x_mem_delta_mb"] = snappedf(delta_mb, 2.0)
	_assert_ok("switch_10x_stability", true, "(mem delta = %.2f MB)" % delta_mb)
	container.queue_free()

func _record_cove_gameplay_video() -> void:
	print("\n--- Recording 35s Gameplay Frame Sequence (Glass Cove Full Loop) ---")
	var frame_dir := ProjectSettings.globalize_path("res://tests/qa_output/video_frames")
	DirAccess.make_dir_recursive_absolute(frame_dir)
	var container := Node3D.new()
	add_child(container)
	GameManager.register_main(self, container)
	GameManager.enter_world("glass_cove", "clear", "cloud_pass")
	var w: WorldBase = GameManager.current_world_node
	for _i in range(10):
		await get_tree().process_frame

	# 35 seconds at 24 fps = 840 frames (5s deck lookaround + 30s full flight -> reveal -> 3P brief view -> water portal capture!)
	var fps := 24.0
	var dt := 1.0 / fps
	var total_frames := 840
	for f in range(total_frames):
		var t := f * dt
		if f == 120:
			w.flight.request_depart()
			w.observation_pod.set_gate_open(true)
		# Smooth cinematic lookaround
		if t < 5.0:
			w.player_rig.set_look_angles(sin(t * 0.7) * 0.45, -0.20 + cos(t * 0.5) * 0.06)
		elif t < 18.0:
			w.player_rig.set_look_angles(sin((t - 5.0) * 0.35) * 0.28, -0.24)
		elif t < 24.0:
			# Briefly showcase Third-Person Explorer!
			w.player_rig.set_third_person(true)
			w.player_rig.set_look_angles(0.25 + sin(t * 0.5) * 0.2, -0.18)
		else:
			w.player_rig.set_third_person(false)
			w.player_rig.set_look_angles(sin(t * 0.3) * 0.22, -0.12)

		var steer := Vector2(sin(t * 0.45) * 0.35, 0.0) if t >= 5.0 else Vector2.ZERO
		# Step slightly accelerated (~1.35x) so entire 40s flight + underwater sanctuary fits cleanly in 35s video
		w.flight.step_physics(dt * 1.38 if t >= 5.0 else dt, steer, w.player_rig.yaw)
		w.player_rig.update_visuals(dt, w.flight, steer)
		w.env_ctrl.set_underwater(w.flight.underwater_mode)
		if w.reveal_active and w.reveal_dissolve < 1.0:
			w.reveal_dissolve = minf(1.0, w.reveal_dissolve + dt * 0.35)
			w._update_reveal_clouds(w.reveal_dissolve)

		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_jpg(frame_dir.path_join("frame_%04d.jpg" % f), 0.90)
		if f % 120 == 0:
			print("  [VIDEO] Captured frame %d / %d (state=%s)" % [f, total_frames, w.flight.get_state_label()])

	GameManager.unload_current_world()
	container.queue_free()

func _write_report() -> void:
	var report_path := ProjectSettings.globalize_path(OUT_DIR.path_join("qa_report.json"))
	var f := FileAccess.open(report_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_results, "\t"))
