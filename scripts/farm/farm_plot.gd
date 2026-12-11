extends Node2D
class_name FarmPlot

## Visual representation of a single farmland plot (painted soil,
## soil tier, crop stage sprite, sequence-frame hazard & sparkle overlays, and ready badge).

const TILE_SCALE := Vector2(0.84, 0.84)
const DIAMOND_HW: float = 64.0
const DIAMOND_HH: float = 33.0
const CULTIVATED_SOIL = [
	preload("res://assets/sprites/soil/soil_normal_painted.webp"),
	preload("res://assets/sprites/soil/soil_red_painted.webp"),
	preload("res://assets/sprites/soil/soil_black_painted.webp"),
	preload("res://assets/sprites/soil/soil_gold_painted.webp"),
]
const FALLOW_SOIL = [
	preload("res://assets/sprites/soil/soil_fallow_painted.webp"),
	preload("res://assets/sprites/soil/soil_fallow_b_painted.webp"),
]
const WET_SOIL_COLOR := Color(0.81, 0.77, 0.73)
const HARVEST_BADGE := preload("res://assets/sprites/ui/guochao/harvest.webp")
const STEAL_BADGE := preload("res://assets/sprites/ui/guochao/harvest_all.webp")
const SHOVEL_BADGE := preload("res://assets/sprites/ui/guochao/shovel.webp")
const HAZARD_DRY_TEX := preload("res://assets/sprites/crops/hazard_dry.svg")

var plot_index: int = 0
var _hovered: bool = false
var _soil_color := Color.WHITE
var _last_crop_path: String = ""
var _last_soil_tex: Texture2D = null
var _last_badge_state: int = -1
var _bounce_tween: Tween = null

@onready var soil_sprite: Sprite2D = $SoilSprite
@onready var crop_sprite: Sprite2D = $CropSprite
@onready var weed_anim: AnimatedSprite2D = $WeedAnim
@onready var bug_anim: AnimatedSprite2D = $BugAnim
@onready var mature_sparkle_anim: AnimatedSprite2D = $MatureSparkleAnim
@onready var dry_sprite: Sprite2D = $DrySprite
@onready var status_badge: TextureRect = $StatusBadge


func _ready() -> void:
	crop_sprite.scale = TILE_SCALE
	dry_sprite.scale = TILE_SCALE
	weed_anim.scale = Vector2(0.92, 0.92)
	bug_anim.scale = Vector2(0.62, 0.62)
	mature_sparkle_anim.scale = Vector2(0.95, 0.95)
	mature_sparkle_anim.z_index = 2

	dry_sprite.texture = HAZARD_DRY_TEX
	status_badge.z_index = 4


func contains_local_point(local_pt: Vector2) -> bool:
	return (absf(local_pt.x) / DIAMOND_HW + absf(local_pt.y) / DIAMOND_HH) <= 1.0


func set_hovered(hovered: bool) -> void:
	if _hovered == hovered:
		return
	_hovered = hovered
	_update_soil_color()


func _update_soil_color() -> void:
	soil_sprite.self_modulate = _soil_color * Color(0.87, 0.85, 0.80) if _hovered else _soil_color


func _set_badge_state(state: int) -> void:
	if _last_badge_state == state:
		return
	_last_badge_state = state
	status_badge.visible = state != 0
	match state:
		1:
			status_badge.texture = HARVEST_BADGE
		2:
			status_badge.texture = STEAL_BADGE
		3:
			status_badge.texture = SHOVEL_BADGE


func refresh(plot_data: Dictionary, is_own: bool) -> void:
	var unlocked: bool = bool(plot_data.get("unlocked", false))
	var tier: int = int(plot_data.get("soil_tier", 0))
	var watered: bool = bool(plot_data.get("watered", true))
	var cid: String = String(plot_data.get("crop_id", ""))
	var stage: int = FarmManager.get_plot_stage(plot_data)

	var target_soil: Texture2D = CULTIVATED_SOIL[tier] if unlocked else FALLOW_SOIL[plot_index % FALLOW_SOIL.size()]
	if target_soil != _last_soil_tex:
		_last_soil_tex = target_soil
		soil_sprite.texture = target_soil
	_soil_color = WET_SOIL_COLOR if unlocked and watered else Color.WHITE
	_update_soil_color()

	if not unlocked or cid.is_empty():
		crop_sprite.visible = false
		_set_loop_anim(weed_anim, false)
		_set_loop_anim(bug_anim, false)
		_set_loop_anim(mature_sparkle_anim, false)
		dry_sprite.visible = false
		_set_badge_state(0)
		return

	var crop_path: String = GameData.get_crop_texture_path(cid, stage)
	if crop_path != _last_crop_path:
		_last_crop_path = crop_path
		crop_sprite.texture = SpriteSheetHelper.load_sheet_texture(crop_path)
	crop_sprite.visible = true

	var withered: bool = bool(plot_data.get("withered", false))
	_set_loop_anim(weed_anim, bool(plot_data.get("has_weed", false)) and not withered)
	_set_loop_anim(bug_anim, bool(plot_data.get("has_bug", false)) and not withered)
	dry_sprite.visible = (not watered) and (not withered) and (stage != GameData.STAGE_MATURE)

	var is_mature: bool = (stage == GameData.STAGE_MATURE)
	if is_mature:
		if is_own:
			_set_badge_state(1)
			mature_sparkle_anim.modulate = Color.WHITE
			_set_loop_anim(mature_sparkle_anim, true)
		elif FarmManager.can_steal_from_plot(plot_data, FarmManager.PLAYER_OWNER):
			_set_badge_state(2)
			mature_sparkle_anim.modulate = Color(1.0, 0.72, 0.58)
			_set_loop_anim(mature_sparkle_anim, true)
		else:
			_set_badge_state(0)
			_set_loop_anim(mature_sparkle_anim, false)
	elif withered and is_own:
		_set_badge_state(3)
		_set_loop_anim(mature_sparkle_anim, false)
	else:
		_set_badge_state(0)
		_set_loop_anim(mature_sparkle_anim, false)


func _ensure_loop_frames(anim: AnimatedSprite2D) -> void:
	if anim.sprite_frames != null:
		return
	if anim == weed_anim:
		anim.sprite_frames = SpriteSheetHelper.build_sprite_frames(
			"res://assets/sprites/anim/anim_weed_sheet.png", 6, Vector2i(128, 128), 7.0, true
		)
		anim.frame = plot_index % 6
	elif anim == bug_anim:
		anim.sprite_frames = SpriteSheetHelper.build_sprite_frames(
			"res://assets/sprites/anim/anim_bug_sheet.png", 6, Vector2i(128, 128), 9.0, true
		)
		anim.frame = (plot_index * 2) % 6
	elif anim == mature_sparkle_anim:
		anim.sprite_frames = SpriteSheetHelper.build_sprite_frames(
			"res://assets/sprites/anim/anim_mature_sparkle_sheet.png", 8, Vector2i(128, 128), 10.0, true
		)
		anim.frame = (plot_index * 3) % 8


func _set_loop_anim(anim: AnimatedSprite2D, active: bool) -> void:
	anim.visible = active
	if active:
		_ensure_loop_frames(anim)
		anim.process_mode = Node.PROCESS_MODE_INHERIT
		if not anim.is_playing():
			anim.play("default")
	else:
		if anim.is_playing():
			anim.stop()
		anim.process_mode = Node.PROCESS_MODE_DISABLED


func play_bounce() -> void:
	if _bounce_tween != null and _bounce_tween.is_valid():
		_bounce_tween.kill()
	scale = Vector2.ONE
	_bounce_tween = create_tween()
	_bounce_tween.tween_property(self, "scale", Vector2(1.08, 0.92), 0.08).set_trans(Tween.TRANS_QUAD)
	_bounce_tween.tween_property(self, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK)
