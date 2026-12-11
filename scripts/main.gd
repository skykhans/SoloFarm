extends Node

## Main root controller uniting FarmWorld and HUD, plus keyboard shortcuts.

const LOOP_ANIM_SHEETS: Array[String] = [
	"res://assets/sprites/anim/anim_weed_sheet.png",
	"res://assets/sprites/anim/anim_bug_sheet.png",
	"res://assets/sprites/anim/anim_mature_sparkle_sheet.png",
]

@onready var hud: HUDController = $HUD


func _ready() -> void:
	# Decode every lazily-used texture on worker threads so the first harvest,
	# step dust, skill cast or crop stage change never stalls a frame.
	SpriteSheetHelper.warmup_async(_collect_warmup_paths())


func _process(_delta: float) -> void:
	if SpriteSheetHelper.poll_warmup() == 0:
		set_process(false)


func _collect_warmup_paths() -> Array[String]:
	var paths: Array[String] = []
	for stage in [GameData.STAGE_SEED, GameData.STAGE_SPROUT, GameData.STAGE_GROWING, GameData.STAGE_WITHERED]:
		paths.append(GameData.get_crop_texture_path("", stage))
	for cid in GameData.CROP_ORDER:
		paths.append(GameData.get_crop_texture_path(cid, GameData.STAGE_FLOWERING))
		paths.append(GameData.get_crop_texture_path(cid, GameData.STAGE_MATURE))
	paths.append_array(LOOP_ANIM_SHEETS)
	for spec: Dictionary in SpriteSheetHelper.VFX_SPECS.values():
		paths.append(String(spec["path"]))
	paths.append_array(FarmGuestArt.lazy_sheet_paths())
	return paths


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		match k.keycode:
			KEY_1:
				FarmManager.set_tool(GameData.ToolMode.HAND)
			KEY_2:
				if FarmManager.is_viewing_own_farm():
					FarmManager.set_tool(GameData.ToolMode.SEED, FarmManager.selected_seed_id)
			KEY_3:
				FarmManager.set_tool(GameData.ToolMode.WATER)
			KEY_4:
				FarmManager.set_tool(GameData.ToolMode.WEED)
			KEY_5:
				FarmManager.set_tool(GameData.ToolMode.BUG)
			KEY_6:
				if FarmManager.is_viewing_own_farm():
					FarmManager.set_tool(GameData.ToolMode.FERTILIZE, FarmManager.selected_fert_id)
			KEY_7:
				if FarmManager.is_viewing_own_farm():
					FarmManager.set_tool(GameData.ToolMode.SHOVEL)
			KEY_ESCAPE:
				hud.close_guest_palettes()
				hud.shop_dialog.visible = false
				hud.warehouse_dialog.visible = false
				hud.friends_dialog.visible = false
				hud.info_dialog.visible = false
				hud.plot_popover.visible = false
				hud.seed_picker.hide()
				hud.tray_panel.visible = false
