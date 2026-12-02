extends CharacterBody2D
const Actor = preload("res://pet/ShibaActor.gd")
const Layout = preload("res://room/RoomLayout.gd")
const SPEED := 64.0
const ACCELERATION := 420.0
const GRAVITY := 750.0
const JUMP_SPEED := 330.0
const WALK_STRIDE := 35.84
signal reached_anchor(index: int)
var actor: Actor
var catalog: RefCounted
var layout = Layout
var roaming := true
var auto_choose_route := true
var approach_direction := 0.0
var interaction_lock := false
var manual_direction := 0.0
var current_anchor := 0
var path: Array[int] = []
var jump_count := 0
var land_count := 0
var recovery_count := 0
var physics_ticks := 0
var _jump_buffer := 0.0
var _coyote := 0.0
var _anticipation := 0.0
var _landing := 0.0
var _idle_wait := 0.8
var _stuck := 0.0
var _last_x := 0.0
var _walk_distance := 0.0
var _reaction := 0.0
var _random := RandomNumberGenerator.new()

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 3.0
	max_slides = 6
	var shape := CapsuleShape2D.new()
	shape.radius = 17
	shape.height = 54
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.position = Vector2(0, -27)
	add_child(collider)
	actor = Actor.new()
	actor.setup(catalog)
	actor.authoritative_motion = true
	add_child(actor)
	_random.randomize()
	current_anchor = layout.nearest(position)
	_last_x = position.x

func go_to(index: int) -> bool:
	var planned := layout.route(current_anchor, index)
	if index != current_anchor and planned.is_empty():
		return false
	path = planned
	if path.is_empty(): path.append(index)
	_idle_wait = 0
	_stuck = 0
	return true

func request_jump() -> void:
	_jump_buffer = 0.12
	_reaction = 0

func set_manual(direction: float) -> void:
	roaming = false
	path.clear()
	manual_direction = clampf(direction, -1, 1)
	_reaction = 0

func react() -> void:
	if is_on_floor():
		_reaction = 0.8
		actor.play("pet")

func _physics_process(delta: float) -> void:
	physics_ticks += 1
	_jump_buffer = maxf(0, _jump_buffer - delta)
	_landing = maxf(0, _landing - delta)
	_reaction = maxf(0, _reaction - delta)
	_coyote = 0.08 if is_on_floor() else maxf(0, _coyote - delta)
	var direction := approach_direction if roaming else manual_direction
	if roaming:
		_idle_wait -= delta
		if auto_choose_route and path.is_empty() and _idle_wait <= 0 and is_on_floor():
			var choice := _random.randi_range(0, layout.ANCHORS.size() - 2)
			if choice >= current_anchor:
				choice += 1
			go_to(choice)
		if not path.is_empty():
			var target: Vector2 = layout.ANCHORS[path[0]]
			direction = signf(target.x - position.x) if absf(target.x - position.x) > 2 else 0.0
			# A sleeping toy can be a valid temporary support at a perch.
			if absf(position.x - target.x) < 5 and absf(position.y - target.y) < 26 and is_on_floor():
				current_anchor = path.pop_front()
				reached_anchor.emit(current_anchor)
				_idle_wait = _random.randf_range(0.7, 1.8)
				direction = 0
			else:
				var edge := "%d:%d" % [current_anchor, path[0]]
				if layout.LAUNCH_X.has(edge) and target.y < position.y - 6 and is_on_floor():
					var launch: float = layout.LAUNCH_X[edge]
					if is_on_wall() or (direction > 0 and position.x >= launch) or (direction < 0 and position.x <= launch):
						request_jump()
	if _reaction > 0 or _landing > 0:
		direction = 0
	if interaction_lock:
		direction = 0
		_jump_buffer = 0
		_anticipation = 0
	if _jump_buffer > 0 and _coyote > 0 and _anticipation <= 0:
		_anticipation = 0.10
		_jump_buffer = 0
		actor.play("anticipate")
	if _anticipation > 0:
		_anticipation -= delta
		velocity.x = move_toward(velocity.x, 0, ACCELERATION * delta)
		if _anticipation <= 0:
			velocity.y = -JUMP_SPEED
			_coyote = 0
			jump_count += 1
			actor.play("jump")
	else:
		velocity.x = move_toward(velocity.x, direction * SPEED, ACCELERATION * delta)
	velocity.y = minf(velocity.y + GRAVITY * delta, 500)
	var was_grounded := is_on_floor()
	var before := position
	move_and_slide()
	if is_on_floor() and not was_grounded:
		land_count += 1
		_landing = 0.10
		actor.play("land")
	for index: int in get_slide_collision_count():
		var other := get_slide_collision(index).get_collider()
		if other is RigidBody2D and absf(direction) > 0:
			other.apply_central_impulse(Vector2(direction * 2, 0))
	_update_pose(absf(position.x - before.x))
	if roaming and not path.is_empty() and absf(direction) > 0:
		_stuck = _stuck + delta if absf(position.x - _last_x) < 0.05 else 0.0
		if _stuck > 2 and is_on_floor():
			request_jump()
		if _stuck > 4:
			current_anchor = layout.nearest(position)
			path.clear()
			_stuck = 0
			recovery_count += 1
	_last_x = position.x
	if not position.is_finite() or position.y > 230 or position.x < -30 or position.x > 510:
		position = layout.ANCHORS[current_anchor]
		reset_physics_interpolation()
		velocity = Vector2.ZERO
		path.clear()
		recovery_count += 1

func _update_pose(distance: float) -> void:
	if interaction_lock: return
	if absf(velocity.x) > 1:
		actor.set_facing(velocity.x < 0)
	if _anticipation > 0 or _landing > 0 or _reaction > 0:
		return
	if not is_on_floor():
		var desired := "jump" if velocity.y < 0 else "fall"
		if actor.clip != desired:
			actor.play(desired)
		actor.hold_motion_pose(1 if desired == "jump" else 0)
	elif absf(velocity.x) > 2 and distance > 0.001:
		if actor.clip != "walk":
			actor.play("walk")
		_walk_distance += distance
		actor.hold_motion_pose(int(_walk_distance / (WALK_STRIDE / 4)) % 4)
	else:
		if actor.clip != "idle":
			actor.play("idle")


