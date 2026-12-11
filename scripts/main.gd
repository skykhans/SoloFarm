extends Node

## Main root controller uniting FarmWorld and HUD, plus keyboard shortcuts.

@onready var hud: HUDController = $HUD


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
				hud.tray_panel.visible = false
