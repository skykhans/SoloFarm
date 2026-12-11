extends SceneTree

func _initialize() -> void:
	var paths := [
		"res://assets/sprites/anim/three_kingdoms_grabbed.webp",
		"res://assets/sprites/anim/three_kingdoms_skills.webp",
		"res://assets/sprites/anim/three_kingdoms_effects.webp",
		"res://assets/sprites/anim/guest_motion_effects.webp",
		"res://assets/sprites/anim/guest_flash.webp",
		"res://assets/sprites/anim/three_kingdoms_guests.webp",
		"res://assets/sprites/vfx/vfx_harvest_sheet.png",
		"res://assets/sprites/vfx/vfx_levelup_sheet.png",
		"res://assets/sprites/crops/crop_tomato_flowering_painted.webp",
	]
	for p in paths:
		var t0 := Time.get_ticks_usec()
		var r = load(p)
		print("%7.2f ms  %s" % [(Time.get_ticks_usec() - t0) / 1000.0, p])
	quit()
