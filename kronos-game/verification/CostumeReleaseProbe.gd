extends "res://verification/ReleaseProbe.gd"
var output := ""
var stage := "capture"

func preview_release_check() -> void:
	_app.wardrobe.equip("head", "")
	await _wait_wall(0.4)
	var baseline := int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	_app.wardrobe.begin_preview("head", "cap")
	await _wait_wall(0.4)
	check("preview loads only its texture", int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)) >= baseline + 131072)
	_app.wardrobe.cancel_preview()
	await _wait_wall(0.4)
	check("cancel releases preview GPU texture", int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)) <= baseline + 4096)
	_app.wardrobe.equip("head", "cap")

func capture(label: String) -> Image:
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	var result: Image = _app.shell.companion.get_texture().get_image()
	result.save_png(output.path_join(label + ".png"))
	return result

func finish() -> void:
	_file.close()
	var failed := checks.filter(func(item: Dictionary): return not item.passed)
	var file := FileAccess.open(output.path_join("integration-results.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failed.size(), "failed": failed.size(), "stage": stage}, "\t"))
	file.close()
	_app.request_quit()

func run(app: Node) -> void:
	_app = app
	process_mode = Node.PROCESS_MODE_ALWAYS
	output = app.argument("--phase5-probe")
	stage = app.argument("--phase5-stage", "capture")
	DirAccess.make_dir_recursive_absolute(output)
	app.shell.companion.hide()
	app.shell.companion.unfocusable = true
	app.shell.companion.mouse_passthrough = true
	app.shell.companion.gui_disable_input = true
	app.shell.show_companion()
	_file = FileAccess.open(output.path_join("engine-samples.csv"), FileAccess.WRITE)
	_file.store_csv_line(["ticks_ms", "mode", "fps", "process_sec", "physics_sec", "engine_static_bytes", "nodes", "resources", "draw_calls", "texture_bytes", "render_bytes", "window_visible", "tree_paused", "render_loop", "physics_enabled", "presentation_live", "cache_count", "frames_drawn", "native_handle", "native_menu", "tray_visible", "world_seconds", "pinned_requested", "app_mode", "width", "height", "logical_width", "logical_height"])
	_next_record_ms = Time.get_ticks_msec() + 1000
	check("matching official release", not OS.is_debug_build() and Engine.get_version_info().string == "4.7.2-stable (official)")
	check("small transparent player default", app.shell.companion.content_scale_size == Vector2i(320, 144) and app.shell.companion.transparent and app.shell.companion.transparent_bg and not app.shell.chrome.visible)
	check("autonomous pet, no permanent care panel", app.presentation.room.pet.roaming and not app.presentation.controls.visible)
	if stage == "restart-resume":
		check("all equipped pieces restore from real process restart", app.wardrobe.data.equipped == {"head": "cap", "neck": "bandana", "body": "vest"})
		check("outfit layers restored", app.presentation.outfit.layers.head.visible and app.presentation.outfit.layers.neck.visible and app.presentation.outfit.layers.body.visible)
		finish()
		return
	if stage == "restart-save":
		for id: String in app.wardrobe.ITEMS: app.wardrobe.equip(app.wardrobe.ITEMS[id].slot, id)
		check("equipped pieces checkpoint", app._save_checkpoint())
		finish()
		return
	await _wait_wall(2)
	if stage == "capture":
		for id: String in app.wardrobe.ITEMS: app.wardrobe.equip(app.wardrobe.ITEMS[id].slot, id)
		var image_value := await capture("compact")
		var transparent := 0
		var visible_pixels := 0
		for y: int in range(0, image_value.get_height(), 4):
			for x: int in range(0, image_value.get_width(), 4):
				if image_value.get_pixel(x, y).a < 0.01: transparent += 1
				else: visible_pixels += 1
		check("compact framebuffer has actual transparent pixels", transparent > visible_pixels and image_value.get_pixel(0, image_value.get_height() - 1).a < 0.01)
		check("compact is rendered, not blank", visible_pixels > 100)
		app.set_mode(app.Mode.EXPANDED)
		await _wait_wall(1)
		await capture("wardrobe")
		check("care and wardrobe available on demand", app.shell.companion.content_scale_size == Vector2i(420, 320) and app.presentation.wardrobe_menu.visible and app.presentation.controls.visible)
		var bounds := Rect2(Vector2.ZERO, app.shell.stage.size)
		check("wardrobe fits inside stage", bounds.encloses(Rect2(app.presentation.wardrobe_menu.position, app.presentation.wardrobe_menu.size)))
		app.wardrobe.begin_preview("body", "")
		check("preview updates pet without changing save", not app.presentation.outfit.layers.body.visible and app.wardrobe.data.equipped.body == "vest")
		app.set_mode(app.Mode.COMPACT)
		check("closing menu cancels preview", app.wardrobe.preview.is_empty() and app.presentation.outfit.layers.body.visible)
		await preview_release_check()
		finish()
		return
	var span := clampf(float(app.argument("--phase5-sample", "60")), 30, 300)
	# Warm the same three pet pages in every costume stage.
	for page: String in ["motion", "expression", "sleep"]: app.catalog.acquire("shiba_" + page)
	for id: String in app.wardrobe.ITEMS: app.wardrobe.equip(app.wardrobe.ITEMS[id].slot, "")
	for label: String in ["bare", "cap", "bandana", "vest"]:
		if label != "bare": app.wardrobe.equip(app.wardrobe.ITEMS[label].slot, label)
		_mode = label + "_warmup"
		await _wait_wall(10)
		_mode = label + "_compact"
		await _wait_wall(span)
	app.set_mode(app.Mode.EXPANDED)
	_mode = "expanded_warmup"
	await _wait_wall(10)
	_mode = "expanded_full"
	await _wait_wall(span)
	_mode = "preview_cycles"
	await preview_release_check()
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for index: int in 100:
		app.wardrobe.begin_preview("head", "")
		app.wardrobe.cancel_preview()
		await get_tree().process_frame
	check("100 live previews keep nodes bounded", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) == nodes)
	check("preview texture cache bounded", app.catalog.cached_count() <= 7)
	for index: int in 100:
		app.wardrobe.equip("neck", "" if index % 2 == 0 else "bandana")
		await get_tree().process_frame
	check("100 equip changes keep nodes bounded", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) == nodes)
	app.wardrobe.begin_preview("head", "")
	app.set_mode(app.Mode.INACTIVE)
	_mode = "inactive_warmup"
	await _wait_wall(10)
	check("hidden releases wardrobe and previews", app.presentation == null and app.catalog.cached_count() == 0 and app.wardrobe.preview.is_empty())
	var frames := Engine.get_frames_drawn()
	var clock := float(app.care.data.clock)
	_mode = "inactive_tray"
	await _wait_wall(span)
	check("hidden draws no frames and runs no care ticks", Engine.get_frames_drawn() == frames and float(app.care.data.clock) == clock)
	app.shell.tray_menu.id_pressed.emit(0)
	check("equipped outfit survives hidden unload", app.presentation.outfit.layers.head.visible and app.presentation.outfit.layers.neck.visible and app.presentation.outfit.layers.body.visible)
	finish()
