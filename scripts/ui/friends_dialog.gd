extends Control
class_name FriendsDialog

## Friends list modal: displays simulated neighbors, live stealable/helpable counts, and quick visit.

signal closed

var _last_sig: String = ""

@onready var panel: PanelContainer = $Center/Panel
@onready var title_label: Label = $Center/Panel/VBox/Header/TitleLabel
@onready var close_btn: Button = $Center/Panel/VBox/Header/CloseBtn
@onready var home_btn: Button = $Center/Panel/VBox/Header/HomeBtn
@onready var list_vbox: VBoxContainer = $Center/Panel/VBox/Scroll/List


func _ready() -> void:
	UITheme.style_modal_shell(panel, title_label, close_btn)
	UITheme.set_button_icon(home_btn, "home", "回到我的农场")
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
	var sig_parts: PackedStringArray = [FarmManager.viewing_owner_id]
	var status_cache: Dictionary = {}
	for profile in GameData.FRIEND_PROFILES:
		var fid: String = profile["id"]
		var st: Dictionary = FarmManager.get_friend_status(fid)
		var active: bool = FarmManager.is_friend_dog_active(fid)
		status_cache[fid] = {"st": st, "dog": active}
		sig_parts.append("%s:%d:%d:%s" % [fid, int(st.get("stealable", 0)), int(st.get("helpable", 0)), str(active)])
	var sig := "|".join(sig_parts)
	if sig == _last_sig and list_vbox.get_child_count() > 0:
		return
	_last_sig = sig

	UITheme.clear_children(list_vbox)

	for profile in GameData.FRIEND_PROFILES:
		var fid: String = profile["id"]
		var cached_entry: Dictionary = status_cache[fid]
		var status: Dictionary = cached_entry["st"]
		var stealable: int = int(status.get("stealable", 0))
		var helpable: int = int(status.get("helpable", 0))
		var has_dog: bool = bool(cached_entry["dog"])

		var card := UITheme.make_card()
		var is_current: bool = (FarmManager.viewing_owner_id == fid)
		if is_current:
			var hi := UITheme.make_card_style().duplicate() as StyleBoxFlat
			hi.bg_color = Color("#e8eee0")
			card.add_theme_stylebox_override("panel", hi)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 14)
		card.add_child(hbox)

		var avatar_box := PanelContainer.new()
		avatar_box.custom_minimum_size = Vector2(62, 62)
		var portrait_bg := UITheme.make_tile_style(Color("#dfead9") if stealable > 0 else Color("#eee9db"))
		portrait_bg.set_content_margin_all(5)
		avatar_box.add_theme_stylebox_override("panel", portrait_bg)
		var avatar_tex := TextureRect.new()
		avatar_tex.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		avatar_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		avatar_tex.texture = UITheme.load_tex("res://assets/sprites/ui/avatar_%s.svg" % fid)
		avatar_box.add_child(avatar_tex)
		hbox.add_child(avatar_box)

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
