extends CanvasLayer
class_name HUDController

## Main in-game HUD: paper top bar, tool dock,
## seed/fertilizer trays, live plot hover tooltip, soil upgrade popover, and toasts.

@export var farm_world_path: NodePath

var _farm_world: FarmWorld = null
var _hovered_plot_idx: int = -1
var _tooltip_timer: float = 0.0
var _tooltip_pos_dirty: bool = false
var _toast_tween: Tween = null
var _context_plot_idx: int = -1
var _tray_mode: String = "" # "" | "seed" | "fert"
var _tool_buttons: Dictionary = {}
var _wh_pill_btn: Button = null
var _friends_pill_btn: Button = null
var _fps_timer: float = 0.0
var _fps_frames: int = 0
var _last_fps_val: int = -1
var _farm_title: String = ""
var _last_hud_sig: String = ""
var _last_tray_sig: String = ""
var _last_tasks_hi: int = -1
var _last_guest_styled: String = ""
var _guest_palette_built: bool = false
var _cmd_palette_built: bool = false

@onready var guest_button: Button = $TopBar/Margin/HBox/GuestButton
@onready var commands_button: Button = $TopBar/Margin/HBox/CommandsButton
@onready var guest_palette: PanelContainer = $GuestPalette
@onready var commands_palette: PanelContainer = $CommandsPalette
@onready var xp_bar: ProgressBar = $TopBar/Margin/HBox/XPBar
@onready var gold_lbl: Label = $TopBar/Margin/HBox/GoldBox/GoldLbl
@onready var gem_lbl: Label = $TopBar/Margin/HBox/GemBox/GemLbl
@onready var home_btn: Button = $TopBar/Margin/HBox/HomeBtn
@onready var speed_btn: Button = $TopBar/Margin/HBox/SpeedBtn
@onready var tasks_btn: Button = $TopBar/Margin/HBox/TasksBtn
@onready var almanac_btn: Button = $TopBar/Margin/HBox/AlmanacBtn
@onready var logs_btn: Button = $TopBar/Margin/HBox/LogsBtn
@onready var settings_btn: Button = $TopBar/Margin/HBox/SettingsBtn

@onready var dock_panel: PanelContainer = $BottomDockWrap/BottomDock
@onready var dock_hbox: HBoxContainer = $BottomDockWrap/BottomDock/Margin/HBox
@onready var tray_panel: PanelContainer = $TrayPanel
@onready var tray_hbox: HBoxContainer = $TrayPanel/Margin/Scroll/HBox

@onready var tooltip_panel: PanelContainer = $HoverTooltip
@onready var tooltip_title: Label = $HoverTooltip/Margin/VBox/Title
@onready var tooltip_detail: Label = $HoverTooltip/Margin/VBox/Detail
@onready var tooltip_bar: ProgressBar = $HoverTooltip/Margin/VBox/ProgBar

@onready var plot_popover: PanelContainer = $PlotPopover
@onready var pop_title: Label = $PlotPopover/Margin/VBox/Title
@onready var pop_desc: Label = $PlotPopover/Margin/VBox/Desc
@onready var pop_upgrade_btn: Button = $PlotPopover/Margin/VBox/Btns/UpgradeBtn
@onready var pop_close_btn: Button = $PlotPopover/Margin/VBox/Btns/CloseBtn
@onready var seed_picker: PanelContainer = $SeedPicker
@onready var seed_grid: GridContainer = $SeedPicker/Seeds

@onready var toast_panel: PanelContainer = $ToastPanel
@onready var toast_lbl: Label = $ToastPanel/Margin/Label

@onready var shop_dialog: ShopDialog = $Modals/ShopDialog
@onready var warehouse_dialog: WarehouseDialog = $Modals/WarehouseDialog
@onready var friends_dialog: FriendsDialog = $Modals/FriendsDialog
@onready var info_dialog: InfoDialog = $Modals/InfoDialog


func _ready() -> void:
	_style_chrome()
	_build_bottom_dock()
	_wire_signals()

	if not farm_world_path.is_empty():
		_farm_world = get_node_or_null(farm_world_path) as FarmWorld
	if _farm_world != null:
		_farm_world.plot_hovered.connect(_on_plot_hovered)
		_farm_world.plot_context_requested.connect(_on_plot_context_requested)
		_farm_world.plot_seed_requested.connect(_open_seed_picker)
		_farm_world.mailbox_clicked.connect(func(): info_dialog.open_tab("logs"))
		_farm_world.dog_clicked.connect(func(): shop_dialog.open_shop("dog"))

	tooltip_panel.visible = false
	plot_popover.visible = false
	tray_panel.visible = false
	toast_panel.visible = false

	_build_guest_palettes()
	_refresh_all()


func _process(delta: float) -> void:
	_fps_timer += delta
	_fps_frames += 1
	if _fps_timer >= 0.35:
		var fps: int = int(round(float(_fps_frames) / maxf(0.001, _fps_timer)))
		_fps_timer = 0.0
		_fps_frames = 0
		if fps != _last_fps_val:
			_last_fps_val = fps
			_refresh_guest_tooltip()

	if _hovered_plot_idx >= 0 and tooltip_panel.visible:
		if _tooltip_pos_dirty:
			_tooltip_pos_dirty = false
			_position_floating_card(tooltip_panel, get_viewport().get_mouse_position() + Vector2(18, 18))
		_tooltip_timer += delta
		if _tooltip_timer >= 0.25:
			_tooltip_timer = 0.0
			_update_tooltip_content(_hovered_plot_idx)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mouse := (event as InputEventMouseButton).position
		if guest_palette.visible and not guest_palette.get_global_rect().has_point(mouse) and not guest_button.get_global_rect().has_point(mouse):
			guest_palette.hide()
		if commands_palette.visible and not commands_palette.get_global_rect().has_point(mouse) and not commands_button.get_global_rect().has_point(mouse):
			commands_palette.hide()
		if seed_picker.visible and not seed_picker.get_global_rect().has_point(mouse):
			seed_picker.hide()
	if _hovered_plot_idx >= 0 and tooltip_panel.visible and event is InputEventMouseMotion:
		_tooltip_pos_dirty = true


func _style_chrome() -> void:
	var top_bar := $TopBar as PanelContainer
	top_bar.add_theme_stylebox_override("panel", UITheme.make_panel_style(14, 6))

	UITheme.style_button(guest_button, UITheme.COL_GREEN)
	UITheme.style_button(commands_button, UITheme.COL_WOOD_MID)
	guest_button.expand_icon = true
	commands_button.icon = FarmGuestArt.command_icon(&"run")
	commands_button.expand_icon = true
	commands_button.tooltip_text = "人物动作"
	for palette in [guest_palette, commands_palette]:
		palette.add_theme_stylebox_override("panel", UITheme.make_panel_style(10, 10))
	var nav_font := UITheme.get_ui_font()
	UITheme.set_button_icon(home_btn, "home", "回到我的农场")
	UITheme.set_button_icon(speed_btn, "speed", "流速")
	UITheme.set_button_icon(tasks_btn, "tasks", "每日任务")
	UITheme.set_button_icon(almanac_btn, "almanac", "作物图鉴")
	UITheme.set_button_icon(logs_btn, "logs", "消息动态")
	UITheme.set_button_icon(settings_btn, "settings", "设置与帮助")
	var nav_buttons: Array[Button] = [home_btn, speed_btn, tasks_btn, almanac_btn, logs_btn, settings_btn]
	for button in nav_buttons:
		UITheme.style_button(button, UITheme.COL_WOOD_MID)

	UITheme.style_jade_progress_bar(xp_bar)
	UITheme.style_jade_progress_bar(tooltip_bar)

	dock_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(8, 4))
	tray_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(10, 6))
	tooltip_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(0, 0, 10))
	plot_popover.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	seed_picker.add_theme_stylebox_override("panel", UITheme.make_panel_style(10, 10))
	toast_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	for label in [tooltip_title, tooltip_detail, pop_title, pop_desc, toast_lbl]:
		label.add_theme_font_override("font", nav_font)
	tooltip_title.add_theme_color_override("font_color", UITheme.COL_TEXT_DARK)
	tooltip_detail.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	pop_title.add_theme_color_override("font_color", UITheme.COL_TEXT_DARK)
	pop_desc.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)

	UITheme.style_button(pop_upgrade_btn, UITheme.COL_GOLD)
	UITheme.style_button(pop_close_btn, UITheme.COL_WOOD_MID)


func _wire_signals() -> void:
	FarmManager.state_changed.connect(_refresh_all)
	FarmManager.farm_switched.connect(func(_id): _on_farm_switched())
	FarmManager.tool_changed.connect(func(_m, _id):
		seed_picker.hide()
		_refresh_tool_highlights()
	)
	FarmManager.toast_requested.connect(_show_toast)
	FarmManager.leveled_up.connect(_on_leveled_up)
	FarmManager.dog_alerted.connect(func(msg): _show_toast(msg, "success"))

	home_btn.pressed.connect(func(): FarmManager.switch_farm(FarmManager.PLAYER_OWNER))
	speed_btn.pressed.connect(_cycle_time_scale)
	tasks_btn.pressed.connect(func(): _open_info("tasks"))
	almanac_btn.pressed.connect(func(): _open_info("almanac"))
	logs_btn.pressed.connect(func(): _open_info("logs"))
	settings_btn.pressed.connect(func(): _open_info("settings"))

	pop_upgrade_btn.pressed.connect(_on_upgrade_plot_pressed)
	pop_close_btn.pressed.connect(func(): plot_popover.visible = false)


func _ensure_guest_palette() -> void:
	if _guest_palette_built:
		return
	_guest_palette_built = true
	for id in FarmGuestArt.GUESTS:
		var button := _palette_button(id, FarmGuestArt.caption(id), Vector2(79, 79))
		button.icon = FarmGuestArt.avatar(id)
		button.pressed.connect(func():
			guest_palette.hide()
			FarmManager.select_guest(id)
			_show_toast("已选择 " + FarmGuestArt.caption(id), "info")
		)
		$GuestPalette/Grid.add_child(button)


func _ensure_commands_palette() -> void:
	if _cmd_palette_built:
		return
	_cmd_palette_built = true
	for action in FarmGuestArt.COMMANDS:
		var button := _palette_button(action, FarmGuestArt.COMMANDS[action], Vector2(71, 61))
		button.pressed.connect(func():
			commands_palette.hide()
			_farm_world.send_guest_command(action)
		)
		button.icon = FarmGuestArt.command_icon(action)
		$CommandsPalette/Grid.add_child(button)


func _build_guest_palettes() -> void:
	guest_button.pressed.connect(func():
		var opening := not guest_palette.visible
		close_guest_palettes()
		if opening:
			_ensure_guest_palette()
			if _last_guest_styled != FarmManager.guest_id:
				_last_guest_styled = FarmManager.guest_id
				for button in $GuestPalette/Grid.get_children():
					UITheme.style_button(button, UITheme.COL_GREEN if button.name == FarmManager.guest_id else UITheme.COL_WOOD_MID)
			guest_palette.show()
	)
	commands_button.pressed.connect(func():
		var opening := not commands_palette.visible
		close_guest_palettes()
		if opening:
			_ensure_commands_palette()
			commands_palette.show()
	)

	for overlay in [guest_palette, commands_palette, shop_dialog, warehouse_dialog, friends_dialog, info_dialog]:
		overlay.visibility_changed.connect(_sync_guest_controls)


func _palette_button(id: StringName, hint: String, size: Vector2) -> Button:
	var button := Button.new()
	button.name = id
	button.tooltip_text = hint
	button.accessibility_name = hint
	button.expand_icon = true
	button.custom_minimum_size = size
	UITheme.style_button(button, UITheme.COL_WOOD_MID)
	return button


func close_guest_palettes() -> void:
	guest_palette.hide()
	commands_palette.hide()


func _sync_guest_controls() -> void:
	if _farm_world != null:
		_farm_world.guest.controls_blocked = guest_palette.visible or commands_palette.visible or shop_dialog.visible or warehouse_dialog.visible or friends_dialog.visible or info_dialog.visible


func _refresh_guest_tooltip() -> void:
	guest_button.accessibility_name = "切换人物 · " + FarmGuestArt.caption(FarmManager.guest_id)
	guest_button.tooltip_text = "%s\n切换人物 · %s · %d FPS" % [FarmGuestArt.caption(FarmManager.guest_id), _farm_title, maxi(_last_fps_val, 0)]


func _open_info(tab: String) -> void:
	AudioManager.play_sfx("click")
	_close_tray()
	plot_popover.visible = false
	info_dialog.open_tab(tab)


func _cycle_time_scale() -> void:
	AudioManager.play_sfx("click")
	if is_equal_approx(FarmManager.time_scale, 1.0):
		FarmManager.set_time_scale(2.0)
	elif is_equal_approx(FarmManager.time_scale, 2.0):
		FarmManager.set_time_scale(5.0)
	else:
		FarmManager.set_time_scale(1.0)
	_show_toast("时间流速切换为 %dx" % int(FarmManager.time_scale), "info")


# ---------------------------------------------------------------------------
# Bottom Action Dock & Seed/Fertilizer Trays
# ---------------------------------------------------------------------------
func _build_bottom_dock() -> void:
	UITheme.clear_children(dock_hbox)
	_tool_buttons.clear()
	_wh_pill_btn = null
	_friends_pill_btn = null

	var is_own: bool = FarmManager.is_viewing_own_farm()
	var tools: Array[Dictionary] = [
		{"mode": GameData.ToolMode.HAND, "label": "收获" if is_own else "偷取", "icon": "res://assets/sprites/ui/guochao/harvest.webp"},
	]
	if is_own:
		tools.append({"mode": GameData.ToolMode.SEED, "label": "播种", "icon": "res://assets/sprites/ui/guochao/seed.webp"})
	tools.append({"mode": GameData.ToolMode.WATER, "label": "浇水", "icon": "res://assets/sprites/ui/guochao/water.webp"})
	tools.append({"mode": GameData.ToolMode.WEED, "label": "除草", "icon": "res://assets/sprites/ui/guochao/weed.webp"})
	tools.append({"mode": GameData.ToolMode.BUG, "label": "杀虫", "icon": "res://assets/sprites/ui/guochao/bug.webp"})
	if is_own:
		tools.append({"mode": GameData.ToolMode.FERTILIZE, "label": "施肥", "icon": "res://assets/sprites/ui/guochao/fertilizer.webp"})
		tools.append({"mode": GameData.ToolMode.SHOVEL, "label": "铲除", "icon": "res://assets/sprites/ui/guochao/shovel.webp"})
	else:
		tools.append({"mode": GameData.ToolMode.PRANK_WEED, "label": "放草", "icon": "res://assets/sprites/ui/guochao/weed.webp"})
		tools.append({"mode": GameData.ToolMode.PRANK_BUG, "label": "放虫", "icon": "res://assets/sprites/ui/guochao/bug.webp"})

	for t in tools:
		var mode: int = int(t["mode"])
		var btn := _make_dock_button(String(t["label"]), String(t["icon"]))
		btn.pressed.connect(func(): _on_tool_button_pressed(mode))
		dock_hbox.add_child(btn)
		_tool_buttons[mode] = btn

	var sep := VSeparator.new()
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep.custom_minimum_size = Vector2(7, 40)
	var divider := StyleBoxLine.new()
	divider.color = Color("#d8cbb0")
	divider.vertical = true
	sep.add_theme_stylebox_override("separator", divider)
	dock_hbox.add_child(sep)

	if is_own:
		var harvest_all := _make_action_pill("一键全收", UITheme.COL_GOLD, "harvest_all")
		harvest_all.pressed.connect(func():
			_close_tray()
			FarmManager.harvest_all_own()
		)
		dock_hbox.add_child(harvest_all)

	var shop_btn := _make_action_pill("商店", UITheme.COL_WOOD_MID, "market")
	shop_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_close_tray()
		shop_dialog.open_shop("seeds")
	)
	dock_hbox.add_child(shop_btn)

	var wh_count: int = FarmManager.get_total_warehouse_items()
	var wh_txt := "仓库 · %d 件" % wh_count
	_wh_pill_btn = _make_action_pill(wh_txt, UITheme.COL_WOOD_MID, "warehouse")
	_wh_pill_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_close_tray()
		warehouse_dialog.open_warehouse()
	)
	dock_hbox.add_child(_wh_pill_btn)

	_friends_pill_btn = _make_action_pill("好友串门", UITheme.COL_WOOD_MID, "neighbors")
	_friends_pill_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_close_tray()
		friends_dialog.open_friends()
	)
	dock_hbox.add_child(_friends_pill_btn)

	_refresh_tool_highlights()


func _make_dock_button(caption: String, icon_path: String) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(64, 64)
	UITheme.set_button_icon(btn, icon_path.get_file().get_basename(), caption)
	btn.add_theme_constant_override("icon_max_width", 42)
	return btn


func _make_action_pill(caption: String, col: Color, icon_name: String) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(60, 54)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.set_button_icon(btn, icon_name, caption)
	btn.add_theme_constant_override("icon_max_width", 36)
	UITheme.style_button(btn, col)
	return btn


func _on_tool_button_pressed(mode: int) -> void:
	AudioManager.play_sfx("click")
	plot_popover.visible = false
	if mode == GameData.ToolMode.SEED:
		if _tray_mode == "seed" and tray_panel.visible:
			_close_tray()
		else:
			_open_seed_tray()
		FarmManager.set_tool(GameData.ToolMode.SEED, FarmManager.selected_seed_id)
	elif mode == GameData.ToolMode.FERTILIZE:
		if _tray_mode == "fert" and tray_panel.visible:
			_close_tray()
		else:
			_open_fert_tray()
		FarmManager.set_tool(GameData.ToolMode.FERTILIZE, FarmManager.selected_fert_id)
	else:
		_close_tray()
		FarmManager.set_tool(mode)


func _refresh_tool_highlights() -> void:
	for mode in _tool_buttons:
		var btn: Button = _tool_buttons[mode]
		var active: bool = (mode == FarmManager.current_tool)
		UITheme.style_button(btn, UITheme.COL_GREEN if active else UITheme.COL_WOOD_MID)


func _open_seed_tray() -> void:
	_tray_mode = "seed"
	_rebuild_tray()
	tray_panel.visible = true


func _open_fert_tray() -> void:
	_tray_mode = "fert"
	_rebuild_tray()
	tray_panel.visible = true


func _close_tray() -> void:
	_tray_mode = ""
	_last_tray_sig = ""
	tray_panel.visible = false


func _compute_tray_sig() -> String:
	if _tray_mode == "seed":
		var parts: PackedStringArray = ["seed", FarmManager.selected_seed_id]
		for cid in GameData.CROP_ORDER:
			var cnt: int = int(FarmManager.seed_bag.get(cid, 0))
			if cnt > 0:
				parts.append("%s:%d" % [cid, cnt])
		return "|".join(parts)
	if _tray_mode == "fert":
		var parts: PackedStringArray = ["fert", FarmManager.selected_fert_id]
		for fid in ["fert_normal", "fert_fast", "fert_super"]:
			var cnt: int = int(FarmManager.item_bag.get(fid, 0))
			if cnt > 0:
				parts.append("%s:%d" % [fid, cnt])
		return "|".join(parts)
	return ""


func _rebuild_tray() -> void:
	var sig: String = _compute_tray_sig()
	if sig == _last_tray_sig and tray_hbox.get_child_count() > 0:
		return
	_last_tray_sig = sig
	UITheme.clear_children(tray_hbox)

	if _tray_mode == "seed":
		var any_seed := false
		for cid in GameData.CROP_ORDER:
			var cnt: int = int(FarmManager.seed_bag.get(cid, 0))
			if cnt <= 0:
				continue
			any_seed = true
			var crop: Dictionary = GameData.get_crop(cid)
			var selected: bool = (FarmManager.selected_seed_id == cid)
			var b := Button.new()
			b.custom_minimum_size = Vector2(120, 56)
			b.text = "%s x%d" % [crop["name"], cnt]
			b.icon = UITheme.load_tex(GameData.get_crop_texture_path(cid, GameData.STAGE_MATURE))
			b.expand_icon = true
			UITheme.style_button(b, UITheme.COL_GOLD if selected else UITheme.COL_WOOD_MID)
			b.pressed.connect(func():
				AudioManager.play_sfx("click")
				FarmManager.set_tool(GameData.ToolMode.SEED, cid)
				_rebuild_tray()
			)
			tray_hbox.add_child(b)

		if not any_seed:
			tray_hbox.add_child(UITheme.make_label("锦囊空了~", 14, UITheme.COL_TEXT_MUTED))

		var buy_more := Button.new()
		buy_more.text = "+ 买种子"
		buy_more.custom_minimum_size = Vector2(98, 56)
		UITheme.style_button(buy_more, UITheme.COL_GREEN)
		buy_more.pressed.connect(func():
			_close_tray()
			shop_dialog.open_shop("seeds")
		)
		tray_hbox.add_child(buy_more)

	elif _tray_mode == "fert":
		var any_fert := false
		for fid in ["fert_normal", "fert_fast", "fert_super"]:
			var cnt: int = int(FarmManager.item_bag.get(fid, 0))
			if cnt <= 0:
				continue
			any_fert = true
			var item: Dictionary = GameData.ITEMS[fid]
			var selected: bool = (FarmManager.selected_fert_id == fid)
			var b := Button.new()
			b.custom_minimum_size = Vector2(142, 56)
			b.text = "%s x%d\n(-%ds)" % [item["name"], cnt, int(item["reduce_seconds"])]
			UITheme.style_button(b, UITheme.COL_GOLD if selected else UITheme.COL_WOOD_MID)
			b.pressed.connect(func():
				AudioManager.play_sfx("click")
				FarmManager.set_tool(GameData.ToolMode.FERTILIZE, fid)
				_rebuild_tray()
			)
			tray_hbox.add_child(b)

		if not any_fert:
			tray_hbox.add_child(UITheme.make_label("暂无灵肥~", 14, UITheme.COL_TEXT_MUTED))

		var buy_fert := Button.new()
		buy_fert.text = "+ 买化肥"
		buy_fert.custom_minimum_size = Vector2(98, 56)
		UITheme.style_button(buy_fert, UITheme.COL_GREEN)
		buy_fert.pressed.connect(func():
			_close_tray()
			shop_dialog.open_shop("items")
		)
		tray_hbox.add_child(buy_fert)


# ---------------------------------------------------------------------------
# Refresh HUD & Tooltips
# ---------------------------------------------------------------------------
func _refresh_all() -> void:
	var title_txt: String = FarmManager.get_active_farm_title()
	var need_exp: int = GameData.exp_needed_for_level(FarmManager.level)
	var claimable: int = FarmManager.get_claimable_task_count()
	var wh_cnt: int = FarmManager.get_total_warehouse_items() if _wh_pill_btn != null else -1
	var total_steal: int = FarmManager.get_total_friend_stealable() if _friends_pill_btn != null else -1

	var hud_sig: String = "%s|%d|%d|%d|%d|%d|%d|%d|%d|%s" % [
		title_txt, FarmManager.level, FarmManager.exp, FarmManager.gold, FarmManager.gems,
		int(FarmManager.time_scale), claimable, wh_cnt, total_steal, FarmManager.guest_id
	]
	if hud_sig != _last_hud_sig:
		_last_hud_sig = hud_sig
		_farm_title = title_txt
		guest_button.icon = FarmGuestArt.avatar(FarmManager.guest_id)
		_refresh_guest_tooltip()
		xp_bar.max_value = need_exp
		xp_bar.value = FarmManager.exp
		xp_bar.tooltip_text = "等级 %d · 经验 %d / %d" % [FarmManager.level, FarmManager.exp, need_exp]
		gold_lbl.text = str(FarmManager.gold)
		gem_lbl.text = str(FarmManager.gems)

		home_btn.visible = not FarmManager.is_viewing_own_farm()
		speed_btn.tooltip_text = "流速 %dx" % int(FarmManager.time_scale)
		tasks_btn.tooltip_text = "每日任务 · %d 项可领取" % claimable
		var tasks_hi: int = 1 if claimable > 0 else 0
		if tasks_hi != _last_tasks_hi:
			_last_tasks_hi = tasks_hi
			UITheme.style_button(tasks_btn, UITheme.COL_GOLD if tasks_hi == 1 else UITheme.COL_WOOD_MID)

		if _wh_pill_btn != null:
			_wh_pill_btn.tooltip_text = "仓库 · %d 件" % wh_cnt

		if _friends_pill_btn != null:
			_friends_pill_btn.tooltip_text = "好友串门 · %d 块地可偷取" % total_steal

	if tray_panel.visible:
		_rebuild_tray()


func _on_farm_switched() -> void:
	_close_tray()
	plot_popover.visible = false
	seed_picker.hide()
	_build_bottom_dock()
	_refresh_all()


func _on_plot_hovered(plot_idx: int, screen_pos: Vector2) -> void:
	_hovered_plot_idx = plot_idx
	if plot_idx < 0 or seed_picker.visible:
		tooltip_panel.visible = false
		return
	_update_tooltip_content(plot_idx)
	tooltip_panel.visible = true
	_position_floating_card(tooltip_panel, screen_pos + Vector2(18, 18))


func _update_tooltip_content(plot_idx: int) -> void:
	var plots: Array = FarmManager.get_active_plots()
	if plot_idx < 0 or plot_idx >= plots.size():
		tooltip_panel.visible = false
		return
	var p: Dictionary = plots[plot_idx]
	var is_own: bool = FarmManager.is_viewing_own_farm()

	if not bool(p["unlocked"]):
		var rule: Dictionary = GameData.PLOT_UNLOCK_RULES.get(plot_idx, {"level": 1, "cost": 200})
		tooltip_title.text = "第 %d 块土地 (未开垦)" % (plot_idx + 1)
		tooltip_detail.text = "需要 Lv.%d · 花费 %d 金币\n左键点击即可开垦" % [int(rule["level"]), int(rule["cost"])] if is_own else "好友尚未开垦此地块"
		tooltip_bar.visible = false
		return

	var tier_info: Dictionary = GameData.get_soil_tier(int(p["soil_tier"]))
	var cid: String = String(p["crop_id"])
	if cid.is_empty():
		tooltip_title.text = "第 %d 块地 · %s" % [plot_idx + 1, tier_info["name"]]
		var bonus_pct := int(round(float(tier_info["yield_bonus"]) * 100.0))
		tooltip_detail.text = "空闲中 (产量+%d%%)\n左键选种 · 右键升级土壤" % bonus_pct if is_own else "好友这块地暂无作物"
		tooltip_bar.visible = false
		return

	var crop: Dictionary = GameData.get_crop(cid)
	var stage: int = FarmManager.get_plot_stage(p)
	var stage_name: String = GameData.STAGE_NAMES[stage] if stage >= 0 and stage < GameData.STAGE_NAMES.size() else ""
	tooltip_title.text = "%s (第%d/%d季) · %s" % [crop["name"], int(p["season"]), int(crop["seasons"]), stage_name]

	if bool(p["withered"]):
		tooltip_detail.text = "作物已枯萎，请用铲子翻地清理！" if is_own else "作物已枯萎"
		tooltip_bar.visible = false
		return

	if stage == GameData.STAGE_MATURE:
		tooltip_detail.text = "剩余产量：%d / %d 个 (%s)\n%s" % [
			int(p["remaining_yield"]),
			int(p["total_yield"]),
			tier_info["name"],
			"点击立即收获！" if is_own else ("点击偷取好友果实！" if FarmManager.can_steal_from_plot(p, FarmManager.PLAYER_OWNER) else "你已经偷过或留给好友啦"),
		]
		tooltip_bar.visible = true
		tooltip_bar.value = 100.0
		return

	var prog: float = FarmManager.get_plot_progress(p)
	var rem_sec: float = FarmManager.get_remaining_seconds(p)
	var alerts: Array[String] = []
	if not bool(p["watered"]):
		alerts.append("缺水")
	if bool(p["has_weed"]):
		alerts.append("长草")
	if bool(p["has_bug"]):
		alerts.append("生虫")
	var alert_str := "状态：" + " / ".join(alerts) if not alerts.is_empty() else "生长状态极佳"
	var hint := "\n右键可升级土壤 (%s)" % tier_info["name"] if is_own else ""
	tooltip_detail.text = "距离成熟：%s\n%s%s" % [GameData.format_duration(rem_sec), alert_str, hint]
	tooltip_bar.visible = true
	tooltip_bar.value = prog * 100.0


func _open_seed_picker(plot_idx: int, screen_pos: Vector2) -> void:
	if not FarmManager.can_plant_plot(plot_idx):
		return
	seed_picker.hide()
	plot_popover.hide()
	tooltip_panel.hide()
	UITheme.clear_children(seed_grid)
	for crop_id: String in GameData.CROP_ORDER:
		var stock := int(FarmManager.seed_bag.get(crop_id, 0))
		if stock <= 0:
			continue
		var crop_name := String(GameData.get_crop(crop_id)["name"])
		var button := Button.new()
		button.custom_minimum_size = Vector2(62, 62)
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.icon = UITheme.load_tex(GameData.get_crop_texture_path(crop_id, GameData.STAGE_MATURE))
		button.tooltip_text = "%s · 种子余 %d" % [crop_name, stock]
		button.accessibility_name = button.tooltip_text
		button.pressed.connect(func():
			seed_picker.hide()
			_farm_world.plant_seed_at(plot_idx, crop_id)
		)
		UITheme.style_button(button, UITheme.COL_WOOD_MID)
		seed_grid.add_child(button)
	if seed_grid.get_child_count() == 0:
		_show_toast("种子袋空了，去商店买点新种子吧！")
		return
	seed_picker.show()
	seed_picker.reset_size()
	_position_floating_card(seed_picker, screen_pos + Vector2(10, 10))


func _on_plot_context_requested(plot_idx: int, screen_pos: Vector2) -> void:
	if not FarmManager.is_viewing_own_farm():
		return
	seed_picker.hide()
	var plots: Array = FarmManager.get_active_plots()
	if plot_idx < 0 or plot_idx >= plots.size():
		return
	var p: Dictionary = plots[plot_idx]
	if not bool(p["unlocked"]):
		FarmManager.unlock_plot(plot_idx)
		return

	_context_plot_idx = plot_idx
	var tier: int = int(p["soil_tier"])
	var cur_info: Dictionary = GameData.get_soil_tier(tier)
	pop_title.text = "第 %d 块地 · %s" % [plot_idx + 1, cur_info["name"]]
	if tier >= 3:
		pop_desc.text = "已是顶级金土地！\n产量 +65% | 速度 +38% | 经验 +50%"
		pop_upgrade_btn.visible = false
	else:
		var nxt: Dictionary = GameData.get_soil_tier(tier + 1)
		pop_desc.text = "下一级：%s\n产量 +%d%% · 速度 +%d%% · 经验 +%d%%\n要求：Lv.%d · 费用：%d 金币" % [
			nxt["name"],
			int(round(float(nxt["yield_bonus"]) * 100.0)),
			int(round(float(nxt["speed_bonus"]) * 100.0)),
			int(round(float(nxt["exp_bonus"]) * 100.0)),
			int(nxt["unlock_level"]),
			int(nxt["upgrade_cost"]),
		]
		pop_upgrade_btn.visible = true
		pop_upgrade_btn.text = "升级为%s (%d金)" % [nxt["name"], int(nxt["upgrade_cost"])]
		pop_upgrade_btn.disabled = FarmManager.level < int(nxt["unlock_level"]) or FarmManager.gold < int(nxt["upgrade_cost"])

	plot_popover.visible = true
	_position_floating_card(plot_popover, screen_pos + Vector2(10, 10))


func _on_upgrade_plot_pressed() -> void:
	if _context_plot_idx >= 0:
		FarmManager.upgrade_plot_soil(_context_plot_idx)
		plot_popover.visible = false


func _position_floating_card(card: Control, desired_pos: Vector2) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var sz: Vector2 = card.size
	var x: float = clampf(desired_pos.x, 8.0, maxf(8.0, vp.x - sz.x - 12.0))
	var y: float = clampf(desired_pos.y, 74.0, maxf(74.0, vp.y - sz.y - 12.0))
	card.position = Vector2(x, y)


func _on_leveled_up(new_level: int, bonus_gold: int) -> void:
	_show_toast("恭喜升级到 Lv.%d！获得奖励 +%d 金币，+5 玉佩！" % [new_level, bonus_gold], "success")


func _show_toast(text: String, kind: String = "info") -> void:
	toast_lbl.text = text
	var col := UITheme.COL_TEXT_DARK
	if kind == "warn":
		col = UITheme.COL_RED
	elif kind == "success":
		col = UITheme.COL_GREEN
	toast_lbl.add_theme_color_override("font_color", col)
	toast_panel.visible = true
	toast_panel.modulate.a = 1.0
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.4)
	_toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(func(): toast_panel.visible = false)
