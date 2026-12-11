extends Node2D
class_name FarmGuest

signal pickup_contact
signal message_requested(text: String)

const FIELD := Rect2(100, 213, 1000, 385)
const BRIDGE_FOOT := Vector2(1079, 361)
const BRIDGE_TOP := Vector2(1130, 322)
const BANK := Vector2(1100, 445)
const SWIM_ROUTE := [Vector2(1163, 446), Vector2(1210, 473), Vector2(1176, 467), BANK]
const BURSTS := {
	&"sprint": [0.58, 372.0, &"wind"],
	&"slide": [0.46, 300.0, &"dust"],
	&"roll": [0.50, 214.0, &"dust"],
	&"dodge": [0.37, 260.0, &"wind"],
}
const GRAVITY := 910.0
const SECOND_JUMP_SPEED_THRESHOLD := 55.0
const WALK_SPEED := 135.0
const RUN_SPEED := 223.0
const CAST_RECHARGE := 12.0
const SPRITE_SCALE := 0.66
const FEET_OFFSET := Vector2(0, 84)
const RANDOM_ACTIONS: Array[StringName] = [
	&"walk", &"run", &"sprint", &"jump", &"double_jump", &"slide", &"roll", &"dodge", &"flash",
]
const STEP_MOTIONS := [&"walk", &"run", &"sprint", &"climb", &"swim"]
const LOCKED_MOTIONS := [&"cast", &"pickup", &"grabbed"]

var controls_blocked := false

var _id := ""
var _motion: StringName = &"idle"
var _ground_direction := Vector2.LEFT
var _facing_right := false
var _remaining := 0.0
var _effect_timer := 0.0
var _cast_recharge := 0.0
var _cast_owner := ""
var _roll_tween: Tween
var _motion_speed := 0.0
var _height := 0.0
var _vertical_speed := 0.0
var _jumps := 0
var _combo := false
var _air_flash := 0.0
var _last_random_action := -1
var _random_action_pending := false
var _grab_time := 0.0
var _route: Array[Vector2] = []
var _route_animation: StringName = &"idle"
var _last_visual_height: float = -1.0
var _last_swim_shadow: int = -1

@onready var _sprite: AnimatedSprite2D = $Anim
@onready var _grab_hand: Sprite2D = $Anim/GrabHand
@onready var _shadow: Polygon2D = $Shadow
@onready var _hint: Control = $Hint
@onready var _grab_speech: Label = $GrabSpeech


func _ready() -> void:
	_sprite.animation_finished.connect(_finish_animation)
	_sprite.frame_changed.connect(_on_frame_changed)
	_grab_speech.add_theme_font_override("font", UITheme.get_ui_font())
	_sync_costume()


func _process(delta: float) -> void:
	if _cast_recharge > 0.0:
		_cast_recharge = maxf(0.0, _cast_recharge - delta)
	if _motion == &"grabbed":
		_update_grab(delta)
		_update_pose()
		return

	if _random_action_pending and _jumps == 0 and _remaining <= 0.0 and _route.is_empty() and not _command_locked():
		_play_random_action()
	var direction := _keyboard_direction()
	if _jumps > 0:
		_update_air(delta, direction)
	elif not _route.is_empty():
		_update_route(delta)
	elif _remaining > 0.0:
		_update_command(delta)
	elif _motion != &"cast" and _motion != &"pickup":
		_sync_costume()
		if direction == Vector2.ZERO:
			if _motion != &"crouch":
				_play(&"idle")
		else:
			var running := Input.is_physical_key_pressed(KEY_SHIFT)
			_face(direction)
			var walking_crouched := _motion == &"crouch"
			var speed := 64.0 if walking_crouched else (RUN_SPEED if running else WALK_SPEED)
			_move(direction, speed * delta)
			if not walking_crouched:
				_play(&"run" if running else &"walk")

	_update_pose()
	if _motion in STEP_MOTIONS:
		_step_effect(delta)


func command(action: StringName, target: Vector2 = Vector2.INF) -> bool:
	if _command_locked():
		return false
	if _jumps > 0 and not action in [&"jump", &"double_jump", &"fall", &"flash"]:
		return false
	if not _route.is_empty() and _motion in [&"climb", &"swim"]:
		return false
	_route.clear()
	_stop_roll()
	_remaining = 0.0
	var direction := _keyboard_direction()
	if direction != Vector2.ZERO:
		_face(direction)
	if BURSTS.has(action):
		var burst: Array = BURSTS[action]
		_remaining = float(burst[0])
		_motion_speed = float(burst[1])
		if action == &"dodge":
			_motion_speed = -_motion_speed
		_play(action, true)
		if action == &"roll":
			_roll_tween = create_tween()
			_roll_tween.tween_interval(0.12)
			_roll_tween.tween_property(_sprite, "rotation", TAU * (1.0 if _facing_right else -1.0), 0.26)
			_roll_tween.tween_callback(func(): _sprite.rotation = 0.0)
		_spawn_effect(burst[2], position + Vector2(0, -10) if action != &"slide" else position, 0.7)
		return true

	match action:
		&"idle":
			_play(&"idle")
			_spawn_effect(&"dust", position, 0.28)
		&"walk", &"run", &"crouch":
			if action == &"crouch" and _motion == &"crouch":
				_play(&"idle")
			else:
				_play(action)
				if action == &"crouch":
					_spawn_effect(&"dust", position, 0.42)
				else:
					_remaining = 0.82
					_motion_speed = WALK_SPEED if action == &"walk" else RUN_SPEED
		&"jump", &"double_jump":
			if _jumps >= 2:
				return false
			_combo = action == &"double_jump" and _jumps == 0
			_jump()
		&"fall":
			if _jumps == 0:
				_height = 65.0
				_jumps = 2
			_combo = false
			_vertical_speed = -155.0
			_play(&"fall", true)
			_spawn_effect(&"wind", position - Vector2(0, _height + 18.0), 0.44)
		&"flash":
			if _air_flash > 0.0 or _motion == &"flash":
				return false
			_flash()
		&"climb", &"swim":
			_route_animation = action
			_route.append(BRIDGE_FOOT if action == &"climb" else BANK)
			_play(&"run")
		&"pickup":
			_face(position.direction_to(target))
			_play(&"pickup", true)
		&"cast":
			_cast_owner = FarmManager.viewing_owner_id
			_play(&"cast", true)
			if _id != "xun_yu":
				_skill_trail(Vector2(24, -20), 0.58, 1.28, 0.0, 0.72)
	return true


func queue_random_action() -> void:
	_random_action_pending = true


func _play_random_action() -> void:
	_random_action_pending = false
	var choice := randi_range(0, RANDOM_ACTIONS.size() - (1 if _last_random_action < 0 else 2))
	if _last_random_action >= 0 and choice >= _last_random_action:
		choice += 1
	_last_random_action = choice
	command(RANDOM_ACTIONS[choice])


func grab() -> bool:
	if _command_locked():
		return false
	_stop_roll()
	_route.clear()
	_remaining = 0.0
	_combo = false
	_air_flash = 0.0
	_random_action_pending = false
	_grab_time = 0.0
	_grab_speech.modulate.a = 1.0
	_grab_speech.show()
	FarmGuestArt.add_grab_animation(_id, _sprite.sprite_frames)
	_play(&"grabbed", true)
	_grab_hand.scale.x = -absf(_grab_hand.scale.x) if _facing_right else absf(_grab_hand.scale.x)
	_update_grab_hand()
	_grab_hand.show()
	return true


func drag_to(target: Vector2) -> void:
	position = target.clamp(FIELD.position, FIELD.end)


func release_grab() -> void:
	_grab_hand.hide()
	_grab_speech.hide()
	_sprite.rotation = 0.0
	_jumps = 2
	_vertical_speed = 0.0
	_play(&"fall", true)


func _update_grab(delta: float) -> void:
	_grab_time += delta
	_height = move_toward(_height, 34.0, 240.0 * delta)
	_sprite.rotation = sin(_grab_time * 16.0) * 0.085
	if _grab_speech.visible:
		_grab_speech.position.y = -153.0 - _height - minf(_grab_time * 14.0, 22.0)
		_grab_speech.modulate.a = 1.0 - smoothstep(0.9, 1.5, _grab_time)
		if _grab_time >= 1.5:
			_grab_speech.hide()


func _update_grab_hand() -> void:
	var collar := FarmGuestArt.grab_collar(_id, _sprite.frame)
	if _facing_right:
		collar.x = -collar.x
	_grab_hand.position = collar + _sprite.offset


func _update_pose() -> void:
	var swim_flag: int = 1 if _motion == &"swim" else 0
	if not is_equal_approx(_height, _last_visual_height):
		_last_visual_height = _height
		_sprite.position.y = -55.0 - _height
		_shadow.scale = Vector2.ONE * (1.0 - minf(_height / 170.0, 0.42))
		_hint.position.y = _sprite.position.y - 42.0
		_last_swim_shadow = -1
	if swim_flag != _last_swim_shadow:
		_last_swim_shadow = swim_flag
		_shadow.modulate.a = 0.0 if swim_flag == 1 else 1.0 - minf(_height / 180.0, 0.6)


func _command_locked() -> bool:
	return _motion in LOCKED_MOTIONS


func _stop_roll() -> void:
	if _motion == &"roll" and _roll_tween.is_valid():
		_roll_tween.kill()
		_sprite.rotation = 0.0


func contains_point(point: Vector2) -> bool:
	return Rect2(position + Vector2(-34, -110 - _height), Vector2(68, 110)).has_point(point)


func _keyboard_direction() -> Vector2:
	if controls_blocked or not get_window().has_focus():
		return Vector2.ZERO
	var x := int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
	x -= int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var y := int(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
	y -= int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	return Vector2(x, y).normalized()


func _face(direction: Vector2) -> void:
	if direction != Vector2.ZERO:
		_ground_direction = direction
	if absf(direction.x) > 0.01:
		_facing_right = direction.x > 0.0
	_sprite.flip_h = _facing_right


func _move(direction: Vector2, distance: float) -> void:
	var target := position + direction * Vector2(1.0, 0.70) * distance
	position = target.clamp(FIELD.position, FIELD.end)


func _play(action: StringName, restart: bool = false) -> void:
	if _motion != action or restart or not _sprite.is_playing():
		if restart:
			_sprite.stop()
		_motion = action
		var motion_scale := FarmGuestArt.motion_scale(_id, action)
		_sprite.scale = Vector2.ONE * SPRITE_SCALE * motion_scale
		# Scale around the feet so changing clips does not move the ground contact.
		_sprite.offset = FEET_OFFSET * (1.0 / motion_scale - 1.0)
		_sprite.play(action)


func _sync_costume() -> void:
	if _id == FarmManager.guest_id:
		return
	var motion := _motion
	_id = FarmManager.guest_id
	_sprite.sprite_frames = FarmGuestArt.animations(_id)
	_play(motion, true)
	_hint.tooltip_text = FarmGuestArt.caption(_id) + "\n轻点随机动作 · 长按提起 · E 施放技能"


func _update_command(delta: float) -> void:
	_remaining -= delta
	if _motion_speed != 0.0:
		_move(_ground_direction, _motion_speed * delta)
	if _remaining <= 0.0:
		_play(&"idle")


func _jump() -> void:
	_jumps += 1
	_vertical_speed = 298.0 if _jumps == 1 else 261.0
	_play(&"jump" if _jumps == 1 else &"double_jump", true)
	_spawn_effect(&"impact" if _jumps == 1 else &"wind", position - Vector2(0, _height), 0.57)


func _update_air(delta: float, direction: Vector2) -> void:
	if direction != Vector2.ZERO:
		_face(direction)
		_move(direction, (RUN_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED) * delta)
	var flight_time := delta
	if _combo:
		var time_to_second_jump := (_vertical_speed - SECOND_JUMP_SPEED_THRESHOLD) / GRAVITY
		if time_to_second_jump <= delta:
			_advance_air(time_to_second_jump)
			flight_time -= time_to_second_jump
			_combo = false
			_jump()
	_advance_air(flight_time)
	if _height <= 0.0:
		_height = 0.0
		_jumps = 0
		_air_flash = 0.0
		_motion_speed = 0.0
		_remaining = 0.15
		_play(&"land", true)
		_spawn_effect(&"impact", position, 0.72)
		return
	if _air_flash > 0.0:
		_air_flash -= delta
	elif _vertical_speed < 0.0:
		_play(&"fall")


func _advance_air(delta: float) -> void:
	_height += (_vertical_speed - 0.5 * GRAVITY * delta) * delta
	_vertical_speed -= GRAVITY * delta


func _flash() -> void:
	var origin := position - Vector2(0, _height + 25.0)
	_move(_ground_direction, 168.0)
	_spawn_effect(&"flash", origin, 0.82)
	_spawn_effect(&"flash", position - Vector2(0, _height + 27.0), 1.0)
	_play(&"flash", true)
	if _jumps > 0:
		_air_flash = 0.23
	else:
		_motion_speed = 0.0
		_remaining = 0.25


func _update_route(delta: float) -> void:
	var target: Vector2 = _route.front()
	var speed := 94.0 if _motion == &"swim" or _motion == &"climb" else RUN_SPEED
	_face(position.direction_to(target))
	position = position.move_toward(target, speed * delta)
	if position != target:
		return
	_route.pop_front()
	if not _route.is_empty():
		return
	if _motion == &"run":
		_play(_route_animation)
		if _motion == &"climb":
			_route.assign([BRIDGE_TOP, BRIDGE_FOOT])
		else:
			_route.assign(SWIM_ROUTE)
	else:
		_play(&"idle")


func _step_effect(delta: float) -> void:
	_effect_timer -= delta
	if _effect_timer > 0.0:
		return
	_effect_timer = 0.25 if _motion != &"walk" else 0.39
	var effect := &"dust"
	var offset := Vector2.ZERO
	match _motion:
		&"swim":
			effect = &"splash"
		&"sprint":
			effect = &"wind"
			offset = Vector2(0, -28)
		&"climb":
			offset = Vector2(0, -33)
	_spawn_effect(effect, position + offset, 0.46 if _motion == &"walk" else 0.62)


func _spawn_effect(effect: StringName, at: Vector2, size: float) -> void:
	SpriteSheetHelper.spawn_pooled_frames(
		get_parent(), FarmGuestArt.motion_effect(effect), at, Vector2.ONE * size, _facing_right, z_index + 1, &"default"
	)


func _on_frame_changed() -> void:
	if _motion == &"grabbed":
		_update_grab_hand()
	elif _motion == &"pickup" and _sprite.frame == 1:
		pickup_contact.emit()
	elif _motion == &"cast" and _sprite.frame == (4 if _id == FarmGuestArt.DEFAULT_ID else 2):
		_release_skill()


func _finish_animation() -> void:
	if _motion == &"cast" or _motion == &"pickup":
		_play(&"idle")
		_sync_costume()


func _release_skill() -> void:
	var info: Array = FarmGuestArt.GUESTS[_id]
	if _id == "xun_yu":
		_place_bamboo_formation()
	else:
		var travel: Vector2 = info[2]
		var turn: float = info[3]
		_skill_trail(travel, 1.35, 1.52, turn, 0.98)
		_skill_trail(travel * Vector2(0.71, -0.65), 0.92, 1.82, -turn, 0.72, 0.22)
		_skill_trail(travel * Vector2(0.43, 0.20), 0.72, 1.52, turn * 0.55, 0.59, 0.79)
	if _cast_owner == FarmManager.PLAYER_OWNER and FarmManager.is_viewing_own_farm():
		if _cast_recharge <= 0.0:
			_cast_recharge = CAST_RECHARGE
			FarmManager.apply_guest_blessing(5.0, _id)
		else:
			message_requested.emit("%s · 休整 %d 秒" % [info[1], ceili(_cast_recharge)])
	else:
		message_requested.emit(String(info[1]))


func _place_bamboo_formation() -> void:
	var direction := 1.0 if _facing_right else -1.0
	var tablets := FarmGuestArt.skill_effect(_id)
	var positions := [Vector2(35, 12), Vector2(81, -19), Vector2(114, 19), Vector2(72, 5)]
	for i in range(positions.size()):
		var formation := i == positions.size() - 1
		var offset: Vector2 = positions[i]
		var glyph := Sprite2D.new()
		glyph.texture = FarmGuestArt.xun_yu_formation() if formation else tablets
		glyph.position = position + offset * Vector2(direction, 1.0)
		glyph.z_index = z_index - 1 if formation else z_index + 1
		glyph.modulate.a = 0.0
		glyph.scale = Vector2.ONE * (0.76 if formation else 0.23)
		get_parent().add_child(glyph)

		var delay := i * 0.25
		var size := 1.24 if formation else 0.48
		var tween := glyph.create_tween().set_parallel()
		tween.tween_property(glyph, "modulate:a", 1.0, 0.20).set_delay(delay)
		tween.tween_property(glyph, "scale", Vector2.ONE * size, 0.36).set_delay(delay).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(glyph, "modulate:a", 0.0, 0.55 if formation else 0.38).set_delay(2.22 if formation else 1.16)
		tween.chain().tween_callback(glyph.queue_free)


func _skill_trail(travel: Vector2, size: float, duration: float, turn: float, opacity: float, delay: float = 0.0) -> void:
	var direction := 1.0 if _facing_right else -1.0
	var sprite := Sprite2D.new()
	sprite.texture = FarmGuestArt.skill_effect(_id)
	sprite.position = position + Vector2(direction * 26, -48)
	sprite.z_index = z_index + 2
	sprite.flip_h = _facing_right
	sprite.modulate.a = 0.0
	sprite.scale = Vector2.ONE * 0.26
	get_parent().add_child(sprite)
	var tween := sprite.create_tween().set_parallel()
	tween.tween_property(sprite, "modulate:a", opacity, 0.24).set_delay(delay)
	tween.tween_property(sprite, "scale", Vector2.ONE * size, duration).set_delay(delay).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(sprite, "position", sprite.position + Vector2(direction * travel.x, travel.y), duration).set_delay(delay).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(sprite, "rotation", direction * turn, duration).set_delay(delay)
	tween.tween_property(sprite, "modulate:a", 0.0, duration - 0.35).set_delay(delay + 0.35)
	tween.chain().tween_callback(sprite.queue_free)
