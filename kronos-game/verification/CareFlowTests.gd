extends SceneTree
const Care = preload("res://care/CareLedger.gd")
const Room = preload("res://care/CareRoom.gd")
const View = preload("res://care/CareView.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
var checks: Array = []
var ledger: Care
var room: Room
var history: Array = []

func _initialize() -> void:
	run.call_deferred()

func check(label: String, value: bool) -> void:
	checks.append({"name": label, "passed": value})
	if not value: push_error(label)

func wait_for(predicate: Callable, count := 2400) -> bool:
	for index: int in count:
		if predicate.call(): return true
		await physics_frame
	return false

func tick(count: int) -> void:
	for index: int in count: await physics_frame

func create_room() -> void:
	room = Room.new()
	room.catalog = Catalog.new()
	room.ledger = ledger
	root.add_child(room)
	room.pet._random.seed = 41

func run() -> void:
	ledger = Care.new()
	create_room()
	check("autonomous pet is default", room.pet.roaming)
	check("single bounded prop page", room.props.texture.get_width() == 512 and room.props.texture.get_height() == 512)
	room.pet.current_anchor = 0
	room.pet.position = Vector2(90, 170)
	room.pet.go_to(0)
	check("request returns to last anchor after leaving it", room.pet.path == [0])
	room.director.request("bed")
	check("care route owns destination until arrival", not room.pet.auto_choose_route and room.pet.path == [0])
	room.director.cancel()
	check("released care route resumes autonomous choices", room.pet.auto_choose_route and room.pet.roaming)
	for food: String in ["berry", "porridge", "water"]:
		ledger.data.needs.hunger = 100
		ledger.data.needs.thirst = 100
		var before := int(ledger.data.consumed)
		check("serve " + food, ledger.prepare(food))
		room.director.request("feed")
		var id := int(ledger.data.active.get("id", 0))
		for repeat: int in 5: room.director.request("feed")
		check("repeated clicks share one action " + food, int(ledger.data.active.get("id", 0)) == id)
		var completed := await wait_for(func(): return int(ledger.data.consumed) == before + 1)
		history.append({"food": food, "completed": completed, "phase": room.director.phase, "status": room.director.status, "active": ledger.data.active.duplicate(true), "position": [room.pet.position.x, room.pet.position.y]})
		check("animated consumption completes " + food, completed)
		check("one unit consumed " + food, int(ledger.data.bowl.remaining) == 0 and int(ledger.data.consumed) == before + 1)
		await wait_for(func(): return room.director.phase == "idle", 240)
	check("three food preferences reward once", int(ledger.data.trust) == 6)
	ledger.data.needs.hunger = 0
	ledger.prepare("berry")
	var count_before := int(ledger.data.consumed)
	room.director.request("feed")
	await tick(100)
	check("refusal leaves portion available", int(ledger.data.consumed) == count_before and int(ledger.data.bowl.remaining) == 3)
	await wait_for(func(): return room.director.phase == "idle", 120)
	ledger.data.needs.hunger = 100
	room.director.request("feed")
	var partial := await wait_for(func(): return int(ledger.data.bowl.remaining) == 2)
	check("bite progression becomes durable partial state", partial)
	var unit := int(ledger.data.bowl.id)
	var token := room.director.pose_id
	room.director._animation_event("swallow", token)
	check("duplicate animation cue is ignored", int(ledger.data.bowl.remaining) == 2 and room.director.phase == "act")
	room.director.suspend()
	room.director._animation_event("swallow", token)
	check("suspended action cannot consume", int(ledger.data.bowl.remaining) == 2 and ledger.data.active.is_empty())
	var saved := ledger.data.duplicate(true)
	room.queue_free()
	await process_frame
	ledger = Care.new(saved)
	create_room()
	check("reload retains food unit and portions", int(ledger.data.bowl.id) == unit and int(ledger.data.bowl.remaining) == 2)
	var resumed := await wait_for(func(): return int(ledger.data.consumed) == count_before + 1)
	check("autonomy resumes partial meal once", resumed)
	await wait_for(func(): return room.director.phase == "idle", 240)
	var trust_before := int(ledger.data.trust)
	room.director.request("bed")
	var slept := await wait_for(func(): return room.director.phase == "sleeping")
	check("pet approaches and curls in bed", slept)
	var nap_id := int(ledger.data.active.get("id", 0))
	room.director.request("bed")
	check("repeated nap is not a second action", int(ledger.data.active.get("id", 0)) == nap_id)
	await tick(30)
	check("sleep stays aligned inside cushion", absf(room.pet.actor.position.y + 10) < 0.1)
	await wait_for(func(): return room.director.phase == "idle", 1200)
	check("sleep wakes and rewards once", int(ledger.data.trust) == trust_before + 1 and is_zero_approx(room.pet.actor.position.y))
	trust_before = int(ledger.data.trust)
	room.ball.reset_to(Vector2(108, 160)) # Between approach perches: chasing must close the final gap.
	ledger.data.needs.fun = 0
	room.director.request("ball")
	var played := await wait_for(func(): return int(ledger.data.trust) == trust_before + 1, 2400)
	check("pet chases nudges and reacts to ball", played)
	check("play cooldown prevents repeat rewards", ledger.begin("ball") == 0)
	room.director.suspend()
	room.queue_free()
	await process_frame
	var view := View.new()
	view.catalog = Catalog.new()
	view.ledger = ledger
	root.add_child(view)
	view.resize(Vector2(456, 216))
	var event := InputEventKey.new()
	event.keycode = KEY_D
	event.pressed = true
	view.handle_key(event)
	check("production movement keys do not take over pet", view.room.pet.roaming and view.room.pet.manual_direction == 0)
	var movement_buttons := 0
	for button: Button in view.controls.find_children("*", "Button", true, false):
		if button.text in ["Left", "Right", "Jump", "Roam"]: movement_buttons += 1
	check("manual movement UI is absent in care mode", movement_buttons == 0)
	check("care view scales pointer correctly", view.room_point(view._display_rect.get_center()).distance_to(Vector2(240, 90)) < 0.01)
	var failed := checks.filter(func(item: Dictionary): return not item.passed)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--test-output="):
			var file := FileAccess.open(arg.substr(14), FileAccess.WRITE)
			file.store_string(JSON.stringify({"checks": checks, "history": history, "passed": checks.size() - failed.size(), "failed": failed.size()}, "\t"))
			file.close()
	quit(0 if failed.is_empty() else 1)
