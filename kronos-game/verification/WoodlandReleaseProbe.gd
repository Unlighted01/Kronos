extends "res://verification/ReleaseProbe.gd"
var output := ""
var stage := "capture"
var _transition_file: FileAccess

func until(predicate: Callable, seconds := 30.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < deadline:
		if predicate.call(): return true
		await get_tree().process_frame
	return false

func capture(label: String) -> void:
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	var image: Image = _app.shell.companion.get_texture().get_image()
	image.save_png(output.path_join(label + ".png"))
	var clear := 0
	var filled := 0
	for y: int in range(0, image.get_height(), 4):
		for x: int in range(0, image.get_width(), 4):
			if image.get_pixel(x, y).a < 0.01: clear += 1
			else: filled += 1
	if _app.mode == _app.Mode.COMPACT: check(label + " remains truly transparent", clear > filled and filled > 80)

func fast_trip(destination: String) -> bool:
	var view: Node = _app.presentation
	view.explorer.auto_enabled = false
	if not view.explorer.request_room(destination): return false
	view.room.pet.position = view.room.layout.ANCHORS[5]
	view.room.pet.velocity = Vector2.ZERO
	view.room.pet.reset_physics_interpolation()
	for index: int in 4: await get_tree().physics_frame
	view.explorer.tick()
	return await until(func(): return is_instance_valid(_app.presentation.room) and not _app.presentation.busy and _app.exploration.data.current == destination, 8)

func finish() -> void:
	_file.close()
	if _transition_file != null: _transition_file.close()
	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	var file := FileAccess.open(output.path_join("integration-results.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failures.size(), "failed": failures.size(), "stage": stage, "trips": _app.exploration.data.trips, "current": _app.exploration.data.current}, "\t"))
	file.close()
	_app.request_quit()

func run(app: Node) -> void:
	_app = app
	process_mode = Node.PROCESS_MODE_ALWAYS
	output = app.argument("--phase7-probe")
	stage = app.argument("--phase7-stage", "capture")
	DirAccess.make_dir_recursive_absolute(output)
	app.shell.companion.hide()
	app.shell.companion.unfocusable = true
	app.shell.companion.mouse_passthrough = true
	app.shell.companion.gui_disable_input = true
	app.shell.show_companion()
	app.presentation.explorer.auto_enabled = false
	_file = FileAccess.open(output.path_join("engine-samples.csv"), FileAccess.WRITE)
	_file.store_csv_line(["ticks_ms", "mode", "fps", "process_sec", "physics_sec", "engine_static_bytes", "nodes", "resources", "draw_calls", "texture_bytes", "render_bytes", "window_visible", "tree_paused", "render_loop", "physics_enabled", "presentation_live", "cache_count", "frames_drawn", "native_handle", "native_menu", "tray_visible", "world_seconds", "pinned_requested", "app_mode", "width", "height", "logical_width", "logical_height"])
	_next_record_ms = Time.get_ticks_msec() + 1000
	check("official matching release", not OS.is_debug_build() and Engine.get_version_info().string == "4.7.2-stable (official)")
	check("small transparent default retained", app.shell.companion.content_scale_size == Vector2i(320, 144) and app.shell.companion.transparent and app.shell.companion.transparent_bg)
	if stage in ["restart-resume", "offline-resume"]:
		check("garden and discovery restore", app.exploration.data.current == "room_garden" and app.exploration.data.discovered.room_garden)
		check("one restored pet and room", app.presentation.find_children("*", "CharacterBody2D", true, false).size() == 1 and app.presentation.find_children("*", "SubViewport", true, false).size() == 1)
		check("costume and partial food restore", app.wardrobe.data.equipped.head == "cap" and int(app.care.data.bowl.remaining) == 2 and int(app.care.data.consumed) == 0)
		if stage == "offline-resume":
			var before := int(app.exploration.data.trips)
			app.exploration.reconcile(float(app.care.data.clock))
			check("offline outcome cannot replay", app.exploration.data.pending.is_empty() and int(app.exploration.data.trips) == before)
		finish()
		return
	for id: String in app.wardrobe.ITEMS: app.wardrobe.equip(app.wardrobe.ITEMS[id].slot, id)
	await _wait_wall(1)
	if stage in ["restart-save", "offline-save"]:
		app.care.data.needs.hunger = 100
		app.presentation.serve()
		check("restart fixture reaches partial berry", await until(func(): return int(app.care.data.bowl.get("remaining", 0)) == 2))
		if stage == "restart-save": check("restart fixture reaches garden", await fast_trip("room_garden"))
		else:
			app.presentation.explorer.request_room("room_garden")
			app.presentation.snapshot()
			check("offline departure is durable data", app.exploration.data.pending.phase == "offline")
		finish()
		return
	if stage == "capture":
		await _wait_wall(1)
		await capture("home-compact")
		var hidden_items: Array[CanvasItem] = []
		for node: Node in app.presentation.room.get_children():
			if node is CanvasItem and node.visible:
				hidden_items.append(node)
				node.hide()
		await get_tree().process_frame
		RenderingServer.force_draw(false)
		var empty_world: Image = app.presentation.viewport.get_texture().get_image()
		var empty := true
		for y: int in range(0, 180, 4):
			for x: int in range(0, 480, 4):
				empty = empty and empty_world.get_pixel(x, y).a < 0.01
		check("room draws no floor ramps or platforms", empty)
		for node: CanvasItem in hidden_items: node.show()
		for surface: String in ["light", "dark"]:
			var background := ColorRect.new()
			background.color = Color("f7f6f0" if surface == "light" else "262a2e")
			background.size = Vector2(320, 144)
			background.z_index = -100
			background.mouse_filter = Control.MOUSE_FILTER_IGNORE
			app.shell.companion.add_child(background)
			await get_tree().process_frame
			RenderingServer.force_draw(false)
			app.shell.companion.get_texture().get_image().save_png(output.path_join("home-on-" + surface + ".png"))
			background.queue_free()
			await get_tree().process_frame
		app.set_mode(app.Mode.EXPANDED)
		await _wait_wall(1)
		await capture("home-care")
		app.presentation.show_wardrobe(true)
		await _wait_wall(1)
		await capture("home-wardrobe")
		check("wardrobe fits its tab", Rect2(Vector2.ZERO, app.shell.stage.size).encloses(Rect2(app.presentation.wardrobe_menu.position, app.presentation.wardrobe_menu.size)))
		app.presentation.show_wardrobe(false)
		app.set_mode(app.Mode.COMPACT)
		app.exploration.data.cooldown = 0
		app.care.data.needs.fun = 100
		app.presentation.explorer.auto_enabled = true
		check("autonomy announces doorway intent", await until(func(): return not app.exploration.data.pending.is_empty(), 5))
		await capture("doorway-intent")
		check("autonomous route reaches garden", await until(func(): return app.exploration.data.current == "room_garden" and not app.presentation.busy))
		app.presentation.explorer.auto_enabled = false
		await _wait_wall(1)
		await capture("garden-compact")
		app.set_mode(app.Mode.EXPANDED)
		await _wait_wall(1)
		await capture("garden-menu")
		check("room selector and wardrobe fit", Rect2(Vector2.ZERO, app.shell.stage.size).encloses(Rect2(app.presentation.wardrobe_menu.position, app.presentation.wardrobe_menu.size)) and app.presentation.controls.get_combined_minimum_size().x <= app.shell.stage.size.x)
		app.presentation.explorer.request_room("room_home")
		check("garden doorway returns home", await until(func(): return app.exploration.data.current == "room_home" and not app.presentation.busy))
		finish()
		return
	var span := clampf(float(app.argument("--phase7-sample", "60")), 30, 300)
	# Warm menu/font and all shared pet pages before comparing room heaps.
	for page: String in ["motion", "expression", "sleep"]: app.catalog.acquire("shiba_" + page)
	app.set_mode(app.Mode.EXPANDED)
	app.presentation.show_wardrobe(true)
	await _wait_wall(3)
	app.presentation.show_wardrobe(false)
	app.set_mode(app.Mode.COMPACT)
	# Warm room/render-target allocation separately from the measured 100 swaps.
	_mode = "allocation_warmup"
	for index: int in 100:
		check("allocation warmup " + str(index), await fast_trip("room_garden" if app.exploration.data.current == "room_home" else "room_home"))
		await _wait_wall(0.1)
	for name: String in ["home_visible", "garden_visible", "menu_garden"]:
		if name == "garden_visible": check("garden sample entry", await fast_trip("room_garden"))
		if name == "menu_garden": app.set_mode(app.Mode.EXPANDED)
		_mode = name + "_warmup"
		await _wait_wall(10)
		_mode = name
		await _wait_wall(span)
	app.set_mode(app.Mode.COMPACT)
	_mode = "transition_checks"
	_transition_file = FileAccess.open(output.path_join("transition-samples.csv"), FileAccess.WRITE)
	_transition_file.store_csv_line(["index", "ticks_ms", "room", "nodes", "resources", "cache", "pets", "viewports", "old_art_cached"])
	for index: int in 100:
		var old_id: String = app.exploration.data.current
		var destination := "room_garden" if old_id == "room_home" else "room_home"
		check("streamed room " + str(index), await fast_trip(destination))
		await _wait_wall(0.1)
		var pets: int = app.presentation.find_children("*", "CharacterBody2D", true, false).size()
		var views: int = app.presentation.find_children("*", "SubViewport", true, false).size()
		var old_cached: bool = app.catalog._cache.has("art_" + old_id)
		check("one live room and no stale art " + str(index), pets == 1 and views == 1 and not old_cached and app.catalog.cached_count() <= 8)
		_transition_file.store_csv_line([str(index), str(Time.get_ticks_msec()), destination, str(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), str(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), str(app.catalog.cached_count()), str(pets), str(views), str(old_cached)])
		_transition_file.flush()
	for name: String in ["settled_home", "settled_garden"]:
		var destination := "room_home" if name == "settled_home" else "room_garden"
		if app.exploration.data.current != destination: check("settled sample entry " + destination, await fast_trip(destination))
		_mode = name + "_warmup"
		await _wait_wall(10)
		_mode = name
		await _wait_wall(span)
	check("no food or equipment effects from traversal", app.wardrobe.data.equipped == {"head": "cap", "neck": "bandana", "body": "vest"} and int(app.care.data.consumed) == 0)
	var target := "room_home" if app.exploration.data.current == "room_garden" else "room_garden"
	app.presentation.explorer.request_room(target)
	app.set_mode(app.Mode.INACTIVE)
	_mode = "inactive_warmup"
	await _wait_wall(10)
	check("hidden retains only room data", app.presentation == null and app.catalog.cached_count() == 0 and app.exploration.data.pending.phase == "offline")
	var frames := Engine.get_frames_drawn()
	var clock := float(app.care.data.clock)
	var trips := int(app.exploration.data.trips)
	_mode = "inactive_tray"
	await _wait_wall(span)
	check("hidden performs no unseen simulation", Engine.get_frames_drawn() == frames and float(app.care.data.clock) == clock and int(app.exploration.data.trips) == trips)
	app.shell.tray_menu.id_pressed.emit(0)
	check("scheduled hidden journey resolves once on return", app.exploration.data.current == target and app.exploration.data.pending.is_empty() and int(app.exploration.data.trips) == trips + 1)
	check("restoration has one safe pet", app.presentation.find_children("*", "CharacterBody2D", true, false).size() == 1 and app.presentation.room.pet.position.y <= 170)
	finish()
