extends SceneTree
const Room = preload("res://room/TestRoom.gd")
const Layout = preload("res://room/RoomLayout.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
var checks: Array = []
var trace: Array = []
var room: Room

func _initialize() -> void:
	run.call_deferred()

func check(label: String, value: bool) -> void:
	checks.append({"name": label, "passed": value})
	if not value: push_error(label)

func ticks(count: int) -> void:
	for index: int in count:
		await physics_frame

func run() -> void:
	room = Room.new()
	room.catalog = Catalog.new()
	root.add_child(room)
	room.pet.roaming = false
	room.pet.collision_mask = 1
	await ticks(5)
	check("fixed 60 Hz physics", Engine.physics_ticks_per_second == 60)
	check("spawn grounded", room.pet.is_on_floor() and absf(room.pet.position.y - 170) < 0.2)
	room.pet.set_manual(1)
	var start := room.pet.position.x
	await ticks(60)
	var distance := room.pet.position.x - start
	check("accelerated walk distance", distance > 55 and distance < 65)
	room.pet.set_manual(-1)
	await ticks(180)
	check("solid left wall", room.pet.position.x >= 16.8 and room.pet.position.x < 18)
	check("blocked walk stops pose", room.pet.actor.clip == "idle")
	room.pet.set_manual(0)
	room.pet.position = Vector2(80, 170)
	await ticks(4)
	var before_jumps := room.pet.jump_count
	room.pet.request_jump()
	var highest := 170.0
	for index: int in 85:
		await ticks(1)
		highest = minf(highest, room.pet.position.y)
	check("real jump arc", highest > 95 and highest < 103)
	check("one takeoff and grounded landing", room.pet.jump_count == before_jumps + 1 and room.pet.is_on_floor())
	check("no visual double jump offset", is_zero_approx(room.pet.actor._pose_lift()))
	room.pet.position = Vector2(355, 170)
	await ticks(4)
	room.pet.request_jump()
	var head_limit := 170.0
	for index: int in 70:
		await ticks(1)
		head_limit = minf(head_limit, room.pet.position.y)
	check("platform underside blocks head", head_limit >= 157 and room.pet.is_on_floor())
	room.pet.position = Layout.ANCHORS[0]
	room.pet.velocity = Vector2.ZERO
	room.pet.current_anchor = 0
	room.pet.roaming = true
	await ticks(5)
	for target: int in [1, 2, 3, 4, 5, 3, 2, 1, 0]:
		room.pet.go_to(target)
		var reached := false
		for step: int in 600:
			await ticks(1)
			if room.pet.current_anchor == target:
				reached = true
				break
		trace.append({"target": target, "reached": reached, "position": [room.pet.position.x, room.pet.position.y], "recoveries": room.pet.recovery_count})
		check("authored route reaches " + str(target), reached)
		if not reached: break
	check("route needs no recovery teleport", room.pet.recovery_count == 0)
	room.pet.set_manual(0)
	room.pet.position = Vector2(60, 170)
	var drops_ok := true
	for drop: int in 30:
		room.ball.reset_to(Vector2(105, 20 + drop % 3 * 15))
		await ticks(100)
		drops_ok = drops_ok and room.ball.position.is_finite() and room.ball.position.y <= 161.3 and room.ball.position.y > 80
	check("30 ball drops do not tunnel", drops_ok)
	room.ball.reset_to(Vector2(105, 80))
	await ticks(2)
	room.ball.begin_drag(room.ball.position)
	room.ball.update_drag(Vector2(260, 158))
	await ticks(45)
	check("drag sweeps against solid step", room.ball.position.x < 226.2 or room.ball.position.y < 129.2)
	room.ball.update_drag(Vector2(-10000, -10000))
	await ticks(40)
	check("drag target bounded to room", room.ball.position.x >= 8.9 and room.ball.position.y >= 8.9)
	room.ball.update_drag(Vector2(150, 50))
	await ticks(3)
	room.ball.end_drag()
	check("throw velocity capped", room.ball.linear_velocity.length() <= 240.1)
	await ticks(400)
	trace.append({"sleep_position": [room.ball.position.x, room.ball.position.y], "velocity": [room.ball.linear_velocity.x, room.ball.linear_velocity.y], "angular_velocity": room.ball.angular_velocity, "sleeping": room.ball.sleeping})
	check("toy settles and sleeps", room.ball.sleeping)
	check("sleeping toy has no script tick loop", not room.ball.is_physics_processing())
	room.ball.begin_drag(room.ball.position)
	room.pointer_up(false)
	# Directly held toys use end_drag; room pointer ownership is tested below.
	room.ball.end_drag(false)
	room.pointer_down(room.ball.position)
	check("pointer selects ball", room.held == room.ball and room.ball.dragging)
	room.pointer_up(false)
	check("cancel drag drops without throw", room.held == null and not room.ball.dragging and room.ball.linear_velocity == Vector2.ZERO)
	room.pet.collision_mask = 1 | 4
	room.crate.reset_to(Vector2(128, 158))
	room.ball.reset_to(Vector2(450, 50))
	room.pet.position = Vector2(60, 170)
	room.pet.set_manual(1)
	await ticks(110)
	check("Shiba nudges movable crate", room.crate.position.x > 130 and room.crate.position.is_finite())
	room.pet.set_manual(0)
	var frozen_position := room.pet.position
	paused = true
	await create_timer(0.1, true).timeout
	check("scene pause stops character", room.pet.position.is_equal_approx(frozen_position))
	paused = false
	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--test-output="):
			var file := FileAccess.open(arg.substr(14), FileAccess.WRITE)
			file.store_string(JSON.stringify({"checks": checks, "trace": trace, "passed": checks.size() - failures.size(), "failed": failures.size(), "walk_distance": distance, "jump_peak_y": highest, "physics_hz": Engine.physics_ticks_per_second}, "\t"))
			file.close()
	quit(0 if failures.is_empty() else 1)
