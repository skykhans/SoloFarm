extends SceneTree

## Headless verification test suite for SoloFarm core logic, sequence frames, and main scene.
## Run with: Godot_v4.7.2-stable_win64_console.exe --headless --path . -s res://tests/test_farm_logic.gd

func _initialize() -> void:
	await process_frame

	var game_data: Node = root.get_node("GameData")
	var audio_mgr: Node = root.get_node("AudioManager")
	var farm_mgr: Node = root.get_node("FarmManager")
	assert(game_data != null and audio_mgr != null and farm_mgr != null, "Autoloads must exist")

	audio_mgr.set_sfx_enabled(false)
	audio_mgr.set_bgm_enabled(false)
	farm_mgr.reset_save()

	# Instantiate full Main scene (FarmWorld + 18 FarmPlots + HUD + all Modals) to catch any runtime/node errors
	var main_packed: PackedScene = load("res://scenes/main.tscn")
	assert(main_packed != null, "main.tscn must load")
	var main_inst: Node = main_packed.instantiate()
	root.add_child(main_inst)
	await process_frame

	assert(farm_mgr.player_plots.size() == 18, "Should initialize 18 plots")
	assert(farm_mgr.friend_farms.size() == 6, "Should initialize 6 friend farms")
	assert(farm_mgr.gold == 300, "Initial gold should be 300")

	# Plot 0 starts mature (radish): harvest it with HAND tool
	farm_mgr.set_tool(game_data.ToolMode.HAND)
	var res_harvest: Dictionary = farm_mgr.interact_plot(0)
	assert(bool(res_harvest.get("ok", false)), "Plot 0 starts mature and should harvest")
	assert(farm_mgr.get_total_warehouse_items() > 0, "Warehouse should contain harvested radish")

	# Sell all harvested crops
	var sold_val: int = farm_mgr.sell_all_warehouse()
	assert(sold_val > 0, "Selling harvested radish should yield gold")
	assert(farm_mgr.get_total_warehouse_items() == 0, "Warehouse should be empty after sell_all")

	# Plant radish on empty plot 3
	farm_mgr.set_tool(game_data.ToolMode.SEED, "radish")
	var res_plant: Dictionary = farm_mgr.interact_plot(3)
	assert(bool(res_plant.get("ok", false)), "Should plant radish on plot 3")
	assert(farm_mgr.player_plots[3]["crop_id"] == "radish", "Plot 3 should contain radish")

	# Apply normal fertilizer (-30s) to mature 25s radish immediately
	farm_mgr.set_tool(game_data.ToolMode.FERTILIZE, "fert_normal")
	var res_fert: Dictionary = farm_mgr.interact_plot(3)
	assert(bool(res_fert.get("ok", false)), "Should fertilize plot 3")
	assert(farm_mgr.get_plot_stage(farm_mgr.player_plots[3]) == game_data.STAGE_MATURE, "Normal fertilizer (-30s) should mature 25s radish")

	# Switch to friend farm and back (verifies HUD dock rebuild + FarmWorld switch)
	farm_mgr.switch_farm("friend_xiaomei")
	assert(not farm_mgr.is_viewing_own_farm(), "Should be viewing friend farm")
	farm_mgr.switch_farm(farm_mgr.PLAYER_OWNER)
	assert(farm_mgr.is_viewing_own_farm(), "Should return to own farm")

	# Save & load roundtrip
	var gold_before: int = farm_mgr.gold
	farm_mgr.save_game()
	assert(FileAccess.file_exists(farm_mgr.SAVE_PATH), "Save file should exist")
	assert(farm_mgr.load_game(), "Save file should load cleanly")
	assert(farm_mgr.gold == gold_before, "Gold should persist across save/load")

	# Verify sequence-frame SpriteFrames slicing for all VFX and loop animations
	for vfx_key in SpriteSheetHelper.VFX_SPECS:
		var spec: Dictionary = SpriteSheetHelper.VFX_SPECS[vfx_key]
		var sf: SpriteFrames = SpriteSheetHelper.build_sprite_frames(
			String(spec["path"]), int(spec["frames"]), spec["size"] as Vector2i, float(spec["fps"]), false
		)
		assert(sf.get_frame_count("default") == int(spec["frames"]), "VFX frame count mismatch for " + vfx_key)

	var loop_checks: Array[Array] = [
		["res://assets/sprites/anim/anim_dog_idle_sheet.png", 6, Vector2i(128, 128)],
		["res://assets/sprites/anim/anim_dog_alert_sheet.png", 6, Vector2i(128, 128)],
		["res://assets/sprites/anim/anim_bug_sheet.png", 6, Vector2i(128, 128)],
		["res://assets/sprites/anim/anim_weed_sheet.png", 6, Vector2i(128, 128)],
		["res://assets/sprites/anim/anim_mature_sparkle_sheet.png", 8, Vector2i(128, 128)],
		["res://assets/sprites/anim/anim_butterfly_sheet.png", 6, Vector2i(96, 96)],
		["res://assets/sprites/anim/zhuge_skill_sheet.png", 10, Vector2i(200, 240)],
	]
	for item in loop_checks:
		var sf_loop: SpriteFrames = SpriteSheetHelper.build_sprite_frames(
			String(item[0]), int(item[1]), item[2] as Vector2i, 10.0, true
		)
		assert(sf_loop.get_frame_count("default") == int(item[1]), "Anim frame count mismatch for " + String(item[0]))

	# Test Zhuge Liang blessing helper
	farm_mgr.apply_zhuge_blessing(5.0)

	# Verify all UI dialogs open and rebuild cleanly
	var hud: Node = main_inst.get_node("HUD")
	hud.shop_dialog.open_shop("seeds")
	hud.shop_dialog.open_shop("items")
	hud.shop_dialog.open_shop("dog")
	hud.warehouse_dialog.open_warehouse()
	hud.friends_dialog.open_friends()
	hud.info_dialog.open_tab("tasks")
	hud.info_dialog.open_tab("almanac")
	hud.info_dialog.open_tab("logs")
	hud.info_dialog.open_tab("settings")

	# Clean up and reset back to pristine starter state
	main_inst.queue_free()
	await process_frame
	farm_mgr.reset_save()

	print("ALL SOLOFARM CORE LOGIC TESTS PASSED!")
	quit(0)
