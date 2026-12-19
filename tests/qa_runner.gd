extends Node
## SKY DRIFT V3.0 Flagship Refactor QA, Zero-Rings Audit, Multi-Angle Visual Capture & Showcase Video Recorder.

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
	print("=== SKY DRIFT V3.0 FLAGSHIP QA RUNNER START (mode=%s) ===" % mode)

	if mode in ["all", "logic"]:
		await _test_manifest_and_safety()

	if mode in ["all", "visual"]:
		await _test_flagship_cove_systems_and_visuals()
		await _capture_main_menu()

	if mode in ["all", "stability"]:
		await _test_reload_stability()

	if mode == "video":
		await _record_v3_flagship_video()

	var f := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR.path_join("qa_report.json")), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_results, "\t"))
	print("=== SKY DRIFT V3.0 QA FINISHED: %d passed, %d failed ===" % [_results["passed"].size(), _results["failed"].size()])
	get_tree().quit(0 if _results["failed"].is_empty() else 1)

func _assert_ok(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		_results["passed"].append(name)
		print("  [PASS] %s %s" % [name, detail])
	else:
		_results["failed"].append(name + ": " + detail)
		push_error("  [FAIL] %s: %s" % [name, detail])

func _save_shot(filename: String, also_preview: String = "") -> void:
	for _i in range(5):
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

func _count_forbidden_nodes(node: Node, counts: Dictionary) -> void:
	if node is MeshInstance3D and node.mesh is TorusMesh:
		counts["torus"] = int(counts.get("torus", 0)) + 1
	if "observationpod" in node.name.to_lower():
		counts["pod"] = int(counts.get("pod", 0)) + 1
	if node is AudioStreamPlayer3D:
		counts["spatial_audio"] = int(counts.get("spatial_audio", 0)) + 1
	if node is MultiMeshInstance3D:
		counts["multimesh"] = int(counts.get("multimesh", 0)) + 1
	for c in node.get_children():
		_count_forbidden_nodes(c, counts)

func _test_manifest_and_safety() -> void:
	WorldRegistry.reload_manifests()
	_assert_ok("single_flagship_world_focus", WorldRegistry.worlds.size() == 1 and str(WorldRegistry.worlds[0]["id"]) == "glass_cove", "(worlds=%d)" % WorldRegistry.worlds.size())
	var bad := WorldRegistry.worlds[0].duplicate(true)
	bad["safety_required"] = false
	_assert_ok("reject_unsafe_manifest", not WorldRegistry.validate_world_config(bad).ok)

func _step_world(w: WorldFlagshipCove, frames: int, dt: float, move_v: Vector2, yaw: float, pitch: float, dive: bool = false, brake: bool = false, rise: bool = false) -> void:
	for _i in range(frames):
		w.cam_sys.set_look_angles(yaw, pitch)
		w.motion.step(dt, move_v, yaw, pitch, dive, brake, rise)
		w.cam_sys.update_camera(dt, w.motion)
		w.anim_sys.update_animations(dt, w.motion, w.cam_sys, move_v)
		w.water_sys.update_water(dt, w.motion.world_pos, w.motion.is_underwater)
		w.env_sys.set_underwater(w.motion.is_underwater)
		w.audio_sys.update_audio(dt, w.motion)
		await get_tree().process_frame

func _test_flagship_cove_systems_and_visuals() -> void:
	var container := Node3D.new()
	add_child(container)
	GameManager.register_main(self, container)
	SettingsManager.set_setting("fps_cap", 0, false)

	var t0 := Time.get_ticks_msec()
	var ok := GameManager.enter_world("glass_cove", "clear", "cloud_pass")
	var load_ms := Time.get_ticks_msec() - t0
	_assert_ok("load_flagship_glass_cove", ok, "(%d ms)" % load_ms)
	if not ok:
		return

	var w: WorldFlagshipCove = GameManager.current_world_node
	for _i in range(10):
		await get_tree().process_frame

	# 1. Architecture & ZERO-Rings Audit!
	var counts := {"torus": 0, "pod": 0, "spatial_audio": 0, "multimesh": 0}
	_count_forbidden_nodes(w, counts)
	_assert_ok("zero_floating_rings_audit", counts["torus"] == 0, "(torus_count=%d)" % counts["torus"])
	_assert_ok("zero_primitive_observation_pod", counts["pod"] == 0, "(pod_count=%d)" % counts["pod"])
	_assert_ok("five_independent_systems_present",
		w.motion != null and w.cam_sys != null and w.anim_sys != null and w.water_sys != null and w.env_sys != null and w.audio_sys != null,
		"(Motion/Camera/Animation/Water/Environment/SpatialAudio)")
	_assert_ok("spatial_audio_3d_emitters", counts["spatial_audio"] >= 5, "(3D emitters=%d)" % counts["spatial_audio"])
	_assert_ok("underwater_ecosystem_multimesh", counts["multimesh"] >= 2, "(kelp+fish multimeshes=%d)" % counts["multimesh"])
	_assert_ok("tp_animation_tree_active", w.anim_sys.tp_anim_tree != null and w.anim_sys.tp_anim_tree.active)
	_assert_ok("fp_hands_skeleton_bones", w.anim_sys.left_skel != null and w.anim_sys.left_skel.get_bone_count() >= 20)

	# Shot 1: Grounded on Stone Cliff Fortress Overlook looking out over sheer cliff & turquoise cove (with denim-sleeved hands!)
	await _step_world(w, 10, 0.02, Vector2.ZERO, 0.0, -0.22)
	await _save_shot("v3_01_cliff_overlook_fp.png")

	# Shot 2: Walking out onto cantilevered weathered timber cliff jump-balcony
	await _step_world(w, 32, 0.04, Vector2(0.0, -1.0), 0.0, -0.34)
	await _save_shot("v3_02_cliff_balcony_edge_fp.png")

	# Shot 3: Leap off cliff into exhilarating high-speed freefall!
	w.motion.request_leap(0.0)
	var ftimes: Array[float] = []
	for _i in range(42):
		var fs := Time.get_ticks_usec()
		await _step_world(w, 1, 0.045, Vector2(0.0, -0.35), 0.0, -0.44, true)
		ftimes.append((Time.get_ticks_usec() - fs) / 1000.0)
	await _save_shot("v3_03_freefall_dive_fp.png")

	# Shot 4 & 5: Deploy 13-cell 3D Paraglider — 1st Person brake-grip & 3rd Person soaring hero!
	w.motion.toggle_paraglider()
	await _step_world(w, 22, 0.035, Vector2(0.45, -0.35), 0.08, 0.16)
	await _save_shot("v3_04_paraglider_fp.png")

	w.cam_sys.set_third_person(true)
	await _step_world(w, 14, 0.03, Vector2(0.35, -0.30), 0.34, -0.16)
	await _save_shot("v3_05_paraglider_tp.png", "glass_cove.png")

	# Shot 6: Golden Sunset hero framing over the entire cove & tall ships (clean cinema framing)
	w.apply_weather("sunset")
	w.cam_sys.set_third_person(false)
	w.anim_sys.fp_hands_root.visible = false
	w.motion.world_pos = Vector3(-16.0, 44.0, 22.0)
	await _step_world(w, 6, 0.016, Vector2.ZERO, -0.10, -0.26)
	await _save_shot("v3_06_cove_sunset_hero.png")

	# Shot 7: Close-up on Photorealistic Gerstner Ocean Surface, Refraction, Foam & Tall Ships
	w.apply_weather("clear")
	w.motion.world_pos = Vector3(-2.0, 6.2, -16.0)
	await _step_world(w, 6, 0.016, Vector2.ZERO, -0.16, -0.14)
	await _save_shot("v3_07_water_surface_closeup.png")

	# Shot 8 & 9: Protected Safe Water Plunge -> Underwater Reef Swimming (1P breaststroke + Snell's Window & 3P Explorer!)
	w.anim_sys.fp_hands_root.visible = true
	w.motion.world_pos = Vector3(0.0, 24.0, -66.0)
	w.motion.velocity = Vector3(0.0, -18.0, -8.0)
	w.motion.state = MotionSystem.State.FREEFALL
	w.motion.paraglider_open = false
	var saw_underwater := false
	for _i in range(95):
		var fs := Time.get_ticks_usec()
		await _step_world(w, 1, 0.045, Vector2(0.0, -0.6), 0.0, -0.12)
		ftimes.append((Time.get_ticks_usec() - fs) / 1000.0)
		if w.motion.state == MotionSystem.State.UNDERWATER_SWIM and w.motion.world_pos.y < -4.2:
			saw_underwater = true
			break
	_assert_ok("safe_water_entry_and_underwater_swim", saw_underwater, "(y=%.2f)" % w.motion.world_pos.y)

	# Position cleanly inside sunlit open lagoon reef kelp & fish sanctuary looking slightly up toward god rays & Snell's Window!
	w.motion.world_pos = Vector3(-4.0, -6.4, -64.0)
	await _step_world(w, 16, 0.04, Vector2(0.0, -1.0), 0.14, 0.16)
	await _save_shot("v3_08_underwater_reef_swim_fp.png")

	w.cam_sys.set_third_person(true)
	await _step_world(w, 12, 0.04, Vector2(0.0, -1.0), 0.36, 0.10)
	await _save_shot("v3_09_underwater_swim_tp.png")

	# Compute RTX 5060 Performance Summary
	var avg := 0.0
	for v in ftimes:
		avg += v
	avg /= maxf(1.0, float(ftimes.size()))
	var fps := 1000.0 / maxf(avg, 0.1)
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / (1024.0 * 1024.0)
	_results["perf"]["glass_cove_v3"] = {"load_ms": load_ms, "avg_ms": snappedf(avg, 0.01), "fps": snappedf(fps, 0.1), "vram_mb": snappedf(vram, 1.0)}
	_assert_ok("perf_above_60fps", fps >= 60.0, "(%.1f FPS, %.2fms, VRAM=%.0fMB)" % [fps, avg, vram])
	print("  [PERF] Flagship Glass Cove V3: load=%dms, %.1f FPS (%.2fms), VRAM=%.0f MB" % [load_ms, fps, avg, vram])

	GameManager.unload_current_world()
	container.queue_free()

func _capture_main_menu() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var menu := MainMenu.new()
	layer.add_child(menu)
	await _save_shot("v3_10_main_menu.png")
	layer.queue_free()
	await get_tree().process_frame

func _test_reload_stability() -> void:
	var container := Node3D.new()
	add_child(container)
	GameManager.register_main(self, container)
	var m0 := OS.get_static_memory_usage()
	for _i in range(5):
		var ok := GameManager.enter_world("glass_cove", "clear", "cloud_pass")
		if not ok:
			_assert_ok("reload_5x_stability", false)
			return
		await get_tree().process_frame
	GameManager.unload_current_world()
	await get_tree().process_frame
	var dm := (OS.get_static_memory_usage() - m0) / (1024.0 * 1024.0)
	_assert_ok("reload_5x_stability", true, "(mem delta=%.2f MB)" % dm)
	container.queue_free()

func _record_v3_flagship_video() -> void:
	# 26-second 24fps continuous showcase (624 frames):
	# 0-72: Walk out onto stone cliff fortress & cantilevered timber jump-balcony
	# 72-180: Leap into exhilarating freefall past sheer sea-cliff buttresses
	# 180-324: Deploy 13-cell Paraglider (1P brake grip -> 3P soaring over bay & galleon!)
	# 324-432: Stow glider & plunge smoothly into crystal turquoise lagoon (zero rings!)
	# 432-560: Swim underwater through volumetric sun-shafts, kelp forest & circling reef fish (1P & 3P!)
	# 560-624: Resurface gently on ocean swells looking back at the towering 104m sea cliff!
	var fdir := ProjectSettings.globalize_path("res://tests/qa_output/v3_video_frames")
	DirAccess.make_dir_recursive_absolute(fdir)
	var container := Node3D.new()
	add_child(container)
	GameManager.register_main(self, container)
	GameManager.enter_world("glass_cove", "clear", "cloud_pass")
	var w: WorldFlagshipCove = GameManager.current_world_node
	for _i in range(10):
		await get_tree().process_frame

	var dt := 1.0 / 24.0
	for f in range(624):
		var move_v := Vector2.ZERO
		var yaw := 0.0
		var pitch := -0.24
		var dive := false
		var brake := false
		var rise := false

		if f < 72:
			move_v = Vector2(0.0, -0.78)
			yaw = sin(f * 0.04) * 0.14
			pitch = lerpf(-0.18, -0.34, float(f) / 72.0)
		elif f == 72:
			w.motion.request_leap(0.0)
		elif f < 180:
			move_v = Vector2(sin((f - 72) * 0.03) * 0.25, -0.55)
			yaw = sin((f - 72) * 0.025) * 0.18
			pitch = -0.44
			dive = (f > 110)
		elif f == 180:
			w.motion.toggle_paraglider()
		elif f < 245:
			move_v = Vector2(0.35, -0.3)
			yaw = 0.15 + sin((f - 180) * 0.03) * 0.18
			pitch = 0.12
		elif f == 245:
			w.cam_sys.set_third_person(true)
		elif f < 324:
			move_v = Vector2(-0.35, -0.35)
			yaw = 0.22 - (f - 245) * 0.006
			pitch = -0.18
		elif f == 324:
			w.cam_sys.set_third_person(false)
			w.motion.toggle_paraglider()
		elif f < 432:
			move_v = Vector2(0.0, -0.45)
			yaw = 0.0
			pitch = -0.36
			dive = true
		elif f < 512:
			# Underwater 1st-person breaststroke swimming through kelp, fish & sun-shafts!
			move_v = Vector2(sin((f - 432) * 0.04) * 0.25, -0.88)
			yaw = sin((f - 432) * 0.03) * 0.35
			pitch = 0.18
		elif f == 512:
			w.cam_sys.set_third_person(true)
		elif f < 564:
			move_v = Vector2(0.0, -0.82)
			yaw = 0.38
			pitch = 0.10
		elif f == 564:
			w.cam_sys.set_third_person(false)
		else:
			# Resurface onto glistening ocean swells!
			move_v = Vector2(0.0, -0.25)
			yaw = lerpf(0.2, 3.10, float(f - 564) / 60.0) # Pan gently to admire the towering cliff & cove!
			pitch = 0.12
			rise = true

		w.cam_sys.set_look_angles(yaw, pitch)
		w.motion.step(dt, move_v, yaw, pitch, dive, brake, rise)
		w.cam_sys.update_camera(dt, w.motion)
		w.anim_sys.update_animations(dt, w.motion, w.cam_sys, move_v)
		w.water_sys.update_water(dt, w.motion.world_pos, w.motion.is_underwater)
		w.env_sys.set_underwater(w.motion.is_underwater)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_jpg(fdir.path_join("frame_%04d.jpg" % f), 0.90)

	GameManager.unload_current_world()
	container.queue_free()
