extends Node2D

const LANDSCAPE := preload("res://assets/sprites/world/jiangnan_farm.webp")


func _ready() -> void:
	get_viewport().size_changed.connect(queue_redraw)


func _draw() -> void:
	var viewport_size := get_viewport_rect().size
	var image_size := LANDSCAPE.get_size()
	var cover_scale := maxf(viewport_size.x / image_size.x, viewport_size.y / image_size.y)
	var size := image_size * cover_scale
	draw_texture_rect(LANDSCAPE, Rect2((Vector2(1280, 720) - size) * 0.5, size), false)
