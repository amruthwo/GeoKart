class_name CoinIcon
extends Node2D
## The coin beside the counter.


func _draw() -> void:
	draw_circle(Vector2.ZERO, 23, Color(0.05, 0.03, 0.15))
	draw_circle(Vector2.ZERO, 19, Color(1.0, 0.76, 0.12))
	draw_circle(Vector2.ZERO, 14, Color(0.93, 0.55, 0.05))
	var star := PackedVector2Array()
	for i in 10:
		star.append(Vector2.UP.rotated(TAU * i / 10) * (11.5 if i % 2 == 0 else 5.0))
	draw_colored_polygon(star, Color(1.0, 0.92, 0.5))
