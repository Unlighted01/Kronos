extends RigidBody2D
const RELEASE_LIMIT := 240.0
const SPEED_LIMIT := 300.0
var box := false
var show_placeholder := true
var dragging := false
var drag_target := Vector2.ZERO
var _release_velocity := Vector2.ZERO
var _reset_pending := false
var _reset_position := Vector2.ZERO
var physics_ticks := 0

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	mass = 0.8 if box else 0.35
	gravity_scale = 1.0
	linear_damp = 1.0
	angular_damp = 2.0
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC
	can_sleep = true
	var material_value := PhysicsMaterial.new()
	material_value.bounce = 0.12 if box else 0.58
	material_value.friction = 0.7
	physics_material_override = material_value
	var collider := CollisionShape2D.new()
	if box:
		var rectangle := RectangleShape2D.new()
		rectangle.size = Vector2(24, 24)
		collider.shape = rectangle
	else:
		var circle := CircleShape2D.new()
		circle.radius = 9
		collider.shape = circle
	add_child(collider)
	set_physics_process(false)

func begin_drag(target: Vector2) -> void:
	dragging = true
	drag_target = target
	_release_velocity = Vector2.ZERO
	sleeping = false
	freeze = true
	set_physics_process(true)

func update_drag(target: Vector2) -> void:
	drag_target = Vector2(clampf(target.x, 12, 468), clampf(target.y, 14, 158))

func end_drag(throw_toy := true) -> void:
	if not dragging:
		return
	dragging = false
	freeze = false
	linear_velocity = _release_velocity.limit_length(RELEASE_LIMIT) if throw_toy else Vector2.ZERO
	angular_velocity = clampf(linear_velocity.x / 20, -8, 8)
	sleeping = false
	set_physics_process(false)

func reset_to(point: Vector2) -> void:
	end_drag(false)
	_reset_position = point
	_reset_pending = true
	sleeping = false

func _physics_process(delta: float) -> void:
	if not dragging:
		return
	var before := global_position
	move_and_collide((drag_target - global_position).limit_length(500 * delta))
	_release_velocity = _release_velocity.lerp((global_position - before) / delta, 0.45).limit_length(RELEASE_LIMIT)

func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	physics_ticks += 1
	if _reset_pending or not state.transform.origin.is_finite() or state.transform.origin.y > 220 or state.transform.origin.x < -20 or state.transform.origin.x > 500:
		state.transform = Transform2D(0, _reset_position if _reset_pending else Vector2(115, 80))
		state.linear_velocity = Vector2.ZERO
		state.angular_velocity = 0
		_reset_pending = false
		reset_physics_interpolation.call_deferred()
	if state.linear_velocity.length_squared() > SPEED_LIMIT * SPEED_LIMIT:
		state.linear_velocity = state.linear_velocity.limit_length(SPEED_LIMIT)
	if absf(state.angular_velocity) > 8:
		state.angular_velocity = clampf(state.angular_velocity, -8, 8)

func _draw() -> void:
	if not show_placeholder: return
	if box:
		draw_rect(Rect2(-12, -12, 24, 24), Color("b49b70"))
		draw_rect(Rect2(-10, -10, 20, 20), Color("77684e"), false, 1)
		draw_line(Vector2(-8, -8), Vector2(8, 8), Color("77684e"), 1)
	else:
		draw_circle(Vector2.ZERO, 9, Color("af6146"))
		draw_arc(Vector2.ZERO, 6, -1.3, 1.3, 12, Color("ecd9b2"), 2, true)
		draw_circle(Vector2(-3, -3), 2, Color("e2ab7d"))
