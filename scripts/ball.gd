extends Node2D
## The football, drawn as a small brown oval with laces.


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.62))
	draw_circle(Vector2.ZERO, 9.0, Color.WHITE)  # outline so it shows on any jersey
	draw_circle(Vector2.ZERO, 7.5, Color(0.55, 0.30, 0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_line(Vector2(-3.5, 0), Vector2(3.5, 0), Color.WHITE, 1.5)
