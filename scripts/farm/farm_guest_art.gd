extends RefCounted
class_name FarmGuestArt

const DEFAULT_ID := "zhuge"
const CAST_DURATION := 4.2
const GUESTS := {
	"zhuge": ["诸葛亮", "借东风", Vector2(245, -38), 0.28],
	"liu_bei": ["刘备", "仁风化雨", Vector2(175, -82), 0.70],
	"guan_yu": ["关羽", "青龙斩", Vector2(250, -28), 0.20],
	"zhang_fei": ["张飞", "震雷喝", Vector2(120, 5), 0.52],
	"zhao_yun": ["赵云", "银枪破云", Vector2(285, -12), 0.12],
	"ma_chao": ["马超", "锦骑双斩", Vector2(220, -50), 0.28],
	"huang_zhong": ["黄忠", "穿云箭", Vector2(330, -75), 0.08],
	"cao_cao": ["曹操", "号令山河", Vector2(135, -115), 0.55],
	"xun_yu": ["荀彧", "竹简布阵"],
	"guo_jia": ["郭嘉", "墨风回旋", Vector2(160, -85), 0.88],
	"sun_ce": ["孙策", "江东焰刃", Vector2(240, -14), 0.32],
}
const COMMANDS := {
	&"idle": "待机",
	&"walk": "行走 · WASD / 方向键",
	&"run": "跑步 · Shift + 移动",
	&"sprint": "冲刺 · R",
	&"jump": "跳跃 · 空格",
	&"double_jump": "二段跳 · 空中按空格",
	&"crouch": "下蹲 · C",
	&"slide": "滑铲 · X",
	&"roll": "翻滚 · Z",
	&"dodge": "闪避 · V",
	&"climb": "攀爬 · 去石桥",
	&"swim": "游泳 · 去溪边",
	&"fall": "下落 · 空中按 G",
	&"flash": "闪现 · Q",
	&"pickup": "拾取 · F",
	&"cast": "技能 · E",
}
const FRAME_SIZE := Vector2i(200, 240)
const ZHUGE_SHEET := preload("res://assets/sprites/anim/zhuge_skill_sheet.png")
const MOTION_SHEET := preload("res://assets/sprites/anim/three_kingdoms_motion.webp")
const ACTION_SHEET := preload("res://assets/sprites/anim/three_kingdoms_actions.webp")
const IDLE_SHEET := preload("res://assets/sprites/anim/three_kingdoms_idle.webp")
const GRAB_SHEET_PATH := "res://assets/sprites/anim/three_kingdoms_grabbed.webp"
const GUEST_SHEET_PATH := "res://assets/sprites/anim/three_kingdoms_guests.webp"
const SKILL_SHEET_PATH := "res://assets/sprites/anim/three_kingdoms_skills.webp"
const EFFECT_SHEET_PATH := "res://assets/sprites/anim/three_kingdoms_effects.webp"
const MOTION_EFFECTS_PATH := "res://assets/sprites/anim/guest_motion_effects.webp"
const COMMAND_ICONS_PATH := "res://assets/sprites/ui/guochao/guest_commands.webp"
const FLASH_SHEET_PATH := "res://assets/sprites/anim/guest_flash.webp"
const EFFECT_ROWS := {&"dust": 0, &"wind": 1, &"splash": 2, &"impact": 3}
const FRAME_BOUNDS := {
	"res://assets/sprites/anim/three_kingdoms_actions.webp": Rect2i(6, 49, 188, 157),
	"res://assets/sprites/anim/three_kingdoms_motion.webp": Rect2i(11, 33, 177, 173),
	SKILL_SHEET_PATH: Rect2i(9, 22, 182, 184),
	GRAB_SHEET_PATH: Rect2i(8, 57, 184, 151),
}
# Match the character's proportions to idle while keeping the height of the pose.
const MOTION_SCALE := {
	&"run": 1.03,
	&"sprint": 1.08,
	&"jump": 1.05,
	&"double_jump": 1.05,
	&"land": 1.05,
	&"slide": 1.07,
	&"roll": 1.07,
	&"dodge": 1.10,
	&"climb": 1.14,
	&"swim": 1.12,
	&"fall": 1.15,
	&"flash": 1.08,
}
const GRAB_SCALE := [0.93, 0.96, 0.96, 0.96, 0.96, 0.96, 0.96, 0.93, 0.90, 0.95, 0.98]
const GRAB_ROWS := [0, 1, 0, 2]
# Collar points relative to the center of each original 200 by 240 frame.
const GRAB_COLLARS := [
	[Vector2(28, -38), Vector2(26, -36), Vector2(25, -38)], # Zhuge Liang
	[Vector2(24, -37), Vector2(21, -37), Vector2(20, -41)], # Liu Bei
	[Vector2(21, -45), Vector2(17, -42), Vector2(15, -43)], # Guan Yu
	[Vector2(21, -39), Vector2(19, -40), Vector2(16, -38)], # Zhang Fei
	[Vector2(21, -40), Vector2(19, -41), Vector2(22, -42)], # Zhao Yun
	[Vector2(20, -37), Vector2(20, -31), Vector2(19, -34)], # Ma Chao
	[Vector2(25, -36), Vector2(25, -34), Vector2(20, -42)], # Huang Zhong
	[Vector2(23, -40), Vector2(23, -34), Vector2(19, -42)], # Cao Cao
	[Vector2(5, -39), Vector2(4, -38), Vector2(5, -40)], # Xun Yu
	[Vector2(2, -38), Vector2(4, -38), Vector2(6, -40)], # Guo Jia
	[Vector2(13, -34), Vector2(14, -32), Vector2(12, -38)], # Sun Ce
]

static var _guest_indices: Dictionary = {}
static var _cmd_indices: Dictionary = {}
static var _animations: Dictionary = {}
static var _portraits: Dictionary = {}
static var _effects: Dictionary = {}
static var _avatars: Dictionary = {}
static var _skill_effects: Dictionary = {}
static var _cmd_icons: Dictionary = {}
static var _tile_cache: Dictionary = {}
static var _xun_yu_tex: AtlasTexture = null


static func _guest_col(id: String) -> int:
	if _guest_indices.is_empty():
		var keys := GUESTS.keys()
		for i in range(keys.size()):
			_guest_indices[keys[i]] = i
	return int(_guest_indices.get(id, 0))


static func _cmd_idx(action: StringName) -> int:
	if _cmd_indices.is_empty():
		var keys := COMMANDS.keys()
		for i in range(keys.size()):
			_cmd_indices[keys[i]] = i
	return int(_cmd_indices.get(action, 0))


static func caption(id: String) -> String:
	return "%s · %s" % [GUESTS[id][0], GUESTS[id][1]]


static func portrait(id: String) -> AtlasTexture:
	if not _portraits.has(id):
		var column := _guest_col(id)
		_portraits[id] = _tile(ZHUGE_SHEET, 0, 0, FRAME_SIZE) if column == 0 else _tile(SpriteSheetHelper.load_sheet_texture(GUEST_SHEET_PATH), column - 1, 0, FRAME_SIZE)
	return _portraits[id] as AtlasTexture


static func avatar(id: String) -> AtlasTexture:
	if not _avatars.has(id):
		var column := _guest_col(id)
		var frame := AtlasTexture.new()
		frame.atlas = IDLE_SHEET
		frame.region = Rect2(column * FRAME_SIZE.x + 36, 32, 135, 137)
		frame.filter_clip = true
		_avatars[id] = frame
	return _avatars[id] as AtlasTexture


static func command_icon(action: StringName) -> AtlasTexture:
	if not _cmd_icons.has(action):
		var index := _cmd_idx(action)
		_cmd_icons[action] = _tile(SpriteSheetHelper.load_sheet_texture(COMMAND_ICONS_PATH), index % 4, index / 4, Vector2i(96, 96))
	return _cmd_icons[action] as AtlasTexture


static func skill_effect(id: String) -> AtlasTexture:
	if not _skill_effects.has(id):
		_skill_effects[id] = _tile(SpriteSheetHelper.load_sheet_texture(EFFECT_SHEET_PATH), _guest_col(id), 0, Vector2i(160, 120))
	return _skill_effects[id] as AtlasTexture


static func xun_yu_formation() -> AtlasTexture:
	if _xun_yu_tex == null:
		_xun_yu_tex = _tile(SpriteSheetHelper.load_sheet_texture(EFFECT_SHEET_PATH), GUESTS.size(), 0, Vector2i(160, 120))
	return _xun_yu_tex


static func motion_effect(name: StringName) -> SpriteFrames:
	if not _effects.has(name):
		var frames := SpriteFrames.new()
		frames.set_animation_loop(&"default", false)
		frames.set_animation_speed(&"default", 20.0 if name == &"flash" else 12.0)
		var is_flash := name == &"flash"
		var sheet: Texture2D = SpriteSheetHelper.load_sheet_texture(FLASH_SHEET_PATH if is_flash else MOTION_EFFECTS_PATH)
		var cell := Vector2i(160, 160) if is_flash else Vector2i(160, 120)
		for col in range(8 if is_flash else 4):
			frames.add_frame(&"default", _tile(sheet, col, 0 if is_flash else int(EFFECT_ROWS[name]), cell))
		_effects[name] = frames
	return _effects[name] as SpriteFrames


static func animations(id: String) -> SpriteFrames:
	if _animations.has(id):
		return _animations[id] as SpriteFrames

	var column := _guest_col(id)
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	_add_strip(frames, &"idle", IDLE_SHEET, column, [0, 1], 1.0)
	frames.set_frame(&"idle", 0, frames.get_frame_texture(&"idle", 0), 2.8)
	frames.set_frame(&"idle", 1, frames.get_frame_texture(&"idle", 1), 0.16)
	_add_strip(frames, &"walk", MOTION_SHEET, column, [0, 1, 2, 3], 8.5)
	_add_strip(frames, &"run", MOTION_SHEET, column, [4, 5, 6, 5], 13.0)
	_add_strip(frames, &"jump", MOTION_SHEET, column, [7, 8], 10.0, false)
	_add_strip(frames, &"double_jump", MOTION_SHEET, column, [9, 8], 11.0, false)
	_add_strip(frames, &"land", MOTION_SHEET, column, [9, 7], 13.0, false)
	_add_strip(frames, &"pickup", MOTION_SHEET, column, [10, 11], 3.6, false)
	_add_strip(frames, &"sprint", ACTION_SHEET, column, [0, 1], 15.0)
	_add_strip(frames, &"crouch", ACTION_SHEET, column, [2, 3], 3.0)
	_add_strip(frames, &"slide", ACTION_SHEET, column, [4, 5], 4.3, false)
	_add_strip(frames, &"roll", ACTION_SHEET, column, [3, 6, 6, 7], 8.0, false)
	_add_strip(frames, &"dodge", ACTION_SHEET, column, [8, 9], 5.4, false)
	_add_strip(frames, &"climb", ACTION_SHEET, column, [10, 11], 6.0)
	_add_strip(frames, &"swim", ACTION_SHEET, column, [12, 13], 5.0)
	_add_strip(frames, &"fall", ACTION_SHEET, column, [14, 15], 8.0)
	_add_strip(frames, &"flash", ACTION_SHEET, column, [8, 0, 7], 12.0, false)

	frames.add_animation(&"cast")
	frames.set_animation_loop(&"cast", false)
	frames.set_animation_speed(&"cast", 1.0)
	if column == 0:
		var times := [0.27, 0.28, 0.30, 0.37, 0.47, 0.57, 0.56, 0.51, 0.47, CAST_DURATION - 3.80]
		for i in range(times.size()):
			frames.add_frame(&"cast", _tile(ZHUGE_SHEET, i, 0, FRAME_SIZE), times[i])
	else:
		var skill_sheet := SpriteSheetHelper.load_sheet_texture(SKILL_SHEET_PATH)
		frames.add_frame(&"cast", portrait(id), 0.32)
		frames.add_frame(&"cast", _tile(skill_sheet, column - 1, 0, FRAME_SIZE), 0.90)
		frames.add_frame(&"cast", _tile(skill_sheet, column - 1, 1, FRAME_SIZE), 0.67)
		frames.add_frame(&"cast", _tile(skill_sheet, column - 1, 2, FRAME_SIZE), 0.92)
		frames.add_frame(&"cast", _tile(skill_sheet, column - 1, 3, FRAME_SIZE), 0.84)
		frames.add_frame(&"cast", portrait(id), CAST_DURATION - 3.65)
	_animations[id] = frames
	return frames


static func _add_strip(frames: SpriteFrames, name: StringName, sheet: Texture2D, column: int,
		rows: Array, fps: float, loop: bool = true) -> void:
	frames.add_animation(name)
	frames.set_animation_speed(name, fps)
	frames.set_animation_loop(name, loop)
	for row in rows:
		frames.add_frame(name, _tile(sheet, column, int(row), FRAME_SIZE))


static func add_grab_animation(id: String, frames: SpriteFrames) -> void:
	if not frames.has_animation(&"grabbed"):
		var sheet := SpriteSheetHelper.load_sheet_texture(GRAB_SHEET_PATH)
		_add_strip(frames, &"grabbed", sheet, _guest_col(id), GRAB_ROWS, 10.0)


## Sheets that are loaded lazily on first use; warmed up in the background at startup.
static func lazy_sheet_paths() -> Array[String]:
	return [
		MOTION_EFFECTS_PATH, FLASH_SHEET_PATH, EFFECT_SHEET_PATH, GUEST_SHEET_PATH,
		COMMAND_ICONS_PATH, SKILL_SHEET_PATH, GRAB_SHEET_PATH,
	]


static func motion_scale(id: String, action: StringName) -> float:
	if action == &"grabbed":
		return GRAB_SCALE[_guest_col(id)]
	if action == &"cast" and id == DEFAULT_ID:
		return 1.10
	if id == "xun_yu":
		return 1.0
	return MOTION_SCALE.get(action, 1.0)


static func grab_collar(id: String, frame: int) -> Vector2:
	return GRAB_COLLARS[_guest_col(id)][GRAB_ROWS[frame]]


static func _tile(sheet: Texture2D, column: int, row: int, cell: Vector2i) -> AtlasTexture:
	var key := "%d|%d|%d|%d|%d" % [sheet.get_instance_id(), column, row, cell.x, cell.y]
	if _tile_cache.has(key):
		return _tile_cache[key] as AtlasTexture
	var frame := AtlasTexture.new()
	frame.atlas = sheet
	if FRAME_BOUNDS.has(sheet.resource_path):
		var bounds: Rect2i = FRAME_BOUNDS[sheet.resource_path]
		# Restore the original canvas so every pose keeps the same anchor.
		frame.margin = Rect2(bounds.position, cell - bounds.size)
		cell = bounds.size
	frame.region = Rect2(Vector2i(column, row) * cell, cell)
	frame.filter_clip = true
	_tile_cache[key] = frame
	return frame
