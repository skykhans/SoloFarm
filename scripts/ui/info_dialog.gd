extends Control
class_name InfoDialog

## Multi-tab informational modal: Daily Tasks, Crop Almanac, Farm Activity Logs, and Settings.

signal closed

var _active_tab: String = "tasks"
var _confirm_reset: bool = false

@onready var panel: PanelContainer = $Center/Panel
@onready var title_label: Label = $Center/Panel/VBox/Header/TitleLabel
@onready var close_btn: Button = $Center/Panel/VBox/Header/CloseBtn
@onready var tasks_tab: Button = $Center/Panel/VBox/Tabs/TasksTab
@onready var almanac_tab: Button = $Center/Panel/VBox/Tabs/AlmanacTab
@onready var logs_tab: Button = $Center/Panel/VBox/Tabs/LogsTab
@onready var settings_tab: Button = $Center/Panel/VBox/Tabs/SettingsTab
@onready var content_vbox: VBoxContainer = $Center/Panel/VBox/Scroll/Content


func _ready() -> void:
	UITheme.style_modal_shell(panel, title_label, close_btn)
	UITheme.set_button_icon(tasks_tab, "tasks", "每日任务")
	UITheme.set_button_icon(almanac_tab, "almanac", "作物图鉴")
	UITheme.set_button_icon(logs_tab, "logs", "消息动态")
	UITheme.set_button_icon(settings_tab, "settings", "设置与帮助")
	close_btn.pressed.connect(_close)
	tasks_tab.pressed.connect(func(): _switch("tasks"))
	almanac_tab.pressed.connect(func(): _switch("almanac"))
	logs_tab.pressed.connect(func(): _switch("logs"))
	settings_tab.pressed.connect(func(): _switch("settings"))
	FarmManager.state_changed.connect(_on_state_changed)
	visible = false


func open_tab(tab_name: String) -> void:
	_active_tab = tab_name
	_confirm_reset = false
	visible = true
	_rebuild()


func _close() -> void:
	AudioManager.play_sfx("click")
	visible = false
	closed.emit()


func _switch(tab_name: String) -> void:
	AudioManager.play_sfx("click")
	_active_tab = tab_name
	_confirm_reset = false
	_rebuild()


func _on_state_changed() -> void:
	if visible and _active_tab != "settings":
		_rebuild()


func _rebuild() -> void:
	UITheme.style_button(tasks_tab, UITheme.COL_GREEN if _active_tab == "tasks" else UITheme.COL_WOOD_MID)
	UITheme.style_button(almanac_tab, UITheme.COL_GREEN if _active_tab == "almanac" else UITheme.COL_WOOD_MID)
	UITheme.style_button(logs_tab, UITheme.COL_GREEN if _active_tab == "logs" else UITheme.COL_WOOD_MID)
	UITheme.style_button(settings_tab, UITheme.COL_GREEN if _active_tab == "settings" else UITheme.COL_WOOD_MID)

	UITheme.clear_children(content_vbox)

	match _active_tab:
		"tasks":
			title_label.text = "每日农场任务"
			_build_tasks()
		"almanac":
			title_label.text = "作物收集图鉴"
			_build_almanac()
		"logs":
			title_label.text = "农场消息动态"
			_build_logs()
		"settings":
			title_label.text = "设置与操作说明"
			_build_settings()


func _build_tasks() -> void:
	for t in GameData.DAILY_TASKS:
		var tid: String = t["id"]
		var prog: int = int(FarmManager.task_progress.get(t["metric"], 0))
		var target: int = int(t["target"])
		var claimed: bool = bool(FarmManager.task_claimed.get(tid, false))

		var card := UITheme.make_card()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		card.add_child(h)

		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UITheme.make_label("%s (%d / %d)" % [t["title"], mini(prog, target), target], 16, UITheme.COL_WOOD_DARK))
		v.add_child(UITheme.make_label(String(t["desc"]), 13, UITheme.COL_TEXT_MUTED))
		var reward_item_name: String = GameData.ITEMS[t["reward_item"]]["name"]
		v.add_child(UITheme.make_label(
			"奖励：%d 金币 + %d 经验 + %s x%d" % [int(t["reward_gold"]), int(t["reward_exp"]), reward_item_name, int(t["reward_item_count"])],
			12, Color(0.72, 0.42, 0.04)
		))

		var btn := Button.new()
		if claimed:
			btn.text = "已领取"
			btn.disabled = true
			UITheme.style_button(btn, Color(0.6, 0.6, 0.6))
		elif prog >= target:
			btn.text = "领取奖励"
			UITheme.style_button(btn, UITheme.COL_GOLD)
			btn.pressed.connect(func(): FarmManager.claim_task(tid))
		else:
			btn.text = "进行中"
			btn.disabled = true
			UITheme.style_button(btn, UITheme.COL_WOOD_MID)
		h.add_child(btn)
		content_vbox.add_child(card)


func _build_almanac() -> void:
	var unlocked_species := 0
	for cid in GameData.CROP_ORDER:
		if int(FarmManager.almanac_counts.get(cid, 0)) > 0:
			unlocked_species += 1
	content_vbox.add_child(UITheme.make_label("已点亮图鉴：%d / %d 种作物" % [unlocked_species, GameData.CROP_ORDER.size()], 16, UITheme.COL_WOOD_DARK))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	content_vbox.add_child(grid)

	for cid in GameData.CROP_ORDER:
		var crop: Dictionary = GameData.get_crop(cid)
		var total_harvested: int = int(FarmManager.almanac_counts.get(cid, 0))
		var card := UITheme.make_card(true)

		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		card.add_child(h)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(56, 56)
		icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = UITheme.load_tex(GameData.get_crop_texture_path(cid, GameData.STAGE_MATURE))
		if total_harvested == 0:
			icon.modulate = Color(0.25, 0.25, 0.25, 0.65)
		h.add_child(icon)

		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UITheme.make_label("%s (Lv.%d · %d季)" % [crop["name"], int(crop["unlock_level"]), int(crop["seasons"])], 15, UITheme.COL_WOOD_DARK))
		var desc := UITheme.make_label(String(crop["description"]), 12, UITheme.COL_TEXT_MUTED)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(desc)
		var count_txt := "累计收获：%d 个" % total_harvested if total_harvested > 0 else "尚未收获过该作物"
		v.add_child(UITheme.make_label(count_txt, 12, UITheme.COL_GREEN if total_harvested > 0 else UITheme.COL_TEXT_MUTED))

		grid.add_child(card)


func _build_logs() -> void:
	if FarmManager.logs.is_empty():
		content_vbox.add_child(UITheme.make_label("暂无农场动态。", 14, UITheme.COL_TEXT_MUTED))
		return
	for entry in FarmManager.logs:
		var card := UITheme.make_card()
		var txt := "[%s]  %s" % [entry.get("time", ""), entry.get("msg", "")]
		var lbl := UITheme.make_label(txt, 14, UITheme.COL_TEXT_DARK)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(lbl)
		content_vbox.add_child(card)


func _build_settings() -> void:
	var guide_card := UITheme.make_card()
	var gv := VBoxContainer.new()
	guide_card.add_child(gv)
	gv.add_child(UITheme.make_label("操作指南（参考经典QQ农场）", 17, UITheme.COL_WOOD_DARK))
	var guide_lbl := UITheme.make_label(
		"1. 左键点击土地：使用当前工具操作；【按住左键滑动】可连续收获、浇水、除草或播种！\n" +
		"2. 右键自家已开垦土地：打开【土地升级】面板，可升级为红土地、黑土地、金土地提高产量与速度！\n" +
		"3. 点击邮箱可快速查看偷菜与动态日志；点击狗窝可领养或喂食看门狗。\n" +
		"4. 离线收益：关闭游戏后现实时间仍会推动作物成长，下次打开即可收获！",
		13, UITheme.COL_TEXT_MUTED
	)
	guide_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gv.add_child(guide_lbl)
	content_vbox.add_child(guide_card)

	var audio_speed_card := UITheme.make_card()
	var ah := HBoxContainer.new()
	ah.add_theme_constant_override("separation", 10)
	audio_speed_card.add_child(ah)

	var bgm_btn := Button.new()
	bgm_btn.text = "音乐：开" if AudioManager.bgm_enabled else "音乐：关"
	UITheme.style_button(bgm_btn, UITheme.COL_GREEN if AudioManager.bgm_enabled else Color(0.55, 0.52, 0.48))
	bgm_btn.pressed.connect(func():
		AudioManager.set_bgm_enabled(not AudioManager.bgm_enabled)
		_rebuild()
	)
	ah.add_child(bgm_btn)

	var sfx_btn := Button.new()
	sfx_btn.text = "音效：开" if AudioManager.sfx_enabled else "音效：关"
	UITheme.style_button(sfx_btn, UITheme.COL_GREEN if AudioManager.sfx_enabled else Color(0.55, 0.52, 0.48))
	sfx_btn.pressed.connect(func():
		AudioManager.set_sfx_enabled(not AudioManager.sfx_enabled)
		_rebuild()
	)
	ah.add_child(sfx_btn)

	var sep := VSeparator.new()
	ah.add_child(sep)
	ah.add_child(UITheme.make_label("时间流速：", 15, UITheme.COL_WOOD_DARK))
	for spd in [1.0, 2.0, 5.0]:
		var sb_btn := Button.new()
		sb_btn.text = "%dx" % int(spd)
		UITheme.style_button(sb_btn, UITheme.COL_GOLD if is_equal_approx(FarmManager.time_scale, spd) else UITheme.COL_WOOD_MID)
		sb_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			FarmManager.set_time_scale(spd)
			_rebuild()
		)
		ah.add_child(sb_btn)
	content_vbox.add_child(audio_speed_card)

	var disp_card := UITheme.make_card()
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	disp_card.add_child(dv)

	var win_sz: Vector2i = DisplayServer.window_get_size()
	var disp_title := UITheme.make_label(
		"画面分辨率与帧率（当前窗口：%dx%d · 实时 %d FPS）：" % [win_sz.x, win_sz.y, int(Engine.get_frames_per_second())],
		15, UITheme.COL_WOOD_DARK
	)
	dv.add_child(disp_title)

	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 8)
	dv.add_child(res_row)
	var mode_labels := {
		"1280x720": "1280×720",
		"1600x900": "1600×900 (推荐)",
		"1920x1080": "1920×1080 (高清)",
		"fullscreen": "全屏显示",
	}
	for mode_id in FarmManager.DISPLAY_MODES:
		var mb := Button.new()
		mb.text = String(mode_labels.get(mode_id, mode_id))
		UITheme.style_button(mb, UITheme.COL_GOLD if FarmManager.display_mode == mode_id else UITheme.COL_WOOD_MID)
		mb.pressed.connect(func():
			AudioManager.play_sfx("click")
			FarmManager.set_display_mode(mode_id)
			_rebuild()
		)
		res_row.add_child(mb)

	var vs_row := HBoxContainer.new()
	vs_row.add_theme_constant_override("separation", 10)
	dv.add_child(vs_row)
	var vs_btn := Button.new()
	vs_btn.text = "垂直同步(VSync)：开启 (锁定刷新率)" if FarmManager.vsync_enabled else "垂直同步(VSync)：关闭 (高帧率 >=120FPS)"
	UITheme.style_button(vs_btn, UITheme.COL_WOOD_MID if FarmManager.vsync_enabled else UITheme.COL_GREEN)
	vs_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		FarmManager.set_vsync_enabled(not FarmManager.vsync_enabled)
		_rebuild()
	)
	vs_row.add_child(vs_btn)
	content_vbox.add_child(disp_card)

	var save_card := UITheme.make_card()
	var sv := HBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	save_card.add_child(sv)

	var save_btn := Button.new()
	save_btn.text = "立即保存进度"
	UITheme.style_button(save_btn, UITheme.COL_BLUE)
	save_btn.pressed.connect(func():
		FarmManager.save_game()
		AudioManager.play_sfx("click")
		FarmManager.toast_requested.emit("农场存档已保存！", "success")
	)
	sv.add_child(save_btn)

	var reset_btn := Button.new()
	reset_btn.text = "确认清空存档并重新开始？" if _confirm_reset else "重置存档"
	UITheme.style_button(reset_btn, UITheme.COL_RED)
	reset_btn.pressed.connect(func():
		if not _confirm_reset:
			_confirm_reset = true
			_rebuild()
		else:
			FarmManager.reset_save()
			_close()
	)
	sv.add_child(reset_btn)
	content_vbox.add_child(save_card)
