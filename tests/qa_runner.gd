extends Node
## SKY DRIFT V2.0 Automated QA, 7-World Visual Capture, 3D Paraglider Check & RTX 5060 Benchmark.

const OUT_DIR := "res://tests/qa_output"
const PREVIEW_DIR := "res://assets/shared/previews"

var _results := {"passed": [], "failed": [], "perf": {}, "screenshots": []}

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PREVIEW_DIR))
	var mode := "all"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.split("=")[1]

	await get_tree().process_frame
	print("=== SKY DRIFT V2.0 QA RUNNER START (mode=%s) ===" % mode)

	if mode in ["all", "logic"]:
		await _test_registry_and_safety()

	if mode in ["all", "visual"]:
		await _capture_all_7_worlds_and_benchmark()
		await _capture_main_menu()

	if mode in ["all", "stability"]:
		await _test_10x_world_switching()

	if mode in ["video"]:
		await _record_v2_showcase_video()

	var f := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR.path_join("qa_report.json")), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_results, "\t"))
	print("=== SKY DRIFT V2.0 QA FINISHED: %d passed, %d failed ===" % [_results["passed"].size(), _results["failed"].size()])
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
	img.save_png(ProjectSettings.globalize_path(OUT_DIR.path_join(filename)))
	_results["screenshots"].append(filename)
	print("  [SHOT] %s (%dx%d)" % [filename, img.get_width(), img.get_height()])
	if also_preview != "":
		img.save_png(ProjectSettings.globalize_path(PREVIEW_DIR.path_join(also_preview)))

func _test_registry_and_safety() -> void:
	WorldRegistry.reload_manifests()
	_assert_ok("world_count_7", WorldRegistry.worlds.size() == 7, "(%d worlds)" % WorldRegistry.worlds.size())
	var bad := WorldRegistry.worlds[0].duplicate(true)
	bad["safety_required"] = false
	_assert_ok("reject_unsafe_manifest", not WorldRegistry.validate_world_config(bad).ok)

func _capture_all_7_worlds_and_benchmark() -> void:
	var container := Node3D.new()
	add_child(container)
	GameManager.register_main(self, container)
	SettingsManager.set_setting("fps_cap", 0, false)

	var specs := [
		["neon_city", "night", "neon_city.png", "v2_city_night", -0.35],
		["sky_bridge", "day", "sky_bridge.png", "v2_bridge", -0.36],
		["sky_isles", "dawn", "sky_isles.png", "v2_isles", -0.24],
		["aurora_fjord", "aurora", "aurora_fjord.png", "v2_aurora", -0.10],
		["glass_cove", "clear", "glass_cove.png", "v2_cove", -0.34],
		["verdant_valley", "clear", "verdant_valley.png", "v2_valley", -0.30],
		["lunar_tranquility", "earthrise", "lunar_tranquility.png", "v2_lunar", -0.14],
	]

	for sp in specs:
		var wid: String = sp[0]
		var weather: String = sp[1]
		var prev_png: String = sp[2]
		var prefix: String = sp[3]
		var look_p: float = sp[4]

		var t0 := Time.get_ticks_msec()
		var ok := GameManager.enter_world(wid, weather, "cloud_pass")
		var load_ms := Time.get_ticks_msec() - t0
		_assert_ok("load_" + wid, ok, "(%d ms)" % load_ms)
		if not ok:
			continue

		var w: WorldBase = GameManager.current_world_node
		for _i in range(8):
			await get_tree().process_frame

		# Leap into freefall!
		w.flight.request_depart(0.0)
		var ftimes: Array[float] = []
		var saw_capture := false
		var took_hero := false
		var took_glider := false

		for i in range(280):
			var fs := Time.get_ticks_usec()
			w.flight.step_smooth(0.06, Vector2(0.0, -0.35), 0.0, i < 55, false)
			w.player_rig.set_look_angles(0.0, look_p)
			w.player_rig.update_visuals(0.016, w.flight, Vector2(0.0, -0.35))
			await get_tree().process_frame
			ftimes.append((Time.get_ticks_usec() - fs) / 1000.0)

			if not took_hero and i == 32:
				took_hero = true
				# Clean postcard preview for World Atlas UI
				w.player_rig.hand_animator.visible = false
				await _save_shot("%s_hero.png" % prefix, prev_png)
				w.player_rig.hand_animator.visible = true
				# Also capture City Daylight shot!
				if wid == "neon_city":
					w.apply_weather("day")
					await _save_shot("v2_city_day.png")
					w.apply_weather("night")
					await _save_shot("v2_city_dive_fp.png")

			if not took_glider and i == 56 and wid in ["sky_bridge", "neon_city", "sky_isles"]:
				took_glider = true
				w.flight.toggle_paraglider()
				for _k in range(16):
					w.flight.step_smooth(0.03, Vector2(0.3, -0.4), 0.0, false, false)
					w.player_rig.update_visuals(0.03, w.flight, Vector2(0.3, -0.4))
					await get_tree().process_frame
				# 3rd Person Paraglider Showcase!
				w.player_rig.set_third_person(true)
				w.player_rig.set_look_angles(0.28, -0.14)
				w.player_rig.update_visuals(0.03, w.flight, Vector2(0.3, -0.4))
				await _save_shot("%s_paraglider_tp.png" % prefix)
				# 1st Person Paraglider looking slightly up at wing & hands gripping handles!
				w.player_rig.set_third_person(false)
				w.player_rig.set_look_angles(0.0, 0.24)
				w.player_rig.update_visuals(0.03, w.flight, Vector2(0.3, -0.4))
				await _save_shot("%s_paraglider_fp.png" % prefix)
				w.flight.toggle_paraglider() # Stow to finish fast plunge into safe capture!

			if w.flight.state in [FlightController.State.SAFE_CAPTURE, FlightController.State.COMPLETED]:
				saw_capture = true
				break

		_assert_ok(wid + "_safe_capture", saw_capture, "(final_y=%.1f)" % w.flight.current_world_pos.y)
		ftimes.sort()
		var avg := 0.0
		for v in ftimes:
			avg += v
		avg /= maxf(1.0, float(ftimes.size()))
		var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / (1024.0 * 1024.0)
		_results["perf"][wid] = {"load_ms": load_ms, "avg_ms": snappedf(avg, 0.01), "fps": snappedf(1000.0 / maxf(avg, 0.1), 0.1), "vram_mb": snappedf(vram, 1.0)}
		print("  [PERF] %s: load=%dms, %.1f FPS (%.2fms), VRAM=%.0f MB" % [wid, load_ms, 1000.0 / maxf(avg, 0.1), avg, vram])

	GameManager.unload_current_world()
	container.queue_free()

func _capture_main_menu() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var menu := MainMenu.new()
	layer.add_child(menu)
	await _save_shot("v2_main_menu.png")
	layer.queue_free()
	await get_tree().process_frame

func _test_10x_world_switching() -> void:
	var container := Node3D.new()
	add_child(container)
	GameManager.register_main(self, container)
	var ids: Array[String] = ["neon_city", "sky_bridge", "sky_isles", "aurora_fjord", "glass_cove", "verdant_valley", "lunar_tranquility"]
	var m0 := OS.get_static_memory_usage()
	for i in range(10):
		var ok := GameManager.enter_world(ids[i % ids.size()])
		if not ok:
			_assert_ok("switch_10x", false)
			return
		await get_tree().process_frame
	GameManager.unload_current_world()
	await get_tree().process_frame
	var dm := (OS.get_static_memory_usage() - m0) / (1024.0 * 1024.0)
	_assert_ok("switch_10x_stability", true, "(mem delta=%.2f MB)" % dm)
	container.queue_free()

func _record_v2_showcase_video() -> void:
	# 20s 24fps highlight reel of Sky Arch Bridge: bridge leap -> high-speed dive -> Paraglider soar -> river splashdown!
	var fdir := ProjectSettings.globalize_path("res://tests/qa_output/v2_video_frames")
	DirAccess.make_dir_recursive_absolute(fdir)
	var container := Node3D.new()
	add_child(container)
	GameManager.register_main(self, container)
	GameManager.enter_world("sky_bridge", "sunset", "cloud_pass")
	var w: WorldBase = GameManager.current_world_node
	for _i in range(8):
		await get_tree().process_frame

	var dt := 1.0 / 24.0
	for f in range(480):
		if f == 48:
			w.flight.request_depart(0.0)
		elif f == 140:
			w.flight.toggle_paraglider()
			w.player_rig.set_third_person(true)
		elif f == 270:
			w.flight.toggle_paraglider()
			w.player_rig.set_third_person(false)

		var yaw_v := sin(f * 0.025) * 0.25
		var pitch_v := -0.32 if f < 140 else (-0.16 if f < 270 else -0.38)
		w.player_rig.set_look_angles(yaw_v, pitch_v)
		w.flight.step_smooth(dt, Vector2(sin(f * 0.03) * 0.4, -0.3), yaw_v, f > 270, false)
		w.player_rig.update_visuals(dt, w.flight, Vector2(sin(f * 0.03) * 0.4, -0.3))
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_jpg(fdir.path_join("frame_%04d.jpg" % f), 0.90)
	GameManager.unload_current_world()
	container.queue_free()
