extends RefCounted
class_name UITheme

## Shared cozy wooden/parchment StyleBox builders and button styling helpers.

const COL_PARCHMENT := Color(0.98, 0.94, 0.83, 0.98)
const COL_CARD := Color(0.96, 0.90, 0.76, 1.0)
const COL_WOOD_DARK := Color(0.34, 0.22, 0.12, 1.0)
const COL_WOOD_MID := Color(0.49, 0.32, 0.18, 1.0)
const COL_TEXT_DARK := Color(0.24, 0.15, 0.07, 1.0)
const COL_TEXT_MUTED := Color(0.48, 0.36, 0.24, 1.0)
const COL_GREEN := Color(0.24, 0.42, 0.29, 1.0)
const COL_GOLD := Color(0.77, 0.52, 0.22, 1.0)
const COL_BLUE := Color(0.28, 0.45, 0.48, 1.0)
const COL_RED := Color(0.65, 0.27, 0.20, 1.0)


static func make_painted_style(texture: Texture2D, slice: Vector2, margin: Vector2) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		style.set_texture_margin(side, slice.x)
		style.set_content_margin(side, margin.x)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		style.set_texture_margin(side, slice.y)
		style.set_content_margin(side, margin.y)
	return style


static func make_panel_style(bg: Color = COL_PARCHMENT, border: Color = COL_WOOD_DARK,
		radius: int = 16, border_w: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.12, 0.07, 0.02, 0.28)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func make_button_style(base_col: Color, radius: int = 10, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = base_col
	sb.border_color = base_col.darkened(0.35)
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


static func style_button(btn: Button, base_col: Color, text_col: Color = Color.WHITE, radius: int = 10) -> void:
	btn.add_theme_stylebox_override("normal", make_button_style(base_col, radius))
	btn.add_theme_stylebox_override("hover", make_button_style(base_col.lightened(0.12), radius))
	btn.add_theme_stylebox_override("pressed", make_button_style(base_col.darkened(0.12), radius))
	btn.add_theme_stylebox_override("disabled", make_button_style(Color(0.62, 0.60, 0.56), radius))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.86, 0.85, 0.82))
	btn.focus_mode = Control.FOCUS_NONE


static func style_modal_shell(panel: PanelContainer, title_lbl: Label, close_btn: Button) -> void:
	var sb := make_painted_style(preload("res://assets/sprites/ui/guochao/panel_scroll.png"),
		Vector2(48, 48), Vector2(34, 32))
	panel.add_theme_stylebox_override("panel", sb)
	title_lbl.add_theme_color_override("font_color", COL_WOOD_DARK)
	title_lbl.add_theme_font_size_override("font_size", 22)
	style_button(close_btn, COL_RED, Color.WHITE, 10)


static func make_label(txt: String, size: int = 14, col: Color = COL_TEXT_DARK) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


static func load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	return null
