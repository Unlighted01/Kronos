extends Node2D
const Layout = preload("res://room/RoomLayout.gd")
const Controller = preload("res://room/ShibaController.gd")
const Toy = preload("res://room/ToyBody.gd")
var catalog: RefCounted
var layout = Layout
var initial_state: Dictionary = {}
var pet: Controller
var ball: Toy
var crate: Toy
var held: Toy

func _ready() -> void:
	for rect: Rect2 in layout.SOLIDS:
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 2 | 4
		body.position = rect.get_center()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		var collider := CollisionShape2D.new()
		collider.shape = shape
		body.add_child(collider)
		add_child(body)
	pet = Controller.new()
	pet.catalog = catalog
	pet.layout = layout
	pet.position = _point("pet", Vector2(60, 170))
	pet.roaming = initial_state.get("roaming", true)
	add_child(pet)
	ball = Toy.new()
	ball.position = _point("ball", Vector2(118, 85))
	add_child(ball)
	crate = Toy.new()
	crate.box = true
	crate.position = _point("crate", Vector2(450, 158))
	add_child(crate)

func _point(key: String, fallback: Vector2) -> Vector2:
	var values: Array = initial_state.get(key, [fallback.x, fallback.y])
	return Vector2(clampf(float(values[0]), 20, 460), clampf(float(values[1]), 20, 170))

func snapshot() -> Dictionary:
	return {"pet": [pet.position.x, pet.position.y], "ball": [ball.position.x, ball.position.y], "crate": [crate.position.x, crate.position.y], "roaming": pet.roaming}

func pointer_down(point: Vector2) -> void:
	for toy: Toy in [ball, crate]:
		if point.distance_to(toy.position) <= (18 if toy.box else 15):
			held = toy
			held.begin_drag(toy.position)
			return
	if point.distance_to(pet.position - Vector2(0, 30)) < 35:
		pet.react()
	else:
		pet.roaming = true
		pet.manual_direction = 0
		pet.go_to(layout.nearest(point))

func pointer_move(point: Vector2) -> void:
	if is_instance_valid(held):
		held.update_drag(point)

func pointer_up(throw_toy := true) -> void:
	if is_instance_valid(held):
		held.end_drag(throw_toy)
	held = null

func reset_room() -> void:
	pointer_up(false)
	pet.position = layout.ANCHORS[0]
	pet.reset_physics_interpolation()
	pet.velocity = Vector2.ZERO
	pet.current_anchor = 0
	pet.path.clear()
	pet.manual_direction = 0
	ball.reset_to(Vector2(118, 85))
	crate.reset_to(Vector2(450, 158))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(layout.SIZE)), Color("f3eddc"))
	for rect: Rect2 in layout.SOLIDS:
		if rect.position.y >= 0 and rect.position.x >= 0 and rect.position.x < 480:
			draw_rect(rect, Color("d1c4a6"))
			draw_line(rect.position, rect.position + Vector2(rect.size.x, 0), Color("6c7958"), 2)
	for point: Vector2 in layout.ANCHORS:
		draw_circle(point + Vector2(0, -2), 2, Color("758260"))

