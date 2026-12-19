extends Node
## SKY DRIFT V4.0 — Hand-Painted 2D Studio Ghibli Edition QA, Multi-Moment Visual Capture & Video Recorder.

const OUT_DIR := "res://tests/qa_output"

var _results := {"passed": [], "failed": [], "perf": {}, "screenshots": []}

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var mode := "all"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.split("=")[1]

	await get_tree().process_frame
	print("=== SKY DRIFT V4.0 2D HAND-PAINTED QA START (mode=%s) ===" % mode)

	if mode in ["all", "logic"]:
		await _test_manifest_and_safety()

	if mode in ["all", "visual"]:
		await _test_2d_world_and_capture()

	if mode == "video":
		await _record_v4_2d_showcase_video()

	var f := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR.path_join("qa_report.json")), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_results, "\t"))
	print("=== SKY DRIFT V4.0 QA FINISHED: %d passed, %d failed ===" % [_results["passed"].size(), _results["failed"].size()])
	get_tree().quit(0 if _results["failed"].is_empty() else 1)

func _assert_ok(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		_results["passed"].append(name)
		print("  [PASS] %s %s" % [name, detail])
	else:
		_results["failed"].append(name + ": " + detail)
		push_error("  [FAIL] %s: %s" % [name, detail])

func _save_shot(filename: String) -> void:
	for _i in range(5):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return
	img.save_png(ProjectSettings.globalize_path(OUT_DIR.path_join(filename)))
	_results["screenshots"].append(filename)
	print("  [SHOT] %s (%dx%d)" % [filename, img.get_width(), img.get_height()])

func _test_manifest_and_safety() -> void:
	WorldRegistry.reload_manifests()
	_assert_ok("single_flagship_2d_world", WorldRegistry.worlds.size() == 1 and str(WorldRegistry.worlds[0]["id"]) == "glass_cove")
	var bad := WorldRegistry.worlds[0].duplicate(true)
	bad["safety_required"] = false
	_assert_ok("reject_unsafe_manifest", not WorldRegistry.validate_world_config(bad).ok)

func _step_2d(w: World2DCove, frames: int, dt: float, move_v: Vector2, dive: bool = false, brake: bool = false, rise: bool = false) -> void:
	for _i in range(frames):
		w.motion.step(dt, move_v, dive, brake, rise)
		w.char_rig.update_rig(dt, w.motion)
		w.cam.update_camera(dt, w.motion)
		await get_tree().process_frame

func _test_2d_world_and_capture() -> void:
	var container := Node.new()
	add_child(container)
	GameManager.register_main(self, container)
	SettingsManager.set_setting("fps_cap", 0, false)

	var t0 := Time.get_ticks_msec()
	GameManager.mount_title_diorama("glass_cove", "clear")
	var load_ms := Time.get_ticks_msec() - t0
	var w: World2DCove = GameManager.current_world_node
	_assert_ok("mount_live_2d_title_diorama", w != null, "(%d ms)" % load_ms)
	if w == null:
		return

	# Shot 1: Living Gallery Main Menu floating transparently over the animated 2D Cliff Sanctuary!
	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	var menu := MainMenu.new()
	ui_layer.add_child(menu)
	await _step_2d(w, 16, 0.02, Vector2.ZERO)
	await _save_shot("v4_01_live_title_day.png")

	# Shot 2: Live Golden Sunset Title Screen (Makoto Shinkai twilight glow + flickering brass lantern!)
	w.apply_weather("sunset", false)
	await _step_2d(w, 8, 0.02, Vector2.ZERO)
	await _save_shot("v4_02_live_title_sunset.png")

	# Shot 3: Live Starlit Aurora Night Title Screen (twinkling stars, emerald aurora & glowing lantern!)
	w.apply_weather("night", false)
	await _step_2d(w, 8, 0.02, Vector2.ZERO)
	await _save_shot("v4_03_live_title_night.png")

	# Enter seamless gameplay in Crisp Sunlit Day!
	menu.queue_free()
	ui_layer.queue_free()
	w.apply_weather("clear", false)
	GameManager.enter_world("glass_cove", "clear", "cloud_pass")

	# Shot 4: Stepping out onto the cantilevered wooden cliff plank right before leaping!
	await _step_2d(w, 22, 0.025, Vector2(0.85, 0.0))
	await _save_shot("v4_04_cliff_plank_walk.png")

	# Shot 5: High-speed freefall skydiving through hand-painted cumulus clouds & flowing silk scarf!
	w.motion.request_leap()
	var ftimes: Array[float] = []
	for _i in range(46):
		var fs := Time.get_ticks_usec()
		await _step_2d(w, 1, 0.032, Vector2(0.55, 0.0), true)
		ftimes.append((Time.get_ticks_usec() - fs) / 1000.0)
	await _save_shot("v4_05_freefall_clouds.png")

	# Shot 6: Soaring under the vivid hand-painted coral & blue silk Paraglider over the turquoise cove & tall ship!
	w.motion.toggle_paraglider()
	for _i in range(38):
		var fs := Time.get_ticks_usec()
		await _step_2d(w, 1, 0.035, Vector2(0.45, 0.0))
		ftimes.append((Time.get_ticks_usec() - fs) / 1000.0)
	await _save_shot("v4_06_paraglider_cove.png")

	# Shot 7: Stow glider & plunge smoothly through the shimmering painterly waterline into the Underwater Sanctuary!
	w.motion.toggle_paraglider()
	var saw_uw := false
	for _i in range(210):
		var fs := Time.get_ticks_usec()
		await _step_2d(w, 1, 0.035, Vector2(0.35, 0.35), true)
		ftimes.append((Time.get_ticks_usec() - fs) / 1000.0)
		if w.motion.state == Motion2D.State.UNDERWATER_SWIM and w.motion.pos.y > 260.0:
			saw_uw = true
			break
	_assert_ok("safe_2d_water_entry_and_swim", saw_uw, "(y=%.1f)" % w.motion.pos.y)
	await _step_2d(w, 14, 0.03, Vector2(0.75, 0.15))
	await _save_shot("v4_07_underwater_sanctuary.png")

	# Shot 8: Underwater Golden-Hour Bioluminescent Jellyfish & Sunken Stone Arches at Night!
	w.apply_weather("night", false)
	w.motion.pos = Vector2(1040.0, 440.0)
	await _step_2d(w, 16, 0.03, Vector2(0.8, -0.05))
	await _save_shot("v4_08_underwater_night_jellyfish.png")

	var avg := 0.0
	for v in ftimes:
		avg += v
	avg /= maxf(1.0, float(ftimes.size()))
	var fps := 1000.0 / maxf(avg, 0.1)
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / (1024.0 * 1024.0)
	_results["perf"]["glass_cove_2d_v4"] = {"load_ms": load_ms, "avg_ms": snappedf(avg, 0.01), "fps": snappedf(fps, 0.1), "vram_mb": snappedf(vram, 1.0)}
	_assert_ok("perf_2d_silky_above_120fps", fps >= 120.0, "(%.1f FPS, %.2fms, VRAM=%.0fMB)" % [fps, avg, vram])
	print("  [PERF] 2D Hand-Painted Glass Cove V4: load=%dms, %.1f FPS (%.2fms), VRAM=%.0f MB" % [load_ms, fps, avg, vram])

	GameManager.unload_current_world()
	container.queue_free()

func _record_v4_2d_showcase_video() -> void:
	# 24-second 24fps continuous Studio Ghibli 2D gameplay reel (576 frames):
	# 0-72: Walk out onto the ivy stone-arch cliff balcony -> leap into sunlit cumulus sky
	# 72-192: Exhilarating freefall with flowing red scarf & drifting watercolor clouds
	# 192-336: Unfurl silk paraglider & soar gracefully over the turquoise bay & tall ships (transitioning clear -> sunset!)
	# 336-410: Stow glider & plunge smoothly through shimmering painted waves with splash crown!
	# 410-576: Swim gracefully through sunken stone arches, glowing sunbeams, pulsing jellyfish & tropical fish!
	var fdir := ProjectSettings.globalize_path("res://tests/qa_output/v4_video_frames")
	DirAccess.make_dir_recursive_absolute(fdir)
	var container := Node.new()
	add_child(container)
	GameManager.register_main(self, container)
	GameManager.enter_world("glass_cove", "clear", "cloud_pass")
	var w: World2DCove = GameManager.current_world_node
	for _i in range(8):
		await get_tree().process_frame

	var dt := 1.0 / 24.0
	for f in range(576):
		var move_v := Vector2.ZERO
		var dive := false
		var rise := false

		if f < 46:
			move_v = Vector2(0.75, 0.0)
		elif f == 46:
			w.motion.request_leap()
		elif f < 176:
			move_v = Vector2(0.45 + sin(f * 0.04) * 0.3, 0.0)
			dive = (f > 95)
		elif f == 176:
			w.motion.toggle_paraglider()
		elif f < 316:
			if f == 240:
				w.apply_weather("sunset", false)
			move_v = Vector2(0.55 if f < 250 else -0.45, 0.0)
		elif f == 316:
			w.motion.toggle_paraglider()
		elif f < 405:
			move_v = Vector2(0.35, 0.2)
		elif f < 520:
			if f == 445:
				w.apply_weather("clear", false)
			move_v = Vector2(0.85, sin((f - 405) * 0.06) * 0.35)
		else:
			move_v = Vector2(0.55, -0.55)
			rise = true

		w.motion.step(dt, move_v, dive, false, rise)
		w.char_rig.update_rig(dt, w.motion)
		w.cam.update_camera(dt, w.motion)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_jpg(fdir.path_join("frame_%04d.jpg" % f), 0.90)

	GameManager.unload_current_world()
	container.queue_free()
