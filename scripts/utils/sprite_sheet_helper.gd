extends RefCounted
class_name SpriteSheetHelper

## Slices horizontal PNG sequence spritesheets into cached SpriteFrames
## and spawns one-shot AnimatedSprite2D VFX nodes cleanly.

const VFX_SPECS: Dictionary = {
	"water": {"path": "res://assets/sprites/vfx/vfx_water_sheet.png", "frames": 8, "size": Vector2i(128, 128), "fps": 16.0},
	"plant": {"path": "res://assets/sprites/vfx/vfx_plant_sheet.png", "frames": 8, "size": Vector2i(128, 128), "fps": 15.0},
	"weed": {"path": "res://assets/sprites/vfx/vfx_weed_sheet.png", "frames": 8, "size": Vector2i(128, 128), "fps": 16.0},
	"spray": {"path": "res://assets/sprites/vfx/vfx_spray_sheet.png", "frames": 8, "size": Vector2i(128, 128), "fps": 16.0},
	"fert": {"path": "res://assets/sprites/vfx/vfx_fert_sheet.png", "frames": 8, "size": Vector2i(128, 128), "fps": 15.0},
	"shovel": {"path": "res://assets/sprites/vfx/vfx_shovel_sheet.png", "frames": 8, "size": Vector2i(128, 128), "fps": 16.0},
	"harvest": {"path": "res://assets/sprites/vfx/vfx_harvest_sheet.png", "frames": 8, "size": Vector2i(128, 128), "fps": 16.0},
	"levelup": {"path": "res://assets/sprites/vfx/vfx_levelup_sheet.png", "frames": 10, "size": Vector2i(160, 160), "fps": 14.0},
}

static var _frames_cache: Dictionary = {}
static var _texture_cache: Dictionary = {}


static func load_sheet_texture(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path] as Texture2D

	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_texture_cache[path] = tex
	return tex


static func build_sprite_frames(sheet_path: String, frame_count: int, frame_size: Vector2i,
		fps: float, loop: bool, anim_name: String = "default") -> SpriteFrames:
	var cache_key: String = "%s|%s|%s" % [sheet_path, anim_name, str(loop)]
	if _frames_cache.has(cache_key):
		return _frames_cache[cache_key] as SpriteFrames

	var frames := SpriteFrames.new()
	if frames.has_animation("default") and anim_name != "default":
		frames.remove_animation("default")
	add_animation(frames, anim_name, sheet_path, frame_count, frame_size, fps, loop)
	_frames_cache[cache_key] = frames
	return frames


static func add_animation(frames: SpriteFrames, anim_name: String, sheet_path: String,
		frame_count: int, frame_size: Vector2i, fps: float, loop: bool) -> void:
	if not frames.has_animation(anim_name):
		frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, fps)
	frames.set_animation_loop(anim_name, loop)

	var sheet_tex: Texture2D = load_sheet_texture(sheet_path)
	if sheet_tex == null:
		return

	for i in range(frame_count):
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet_tex
		atlas.region = Rect2(float(i * frame_size.x), 0.0, float(frame_size.x), float(frame_size.y))
		frames.add_frame(anim_name, atlas)


static func spawn_oneshot_vfx(parent: Node2D, vfx_name: String, pos: Vector2,
		scale_vec: Vector2 = Vector2.ONE, z: int = 35) -> void:
	var spec: Dictionary = VFX_SPECS.get(vfx_name, {})
	if spec.is_empty():
		return

	var sf: SpriteFrames = build_sprite_frames(
		String(spec["path"]),
		int(spec["frames"]),
		spec["size"] as Vector2i,
		float(spec["fps"]),
		false,
		"default"
	)

	var anim := AnimatedSprite2D.new()
	anim.sprite_frames = sf
	anim.position = pos
	anim.scale = scale_vec
	anim.z_index = z
	anim.animation_finished.connect(anim.queue_free)
	parent.add_child(anim)
	anim.play("default")
