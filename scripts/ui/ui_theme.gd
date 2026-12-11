extends RefCounted
class_name UITheme

## Shared Guochao (rice-paper, rosewood, gold filigree, jade & cinnabar) 9-slice StyleBox builders.

const COL_PARCHMENT := Color(0.96, 0.91, 0.80, 0.99)
const COL_CARD := Color(0.98, 0.94, 0.85, 1.0)
const COL_WOOD_DARK := Color(0.28, 0.16, 0.08, 1.0)
const COL_WOOD_MID := Color(0.49, 0.29, 0.14, 1.0)
const COL_TEXT_DARK := Color(0.25, 0.14, 0.07, 1.0)
const COL_TEXT_MUTED := Color(0.46, 0.32, 0.20, 1.0)
const COL_GREEN := Color(0.22, 0.56, 0.35, 1.0)
const COL_GOLD := Color(0.88, 0.65, 0.18, 1.0)
const COL_BLUE := Color(0.22, 0.50, 0.62, 1.0)
const COL_RED := Color(0.76, 0.22, 0.15, 1.0)

const TEX_PANEL_SCROLL := "res://assets/sprites/ui/guochao/panel_scroll.png"
const TEX_PANEL_TOPBAR := "res://assets/sprites/ui/guochao/panel_topbar.png"
const TEX_PANEL_DOCK := "res://assets/sprites/ui/guochao/panel_dock.png"
const TEX_PANEL_CARD := "res://assets/sprites/ui/guochao/panel_card.png"
const TEX_SLOT_IDLE := "res://assets/sprites/ui/guochao/slot_circle.png"
const TEX_SLOT_ACTIVE := "res://assets/sprites/ui/guochao/slot_circle_active.png"
const TEX_BTN_JADE := "res://assets/sprites/ui/guochao/btn_jade.png"
const TEX_BTN_GOLD := "res://assets/sprites/ui/guochao/btn_gold.png"
const TEX_BTN_CINNABAR := "res://assets/sprites/ui/guochao/btn_cinnabar.png"
const TEX_BTN_WOOD := "res://assets/sprites/ui/guochao/btn_wood.png"


static func load_tex(path: String) -> Texture2D:
	return SpriteSheetHelper.load_sheet_texture(path)


static func make_texture_style(tex_path: String, margin_l: float, margin_t: float,
		margin_r: float, margin_b: float, pad_x: float = 12.0, pad_y: float = 8.0,
		tint: Color = Color.WHITE) -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = load_tex(tex_path)
	st.texture_margin_left = margin_l
	st.texture_margin_top = margin_t
	st.texture_margin_right = margin_r
	st.texture_margin_bottom = margin_b
	st.content_margin_left = pad_x
	st.content_margin_top = pad_y
	st.content_margin_right = pad_x
	st.content_margin_bottom = pad_y
	st.modulate_color = tint
	return st


static func make_panel_style(bg: Color = COL_PARCHMENT, border: Color = COL_WOOD_DARK,
		radius: int = 16, border_w: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.14, 0.07, 0.02, 0.28)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_card_style() -> StyleBoxTexture:
	return make_texture_style(TEX_PANEL_CARD, 18.0, 18.0, 18.0, 18.0, 14.0, 11.0)


static func style_button(btn: Button, base_col: Color, text_col: Color = Color.WHITE, _radius: int = 10) -> void:
	var tex_path := TEX_BTN_WOOD
	var tint := Color.WHITE
	if base_col.is_equal_approx(COL_GREEN):
		tex_path = TEX_BTN_JADE
	elif base_col.is_equal_approx(COL_GOLD):
		tex_path = TEX_BTN_GOLD
		text_col = Color(0.24, 0.12, 0.04, 1.0)
	elif base_col.is_equal_approx(COL_RED):
		tex_path = TEX_BTN_CINNABAR
	elif base_col.is_equal_approx(COL_BLUE):
		tex_path = TEX_BTN_JADE
		tint = Color(0.86, 0.96, 1.08, 1.0)

	btn.add_theme_stylebox_override("normal", make_texture_style(tex_path, 16, 12, 16, 14, 12, 6, tint))
	btn.add_theme_stylebox_override("hover", make_texture_style(tex_path, 16, 12, 16, 14, 12, 6, tint * Color(1.10, 1.08, 1.04, 1.0)))
	btn.add_theme_stylebox_override("pressed", make_texture_style(tex_path, 16, 12, 16, 14, 12, 6, tint * Color(0.86, 0.84, 0.80, 1.0)))
	btn.add_theme_stylebox_override("disabled", make_texture_style(TEX_BTN_WOOD, 16, 12, 16, 14, 12, 6, Color(0.58, 0.55, 0.50, 0.72)))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.86, 0.83, 0.76))
	btn.focus_mode = Control.FOCUS_NONE


static func style_modal_shell(panel: PanelContainer, title_lbl: Label, close_btn: Button) -> void:
	panel.add_theme_stylebox_override("panel", make_texture_style(TEX_PANEL_SCROLL, 34, 34, 34, 34, 24, 20))
	title_lbl.add_theme_color_override("font_color", COL_WOOD_DARK)
	title_lbl.add_theme_font_size_override("font_size", 22)
	style_button(close_btn, COL_RED, Color.WHITE, 10)


static func style_jade_progress_bar(bar: ProgressBar) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.18, 0.10, 0.05, 0.90)
	bg.border_color = Color(0.86, 0.68, 0.28, 0.85)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(9)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.28, 0.72, 0.44, 1.0)
	fill.border_color = Color(0.68, 0.94, 0.72, 0.9)
	fill.set_border_width_all(1)
	fill.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


static func make_label(txt: String, size: int = 14, col: Color = COL_TEXT_DARK) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l
