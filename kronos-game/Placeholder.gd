extends Node2D
## Geometry only. No animation loop, imported textures or physics simulation.
func _draw() -> void:
	draw_line(Vector2(-120, 24), Vector2(120, 24), Color(0.45, 0.49, 0.5), 1.0)
	draw_circle(Vector2.ZERO, 16.0, Color(0.72, 0.76, 0.78))
