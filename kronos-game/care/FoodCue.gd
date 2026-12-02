extends Node2D
var props: Node
var kind := "berry"
var remaining := 3
var _fade: Tween

func pop(food_kind: String, amount: int) -> void:
	kind = food_kind
	remaining = clampi(amount, 1, 3)
	if is_instance_valid(_fade): _fade.kill()
	modulate.a = 1
	show()
	queue_redraw()
	_fade = create_tween()
	_fade.tween_interval(0.12)
	_fade.tween_property(self, "modulate:a", 0.0, 0.22)
	_fade.tween_callback(hide)

func clear() -> void:
	if is_instance_valid(_fade): _fade.kill()
	hide()

func _draw() -> void:
	if kind == "berry" and props != null:
		var src: Rect2 = props.source_rect("berry" + str(remaining))
		draw_texture_rect_region(props.texture, Rect2(Vector2(0, -3), Vector2(10, 10 * src.size.y / src.size.x)), src)
	elif kind == "porridge":
		for point: Vector2 in [Vector2(3, 1), Vector2(5, 2), Vector2(4, 0)]:
			draw_circle(point, 1.1, Color("f4dcb5"))
	else:
		draw_circle(Vector2(3, 3), 1.6, Color("80b4bf"))
		draw_arc(Vector2(3, 3), 3, 0, PI, 8, Color("acd6da"), 0.8, true)
