extends SceneTree
var checks: Array = []

func _initialize() -> void:
	run.call_deferred()

func check(label: String, passed: bool) -> void:
	checks.append({"name": label, "passed": passed})
	if not passed:
		push_error(label)

func run() -> void:
	var gallery: Control = load("res://pet/gallery.tscn").instantiate()
	root.add_child(gallery)
	check("four shared-art review lanes", gallery._actors.size() == 4)
	gallery._selector.select(12)
	gallery._selector.item_selected.emit(12)
	check("clip selector controls every lane", gallery._actors.all(func(actor: Node): return actor.clip == "eat"))
	check("left lane mirrored", gallery._actors[2].facing_left and not gallery._actors[1].facing_left)
	check("silhouette has flat material", gallery._actors[3].material != null)
	gallery._speed.select(0)
	gallery._speed.item_selected.emit(0)
	check("quarter-speed control", gallery._actors.all(func(actor: Node): return is_equal_approx(actor.playback_speed, 0.25)))
	gallery._pause.button_pressed = true
	check("pause controls all timers", gallery._actors.all(func(actor: Node): return actor.paused and actor._clock.paused))
	gallery._sockets.button_pressed = true
	gallery._proxies.button_pressed = true
	check("attachment and proxy toggles", gallery._actors.all(func(actor: Node): return actor.show_sockets and actor.show_proxies))
	var buttons := gallery.find_children("*", "Button", true, false)
	for button: Button in buttons:
		if button.text == "Next pose":
			button.pressed.emit()
	check("step advances all paused poses", gallery._actors.all(func(actor: Node): return actor.frame_index == 1 and actor.paused))
	var old_id: int = gallery._actors[0].action_id
	for button: Button in buttons:
		if button.text.begins_with("Cancel action"):
			button.pressed.emit()
	check("cancel button selects idle", gallery._actors.all(func(actor: Node): return actor.clip == "idle"))
	check("cancel replaces action token", gallery._actors[0].action_id > old_id)
	gallery._pause.button_pressed = false
	check("resume releases timer pause", gallery._actors.all(func(actor: Node): return not actor.paused and not actor._clock.paused))
	var file: FileAccess
	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--test-output="):
			file = FileAccess.open(arg.substr(14), FileAccess.WRITE)
			file.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failures.size(), "failed": failures.size()}, "\t"))
			file.close()
	gallery.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
