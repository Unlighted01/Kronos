extends SceneTree
const View = preload("res://room/RoomView.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
const Shell = preload("res://desktop/DesktopShell.gd")
var checks: Array = []

func _initialize() -> void:
	run.call_deferred()

func check(label: String, valid: bool) -> void:
	checks.append({"name": label, "passed": valid})
	if not valid: push_error(label)

func key(view: Node, code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	view.handle_key(event)

func run() -> void:
	var catalog := Catalog.new()
	var view := View.new()
	view.catalog = catalog
	root.add_child(view)
	view.resize(Vector2(456, 176))
	check("isolated physics space", view.viewport.world_2d.space != root.world_2d.space)
	check("compact center maps correctly", view.room_point(view._display_rect.get_center()).distance_to(Vector2(240, 90)) < 0.001)
	var position_before := view.room.pet.position
	view.resize(Vector2(744, 368))
	check("resize keeps fixed world size", view.viewport.size == Vector2i(480, 180))
	check("resize does not move pet", view.room.pet.position == position_before)
	check("expanded center maps correctly", view.room_point(view._display_rect.get_center()).distance_to(Vector2(240, 90)) < 0.001)
	key(view, KEY_A, true)
	check("left input takes manual ownership", view.room.pet.manual_direction == -1 and not view.room.pet.roaming)
	key(view, KEY_D, true)
	check("opposite keys cancel", view.room.pet.manual_direction == 0)
	key(view, KEY_A, false)
	check("remaining held key keeps movement", view.room.pet.manual_direction == 1)
	view.release_controls()
	check("focus loss clears all keys", view.room.pet.manual_direction == 0 and not view._left and not view._right)
	key(view, KEY_T, true)
	check("roam shortcut restores autonomy", view.room.pet.roaming)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = view._display_rect.position + view.room.ball.position * view._display_rect.size / Vector2(480, 180)
	view.handle_pointer(click)
	check("scaled pointer picks ball", view.room.held == view.room.ball and view.room.ball.dragging)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(-100, -100)
	view.handle_pointer(motion)
	check("leaving viewport cancels drag", view.room.held == null and not view.room.ball.dragging)
	view.room.pointer_down(view.room.ball.position)
	click.pressed = false
	view.handle_key(click)
	check("window-level mouse release ends drag", view.room.held == null)
	view.room.pet.position = Vector2(90, 120)
	view.room.pet.velocity = Vector2(64, -100)
	view.room.pointer_down(view.room.ball.position)
	var snapshot: Dictionary = view.snapshot()
	check("snapshot cancels held toy", not view.room.ball.dragging and view.room.held == null)
	var old_world := view.room
	view.queue_free()
	await process_frame
	check("old physics world is freed", not is_instance_valid(old_world))
	catalog.release_all()
	view = View.new()
	view.catalog = catalog
	view.snapshot_seed = snapshot
	root.add_child(view)
	check("snapshot restores pet position", view.room.pet.position.distance_to(Vector2(90, 120)) < 0.001)
	check("restore starts with safe velocities", view.room.pet.velocity == Vector2.ZERO and view.room.ball.linear_velocity == Vector2.ZERO)
	view.room.pet.roaming = false
	for index: int in 60: await physics_frame
	check("restored airborne pet lands safely", view.room.pet.is_on_floor() and view.room.pet.position.y <= 170.2)
	var shell := Shell.new()
	root.add_child(shell)
	shell.build()
	var jump_key := InputEventKey.new()
	jump_key.keycode = KEY_SPACE
	jump_key.pressed = true
	shell._window_input(jump_key)
	check("game keys cannot activate a focused header button", shell.companion.is_input_handled())
	shell.queue_free()
	var failed := checks.filter(func(item: Dictionary): return not item.passed)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--test-output="):
			var file := FileAccess.open(arg.substr(14), FileAccess.WRITE)
			file.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failed.size(), "failed": failed.size()}, "\t"))
			file.close()
	quit(0 if failed.is_empty() else 1)
