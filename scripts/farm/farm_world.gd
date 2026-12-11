extends Node2D
class_name FarmWorld

## Renders and coordinates the 18 isometric farmland plots, painted Guochao courtyard,
## sequence-frame GuardDog, Butterflies, random right-side Zhuge Liang cameo, and pooled VFX.

signal plot_hovered(plot_index: int, screen_pos: Vector2)
signal plot_context_requested(plot_index: int, screen_pos: Vector2)
signal mailbox_clicked
signal dog_clicked

const GRID_COLS: int = 6
const GRID_ROWS: int = 3
const GRID_ORIGIN := Vector2(535.0, 232.0)
const STEP_X: float = 86.0
const STEP_Y: float = 41.0
const FARM_PLOT_SCENE: PackedScene = preload("res://scenes/farm/farm_plot.tscn")
const POPUP_POOL_SIZE: int = 12

var _plots: Array[FarmPlot] = []
var _clouds: Array[Sprite2D] = []
var _cloud_speeds: Array[float] = [12.0, 8.5]
var _hovered_index: int = -1
var _dragging_left: bool = false
var _drag_visited: Dictionary = {}
var _dog_alert_timer: float = 0.0
var _prop_refresh_timer: float = 0.0
var _ambient_time: float = 0.0
var _butterflies: Array[Dictionary] = []
var _last_dog_text: String = ""
var _last_dog_mod: Color = Color.WHITE
var _popup_pool: Array[Label] = []
var _popup_tweens: Array[Tween] = []
var _popup_cursor: int = 0

# Zhuge Liang random right-side cameo state
var _zhuge_active: bool = false
var _zhuge_next_spawn_timer: float = 2.0
var _zhuge_stay_timer: float = 0.0
var _zhuge_blessed_this_visit: bool = false
var _zhuge_rng := RandomNumberGenerator.new()

@onready var plots_root: Node2D = $PlotsRoot
@onready var butterflies_root: Node2D = $Butterflies
@onready var popups_root: Node2D = $PopupsRoot
@onready var cloud_1: Sprite2D = $Clouds/Cloud1
@onready var cloud_2: Sprite2D = $Clouds/Cloud2
@onready var dog_anim: AnimatedSprite2D = $Props/GuardDog
@onready var dog_house: Sprite2D = $Props/Doghouse
@onready var dog_status_label: Label = $Props/DogStatusLabel
@onready var mailbox_sprite: Sprite2D = $Props/Mailbox
@onready var scarecrow_sprite: Sprite2D = $Props/Scarecrow
@onready var zhuge_root: Node2D = $ZhugeLiang
@onready var zhuge_anim: AnimatedSprite2D = $ZhugeLiang/Anim


func _ready() -> void:
	_zhuge_rng.randomize()
	_clouds = [cloud_1, cloud_2]
	_init_popup_pool()
	_setup_dog_frames()
	_setup_zhuge_frames()
	_spawn_butterflies()
	_build_plots()

	get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()

	FarmManager.plot_updated.connect(_on_plot_updated)
	FarmManager.farm_switched.connect(_on_farm_switched)
	FarmManager.state_changed.connect(_refresh_world_props)
	FarmManager.popup_requested.connect(_on_popup_requested)
	FarmManager.vfx_requested.connect(_on_vfx_requested)
	FarmManager.dog_alerted.connect(_on_dog_alerted)
	FarmManager.leveled_up.connect(_on_leveled_up)
	refresh_all_plots()
	_refresh_world_props()


func _on_viewport_resized() -> void:
	var vp_size: Vector2 = get_viewport_rect().size
	position = Vector2((vp_size.x - 1280.0) * 0.5, (vp_size.y - 720.0) * 0.5)


func _process(delta: float) -> void:
	_ambient_time += delta
	_prop_refresh_timer += delta
	if _prop_refresh_timer >= 1.0:
		_prop_refresh_timer = 0.0
		_refresh_world_props()

	# Drift clouds smoothly across sky (zero per-frame array allocation)
	for i in range(_clouds.size()):
		var c: Sprite2D = _clouds[i]
		c.position.x += _cloud_speeds[i] * delta
		if c.position.x > 1480.0:
			c.position.x = -220.0

	scarecrow_sprite.rotation = sin(_ambient_time * 1.4) * 0.025

	# Drift animated-wing butterflies gently over the meadow
	for bf in _butterflies:
		var node: AnimatedSprite2D = bf["node"]
		var anchor: Vector2 = bf["anchor"]
		var t: float = _ambient_time * float(bf["speed"]) + float(bf["phase"])
		node.flip_h = cos(t) < 0.0
		node.position = Vector2(
			anchor.x + sin(t) * float(bf["rx"]),
			anchor.y + sin(t * 2.1) * float(bf["ry"])
		)

	if _dog_alert_timer > 0.0:
		_dog_alert_timer -= delta
		if _dog_alert_timer <= 0.0:
			_refresh_dog_anim()

	_update_zhuge_cameo(delta)

	if _hovered_index >= 0 and get_viewport().gui_get_hovered_control() != null:
		_set_hovered_index(-1)


func _init_popup_pool() -> void:
	for _i in range(POPUP_POOL_SIZE):
		var lbl := Label.new()
		lbl.visible = false
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 17)
		lbl.add_theme_color_override("font_outline_color", Color(0.16, 0.10, 0.04, 0.95))
		lbl.add_theme_constant_override("outline_size", 4)
		lbl.custom_minimum_size = Vector2(180, 28)
		lbl.z_index = 40
		popups_root.add_child(lbl)
		_popup_pool.append(lbl)
		_popup_tweens.append(null)


func _setup_dog_frames() -> void:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	SpriteSheetHelper.add_animation(
		sf, "idle", "res://assets/sprites/anim/anim_dog_idle_sheet.png", 6, Vector2i(128, 128), 8.0, true
	)
	SpriteSheetHelper.add_animation(
		sf, "alert", "res://assets/sprites/anim/anim_dog_alert_sheet.png", 6, Vector2i(128, 128), 12.0, true
	)
	dog_anim.sprite_frames = sf
	dog_anim.play("idle")


func _setup_zhuge_frames() -> void:
	var sf := SpriteSheetHelper.build_sprite_frames(
		"res://assets/sprites/anim/zhuge_skill_sheet.png", 10, Vector2i(200, 240), 9.5, false, "default"
	)
	zhuge_anim.sprite_frames = sf
	zhuge_anim.animation_finished.connect(_on_zhuge_skill_finished)
	zhuge_root.visible = false
	zhuge_anim.process_mode = Node.PROCESS_MODE_DISABLED


func _update_zhuge_cameo(delta: float) -> void:
	if _zhuge_active:
		_zhuge_stay_timer -= delta
		if _zhuge_stay_timer <= 0.0:
			_hide_zhuge()
	else:
		_zhuge_next_spawn_timer -= delta
		if _zhuge_next_spawn_timer <= 0.0:
			_spawn_zhuge_right()


func _spawn_zhuge_right() -> void:
	_zhuge_active = true
	_zhuge_blessed_this_visit = false
	_zhuge_stay_timer = 5.5
	var rx: float = _zhuge_rng.randf_range(1035.0, 1095.0)
	var ry: float = _zhuge_rng.randf_range(390.0, 495.0)
	zhuge_root.position = Vector2(rx, ry)
	zhuge_root.visible = true
	zhuge_root.modulate.a = 0.0
	zhuge_root.scale = Vector2(0.75, 0.75)
	zhuge_anim.process_mode = Node.PROCESS_MODE_INHERIT

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(zhuge_root, "modulate:a", 1.0, 0.3)
	tw.tween_property(zhuge_root, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	zhuge_anim.frame = 0
	zhuge_anim.play("default")


func _on_zhuge_skill_finished() -> void:
	if _zhuge_active and _zhuge_stay_timer > 1.8:
		zhuge_anim.frame = 0
		zhuge_anim.play("default")


func _hide_zhuge() -> void:
	_zhuge_active = false
	_zhuge_next_spawn_timer = _zhuge_rng.randf_range(12.0, 24.0)
	var tw := create_tween()
	tw.tween_property(zhuge_root, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func():
		if not _zhuge_active:
			zhuge_root.visible = false
			zhuge_anim.stop()
			zhuge_anim.process_mode = Node.PROCESS_MODE_DISABLED
	)


func _on_zhuge_clicked() -> void:
	if not _zhuge_active:
		return
	if _zhuge_blessed_this_visit:
		AudioManager.play_sfx("click")
		_spawn_floating_text(zhuge_root.position + Vector2(0, -82), "静观天象中...", Color(0.78, 0.95, 1.0))
		return
	_zhuge_blessed_this_visit = true
	zhuge_anim.frame = 0
	zhuge_anim.play("default")
	FarmManager.apply_zhuge_blessing(5.0)
	SpriteSheetHelper.spawn_oneshot_vfx(popups_root, "fert", zhuge_root.position + Vector2(-42, -16), Vector2(1.0, 1.0), 34)
	_spawn_floating_text(zhuge_root.position + Vector2(0, -86), "孔明借东风！+5s", Color(0.55, 0.96, 1.0))


func _spawn_butterflies() -> void:
	var bf_frames: SpriteFrames = SpriteSheetHelper.build_sprite_frames(
		"res://assets/sprites/anim/anim_butterfly_sheet.png", 6, Vector2i(96, 96), 12.0, true
	)
	var specs: Array[Dictionary] = [
		{"anchor": Vector2(460.0, 260.0), "rx": 90.0, "ry": 28.0, "speed": 0.55, "phase": 0.0, "tint": Color.WHITE, "scale": 0.42},
		{"anchor": Vector2(780.0, 340.0), "rx": 110.0, "ry": 34.0, "speed": 0.45, "phase": 2.1, "tint": Color(1.0, 0.78, 0.92), "scale": 0.36},
		{"anchor": Vector2(610.0, 440.0), "rx": 85.0, "ry": 24.0, "speed": 0.62, "phase": 4.2, "tint": Color(0.75, 0.92, 1.0), "scale": 0.38},
	]
	for s in specs:
		var bf := AnimatedSprite2D.new()
		bf.sprite_frames = bf_frames
		bf.scale = Vector2(float(s["scale"]), float(s["scale"]))
		bf.modulate = s["tint"]
		bf.frame = _butterflies.size() * 2
		butterflies_root.add_child(bf)
		bf.play("default")
		_butterflies.append({
			"node": bf,
			"anchor": s["anchor"],
			"rx": s["rx"],
			"ry": s["ry"],
			"speed": s["speed"],
			"phase": s["phase"],
		})


func _build_plots() -> void:
	for c in plots_root.get_children():
		plots_root.remove_child(c)
		c.queue_free()
	_plots.clear()

	for row in range(GRID_ROWS):
		for col in range(GRID_COLS):
			var idx: int = row * GRID_COLS + col
			var plot_node: FarmPlot = FARM_PLOT_SCENE.instantiate()
			plot_node.plot_index = idx
			plot_node.position = GRID_ORIGIN + Vector2(float(col - row) * STEP_X, float(col + row) * STEP_Y)
			plot_node.z_index = col + row
			plots_root.add_child(plot_node)
			_plots.append(plot_node)


func refresh_all_plots() -> void:
	var data_plots: Array = FarmManager.get_active_plots()
	var is_own: bool = FarmManager.is_viewing_own_farm()
	for i in range(mini(_plots.size(), data_plots.size())):
		_plots[i].refresh(data_plots[i], is_own)


func _refresh_world_props() -> void:
	var is_own: bool = FarmManager.is_viewing_own_farm()
	var target_txt := ""
	var target_mod := Color.WHITE
	if is_own:
		var has_dog: bool = FarmManager.dog_level > 0
		dog_house.visible = true
		dog_anim.visible = has_dog
		if has_dog:
			var info: Dictionary = GameData.DOG_TIERS[FarmManager.dog_level]
			if FarmManager.is_dog_active():
				var rem: float = FarmManager.dog_fed_until - Time.get_unix_time_from_system()
				target_txt = "%s\n守护中 %s" % [info["name"], GameData.format_duration(rem)]
				target_mod = Color(0.92, 1.0, 0.85)
			else:
				target_txt = "%s\n饿了(点击喂食)" % info["name"]
				target_mod = Color(1.0, 0.78, 0.58)
		else:
			target_txt = "空狗窝\n(点击领养)"
			target_mod = Color(0.95, 0.92, 0.82)
	else:
		var fid: String = FarmManager.viewing_owner_id
		var active: bool = FarmManager.is_friend_dog_active(fid)
		dog_house.visible = true
		dog_anim.visible = active
		target_txt = "好友看门狗守护中!" if active else "安全(无看门狗)"
		target_mod = Color(1.0, 0.72, 0.65) if active else Color(0.85, 1.0, 0.85)

	if target_txt != _last_dog_text:
		_last_dog_text = target_txt
		dog_status_label.text = target_txt
	if not target_mod.is_equal_approx(_last_dog_mod):
		_last_dog_mod = target_mod
		dog_status_label.modulate = target_mod
	dog_status_label.visible = true

	_refresh_dog_anim()


func _refresh_dog_anim() -> void:
	if not dog_anim.visible:
		if dog_anim.is_playing():
			dog_anim.stop()
		dog_anim.process_mode = Node.PROCESS_MODE_DISABLED
		return
	dog_anim.process_mode = Node.PROCESS_MODE_INHERIT
	var target_anim := "alert" if _dog_alert_timer > 0.0 else "idle"
	if dog_anim.animation != target_anim or not dog_anim.is_playing():
		dog_anim.play(target_anim)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mouse_pos: Vector2 = get_local_mouse_position()
		var hit_idx: int = _pick_plot_at(mouse_pos)
		_set_hovered_index(hit_idx)
		if _dragging_left and hit_idx >= 0 and not _drag_visited.has(hit_idx):
			_drag_visited[hit_idx] = true
			var res: Dictionary = FarmManager.interact_plot(hit_idx)
			if bool(res.get("ok", false)):
				_plots[hit_idx].play_bounce()

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var mouse_pos: Vector2 = get_local_mouse_position()
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var hit_idx: int = _pick_plot_at(mouse_pos)
				if hit_idx >= 0:
					_dragging_left = true
					_drag_visited.clear()
					_drag_visited[hit_idx] = true
					var res: Dictionary = FarmManager.interact_plot(hit_idx)
					if bool(res.get("ok", false)):
						_plots[hit_idx].play_bounce()
				elif _zhuge_active and _is_near_sprite(mouse_pos, zhuge_root.position, 64.0):
					_on_zhuge_clicked()
				elif _is_near_sprite(mouse_pos, mailbox_sprite.position, 44.0):
					mailbox_clicked.emit()
				elif _is_near_sprite(mouse_pos, dog_house.position, 58.0) or (dog_anim.visible and _is_near_sprite(mouse_pos, dog_anim.position, 48.0)):
					if FarmManager.is_viewing_own_farm():
						dog_clicked.emit()
					elif dog_anim.visible:
						AudioManager.play_sfx("dog")
						_dog_alert_timer = 1.4
						_refresh_dog_anim()
			else:
				_dragging_left = false
				_drag_visited.clear()

		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var hit_idx2: int = _pick_plot_at(mouse_pos)
			if hit_idx2 >= 0 and FarmManager.is_viewing_own_farm():
				plot_context_requested.emit(hit_idx2, mb.global_position)


func _is_near_sprite(pt: Vector2, center: Vector2, radius: float) -> bool:
	return pt.distance_to(center) <= radius


func _pick_plot_at(world_pt: Vector2) -> int:
	for i in range(_plots.size() - 1, -1, -1):
		var plot_node: FarmPlot = _plots[i]
		if plot_node.contains_local_point(world_pt - plot_node.position):
			return i
	return -1


func _set_hovered_index(idx: int) -> void:
	if _hovered_index == idx:
		return
	if _hovered_index >= 0 and _hovered_index < _plots.size():
		_plots[_hovered_index].set_hovered(false)
	_hovered_index = idx
	if idx >= 0 and idx < _plots.size():
		_plots[idx].set_hovered(true)
		plot_hovered.emit(idx, get_viewport().get_mouse_position())
	else:
		plot_hovered.emit(-1, Vector2.ZERO)


func _on_plot_updated(owner_id: String, idx: int) -> void:
	if owner_id != FarmManager.viewing_owner_id:
		return
	if idx < 0 or idx >= _plots.size():
		return
	var data_plots: Array = FarmManager.get_active_plots()
	_plots[idx].refresh(data_plots[idx], FarmManager.is_viewing_own_farm())


func _on_farm_switched(_owner_id: String) -> void:
	refresh_all_plots()
	_refresh_world_props()


func _on_dog_alerted(_msg: String) -> void:
	_dog_alert_timer = 2.4
	_refresh_dog_anim()


func _on_vfx_requested(plot_index: int, vfx_name: String) -> void:
	if plot_index < 0 or plot_index >= _plots.size():
		return
	var vfx_pos: Vector2 = _plots[plot_index].position + Vector2(0, -28)
	var scale_vec := Vector2(1.05, 1.05) if vfx_name == "levelup" else Vector2(0.95, 0.95)
	SpriteSheetHelper.spawn_oneshot_vfx(popups_root, vfx_name, vfx_pos, scale_vec, 34)


func _on_leveled_up(_new_level: int, _bonus_gold: int) -> void:
	SpriteSheetHelper.spawn_oneshot_vfx(popups_root, "levelup", Vector2(640.0, 320.0), Vector2(1.45, 1.45), 38)


func _on_popup_requested(plot_index: int, text: String, color: Color) -> void:
	if plot_index < 0 or plot_index >= _plots.size():
		return
	var origin: Vector2 = _plots[plot_index].position + Vector2(0, -68)
	_spawn_floating_text(origin, text, color)


func _spawn_floating_text(pos: Vector2, text: String, color: Color) -> void:
	if _popup_pool.is_empty():
		return
	var slot: int = _popup_cursor
	var lbl: Label = _popup_pool[slot]
	_popup_cursor = (_popup_cursor + 1) % _popup_pool.size()

	var prev_tw: Tween = _popup_tweens[slot]
	if prev_tw != null and prev_tw.is_valid():
		prev_tw.kill()

	lbl.text = text
	lbl.add_theme_color_override("font_color", color)
	lbl.position = pos - Vector2(90, 14)
	lbl.modulate.a = 1.0
	lbl.visible = true

	var tween := create_tween()
	_popup_tweens[slot] = tween
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 46.0, 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(lbl, "modulate:a", 0.0, 1.05).set_delay(0.35)
	tween.chain().tween_callback(func(): lbl.visible = false)
