extends Button
var kind := "menu"
const INK := Color("443c2c")

func _init() -> void:
	custom_minimum_size = Vector2(26, 26)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL

func _draw() -> void:
	var origin := size * 0.5 - Vector2(7, 7)
	if kind == "move":
		for x: int in [4, 10]:
			for y: int in [3, 7, 11]: draw_circle(origin + Vector2(x, y), 1.1, INK)
	elif kind == "home":
		draw_polyline(PackedVector2Array([origin + Vector2(1, 7), origin + Vector2(7, 2), origin + Vector2(13, 7)]), INK, 1.5, true)
		draw_polyline(PackedVector2Array([origin + Vector2(3, 6), origin + Vector2(3, 13), origin + Vector2(11, 13), origin + Vector2(11, 6)]), INK, 1.5, true)
		draw_line(origin + Vector2(7, 13), origin + Vector2(7, 9), INK, 1.5, true)
	else:
		# A consistent line icon: the companion's care satchel.
		draw_arc(origin + Vector2(7, 5), 3, PI, TAU, 12, INK, 1.5, true)
		draw_rect(Rect2(origin + Vector2(2, 5), Vector2(10, 8)), INK, false, 1.5)
		draw_line(origin + Vector2(2, 8), origin + Vector2(12, 8), INK, 1.5, true)
		draw_line(origin + Vector2(7, 7), origin + Vector2(7, 10), INK, 1.5, true)
