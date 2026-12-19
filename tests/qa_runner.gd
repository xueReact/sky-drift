extends Node
## SKY DRIFT V5.0 — 4-World Hand-Painted 2D + 26-Frame True Character Animation QA & Video Suite.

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
	print("=== SKY DRIFT V5.0 4-WORLD ANIMATED 2D QA START (mode=%s) ===" % mode)

	if mode in ["all", "logic"]:
		await _test_manifest_and_safety()

	if mode in ["all", "visual"]:
		await _test_4worlds_and_capture()

	if mode == "video":
		await _record_v5_4worlds_showcase_video()

	var f := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR.path_join("qa_report.json")), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_results, "\t"))
	print("=== SKY DRIFT V5.0 QA FINISHED: %d passed, %d failed ===" % [_results["passed"].size(), _results["failed"].size()])
	get_tree().quit(0 if _results["failed"].is_empty() else 1)

func _assert_ok(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		_results["passed"].append(name)
		print("  [PASS] %s %s" % [name, detail])
	else:
		_results["failed"].append(name + ": " + detail)
		push_error("  [FAIL] %s: %s" % [name, detail])

func _save_shot(filename: String, preview_name: String = "") -> void:
	for _i in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return
	img.save_png(ProjectSettings.globalize_path(OUT_DIR.path_join(filename)))
	_results["screenshots"].append(filename)
	print("  [SHOT] %s (%dx%d)" % [filename, img.get_width(), img.get_height()])
	if preview_name != "":
		var thumb := img.duplicate()
		thumb.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		thumb.save_png(ProjectSettings.globalize_path(PREVIEW_DIR.path_join(preview_name)))

func _test_manifest_and_safety() -> void:
	WorldRegistry.reload_manifests()
	_assert_ok("four_hand_painted_worlds_loaded", WorldRegistry.worlds.size() == 4, "(count=%d)" % WorldRegistry.worlds.size())
	var expected := ["glass_cove", "neon_city", "cloud_citadel", "aurora_fjord"]
	var got: Array[String] = []
	for w in WorldRegistry.worlds:
		got.append(str(w["id"]))
	_assert_ok("four_world_ids_ordered", got == expected, str(got))
	var bad := WorldRegistry.worlds[0].duplicate(true)
	bad["safety_required"] = false
	_assert_ok("reject_unsafe_manifest", not WorldRegistry.validate_world_config(bad).ok)

func _bind_hud(hud: GameHUD, w: World2DCove) -> void:
	if w.has_signal("hud_message") and not w.hud_message.is_connected(hud.show_message):
		w.hud_message.connect(hud.show_message)
	if w.has_signal("state_updated") and not w.state_updated.is_connected(hud.update_flight_state):
		w.state_updated.connect(hud.update_flight_state)
	var cfg := WorldRegistry.get_world(w.world_id)
	if not cfg.is_empty():
		hud.show_message(str(cfg.get("display_name", "")), "", 2.4)

func _step_2d(w: World2DCove, frames: int, dt: float, move_v: Vector2, dive: bool = false, brake: bool = false, rise: bool = false) -> void:
	for _i in range(frames):
		w.motion.step(dt, move_v, dive, brake, rise)
		w.char_rig.update_rig(dt, w.motion)
		w.cam.update_camera(dt, w.motion)
		await get_tree().process_frame

func _test_4worlds_and_capture() -> void:
	var container := Node.new()
	add_child(container)
	GameManager.register_main(self, container)
	SettingsManager.set_setting("fps_cap", 0, false)

	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	var hud := GameHUD.new()
	hud_layer.add_child(hud)

	# -----------------------------------------------------------------------
	# WORLD 1: GLASS COVE — Verify 26-frame SpriteFrames + mid-stride Walk + Atelier HUD
	# -----------------------------------------------------------------------
	var t0 := Time.get_ticks_msec()
	GameManager.enter_world("glass_cove", "clear", "cloud_pass")
	var load_ms := Time.get_ticks_msec() - t0
	var w: World2DCove = GameManager.current_world_node
	_assert_ok("enter_glass_cove", w != null, "(%d ms)" % load_ms)
	if w == null:
		return
	_bind_hud(hud, w)

	var sf: SpriteFrames = w.char_rig.anim_sprite.sprite_frames
	var n_walk := sf.get_frame_count("walk") if sf.has_animation("walk") else 0
	var n_fall := sf.get_frame_count("freefall") if sf.has_animation("freefall") else 0
	var n_para := sf.get_frame_count("paraglider") if sf.has_animation("paraglider") else 0
	var n_swim := sf.get_frame_count("swim") if sf.has_animation("swim") else 0
	_assert_ok("true_26frame_character_animations", n_walk == 8 and n_fall == 6 and n_para == 6 and n_swim == 6, "(walk=%d, freefall=%d, paraglider=%d, swim=%d)" % [n_walk, n_fall, n_para, n_swim])

	# Walk across cliff balcony to show genuine animated stride + Atelier HUD + AltitudeCompass
	await _step_2d(w, 26, 0.024, Vector2(0.85, 0.0))
	_assert_ok("walk_animation_playing", w.char_rig.anim_sprite.animation == &"walk" and w.char_rig.anim_sprite.is_playing(), "(frame=%d)" % w.char_rig.anim_sprite.frame)
	await _save_shot("v5_01_glass_cove_walk.png", "glass_cove.png")

	# -----------------------------------------------------------------------
	# WORLD 2: NEON RAIN CITY — Makoto Shinkai Rooftop Shrine + Anime Rain + Mirror Neon Canal!
	# -----------------------------------------------------------------------
	GameManager.enter_world("neon_city", "night", "cloud_pass")
	w = GameManager.current_world_node
	_bind_hud(hud, w)
	await _step_2d(w, 22, 0.024, Vector2(0.75, 0.0))
	await _save_shot("v5_02_neon_city_rooftop.png", "neon_city.png")

	# Leap off rainy shrine rooftop -> unfurl silk paraglider -> descend above shimmering liquid neon mirror canal!
	w.motion.request_leap()
	var ftimes: Array[float] = []
	for _i in range(44):
		var fs := Time.get_ticks_usec()
		await _step_2d(w, 1, 0.032, Vector2(0.55, 0.0), true)
		ftimes.append((Time.get_ticks_usec() - fs) / 1000.0)
	w.motion.toggle_paraglider()
	for _i in range(48):
		var fs := Time.get_ticks_usec()
		await _step_2d(w, 1, 0.034, Vector2(0.45, 0.0))
		ftimes.append((Time.get_ticks_usec() - fs) / 1000.0)
	# Drop lower to frame both the animated paraglider and the glowing mirror neon canal below
	w.motion.pos = Vector2(1180.0, -340.0)
	await _step_2d(w, 12, 0.03, Vector2(0.5, 0.0))
	_assert_ok("paraglider_animation_playing", w.char_rig.anim_sprite.animation == &"paraglider", "(frame=%d)" % w.char_rig.anim_sprite.frame)
	await _save_shot("v5_03_neon_city_flight_canal.png")

	# -----------------------------------------------------------------------
	# WORLD 3: SAKURA CLOUD CITADEL — Floating Sky-Isles + Waterfalls + Elastic Cloud-Sea Bounce!
	# -----------------------------------------------------------------------
	GameManager.enter_world("cloud_citadel", "dawn", "cloud_pass")
	w = GameManager.current_world_node
	_bind_hud(hud, w)
	w.motion.request_leap()
	await _step_2d(w, 34, 0.030, Vector2(0.55, 0.0), false)
	w.motion.toggle_paraglider()
	w.motion.pos = Vector2(960.0, -1240.0)
	await _step_2d(w, 18, 0.030, Vector2(0.55, 0.0))
	await _save_shot("v5_04_cloud_citadel_sakura.png", "cloud_citadel.png")

	# Stow glider and plunge into pillowy Cloud-Sea to trigger elastic bounce!
	w.motion.toggle_paraglider()
	w.motion.pos = Vector2(1420.0, -240.0)
	w.motion.velocity = Vector2(140.0, 520.0)
	var saw_cloud_bounce := false
	for _i in range(42):
		await _step_2d(w, 1, 0.030, Vector2(0.45, 0.0), false)
		if w.motion.state == Motion2D.State.CLOUD_SURF:
			saw_cloud_bounce = true
			break
	_assert_ok("cloud_citadel_elastic_bounce", saw_cloud_bounce, "(state=%d, y=%.1f)" % [w.motion.state, w.motion.pos.y])
	await _step_2d(w, 10, 0.025, Vector2(0.55, 0.0))
	await _save_shot("v5_05_cloud_citadel_bounce.png")

	# -----------------------------------------------------------------------
	# WORLD 4: AURORA STAR FJORD — Live 3-Curtain Aurora Borealis + Active Breaststroke Swim!
	# -----------------------------------------------------------------------
	GameManager.enter_world("aurora_fjord", "aurora", "cloud_pass")
	w = GameManager.current_world_node
	_bind_hud(hud, w)
	await _step_2d(w, 22, 0.024, Vector2(0.75, 0.0))
	await _save_shot("v5_06_aurora_fjord_cliff.png", "aurora_fjord.png")

	# Plunge into bioluminescent glacial star-lake and verify genuine 6-frame breaststroke swimming!
	w.motion.request_leap()
	w.motion.pos = Vector2(1060.0, -120.0)
	w.motion.velocity = Vector2(120.0, 460.0)
	var saw_swim := false
	for _i in range(60):
		await _step_2d(w, 1, 0.032, Vector2(0.65, 0.35), false)
		if w.motion.state == Motion2D.State.UNDERWATER_SWIM and w.motion.pos.y > 240.0:
			saw_swim = true
			break
	_assert_ok("aurora_underwater_breaststroke_swim", saw_swim and w.char_rig.anim_sprite.animation == &"swim", "(y=%.1f, anim=%s, frame=%d)" % [w.motion.pos.y, str(w.char_rig.anim_sprite.animation), w.char_rig.anim_sprite.frame])
	await _step_2d(w, 14, 0.03, Vector2(0.80, 0.08))
	await _save_shot("v5_07_aurora_underwater_swim.png")

	# -----------------------------------------------------------------------
	# FINAL HERO SHOT: Atelier Art-Book Main Menu floating over LIVE Neon Rainy City with ALL 4 Fresh Thumbnails!
	# -----------------------------------------------------------------------
	hud.queue_free()
	hud_layer.queue_free()
	GameManager.mount_title_diorama("neon_city", "night")
	w = GameManager.current_world_node
	var menu_layer := CanvasLayer.new()
	menu_layer.layer = 12
	add_child(menu_layer)
	var menu := MainMenu.new()
	menu_layer.add_child(menu)
	menu._select_world("neon_city", false)
	await _step_2d(w, 14, 0.025, Vector2.ZERO)
	await _save_shot("v5_08_atelier_main_menu_4worlds.png")

	var avg := 0.0
	for v in ftimes:
		avg += v
	avg /= maxf(1.0, float(ftimes.size()))
	var fps := 1000.0 / maxf(avg, 0.1)
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / (1024.0 * 1024.0)
	_results["perf"]["v5_2d_4worlds"] = {"load_ms": load_ms, "avg_ms": snappedf(avg, 0.01), "fps": snappedf(fps, 0.1), "vram_mb": snappedf(vram, 1.0)}
	_assert_ok("perf_v5_silky_above_120fps", fps >= 120.0, "(%.1f FPS, %.2fms, VRAM=%.0fMB)" % [fps, avg, vram])
	print("  [PERF] V5.0 4-World Animated 2D: load=%dms, %.1f FPS (%.2fms), VRAM=%.0f MB" % [load_ms, fps, avg, vram])

	menu.queue_free()
	menu_layer.queue_free()
	GameManager.unload_current_world()
	container.queue_free()

func _record_v5_4worlds_showcase_video() -> void:
	# 28-second 24fps multi-world showcase reel (672 frames) featuring all 4 hand-painted worlds & all 26 animated character frames!
	#   0-192 (8s):  Glass Cove — 8-frame walk -> leap -> 6-frame freefall -> 6-frame paraglider soaring over bay
	# 192-360 (7s):  Neon Rain City — Rain-soaked shrine rooftop walk -> leap -> dive toward shimmering liquid neon mirror canal
	# 360-504 (6s):  Sakura Cloud Citadel — Floating sky-islands, sakura petals, paraglider -> weightless Cloud-Sea elastic bounce!
	# 504-672 (7s):  Aurora Star Fjord — Live dancing Aurora Borealis cliff leap -> splash -> 6-frame breaststroke swim among jellyfish!
	var fdir := ProjectSettings.globalize_path("res://tests/qa_output/v5_video_frames")
	DirAccess.make_dir_recursive_absolute(fdir)
	var container := Node.new()
	add_child(container)
	GameManager.register_main(self, container)

	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	var hud := GameHUD.new()
	hud_layer.add_child(hud)

	var dt := 1.0 / 24.0
	var frame_idx := 0

	# --- ACT 1: Glass Cove (192 frames) ---
	GameManager.enter_world("glass_cove", "clear", "cloud_pass")
	var w: World2DCove = GameManager.current_world_node
	_bind_hud(hud, w)
	for _k in range(4):
		await get_tree().process_frame
	for f in range(192):
		var mv := Vector2.ZERO
		var dive := false
		if f < 44:
			mv = Vector2(0.85, 0.0)
		elif f == 44:
			w.motion.request_leap()
		elif f < 118:
			mv = Vector2(0.55, 0.0)
			dive = (f > 74)
		elif f == 118:
			w.motion.toggle_paraglider()
		else:
			mv = Vector2(0.52, 0.0)
		w.motion.step(dt, mv, dive, false, false)
		w.char_rig.update_rig(dt, w.motion)
		w.cam.update_camera(dt, w.motion)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_jpg(fdir.path_join("frame_%04d.jpg" % frame_idx), 0.90)
		frame_idx += 1

	# --- ACT 2: Neon Rain City (168 frames) ---
	GameManager.enter_world("neon_city", "night", "cloud_pass")
	w = GameManager.current_world_node
	_bind_hud(hud, w)
	for _k in range(4):
		await get_tree().process_frame
	for f in range(168):
		var mv := Vector2.ZERO
		var dive := false
		if f < 40:
			mv = Vector2(0.82, 0.0)
		elif f == 40:
			w.motion.request_leap()
		elif f < 106:
			mv = Vector2(0.55, 0.0)
			dive = true
		elif f == 106:
			w.motion.toggle_paraglider()
			w.motion.pos = Vector2(1140.0, -480.0)
		else:
			mv = Vector2(0.45, 0.0)
		w.motion.step(dt, mv, dive, false, false)
		w.char_rig.update_rig(dt, w.motion)
		w.cam.update_camera(dt, w.motion)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_jpg(fdir.path_join("frame_%04d.jpg" % frame_idx), 0.90)
		frame_idx += 1

	# --- ACT 3: Sakura Cloud Citadel (144 frames) ---
	GameManager.enter_world("cloud_citadel", "dawn", "cloud_pass")
	w = GameManager.current_world_node
	_bind_hud(hud, w)
	for _k in range(4):
		await get_tree().process_frame
	w.motion.request_leap()
	w.motion.toggle_paraglider()
	w.motion.pos = Vector2(1150.0, -1420.0)
	for f in range(144):
		var mv := Vector2(0.55, 0.0)
		if f == 68:
			w.motion.toggle_paraglider()
			w.motion.pos = Vector2(1420.0, -320.0)
			w.motion.velocity = Vector2(160.0, 520.0)
		w.motion.step(dt, mv, f >= 68 and f < 94, false, false)
		w.char_rig.update_rig(dt, w.motion)
		w.cam.update_camera(dt, w.motion)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_jpg(fdir.path_join("frame_%04d.jpg" % frame_idx), 0.90)
		frame_idx += 1

	# --- ACT 4: Aurora Star Fjord + Breaststroke Swim (168 frames) ---
	GameManager.enter_world("aurora_fjord", "aurora", "cloud_pass")
	w = GameManager.current_world_node
	_bind_hud(hud, w)
	for _k in range(4):
		await get_tree().process_frame
	for f in range(168):
		var mv := Vector2(0.75, 0.0)
		if f == 34:
			w.motion.request_leap()
		elif f == 64:
			w.motion.pos = Vector2(1040.0, -240.0)
			w.motion.velocity = Vector2(120.0, 520.0)
		elif f > 80:
			mv = Vector2(0.88, sin((f - 80) * 0.08) * 0.28)
		w.motion.step(dt, mv, f >= 34 and f < 80, false, false)
		w.char_rig.update_rig(dt, w.motion)
		w.cam.update_camera(dt, w.motion)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_jpg(fdir.path_join("frame_%04d.jpg" % frame_idx), 0.90)
		frame_idx += 1

	hud.queue_free()
	hud_layer.queue_free()
	GameManager.unload_current_world()
	container.queue_free()
