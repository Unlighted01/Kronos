extends Node
const State = preload("res://exploration/ExplorationState.gd")
var view: Node
var state: RefCounted
var ledger: RefCounted
var wardrobe: RefCounted
var auto_enabled := true
var status := ""
var _age := 0
var _after := ""
signal changed

func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = 1
	timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	timer.timeout.connect(tick)
	add_child(timer)
	timer.start()
	bind_room()

func bind_room() -> void:
	view.room.interact_guard = cancel
	view.room.doorway_requested.connect(func(): request_room("room_garden" if state.data.current == "room_home" else "room_home"))
	if not state.data.pending.is_empty(): _approach()
	elif not _after.is_empty():
		var action := _after
		_after = ""
		view.room.director.request(action)
	status = "Exploring " + State.NAMES[state.data.current]
	changed.emit()

func request_room(destination: String, after := "") -> bool:
	if view.busy or not is_instance_valid(view.room): return false
	if destination == state.data.current: return cancel()
	if not ledger.cancel(): return false
	view.room.director.suspend()
	wardrobe.cancel_preview()
	state.snapshot(state.data.current, view.room.snapshot())
	if not state.request(destination, float(ledger.data.clock), after):
		status = state.error
		changed.emit()
		return false
	_after = after
	_approach()
	return true

func _approach() -> void:
	var room: Node = view.room
	room.director.externally_reserved = true
	room.pet.auto_choose_route = false
	room.pet.roaming = true
	room.pet.collision_mask = 1
	room.pet.go_to(5)
	room.art.highlighted = true
	room.art.queue_redraw()
	_age = 0
	status = "Heading to " + State.NAMES[state.data.pending.to]
	changed.emit()

func cancel() -> bool:
	if state.data.pending.is_empty(): return true
	if not state.cancel(float(ledger.data.clock)):
		status = state.error
		changed.emit()
		return false
	_after = ""
	if is_instance_valid(view.room):
		view.room.director.externally_reserved = false
		view.room.pet.auto_choose_route = true
		view.room.pet.collision_mask = 1 | 4
		view.room.pet.path.clear()
		view.room.art.highlighted = false
		view.room.art.queue_redraw()
	status = "Exploring " + State.NAMES[state.data.current]
	changed.emit()
	return true

func suspend() -> void:
	if is_instance_valid(view.room):
		view.room.director.suspend()
		state.snapshot(state.data.current, view.room.snapshot())
	state.suspend(float(ledger.data.clock))

func tick() -> void:
	if view.busy or not is_instance_valid(view.room) or state.read_only: return
	if not state.data.pending.is_empty():
		_age += 1
		var pet: Node = view.room.pet
		var door: Vector2 = view.room.layout.ANCHORS[5]
		if pet.is_on_floor() and absf(pet.position.x - door.x) < 7 and absf(pet.position.y - door.y) < 20:
			state.snapshot(state.data.current, view.room.snapshot())
			_after = str(state.data.pending.after)
			if not state.complete(int(state.data.pending.id), float(ledger.data.clock)):
				cancel()
		elif _age > 25:
			cancel()
			status = "Doorway route interrupted; exploring nearby"
			changed.emit()
		return
	if not auto_enabled or view.room.director.phase != "idle" or is_instance_valid(view.room.held): return
	if state.data.current == "room_garden" and (ledger.can_eat() or float(ledger.data.needs.energy) < 35):
		request_room("room_home", "feed" if ledger.can_eat() else "bed")
	elif float(ledger.data.clock) >= float(state.data.cooldown):
		request_room("room_garden" if state.data.current == "room_home" else "room_home")
