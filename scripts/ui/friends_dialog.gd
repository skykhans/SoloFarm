extends Control
class_name FriendsDialog

## Friends list modal: displays simulated neighbors, live stealable/helpable counts, and quick visit.

signal closed

@onready var panel: PanelContainer = $Center/Panel
@onready var title_label: Label = $Center/Panel/VBox/Header/TitleLabel
@onready var close_btn: Button = $Center/Panel/VBox/Header/CloseBtn
@onready var home_btn: Button = $Center/Panel/VBox/Header/HomeBtn
@onready var list_vbox: VBoxContainer = $Center/Panel/VBox/Scroll/List


func _ready() -> void:
	UITheme.style_modal_shell(panel, title_label, close_btn)
	UITheme.style_button(home_btn, UITheme.COL_GREEN)
	close_btn.pressed.connect(_close)
	home_btn.pressed.connect(func():
		FarmManager.switch_farm(FarmManager.PLAYER_OWNER)
		_close()
	)
	FarmManager.state_changed.connect(_on_state_changed)
	visible = false


func open_friends() -> void:
	visible = true
	_rebuild()


func _close() -> void:
	AudioManager.play_sfx("click")
	visible = false
	closed.emit()


func _on_state_changed() -> void:
	if visible:
		_rebuild()


func _rebuild() -> void:
	home_btn.visible = not FarmManager.is_viewing_own_farm()
	for c in list_vbox.get_children():
		list_vbox.remove_child(c)
		c.queue_free()

	for profile in GameData.FRIEND_PROFILES:
		var fid: String = profile["id"]
		var status: Dictionary = FarmManager.get_friend_status(fid)
		var stealable: int = int(status.get("stealable", 0))
		var helpable: int = int(status.get("helpable", 0))
		var has_dog: bool = FarmManager.is_friend_dog_active(fid)

		var card := PanelContainer.new()
		var is_current: bool = (FarmManager.viewing_owner_id == fid)
		var border_col := UITheme.COL_GOLD if is_current else Color(0.76, 0.62, 0.44)
		var sb := UITheme.make_panel_style(UITheme.COL_CARD, border_col, 12, 3 if is_current else 2)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		sb.shadow_size = 2
		card.add_theme_stylebox_override("panel", sb)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 14)
		card.add_child(hbox)

		var avatar := ColorRect.new()
		avatar.custom_minimum_size = Vector2(54, 54)
		avatar.color = profile["avatar_color"]
		var av_lbl := Label.new()
		av_lbl.text = String(profile["name"]).substr(0, 1)
		av_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		av_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		av_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		av_lbl.add_theme_font_size_override("font_size", 24)
		av_lbl.add_theme_color_override("font_color", Color.WHITE)
		avatar.add_child(av_lbl)
		hbox.add_child(avatar)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(info_v)

		var dog_tag := " · 有看门狗" if has_dog else ""
		info_v.add_child(UITheme.make_label("%s (Lv.%d%s)" % [profile["name"], int(profile["level"]), dog_tag], 17, UITheme.COL_WOOD_DARK))
		info_v.add_child(UITheme.make_label(String(profile["motto"]), 12, UITheme.COL_TEXT_MUTED))

		var status_row := HBoxContainer.new()
		status_row.add_theme_constant_override("separation", 10)
		info_v.add_child(status_row)
		if stealable > 0:
			status_row.add_child(UITheme.make_label("可偷取: %d 块地!" % stealable, 13, UITheme.COL_RED))
		else:
			status_row.add_child(UITheme.make_label("暂无成熟可偷", 13, UITheme.COL_TEXT_MUTED))
		if helpable > 0:
			status_row.add_child(UITheme.make_label("可帮忙护理: %d 块地" % helpable, 13, UITheme.COL_BLUE))

		var visit_btn := Button.new()
		visit_btn.text = "正在串门" if is_current else "去他家看看"
		visit_btn.disabled = is_current
		UITheme.style_button(visit_btn, UITheme.COL_RED if stealable > 0 else UITheme.COL_GREEN)
		visit_btn.pressed.connect(func():
			FarmManager.switch_farm(fid)
			_close()
		)
		hbox.add_child(visit_btn)

		list_vbox.add_child(card)
