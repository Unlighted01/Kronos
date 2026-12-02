extends SceneTree
const State = preload("res://exploration/ExplorationState.gd")
const Care = preload("res://care/CareLedger.gd")
const Wardrobe = preload("res://costumes/Wardrobe.gd")
const View = preload("res://care/CareView.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
const Format = preload("res://core/StateFormat.gd")
const Repo = preload("res://core/SaveRepository.gd")
var checks: Array = []
var samples: Array = []
var view: View
var state: RefCounted
var care: RefCounted
var wardrobe: RefCounted

func _initialize() -> void:
	run.call_deferred()

func check(label: String, passed: bool) -> void:
	checks.append({"name": label, "passed": passed})
	if not passed: push_error(label)

func wait_for(predicate: Callable, frames := 2400) -> bool:
	for index: int in frames:
		if predicate.call(): return true
		await physics_frame
	return false

func at_door(destination: String) -> bool:
	if not view.explorer.request_room(destination): return false
	view.room.pet.position = view.room.layout.ANCHORS[5]
	view.room.pet.velocity = Vector2.ZERO
	view.room.pet.reset_physics_interpolation()
	for index: int in 4: await physics_frame
	view.explorer.tick()
	return await wait_for(func(): return not view.busy and state.data.current == destination and is_instance_valid(view.room), 120)

func run() -> void:
	var output := ""
	var profile := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--test-output="): output = arg.substr(14)
		if arg.begins_with("--test-root="): profile = arg.substr(12)
	var model := State.new()
	check("fresh exploration valid", State.valid(model.data))
	check("unknown destination rejected", not model.request("missing", 0))
	check("same room does not create trip", not model.request("room_home", 0) and int(model.data.next_trip) == 1)
	model.writer = func(_candidate: Dictionary): return false
	check("failed journey write leaves state unchanged", not model.request("room_garden", 0) and model.data.pending.is_empty() and int(model.data.next_trip) == 1)
	model.writer = Callable()
	model.request("room_garden", 0)
	var token := int(model.data.pending.id)
	check("duplicate destination reuses journey", model.request("room_garden", 0) and int(model.data.pending.id) == token and int(model.data.next_trip) == 2)
	check("stale token cannot transfer", not model.complete(token + 10, 1))
	check("transfer commits discovery and safe arrival", model.complete(token, 15) and model.data.discovered.room_garden and model.data.states.room_garden.pet == [55.0, 170.0])
	check("completed trip cannot replay", not model.complete(token, 16) and int(model.data.trips) == 1)
	var offline := State.new()
	offline.request("room_garden", 0)
	offline.suspend(0)
	var early := State.new(offline.data)
	check("short hide resumes an approach", early.reconcile(5) and early.data.current == "room_home" and early.data.pending.phase == "approach")
	check("due hidden journey resolves once in data", offline.reconcile(30) and offline.data.current == "room_garden" and not offline.reconcile(31) and int(offline.data.trips) == 1)
	var bad := State.fresh()
	bad.states.room_garden.ball[0] = NAN
	check("nonfinite room positions rejected", not State.valid(bad))
	bad = State.fresh()
	bad.states.room_garden.ball_id = "room_home_ball"
	check("cross-room object identity rejected", not State.valid(bad))
	state = State.new()
	care = Care.new()
	wardrobe = Wardrobe.new()
	for id: String in Wardrobe.ITEMS: wardrobe.equip(Wardrobe.ITEMS[id].slot, id)
	view = View.new()
	view.catalog = Catalog.new()
	view.ledger = care
	view.wardrobe = wardrobe
	view.exploration = state
	root.add_child(view)
	view.resize(Vector2(320, 144))
	view.explorer.auto_enabled = false
	check("home scene has isolated physics world", view.viewport.world_2d != root.world_2d and view.room.room_id == "room_home")
	care.data.needs.hunger = 100
	view.serve()
	check("fixture reaches partial meal", await wait_for(func(): return int(care.data.bowl.get("remaining", 0)) == 2))
	var food_id := int(care.data.bowl.id)
	var old_director: Node = view.room.director
	var old_pose: int = old_director.pose_id
	view.explorer.request_room("room_garden")
	old_director._animation_event("swallow", old_pose)
	check("transition cancels stale feeding callback", int(care.data.bowl.remaining) == 2 and care.data.active.is_empty())
	var old_pet: Node = view.room.pet
	check("door handoff loads garden", await at_door("room_garden"))
	check("old pet freed before replacement", not is_instance_valid(old_pet))
	check("garden uses mirrored flat routes", view.room.layout.ANCHORS[0] == Vector2(420, 170) and view.room.layout.ANCHORS[4] == Vector2(125, 170))
	check("home page evicted and garden page loaded", not view.catalog._cache.has("art_room_home") and view.catalog._cache.has("art_room_garden"))
	check("garden has no home bowl/bed interactions", not view.room.props.show_home and view.room.props.hit(Vector2(180, 160)) == "")
	for index: int in 130: await physics_frame
	check("home food is not consumed in garden", int(care.data.bowl.id) == food_id and int(care.data.bowl.remaining) == 2 and int(care.data.consumed) == 0)
	wardrobe.begin_preview("head", "")
	check("return home restores preview and room", await at_door("room_home") and wardrobe.preview.is_empty() and wardrobe.data.equipped.head == "cap")
	check("partial home meal completes once after return", await wait_for(func(): return int(care.data.consumed) == 1))
	check("same food unit retained across rooms", int(care.data.bowl.id) == food_id and int(care.data.bowl.remaining) == 0 and int(care.data.trust) == 3)
	view.room.pointer_down(view.room.ball.position)
	check("fixture holds room ball", is_instance_valid(view.room.held))
	view.explorer.request_room("room_garden")
	check("door approach releases dragged ball", not is_instance_valid(view.room.held))
	view.explorer.cancel()
	await wait_for(func(): return view.room.director.phase == "idle", 300)
	care.data.needs.energy = 100
	care.data.needs.fun = 100
	care.data.cooldowns.bed = float(care.data.clock) + 60
	var base_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var all_transitions := true
	for index: int in 100:
		var destination := "room_garden" if state.data.current == "room_home" else "room_home"
		all_transitions = await at_door(destination) and all_transitions
		samples.append({"index": index, "room": state.data.current, "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "cache": view.catalog.cached_count(), "pets": view.find_children("*", "CharacterBody2D", true, false).size(), "viewports": view.find_children("*", "SubViewport", true, false).size()})
	check("100 room transitions finish", all_transitions)
	check("100 transitions keep one pet and viewport", samples.all(func(item: Dictionary): return item.pets == 1 and item.viewports == 1))
	check("100 transitions keep nodes bounded", samples.all(func(item: Dictionary): return item.nodes <= base_nodes))
	check("room/content cache remains at eight pages or fewer", samples.all(func(item: Dictionary): return item.cache <= 8))
	check("food trust and all equipment survive 100 switches", int(care.data.consumed) == 1 and int(care.data.trust) == 3 and wardrobe.data.equipped == {"head": "cap", "neck": "bandana", "body": "vest"})
	# Unlike the allocation loop above, these journeys traverse the actual route.
	view.room.director.cancel()
	view.room.pet.position = view.room.layout.ANCHORS[0]
	view.room.pet.current_anchor = 0
	view.room.pet.velocity = Vector2.ZERO
	state.data.cooldown = 0
	view.explorer.auto_enabled = true
	check("autonomy announces room intent before departure", await wait_for(func(): return not state.data.pending.is_empty(), 180) and state.data.current == "room_home")
	check("autonomous pet walks to garden doorway", await wait_for(func(): return state.data.current == "room_garden" and not view.busy, 2400))
	view.explorer.auto_enabled = false
	view.room.director.cancel()
	view.room.pet.position = view.room.layout.ANCHORS[0]
	view.room.pet.current_anchor = 0
	view.room.pet.velocity = Vector2.ZERO
	view.room.pet.go_to(4)
	check("garden far ground waypoint reachable", await wait_for(func(): return view.room.pet.current_anchor == 4 and view.room.pet.is_on_floor(), 1800))
	view.explorer.request_room("room_home")
	check("garden doorway returns home from far ground waypoint", await wait_for(func(): return state.data.current == "room_home" and not view.busy, 2400))
	if not profile.is_empty():
		var saved := Format.fresh(1000)
		saved.care = care.data.duplicate(true)
		saved.wardrobe = wardrobe.data.duplicate(true)
		saved.exploration = state.data.duplicate(true)
		saved.pet.room_id = state.data.current
		for id: String in State.IDS: saved.rooms[id] = {"discovered": state.data.discovered[id]}
		var repo := Repo.new(profile)
		var expected: Dictionary = JSON.parse_string(JSON.stringify(saved))
		check("rooms objects and outfit survive disk reload", repo.save_state(saved) == OK and repo.load_state(1000).state.exploration == expected.exploration and repo.load_state(1000).state.wardrobe == expected.wardrobe)
		var old := saved.duplicate(true)
		old.erase("exploration")
		old.pet.room_id = "room_home"
		old.rooms.erase("room_garden")
		check("schema 3 migration preserves care/outfit", Format.migrate_v3(old).care == old.care and Format.migrate_v3(old).wardrobe == old.wardrobe and State.valid(Format.migrate_v3(old).exploration))
	view.snapshot()
	view.queue_free()
	await process_frame
	var failed := checks.filter(func(item: Dictionary): return not item.passed)
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "samples": samples, "passed": checks.size() - failed.size(), "failed": failed.size()}, "\t"))
	file.close()
	quit(0 if failed.is_empty() else 1)
