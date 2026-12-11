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

var plot_index: int = 0
var _hovered: bool = false
var _soil_color := Color.WHITE
var _last_crop_path: String = ""

@onready var soil_sprite: Sprite2D = $SoilSprite
@onready var crop_sprite: Sprite2D = $CropSprite
@onready var weed_anim: AnimatedSprite2D = $WeedAnim
@onready var bug_anim: AnimatedSprite2D = $BugAnim
@onready var mature_sparkle_anim: AnimatedSprite2D = $MatureSparkleAnim
@onready var dry_sprite: Sprite2D = $DrySprite
@onready var status_badge: PanelContainer = $StatusBadge
@onready var status_label: Label = $StatusBadge/Margin/Label


func _ready() -> void:
	crop_sprite.scale = TILE_SCALE
	dry_sprite.scale = TILE_SCALE
	weed_anim.scale = Vector2(0.92, 0.92)
	bug_anim.scale = Vector2(0.62, 0.62)
	mature_sparkle_anim.scale = Vector2(0.95, 0.95)
	mature_sparkle_anim.z_index = 2

	if ResourceLoader.exists("res://assets/sprites/crops/hazard_dry.svg"):
		dry_sprite.texture = SpriteSheetHelper.load_sheet_texture("res://assets/sprites/crops/hazard_dry.svg")

	weed_anim.sprite_frames = SpriteSheetHelper.build_sprite_frames(
		"res://assets/sprites/anim/anim_weed_sheet.png", 6, Vector2i(128, 128), 7.0, true
	)
	bug_anim.sprite_frames = SpriteSheetHelper.build_sprite_frames(
		"res://assets/sprites/anim/anim_bug_sheet.png", 6, Vector2i(128, 128), 9.0, true
	)
	mature_sparkle_anim.sprite_frames = SpriteSheetHelper.build_sprite_frames(
		"res://assets/sprites/anim/anim_mature_sparkle_sheet.png", 8, Vector2i(128, 128), 10.0, true
	)

	# Offset start frames across plots so animations look organic rather than synchronized
	weed_anim.frame = plot_index % 6
	bug_anim.frame = (plot_index * 2) % 6
	mature_sparkle_anim.frame = (plot_index * 3) % 8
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


func refresh(plot_data: Dictionary, is_own: bool) -> void:
	var unlocked: bool = bool(plot_data.get("unlocked", false))
	var tier: int = int(plot_data.get("soil_tier", 0))
	var watered: bool = bool(plot_data.get("watered", true))
	var cid: String = String(plot_data.get("crop_id", ""))
	var stage: int = FarmManager.get_plot_stage(plot_data)

	soil_sprite.texture = CULTIVATED_SOIL[tier] if unlocked else FALLOW_SOIL[plot_index % FALLOW_SOIL.size()]
	_soil_color = WET_SOIL_COLOR if unlocked and watered else Color.WHITE
	_update_soil_color()

	if not unlocked:
		crop_sprite.visible = false
		_set_loop_anim(weed_anim, false)
		_set_loop_anim(bug_anim, false)
		_set_loop_anim(mature_sparkle_anim, false)
		dry_sprite.visible = false
		status_badge.visible = false
		return

	if cid.is_empty():
		crop_sprite.visible = false
		_set_loop_anim(weed_anim, false)
		_set_loop_anim(bug_anim, false)
		_set_loop_anim(mature_sparkle_anim, false)
		dry_sprite.visible = false
		status_badge.visible = false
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
			status_label.text = "可收获"
			status_badge.modulate = Color(1.0, 0.92, 0.35, 1.0)
			status_badge.visible = true
			mature_sparkle_anim.modulate = Color.WHITE
			_set_loop_anim(mature_sparkle_anim, true)
		elif FarmManager.can_steal_from_plot(plot_data, FarmManager.PLAYER_OWNER):
			status_label.text = "可偷取"
			status_badge.modulate = Color(1.0, 0.55, 0.45, 1.0)
			status_badge.visible = true
			mature_sparkle_anim.modulate = Color(1.0, 0.72, 0.58)
			_set_loop_anim(mature_sparkle_anim, true)
		else:
			status_badge.visible = false
			_set_loop_anim(mature_sparkle_anim, false)
	elif withered and is_own:
		status_label.text = "需铲除"
		status_badge.modulate = Color(0.82, 0.72, 0.62, 0.95)
		status_badge.visible = true
		_set_loop_anim(mature_sparkle_anim, false)
	else:
		status_badge.visible = false
		_set_loop_anim(mature_sparkle_anim, false)


func _set_loop_anim(anim: AnimatedSprite2D, active: bool) -> void:
	anim.visible = active
	if active:
		anim.process_mode = Node.PROCESS_MODE_INHERIT
		if not anim.is_playing():
			anim.play("default")
	else:
		if anim.is_playing():
			anim.stop()
		anim.process_mode = Node.PROCESS_MODE_DISABLED


func play_bounce() -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.08, 0.92), 0.08).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK)
