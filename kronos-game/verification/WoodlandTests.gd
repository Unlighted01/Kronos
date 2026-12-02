extends SceneTree
const View = preload("res://care/CareView.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
const Care = preload("res://care/CareLedger.gd")
const Outfit = preload("res://costumes/Wardrobe.gd")
const ThemeSource = preload("res://desktop/WoodlandTheme.gd")
var checks: Array = []

func _initialize() -> void:
	run.call_deferred()

func check(label: String, passed: bool) -> void:
	checks.append({"name": label, "passed": passed})
	if not passed: push_error(label)

func run() -> void:
	var view := View.new()
	view.catalog = Catalog.new()
	view.ledger = Care.new()
	view.wardrobe = Outfit.new()
	root.add_child(view)
	view.explorer.auto_enabled = false
	view.resize(Vector2(320, 144))
	check("Home has only invisible boundary colliders", view.room.layout.SOLIDS.size() == 4)
	check("all Home waypoints share one ground level", view.room.layout.ANCHORS.all(func(point: Vector2): return point.y == 170))
	check("Home atlas bounded to half MiB RGBA8", view.room.art.texture.get_size() == Vector2(512, 256))
	var image: Image = view.room.art.texture.get_image()
	var door: Rect2 = view.room.art.source(0)
	check("doorway opening has true alpha", image.get_pixelv(Vector2i(door.get_center())).a < 0.01)
	check("compact care paper is absent", not view.backdrop.visible and not view.tabs.visible)
	check("idle Home label does not cover desktop", not view.location.visible)
	var buttons := view.toolbar.find_children("*", "Button", true, false)
	check("compact buttons have accessible names and focus", buttons.all(func(button: Button): return not button.accessibility_name.is_empty() and button.focus_mode == Control.FOCUS_ALL))
	view.resize(Vector2(420, 288))
	check("Care opens without wardrobe table", view.controls.visible and not view.wardrobe_menu.visible)
	check("room selector stays with menu tabs", view.room_picker.get_parent() == view.tabs)
	view.show_wardrobe(true)
	check("Wardrobe replaces Care panel", view.wardrobe_menu.visible and not view.controls.visible)
	await process_frame
	check("room selector remains visible in Wardrobe tab", view.room_picker.is_visible_in_tree())
	check("room selector fits menu tabs", Rect2(Vector2.ZERO, Vector2(420, 288)).encloses(Rect2(view.room_picker.global_position, view.room_picker.size)))
	check("wardrobe content fits menu bounds", Rect2(Vector2.ZERO, Vector2(420, 288)).encloses(Rect2(view.wardrobe_menu.position, view.wardrobe_menu.size)))
	view.wardrobe.begin_preview("head", "cap")
	view.show_wardrobe(false)
	check("switching back to care discards try-on", view.wardrobe.preview.is_empty())
	var baseline := get_processed_tweens().size()
	for index: int in 20: view.room.art.nudge_plant()
	await process_frame
	check("repeated fern touches retain at most one tween", get_processed_tweens().filter(func(tween: Tween): return tween.is_running()).size() <= baseline + 1)
	for index: int in 40: await physics_frame
	check("fern returns to rest without perpetual animation", absf(view.room.art.plant_angle) < 0.001 and not view.room.art._sway.is_running())
	var light := ThemeSource.PAPER.srgb_to_linear().get_luminance()
	var dark := ThemeSource.INK.srgb_to_linear().get_luminance()
	check("shared paper and ink meet text contrast", (light + 0.05) / (dark + 0.05) >= 4.5)
	view.explorer.request_room("room_garden")
	for index: int in 1800:
		if not view.busy and view.exploration.data.current == "room_garden": break
		await physics_frame
	check("flat doorway route still reaches garden", view.exploration.data.current == "room_garden" and not view.busy)
	check("garden also has no elevated collision geometry", view.room.layout.SOLIDS.size() == 4 and view.room.layout.ANCHORS.all(func(point: Vector2): return point.y == 170))
	check("Home art unloads on room change", not view.catalog._cache.has("art_room_home") and view.catalog._cache.has("art_room_garden"))
	view.snapshot()
	view.queue_free()
	await process_frame
	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--test-output="):
			var file := FileAccess.open(arg.substr(14), FileAccess.WRITE)
			file.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failures.size(), "failed": failures.size()}, "\t"))
			file.close()
	quit(0 if failures.is_empty() else 1)
