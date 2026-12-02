extends Node
const Layout = preload("res://room/RoomLayout.gd")
const Cue = preload("res://care/FoodCue.gd")
signal changed
var room: Node
var ledger: RefCounted
var status := "Exploring the woodland"
var phase := "idle"
var externally_reserved := false
var kind := ""
var action_id := 0
var pose_id := 0
var expected := 0
var food_id := 0
var food_kind := ""
var _meal_done := false
var cue: Cue
var _age := 0
var _nap_left := 0
var _pending := ""
var _lift: Tween

func _ball_anchor(point: Vector2) -> int:
	var best: int = room.layout.nearest(point)
	var distance := INF
	for index: int in room.layout.ANCHORS.size():
		var anchor: Vector2 = room.layout.ANCHORS[index]
		# Compare the ball's support height, not just distance to the ledge above it.
		if absf(anchor.y - (point.y + 9)) > 26: continue
		var candidate := anchor.distance_squared_to(point)
		if candidate < distance:
			best = index
			distance = candidate
	return best

func _ready() -> void:
	cue = Cue.new()
	cue.props = room.props
	room.pet.actor.attach(cue, "face")
	cue.hide()
	room.pet.actor.animation_event.connect(_animation_event)
	room.pet.actor.animation_finished.connect(_animation_finished)
	ledger.cancel() # A process restart never replays an old in-flight action.
	room.pet.roaming = true
	var clock := Timer.new()
	clock.wait_time = 1.0
	clock.process_callback = Timer.TIMER_PROCESS_PHYSICS
	clock.timeout.connect(tick)
	add_child(clock)
	clock.start()

func _say(text_value: String) -> void:
	status = text_value
	room.props.refresh()
	changed.emit()

func request(value: String) -> bool:
	if value not in ["bed", "ball", "feed"]: return false
	if phase == "sleeping":
		if value == "bed": return true
		_pending = value
		wake()
		return true
	if value == kind and phase not in ["idle", "react", "waking"]: return true
	cancel()
	ledger.room_snapshot(room.snapshot())
	var id: int = ledger.begin(value)
	if id == 0:
		if value == "feed" and not ledger.read_only:
			phase = "react"
			room.pet.roaming = false
			room.pet.interaction_lock = true
			room.pet.path.clear()
			_play("turn")
		_say(ledger.last_error if not ledger.last_error.is_empty() else "A little rest before doing that again")
		return false
	action_id = id
	kind = value
	phase = "approach"
	_age = 0
	room.pet.roaming = true
	room.pet.manual_direction = 0
	room.pet.auto_choose_route = false
	room.pet.collision_mask = 1
	var target := 0 if value == "bed" else 1 if value == "feed" else _ball_anchor(room.ball.position)
	room.pet.go_to(target)
	_say("Heading to bed" if value == "bed" else "Coming for a taste" if value == "feed" else "Going to play")
	return true

func cancel() -> void:
	ledger.cancel()
	phase = "idle"
	kind = ""
	action_id = 0
	pose_id = 0
	if is_instance_valid(_lift): _lift.kill()
	room.pet.actor.position = Vector2.ZERO
	room.pet.interaction_lock = false
	room.pet.collision_mask = 1 | 4
	room.pet.roaming = true
	room.pet.manual_direction = 0
	room.pet.auto_choose_route = true
	room.pet.approach_direction = 0
	room.pet.path.clear()
	room.pet.actor.play("idle")
	cue.clear()
	room.props.refresh()

func suspend() -> void:
	_pending = ""
	cancel()
	room.pointer_up(false)
	ledger.room_snapshot(room.snapshot())

func wake() -> void:
	if phase != "sleeping": return
	ledger.cancel()
	phase = "waking"
	if is_instance_valid(_lift): _lift.kill()
	_lift = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_lift.tween_property(room.pet.actor, "position:y", 0.0, 0.25)
	_play("wake")
	_say("A good stretch")

func tick() -> void:
	ledger.advance(1.0, phase == "sleeping")
	changed.emit()
	if externally_reserved: return
	if phase == "idle":
		if not ledger.data.active.is_empty() and not ledger.cancel():
			_say(ledger.last_error)
			return
		if ledger.can_eat(): request("feed")
		elif float(ledger.data.needs.energy) < 35 or float(ledger.data.clock) > float(ledger.data.cooldowns.bed) + 180:
			request("bed")
		elif float(ledger.data.needs.fun) < 45 and float(ledger.data.clock) >= float(ledger.data.cooldowns.ball) and not room.ball.dragging:
			request("ball")
		return
	if phase == "approach":
		_age += 1
		var target: Vector2 = room.layout.ANCHORS[0] if kind == "bed" else room.layout.ANCHORS[1] if kind == "feed" else room.ball.position
		var near: bool = room.pet.position.distance_to(target) < 42 if kind == "ball" else absf(room.pet.position.x - target.x) < 8 and absf(room.pet.position.y - target.y) < 14
		if room.pet.is_on_floor() and near:
			if not ledger.phase(action_id, "reserve") or not ledger.phase(action_id, "anticipate"):
				cancel()
				_say(ledger.last_error)
				return
			phase = "anticipate"
			room.pet.path.clear()
			room.pet.roaming = false
			room.pet.interaction_lock = true
			room.pet.collision_mask = 1
			room.pet.velocity.x = 0
			if kind == "feed": room.pet.actor.set_facing(false)
			_play("food_look" if kind == "feed" else "sit")
			if kind != "feed": _begin_act()
		elif _age > 20:
			cancel()
			_say("Trying another way in a moment")
		elif kind == "ball":
			var anchor := _ball_anchor(target)
			if room.pet.is_on_floor() and (not room.pet.path.is_empty() and room.pet.path.back() != anchor):
				room.pet.current_anchor = room.layout.nearest(room.pet.position)
				room.pet.approach_direction = 0
				room.pet.go_to(anchor)
			elif room.pet.path.is_empty() and absf(room.pet.position.y - target.y) < 40:
				room.pet.approach_direction = signf(target.x - room.pet.position.x)
			elif room.pet.path.is_empty():
				room.pet.approach_direction = 0
				room.pet.go_to(anchor)
	elif phase == "sleeping":
		_nap_left -= 1
		if _nap_left <= 0:
			if ledger.finish(action_id): wake()
			else:
				cancel()
				_say(ledger.last_error)

func _play(clip: String) -> void:
	room.pet.actor.play(clip)
	pose_id = room.pet.actor.action_id

func _begin_act() -> void:
	if not ledger.phase(action_id, "act"):
		cancel()
		_say(ledger.last_error)
		return
	phase = "act"
	if kind == "feed":
		food_id = int(ledger.data.bowl.id)
		food_kind = ledger.data.bowl.kind
		_meal_done = false
		_eat_pose()
	elif kind == "bed":
		phase = "sleeping"
		_nap_left = 12
		_play("sleep")
		_lift = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_lift.tween_property(room.pet.actor, "position:y", -10.0, 0.35)
		_say("Curled up for a nap")
	else:
		if room.ball.dragging:
			cancel()
			return
		room.pet.actor.set_facing(room.ball.position.x < room.pet.position.x)
		var direction := signf(room.ball.position.x - room.pet.position.x)
		room.ball.apply_central_impulse(Vector2(direction * 9, -12))
		_play("play_bow")
		_say("One more roll!")

func _eat_pose() -> void:
	expected = int(ledger.data.bowl.remaining)
	_play("sip" if ledger.data.bowl.kind == "water" else "eat")
	_say("Lapping water" if ledger.data.bowl.kind == "water" else "Nibbling a berry" if ledger.data.bowl.kind == "berry" else "Tasting warm porridge")

func _animation_event(event_name: String, token: int) -> void:
	if token != pose_id or phase != "act" or kind != "feed": return
	if event_name in ["bite", "lick"]:
		cue.pop(ledger.data.bowl.kind, expected)
		room.props.refresh(maxi(1, expected - 1))
	elif event_name == "swallow":
		if "%d:%d" % [food_id, expected] in ledger.data.receipts: return
		if not ledger.bite(action_id, food_id, expected):
			var message: String = ledger.last_error
			cancel()
			_say(message if not message.is_empty() else "Saving the rest for later")
		else:
			_meal_done = expected == 1
			room.props.refresh()
			changed.emit()

func _animation_finished(clip: String, token: int) -> void:
	if token != pose_id: return
	if phase == "anticipate" and clip == "food_look":
		_begin_act()
	elif phase == "act" and kind == "feed" and clip in ["eat", "sip"]:
		if not _meal_done: _eat_pose()
		else:
			phase = "react"
			_play("happy" if food_kind == "berry" else "lick" if food_kind == "water" else "pet")
			_say("A favorite!" if food_kind == "berry" else "That hit the spot")
	elif phase == "act" and kind == "ball":
		if ledger.finish(action_id): _release()
		else:
			var message: String = ledger.last_error
			cancel()
			_say(message)
	elif phase in ["react", "waking"]:
		_release()

func _release() -> void:
	var next := _pending
	_pending = ""
	cancel()
	_say("Exploring the woodland")
	if not next.is_empty(): request(next)

