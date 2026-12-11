extends Control
class_name ShopDialog

## Farm Shop modal: Seeds (with category filter), Fertilizers/Supplies, and Guard Dog adoption/care.

signal closed

var _active_tab: String = "seeds"
var _seed_filter: String = "全部"
var _built_key: String = ""
var _seed_bindings: Array[Dictionary] = []
var _item_bindings: Array[Dictionary] = []
var _dog_refs: Dictionary = {}

@onready var panel: PanelContainer = $Center/Panel
@onready var title_label: Label = $Center/Panel/VBox/Header/TitleLabel
@onready var close_btn: Button = $Center/Panel/VBox/Header/CloseBtn
@onready var gold_label: Label = $Center/Panel/VBox/Header/GoldLabel
@onready var tab_seeds_btn: Button = $Center/Panel/VBox/Tabs/SeedsTab
@onready var tab_items_btn: Button = $Center/Panel/VBox/Tabs/ItemsTab
@onready var tab_dog_btn: Button = $Center/Panel/VBox/Tabs/DogTab
@onready var filter_bar: HBoxContainer = $Center/Panel/VBox/FilterBar
@onready var list_grid: GridContainer = $Center/Panel/VBox/Scroll/Grid


func _ready() -> void:
	UITheme.style_modal_shell(panel, title_label, close_btn)
	UITheme.set_button_icon(tab_seeds_btn, "seed", "种子商店")
	UITheme.set_button_icon(tab_items_btn, "fertilizer", "肥料与道具")
	UITheme.set_button_icon(tab_dog_btn, "dog", "看门狗驿站")
	close_btn.pressed.connect(_close)
	tab_seeds_btn.pressed.connect(func(): _switch_tab("seeds"))
	tab_items_btn.pressed.connect(func(): _switch_tab("items"))
	tab_dog_btn.pressed.connect(func(): _switch_tab("dog"))

	for cat in ["全部", "蔬菜", "水果", "花卉", "珍稀"]:
		var b := Button.new()
		b.text = cat
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_seed_filter = cat
			_rebuild()
		)
		filter_bar.add_child(b)

	FarmManager.state_changed.connect(_on_state_changed)
	visible = false


func open_shop(initial_tab: String = "seeds") -> void:
	_active_tab = initial_tab
	visible = true
	_rebuild()


func _close() -> void:
	AudioManager.play_sfx("click")
	visible = false
	closed.emit()


func _switch_tab(tab_name: String) -> void:
	AudioManager.play_sfx("click")
	_active_tab = tab_name
	_rebuild()


func _on_state_changed() -> void:
	if not visible:
		return
	if _current_build_key() != _built_key:
		_rebuild()
	else:
		_update_dynamic_values()


func _current_build_key() -> String:
	var dog_lvl: int = FarmManager.dog_level if _active_tab == "dog" else -1
	return "%s|%s|%d|%d" % [_active_tab, _seed_filter, FarmManager.level, dog_lvl]


func _rebuild() -> void:
	_built_key = _current_build_key()
	_seed_bindings.clear()
	_item_bindings.clear()
	_dog_refs.clear()

	gold_label.text = "金币: %d" % FarmManager.gold
	gold_label.add_theme_color_override("font_color", Color(0.65, 0.38, 0.02))
	gold_label.add_theme_font_size_override("font_size", 16)

	UITheme.style_button(tab_seeds_btn, UITheme.COL_GREEN if _active_tab == "seeds" else UITheme.COL_WOOD_MID)
	UITheme.style_button(tab_items_btn, UITheme.COL_GREEN if _active_tab == "items" else UITheme.COL_WOOD_MID)
	UITheme.style_button(tab_dog_btn, UITheme.COL_GREEN if _active_tab == "dog" else UITheme.COL_WOOD_MID)

	filter_bar.visible = (_active_tab == "seeds")
	for b in filter_bar.get_children():
		var btn := b as Button
		UITheme.style_button(btn, UITheme.COL_GOLD if btn.text == _seed_filter else Color(0.76, 0.66, 0.52))

	UITheme.clear_children(list_grid)

	if _active_tab == "seeds":
		list_grid.columns = 2
		_populate_seeds()
	elif _active_tab == "items":
		list_grid.columns = 2
		_populate_items()
	else:
		list_grid.columns = 1
		_populate_dog()


func _update_dynamic_values() -> void:
	gold_label.text = "金币: %d" % FarmManager.gold
	if _active_tab == "seeds":
		for entry in _seed_bindings:
			var cid: String = String(entry["cid"])
			var crop: Dictionary = entry["crop"]
			var owned: int = int(FarmManager.seed_bag.get(cid, 0))
			var meta: Label = entry["meta"] as Label
			var total_rev: int = int(entry["total_rev"])
			meta.text = "成熟 %s | 预计总产 %d金 | +%d经验/季\n背包已有: %d" % [
				GameData.format_duration(float(crop["grow_seconds"])),
				total_rev,
				int(crop["exp_reward"]),
				owned,
			]
			var btns: Array = entry["buttons"]
			for binfo in btns:
				var btn: Button = binfo["btn"] as Button
				btn.disabled = FarmManager.gold < int(binfo["cost"])
	elif _active_tab == "items":
		for entry in _item_bindings:
			var item_id: String = String(entry["item_id"])
			var owned: int = int(FarmManager.item_bag.get(item_id, 0))
			var title_lbl: Label = entry["title"] as Label
			title_lbl.text = "%s (背包: %d)" % [String(entry["name"]), owned]
			var btns: Array = entry["buttons"]
			for binfo in btns:
				var btn: Button = binfo["btn"] as Button
				btn.disabled = FarmManager.gold < int(binfo["cost"])
	elif _active_tab == "dog":
		if _dog_refs.has("status_lbl") and FarmManager.dog_level > 0:
			var cur_info: Dictionary = GameData.DOG_TIERS[FarmManager.dog_level]
			var catch_pct := int(round(float(cur_info["catch_rate"]) * 100.0))
			var status_txt := "正在守护中！(剩余 %s)" % GameData.format_duration(FarmManager.dog_fed_until - Time.get_unix_time_from_system()) if FarmManager.is_dog_active() else "饥饿休息中（喂狗粮后重新上岗！）"
			(_dog_refs["status_lbl"] as Label).text = "抓捕偷菜概率：%d%%  |  状态：%s" % [catch_pct, status_txt]
		if _dog_refs.has("adopt_btn"):
			var next_info: Dictionary = GameData.DOG_TIERS[FarmManager.dog_level + 1]
			(_dog_refs["adopt_btn"] as Button).disabled = FarmManager.level < int(next_info["unlock_level"]) or FarmManager.gold < int(next_info["upgrade_cost"])
		if _dog_refs.has("feed_btn"):
			var food_cnt: int = int(FarmManager.item_bag.get("dog_food", 0))
			var fbtn: Button = _dog_refs["feed_btn"] as Button
			fbtn.text = "喂食香脆狗粮 (拥有:%d)" % food_cnt
			fbtn.disabled = food_cnt <= 0
		if _dog_refs.has("buy_food_btn"):
			(_dog_refs["buy_food_btn"] as Button).disabled = FarmManager.gold < 40


func _populate_seeds() -> void:
	for cid in GameData.CROP_ORDER:
		var crop: Dictionary = GameData.get_crop(cid)
		if _seed_filter != "全部" and crop["category"] != _seed_filter:
			continue

		var unlocked: bool = FarmManager.level >= int(crop["unlock_level"])
		var card := UITheme.make_card(true)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		card.add_child(hbox)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(72, 72)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = UITheme.load_tex(GameData.get_crop_texture_path(cid, GameData.STAGE_MATURE))
		if not unlocked:
			icon.modulate = Color(0.45, 0.45, 0.45, 0.7)
		hbox.add_child(icon)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 3)
		hbox.add_child(info_v)

		var owned: int = int(FarmManager.seed_bag.get(cid, 0))
		var title := UITheme.make_label("%s [%s · %d季]" % [crop["name"], crop["category"], int(crop["seasons"])], 16, UITheme.COL_WOOD_DARK)
		info_v.add_child(title)

		var total_rev: int = int(crop["base_yield"]) * int(crop["sell_price"]) * int(crop["seasons"])
		var meta := UITheme.make_label(
			"成熟 %s | 预计总产 %d金 | +%d经验/季\n背包已有: %d" % [
				GameData.format_duration(float(crop["grow_seconds"])),
				total_rev,
				int(crop["exp_reward"]),
				owned,
			],
			12, UITheme.COL_TEXT_MUTED
		)
		info_v.add_child(meta)

		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 6)
		info_v.add_child(btn_row)

		var price: int = int(crop["seed_price"])
		var card_btns: Array = []
		if not unlocked:
			var lock_lbl := UITheme.make_label("需要 Lv.%d 解锁 (售价 %d金)" % [int(crop["unlock_level"]), price], 13, UITheme.COL_RED)
			btn_row.add_child(lock_lbl)
		else:
			for qty in [1, 5, 10]:
				var cost: int = price * qty
				var b := Button.new()
				b.text = "买%d (%d金)" % [qty, cost]
				b.add_theme_font_size_override("font_size", 14)
				b.disabled = FarmManager.gold < cost
				UITheme.style_button(b, UITheme.COL_GREEN if qty == 1 else UITheme.COL_GOLD)
				b.pressed.connect(func(): FarmManager.buy_seed(cid, qty))
				btn_row.add_child(b)
				card_btns.append({"btn": b, "cost": cost})

		_seed_bindings.append({
			"cid": cid,
			"crop": crop,
			"meta": meta,
			"total_rev": total_rev,
			"buttons": card_btns,
		})
		list_grid.add_child(card)


func _populate_items() -> void:
	for item_id in GameData.ITEM_ORDER:
		var item: Dictionary = GameData.ITEMS[item_id]
		var unlocked: bool = FarmManager.level >= int(item["unlock_level"])
		var card := UITheme.make_card(true)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		card.add_child(hbox)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(64, 64)
		icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var tex_path := "res://assets/sprites/world/guard_dog_idle.svg" if item["type"] == "dog_food" else "res://assets/sprites/ui/guochao/fertilizer.webp"
		icon.texture = UITheme.load_tex(tex_path)
		hbox.add_child(icon)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(info_v)

		var owned: int = int(FarmManager.item_bag.get(item_id, 0))
		var title_lbl := UITheme.make_label("%s (背包: %d)" % [item["name"], owned], 16, UITheme.COL_WOOD_DARK)
		info_v.add_child(title_lbl)
		var desc := UITheme.make_label(String(item["description"]), 12, UITheme.COL_TEXT_MUTED)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_v.add_child(desc)

		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 6)
		info_v.add_child(btn_row)
		var price: int = int(item["price"])
		var item_btns: Array = []
		if not unlocked:
			btn_row.add_child(UITheme.make_label("需要 Lv.%d 解锁" % int(item["unlock_level"]), 13, UITheme.COL_RED))
		else:
			for qty in [1, 5]:
				var cost: int = price * qty
				var b := Button.new()
				b.text = "购买x%d (%d金)" % [qty, cost]
				b.disabled = FarmManager.gold < cost
				UITheme.style_button(b, UITheme.COL_BLUE if item["type"] == "dog_food" else UITheme.COL_GOLD)
				b.pressed.connect(func(): FarmManager.buy_item(item_id, qty))
				btn_row.add_child(b)
				item_btns.append({"btn": b, "cost": cost})

		_item_bindings.append({
			"item_id": item_id,
			"name": String(item["name"]),
			"title": title_lbl,
			"buttons": item_btns,
		})
		list_grid.add_child(card)


func _populate_dog() -> void:
	var card := UITheme.make_card(true)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	card.add_child(hbox)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(110, 110)
	icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = UITheme.load_tex("res://assets/sprites/world/guard_dog_idle.svg")
	hbox.add_child(icon)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	hbox.add_child(v)

	var cur_info: Dictionary = GameData.DOG_TIERS[FarmManager.dog_level]
	v.add_child(UITheme.make_label("当前看门狗：%s" % cur_info["name"], 18, UITheme.COL_WOOD_DARK))

	if FarmManager.dog_level > 0:
		var catch_pct := int(round(float(cur_info["catch_rate"]) * 100.0))
		var status_txt := "正在守护中！(剩余 %s)" % GameData.format_duration(FarmManager.dog_fed_until - Time.get_unix_time_from_system()) if FarmManager.is_dog_active() else "饥饿休息中（喂狗粮后重新上岗！）"
		var status_lbl := UITheme.make_label("抓捕偷菜概率：%d%%  |  状态：%s" % [catch_pct, status_txt], 14, UITheme.COL_TEXT_MUTED)
		v.add_child(status_lbl)
		_dog_refs["status_lbl"] = status_lbl
	else:
		v.add_child(UITheme.make_label("领养一只忠诚的看门狗，抓捕来你农场偷菜的好友并索赔金币！", 14, UITheme.COL_TEXT_MUTED))

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	v.add_child(btn_row)

	if FarmManager.dog_level < 3:
		var next_info: Dictionary = GameData.DOG_TIERS[FarmManager.dog_level + 1]
		var adopt_btn := Button.new()
		var verb := "领养" if FarmManager.dog_level == 0 else "升级为"
		adopt_btn.text = "%s %s (%d金 · Lv.%d)" % [verb, next_info["name"], int(next_info["upgrade_cost"]), int(next_info["unlock_level"])]
		adopt_btn.disabled = FarmManager.level < int(next_info["unlock_level"]) or FarmManager.gold < int(next_info["upgrade_cost"])
		UITheme.style_button(adopt_btn, UITheme.COL_GOLD)
		adopt_btn.pressed.connect(func(): FarmManager.buy_or_upgrade_dog())
		btn_row.add_child(adopt_btn)
		_dog_refs["adopt_btn"] = adopt_btn

	if FarmManager.dog_level > 0:
		var food_cnt: int = int(FarmManager.item_bag.get("dog_food", 0))
		var feed_btn := Button.new()
		feed_btn.text = "喂食香脆狗粮 (拥有:%d)" % food_cnt
		feed_btn.disabled = food_cnt <= 0
		UITheme.style_button(feed_btn, UITheme.COL_GREEN)
		feed_btn.pressed.connect(func(): FarmManager.feed_dog())
		btn_row.add_child(feed_btn)
		_dog_refs["feed_btn"] = feed_btn

		var buy_food_btn := Button.new()
		buy_food_btn.text = "买一份狗粮 (40金)"
		buy_food_btn.disabled = FarmManager.gold < 40
		UITheme.style_button(buy_food_btn, UITheme.COL_BLUE)
		buy_food_btn.pressed.connect(func(): FarmManager.buy_item("dog_food", 1))
		btn_row.add_child(buy_food_btn)
		_dog_refs["buy_food_btn"] = buy_food_btn

	list_grid.add_child(card)
