extends SceneTree
const Care = preload("res://care/CareLedger.gd")
const Room = preload("res://care/CareRoom.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
var checks: Array = []
var cases: Array = []

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for spot: Vector2 in [Vector2(108, 160), Vector2(355, 160), Vector2(260, 128), Vector2(355, 82), Vector2(425, 160), Vector2(210, 144)]:
		var model := Care.new()
		var room := Room.new()
		room.catalog = Catalog.new()
		room.ledger = model
		root.add_child(room)
		room.ball.reset_to(spot)
		for frame: int in 60: await physics_frame
		room.director.request("ball")
		for frame: int in 2400:
			if int(model.data.trust) > 0: break
			await physics_frame
		var passed := int(model.data.trust) == 1
		checks.append({"name": "ball access " + str(spot), "passed": passed})
		cases.append({"ball": [room.ball.position.x, room.ball.position.y], "pet": [room.pet.position.x, room.pet.position.y], "phase": room.director.phase, "anchor": room.pet.current_anchor, "path": room.pet.path.duplicate(), "passed": passed})
		if not passed: push_error("ball access " + str(spot))
		room.director.suspend()
		room.queue_free()
		await process_frame
	var failed := checks.filter(func(item: Dictionary): return not item.passed)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--test-output="):
			var file := FileAccess.open(arg.substr(14), FileAccess.WRITE)
			file.store_string(JSON.stringify({"checks": checks, "cases": cases, "passed": checks.size() - failed.size(), "failed": failed.size()}, "\t"))
			file.close()
	quit(0 if failed.is_empty() else 1)
