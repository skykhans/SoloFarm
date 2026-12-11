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

const VFX_POOL_MAX: int = 20

static var _frames_cache: Dictionary = {}
static var _texture_cache: Dictionary = {}
static var _vfx_pools: Dictionary = {}
static var _pending_loads: Dictionary = {}


## Starts background-thread loading so textures are decoded before first use,
## avoiding main-thread hitches (large sheets take 10-25 ms to decode).
static func warmup_async(paths: Array) -> void:
	for p in paths:
		var path := String(p)
		if path.is_empty() or _texture_cache.has(path) or _pending_loads.has(path):
			continue
		if not ResourceLoader.exists(path):
			continue
		if ResourceLoader.load_threaded_request(path, "Texture2D", true) == OK:
			_pending_loads[path] = true


## Moves finished background loads into the cache without blocking.
## Returns how many loads are still pending.
static func poll_warmup() -> int:
	if _pending_loads.is_empty():
		return 0
	for path: String in _pending_loads.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var tex := ResourceLoader.load_threaded_get(path) as Texture2D
			if tex != null:
				_texture_cache[path] = tex
			_pending_loads.erase(path)
		elif status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_pending_loads.erase(path)
	return _pending_loads.size()


static func load_sheet_texture(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path] as Texture2D

	var tex: Texture2D = null
	if _pending_loads.has(path):
		# Needed now: wait for the in-flight background load instead of decoding twice.
		_pending_loads.erase(path)
		tex = ResourceLoader.load_threaded_get(path) as Texture2D
	if tex == null and ResourceLoader.exists(path):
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


static func _on_vfx_finished(anim: AnimatedSprite2D) -> void:
	if not is_instance_valid(anim):
		return
	anim.stop()
	anim.visible = false
	anim.process_mode = Node.PROCESS_MODE_DISABLED


static func spawn_pooled_frames(parent: Node, sf: SpriteFrames, pos: Vector2,
		scale_vec: Vector2 = Vector2.ONE, flip_h: bool = false, z: int = 35, anim_name: StringName = &"default") -> void:
	if parent == null or sf == null:
		return
	var pid: int = parent.get_instance_id()
	if not _vfx_pools.has(pid):
		_vfx_pools[pid] = {"nodes": [], "cursor": 0}
		parent.tree_exiting.connect(func() -> void: _vfx_pools.erase(pid), CONNECT_ONE_SHOT)

	var pool_entry: Dictionary = _vfx_pools[pid]
	var nodes: Array = pool_entry["nodes"]
	var anim: AnimatedSprite2D = null
	for i in range(nodes.size()):
		var cand: Variant = nodes[i]
		if is_instance_valid(cand) and not (cand as AnimatedSprite2D).visible:
			anim = cand as AnimatedSprite2D
			break

	if anim == null:
		if nodes.size() < VFX_POOL_MAX:
			anim = AnimatedSprite2D.new()
			anim.visible = false
			anim.process_mode = Node.PROCESS_MODE_DISABLED
			anim.animation_finished.connect(func() -> void: _on_vfx_finished(anim))
			parent.add_child(anim)
			nodes.append(anim)
		else:
			var cur: int = int(pool_entry["cursor"]) % nodes.size()
			pool_entry["cursor"] = (cur + 1) % nodes.size()
			anim = nodes[cur] as AnimatedSprite2D
			if not is_instance_valid(anim):
				anim = AnimatedSprite2D.new()
				anim.visible = false
				anim.process_mode = Node.PROCESS_MODE_DISABLED
				anim.animation_finished.connect(func() -> void: _on_vfx_finished(anim))
				parent.add_child(anim)
				nodes[cur] = anim

	anim.sprite_frames = sf
	anim.position = pos
	anim.scale = scale_vec
	anim.flip_h = flip_h
	anim.z_index = z
	anim.visible = true
	anim.process_mode = Node.PROCESS_MODE_INHERIT
	anim.frame = 0
	anim.play(anim_name)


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
	spawn_pooled_frames(parent, sf, pos, scale_vec, false, z, &"default")
