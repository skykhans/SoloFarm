extends Control
class_name WarehouseDialog

## Harvested crops warehouse: inspect stored fruits, lock favorites, sell individually or sell all.

signal closed

var _last_sig: String = ""

@onready var panel: PanelContainer = $Center/Panel
@onready var title_label: Label = $Center/Panel/VBox/Header/TitleLabel
@onready var close_btn: Button = $Center/Panel/VBox/Header/CloseBtn
@onready var summary_label: Label = $Center/Panel/VBox/SummaryRow/SummaryLabel
@onready var sell_all_btn: Button = $Center/Panel/VBox/SummaryRow/SellAllBtn
@onready var list_grid: GridContainer = $Center/Panel/VBox/Scroll/Grid
@onready var empty_label: Label = $Center/Panel/VBox/EmptyLabel


func _ready() -> void:
	UITheme.style_modal_shell(panel, title_label, close_btn)
	UITheme.style_button(sell_all_btn, UITheme.COL_GOLD)
	close_btn.pressed.connect(_close)
	sell_all_btn.pressed.connect(func(): FarmManager.sell_all_warehouse())
	FarmManager.state_changed.connect(_on_state_changed)
	visible = false


func open_warehouse() -> void:
	visible = true
	_rebuild()


func _close() -> void:
	AudioManager.play_sfx("click")
	visible = false
	closed.emit()


func _on_state_changed() -> void:
	if visible:
		_rebuild()


func _compute_sig() -> String:
	var parts: PackedStringArray = []
	for cid in GameData.CROP_ORDER:
		var qty: int = int(FarmManager.warehouse.get(cid, 0))
		if qty > 0:
			parts.append("%s:%d:%s" % [cid, qty, str(bool(FarmManager.warehouse_locked.get(cid, false)))])
	return "|".join(parts)


func _rebuild() -> void:
	var sig := _compute_sig()
	if sig == _last_sig and (list_grid.get_child_count() > 0 or empty_label.visible):
		return
	_last_sig = sig
	UITheme.clear_children(list_grid)

	var total_items: int = FarmManager.get_total_warehouse_items()
	var total_val: int = FarmManager.get_warehouse_total_value()
	summary_label.text = "仓库总计：%d 个果实  |  总估值：%d 金币" % [total_items, total_val]
	summary_label.add_theme_color_override("font_color", UITheme.COL_TEXT_DARK)
	summary_label.add_theme_font_size_override("font_size", 15)

	sell_all_btn.disabled = total_items <= 0
	empty_label.visible = total_items <= 0

	for cid in GameData.CROP_ORDER:
		var qty: int = int(FarmManager.warehouse.get(cid, 0))
		if qty <= 0:
			continue
		var crop: Dictionary = GameData.get_crop(cid)
		var locked: bool = bool(FarmManager.warehouse_locked.get(cid, false))
		var unit_price: int = int(crop["sell_price"])

		var card := UITheme.make_card(true)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		card.add_child(hbox)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(64, 64)
		icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = UITheme.load_tex(GameData.get_crop_texture_path(cid, GameData.STAGE_MATURE))
		hbox.add_child(icon)

		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(v)

		v.add_child(UITheme.make_label("%s  x%d" % [crop["name"], qty], 16, UITheme.COL_WOOD_DARK))
		v.add_child(UITheme.make_label("单价 %d金 | 小计 %d金" % [unit_price, unit_price * qty], 13, UITheme.COL_TEXT_MUTED))

		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 6)
		v.add_child(actions)

		var lock_btn := Button.new()
		lock_btn.text = "已锁定" if locked else "锁定"
		UITheme.style_button(lock_btn, Color(0.55, 0.50, 0.45) if not locked else UITheme.COL_BLUE)
		lock_btn.pressed.connect(func(): FarmManager.toggle_warehouse_lock(cid))
		actions.add_child(lock_btn)

		var sell_one := Button.new()
		sell_one.text = "卖1个"
		sell_one.disabled = locked
		UITheme.style_button(sell_one, UITheme.COL_GREEN)
		sell_one.pressed.connect(func(): FarmManager.sell_crop(cid, 1))
		actions.add_child(sell_one)

		var sell_stack := Button.new()
		sell_stack.text = "全卖 (+%d金)" % (unit_price * qty)
		sell_stack.disabled = locked
		UITheme.style_button(sell_stack, UITheme.COL_GOLD)
		sell_stack.pressed.connect(func(): FarmManager.sell_crop(cid, -1))
		actions.add_child(sell_stack)

		list_grid.add_child(card)
