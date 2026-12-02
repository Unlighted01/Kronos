extends SceneTree
const Room = preload("res://room/TestRoom.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
var visited: Dictionary = {}

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var room := Room.new()
	room.catalog = Catalog.new()
	root.add_child(room)
	room.pet._random.seed = 4490
	room.pet.reached_anchor.connect(func(index: int): visited[index] = true)
	var valid := true
	var max_ball_speed := 0.0
	var max_floor_penetration := 0.0
	var first_violation: Dictionary = {}
	var start_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for index: int in 36000:
		await physics_frame
		valid = valid and room.pet.position.is_finite() and room.pet.position.x >= 16.5 and room.pet.position.x <= 463.5 and room.pet.position.y >= 65.5 and room.pet.position.y <= 170.5
		valid = valid and room.ball.position.is_finite() and room.ball.position.x >= 8.5 and room.ball.position.x <= 471.5 and room.ball.position.y <= 170
		max_floor_penetration = maxf(max_floor_penetration, room.ball.position.y + 9 - 170)
		max_ball_speed = maxf(max_ball_speed, room.ball.linear_velocity.length())
		if not valid and first_violation.is_empty():
			first_violation = {"tick": index, "pet": [room.pet.position.x, room.pet.position.y], "ball": [room.ball.position.x, room.ball.position.y]}
	var checks := [
		{"name": "ten simulated minutes stay in room bounds", "passed": valid},
		{"name": "all six authored perches visited with toys present", "passed": visited.size() == 6},
		{"name": "no actor node growth", "passed": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) == start_nodes},
		{"name": "ball speed remains bounded", "passed": max_ball_speed <= 301},
		{"name": "transient floor contact slop below 3.5 pixels", "passed": max_floor_penetration < 3.5},
		{"name": "no route recovery needed", "passed": room.pet.recovery_count == 0}
	]
	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--test-output="):
			var file := FileAccess.open(arg.substr(14), FileAccess.WRITE)
			file.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failures.size(), "failed": failures.size(), "visited": visited.keys(), "max_ball_speed": max_ball_speed, "max_floor_penetration": max_floor_penetration, "recoveries": room.pet.recovery_count, "first_violation": first_violation, "end": {"pet": [room.pet.position.x, room.pet.position.y], "path": room.pet.path, "jumps": room.pet.jump_count, "stuck": room.pet._stuck}}, "\t"))
			file.close()
	quit(0 if failures.is_empty() else 1)
