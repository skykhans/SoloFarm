extends Node2D

## Draws wide rice-paper & meadow padding around the painted Jiangnan backdrop
## so ultrawide aspect="expand" viewports never show blank borders.

func _draw() -> void:
	var left: float = -700.0
	var right: float = 2000.0
	var width: float = right - left

	# Warm rice-paper sky & sunlit meadow base matching jiangnan_farm.webp edges
	draw_rect(Rect2(left, -400.0, width, 620.0), Color(0.95, 0.89, 0.74))
	draw_rect(Rect2(left, 220.0, width, 740.0), Color(0.67, 0.68, 0.42))
