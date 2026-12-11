extends RefCounted
class_name UITheme

## Shared paper surfaces and muted ink colors for the farm interface.

const COL_PARCHMENT := Color("#f8f3e6")
const COL_WOOD_DARK := Color("#2f4235")
const COL_WOOD_MID := Color("#6d6655")
const COL_TEXT_DARK := COL_WOOD_DARK
const COL_TEXT_MUTED := Color("#675d4c")
const COL_GREEN := Color("#387150")
const COL_GOLD := Color("#98671b")
const COL_BLUE := Color("#3b6680")
const COL_RED := Color("#a64b3d")

static var _btn_theme_cache: Dictionary = {}
static var _card_style_cached: StyleBoxFlat
static var _modal_style_cached: StyleBoxFlat
static var _modal_theme: Theme
static var _jade_bar_bg: StyleBoxFlat
static var _jade_bar_fill: StyleBoxFlat
static var _ui_font: SystemFont


static func load_tex(path: String) -> Texture2D:
	return SpriteSheetHelper.load_sheet_texture(path)


static func get_ui_font() -> SystemFont:
	if _ui_font == null:
		_ui_font = SystemFont.new()
		_ui_font.font_names = PackedStringArray(["Noto Sans SC", "Microsoft YaHei UI", "Microsoft YaHei"])
		_ui_font.font_weight = 500
	return _ui_font


static func set_button_icon(button: Button, icon_name: String, hint: String) -> void:
	button.text = ""
	button.icon = load_tex("res://assets/sprites/ui/guochao/%s.webp" % icon_name)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = hint
	button.add_theme_constant_override("icon_max_width", 32)


static func make_panel_style(pad_x: float = 0, pad_y: float = 0, radius: int = 14) -> StyleBoxFlat:
	var panel := make_tile_style(COL_PARCHMENT, radius)
	panel.border_color = Color("#d8cbb0")
	panel.set_border_width_all(1)
	panel.content_margin_left = pad_x
	panel.content_margin_right = pad_x
	panel.content_margin_top = pad_y
	panel.content_margin_bottom = pad_y
	panel.shadow_color = Color("#3a332326")
	panel.shadow_size = 6
	panel.shadow_offset = Vector2(0, 3)
	return panel


static func make_tile_style(background: Color, radius: int = 8) -> StyleBoxFlat:
	var tile := StyleBoxFlat.new()
	tile.bg_color = background
	tile.set_corner_radius_all(radius)
	return tile


static func make_card_style() -> StyleBoxFlat:
	if _card_style_cached == null:
		_card_style_cached = make_panel_style(14, 10, 10)
		_card_style_cached.bg_color = Color("#fffbef")
		_card_style_cached.border_color = Color("#e3dac5")
		_card_style_cached.shadow_size = 0
	return _card_style_cached


static func style_button(btn: Button, accent: Color) -> void:
	var background := Color("#eee9db")
	var ink := COL_TEXT_DARK
	match accent:
		COL_GREEN:
			background = Color("#dfead9")
			ink = Color("#28563a")
		COL_GOLD:
			background = Color("#f0e1bc")
			ink = Color("#634815")
		COL_BLUE:
			background = Color("#dee9e9")
			ink = Color("#35565d")
		COL_RED:
			background = Color("#f1dfd5")
			ink = Color("#853e32")

	if not _btn_theme_cache.has(background):
		var normal := make_tile_style(background)
		normal.content_margin_left = 12
		normal.content_margin_right = 12
		normal.content_margin_top = 5
		normal.content_margin_bottom = 5
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = background.darkened(0.06)
		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = background.darkened(0.13)
		var disabled := normal.duplicate() as StyleBoxFlat
		disabled.bg_color = Color("#ede9df")
		var btn_theme := Theme.new()
		btn_theme.set_stylebox("normal", "Button", normal)
		btn_theme.set_stylebox("hover", "Button", hover)
		btn_theme.set_stylebox("pressed", "Button", pressed)
		btn_theme.set_stylebox("disabled", "Button", disabled)
		btn_theme.set_color("font_color", "Button", ink)
		btn_theme.set_color("font_hover_color", "Button", ink)
		btn_theme.set_color("font_pressed_color", "Button", ink)
		btn_theme.set_color("font_disabled_color", "Button", Color("#6b6659"))
		btn_theme.set_font("font", "Button", get_ui_font())
		_btn_theme_cache[background] = btn_theme
	btn.theme = _btn_theme_cache[background] as Theme
	btn.focus_mode = Control.FOCUS_NONE


static func style_modal_shell(panel: PanelContainer, title_lbl: Label, close_btn: Button) -> void:
	if _modal_style_cached == null:
		_modal_style_cached = make_panel_style(24, 20, 16)
		_modal_theme = Theme.new()
		_modal_theme.default_font = get_ui_font()
		_modal_theme.set_stylebox("scroll", "VScrollBar", make_tile_style(Color("#ede6d6"), 4))
		_modal_theme.set_stylebox("grabber", "VScrollBar", make_tile_style(Color("#a4b49c"), 4))
		_modal_theme.set_stylebox("grabber_highlight", "VScrollBar", make_tile_style(Color("#879c80"), 4))
		_modal_theme.set_stylebox("grabber_pressed", "VScrollBar", make_tile_style(Color("#6e8967"), 4))
		_modal_theme.get_stylebox("scroll", "VScrollBar").set_content_margin_all(3)
	panel.theme = _modal_theme
	panel.add_theme_stylebox_override("panel", _modal_style_cached)
	title_lbl.add_theme_color_override("font_color", COL_TEXT_DARK)
	title_lbl.add_theme_font_size_override("font_size", 22)
	close_btn.text = "×"
	close_btn.tooltip_text = "关闭"
	style_button(close_btn, COL_WOOD_MID)


static func style_jade_progress_bar(bar: ProgressBar) -> void:
	if _jade_bar_bg == null:
		_jade_bar_bg = make_tile_style(Color("#eee9db"))
		_jade_bar_fill = make_tile_style(Color("#a4bb9b"))
	bar.add_theme_stylebox_override("background", _jade_bar_bg)
	bar.add_theme_stylebox_override("fill", _jade_bar_fill)
	bar.add_theme_color_override("font_color", COL_TEXT_DARK)
	bar.add_theme_font_override("font", get_ui_font())
	bar.add_theme_font_size_override("font_size", 13)


static func make_card(expand_x: bool = false) -> PanelContainer:
	var card := PanelContainer.new()
	if expand_x:
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", make_card_style())
	return card


static func clear_children(container: Node) -> void:
	for c in container.get_children():
		container.remove_child(c)
		c.queue_free()


static func make_label(txt: String, size: int = 14, col: Color = COL_TEXT_DARK) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", get_ui_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l
