extends Node

## Central farm simulation, friend farms, economy, tasks, save/load, and offline progress.

signal state_changed
signal plot_updated(owner_id: String, plot_index: int)
signal farm_switched(owner_id: String)
signal tool_changed(tool_mode: int, selected_id: String)
signal popup_requested(plot_index: int, text: String, color: Color)
signal vfx_requested(plot_index: int, vfx_name: String)
signal toast_requested(text: String, kind: String)
signal leveled_up(new_level: int, bonus_gold: int)
signal dog_alerted(message: String)

const SAVE_PATH: String = "user://solofarm_save.json"
const SAVE_VERSION: int = 1
const PLAYER_OWNER: String = "player"
const DISPLAY_MODES: Array[String] = ["800x450", "1280x720", "1600x900", "1920x1080", "fullscreen"]

# Core player profile
var farm_name: String = "我的开心农场"
var level: int = 1
var exp: int = 0
var gold: int = 300
var gems: int = 20

# Inventories
var seed_bag: Dictionary = {}
var item_bag: Dictionary = {}
var warehouse: Dictionary = {}
var warehouse_locked: Dictionary = {}
var almanac_counts: Dictionary = {}

# Guard dog
var dog_level: int = 0
var dog_fed_until: float = 0.0

# Plots & Friends
var player_plots: Array[Dictionary] = []
var friend_farms: Dictionary = {} # friend_id -> { profile..., plots: Array[Dictionary], dog_fed_until: float }

# Social log & daily tasks
var logs: Array[Dictionary] = []
var task_progress: Dictionary = {}
var task_claimed: Dictionary = {}
var time_scale: float = 1.0
var guest_id: String = FarmGuestArt.DEFAULT_ID
var display_mode: String = "800x450"
var vsync_enabled: bool = false

# Current interactive state
var viewing_owner_id: String = PLAYER_OWNER
var current_tool: int = GameData.ToolMode.HAND
var selected_seed_id: String = "radish"
var selected_fert_id: String = "fert_normal"

var _rng := RandomNumberGenerator.new()
var _autosave_timer: float = 0.0
var _npc_visit_timer: float = 45.0
var _friend_ai_timer: float = 0.0
var _sim_accum: float = 0.0
var _save_dirty: bool = false
var _friend_steal_dirty: bool = true
var _cached_total_steal: int = 0
var _last_saved_unix: float = 0.0
var _window_focused: bool = true

const BACKGROUND_FPS: int = 15


func _ready() -> void:
	_rng.randomize()
	state_changed.connect(func() -> void: _save_dirty = true)
	plot_updated.connect(func(_owner: String, _idx: int) -> void: _save_dirty = true)
	if not load_game():
		_init_new_game()
		save_game()
	apply_display_settings()


func _process(delta: float) -> void:
	_sim_accum += delta
	if _sim_accum >= 0.2:
		var sim_delta: float = _sim_accum * time_scale
		_sim_accum = 0.0
		_advance_farm_plots(player_plots, sim_delta, true)

	_friend_ai_timer += delta
	if _friend_ai_timer >= 2.0:
		_tick_friends(_friend_ai_timer * time_scale)
		_friend_ai_timer = 0.0

	_npc_visit_timer -= delta * time_scale
	if _npc_visit_timer <= 0.0:
		_npc_visit_timer = _rng.randf_range(55.0, 95.0)
		_simulate_npc_visit_to_player()

	_autosave_timer += delta
	if _autosave_timer >= 30.0:
		_autosave_timer = 0.0
		if _save_dirty:
			save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_window_focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		if DisplayServer.get_name() != "headless":
			_apply_fps_cap()
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED) and _save_dirty:
		save_game()


func _init_new_game() -> void:
	farm_name = "我的开心农场"
	level = 1
	exp = 0
	gold = 300
	gems = 20

	seed_bag = {
		"radish": 4,
		"carrot": 2,
	}
	item_bag = {
		"fert_normal": 2,
		"dog_food": 2,
	}
	warehouse = {}
	warehouse_locked = {}
	almanac_counts = {}
	dog_level = 0
	dog_fed_until = 0.0
	logs = []
	task_progress = {}
	task_claimed = {}
	time_scale = 1.0
	guest_id = FarmGuestArt.DEFAULT_ID

	player_plots.clear()
	for i in range(GameData.MAX_PLOTS):
		var p := _create_empty_plot(i, i < GameData.INITIAL_UNLOCKED_PLOTS)
		# Give player 2 pre-planted sprouts and 1 ready-to-harvest radish so first play feels alive immediately!
		if i == 0:
			_seed_plot_direct(p, "radish", 1.0)
		elif i == 1:
			_seed_plot_direct(p, "radish", 0.72)
		elif i == 2:
			_seed_plot_direct(p, "carrot", 0.35)
			p["has_weed"] = true
		player_plots.append(p)

	_init_friend_farms()
	add_log("欢迎来到开心农场！点击成熟白萝卜收获，或去好友农场偷菜吧！")
	_last_saved_unix = Time.get_unix_time_from_system()


func _create_empty_plot(index: int, unlocked: bool) -> Dictionary:
	return {
		"index": index,
		"unlocked": unlocked,
		"soil_tier": 0,
		"crop_id": "",
		"season": 1,
		"elapsed_grow": 0.0,
		"watered": true,
		"has_weed": false,
		"has_bug": false,
		"withered": false,
		"remaining_yield": 0,
		"total_yield": 0,
		"stolen_by": [],
		"hazard_timer": _rng.randf_range(18.0, 42.0),
		"dry_timer": _rng.randf_range(22.0, 50.0),
	}


func _seed_plot_direct(plot: Dictionary, crop_id: String, progress_ratio: float) -> void:
	var crop: Dictionary = GameData.get_crop(crop_id)
	if crop.is_empty():
		return
	var grow_sec: float = float(crop["grow_seconds"])
	plot["crop_id"] = crop_id
	plot["season"] = 1
	plot["elapsed_grow"] = clampf(progress_ratio, 0.0, 1.0) * grow_sec
	plot["watered"] = true
	plot["has_weed"] = false
	plot["has_bug"] = false
	plot["withered"] = false
	plot["stolen_by"] = []
	plot["hazard_timer"] = _rng.randf_range(18.0, 45.0)
	plot["dry_timer"] = _rng.randf_range(24.0, 55.0)
	if progress_ratio >= 1.0:
		_finalize_maturity(plot)
	else:
		plot["total_yield"] = 0
		plot["remaining_yield"] = 0


func _init_friend_farms() -> void:
	friend_farms.clear()
	for profile in GameData.FRIEND_PROFILES:
		var fid: String = profile["id"]
		var plots: Array[Dictionary] = []
		var unlocked_cnt: int = int(profile["unlocked_plots"])
		var favs: Array = profile["favorite_crops"]
		var friend_lvl: int = int(profile["level"])
		for i in range(GameData.MAX_PLOTS):
			var p := _create_empty_plot(i, i < unlocked_cnt)
			if p["unlocked"]:
				if friend_lvl >= 12 and i < 6:
					p["soil_tier"] = 3
				elif friend_lvl >= 8 and i < 6:
					p["soil_tier"] = 2
				elif friend_lvl >= 5 and i < 4:
					p["soil_tier"] = 1
				var cid: String = favs[_rng.randi_range(0, favs.size() - 1)]
				var roll: float = _rng.randf()
				var ratio: float = 1.0 if roll < 0.42 else _rng.randf_range(0.25, 0.92)
				_seed_plot_direct(p, cid, ratio)
				if ratio < 1.0:
					if _rng.randf() < 0.28:
						p["has_weed"] = true
					if _rng.randf() < 0.22:
						p["has_bug"] = true
					if _rng.randf() < 0.25:
						p["watered"] = false
			plots.append(p)

		friend_farms[fid] = {
			"id": fid,
			"plots": plots,
			"dog_fed_until": Time.get_unix_time_from_system() + 3600.0 if bool(profile["has_dog"]) else 0.0,
		}
	_friend_steal_dirty = true


# ---------------------------------------------------------------------------
# Plot Growth & Hazard Simulation
# ---------------------------------------------------------------------------
static func _stage_from_progress(progress: float) -> int:
	if progress >= 1.0:
		return GameData.STAGE_MATURE
	if progress >= 0.72:
		return GameData.STAGE_FLOWERING
	if progress >= 0.42:
		return GameData.STAGE_GROWING
	if progress >= 0.15:
		return GameData.STAGE_SPROUT
	return GameData.STAGE_SEED


func get_plot_stage(plot: Dictionary) -> int:
	if not bool(plot["unlocked"]) or String(plot["crop_id"]).is_empty():
		return -1
	if bool(plot["withered"]):
		return GameData.STAGE_WITHERED
	return _stage_from_progress(get_plot_progress(plot))


func get_plot_progress(plot: Dictionary) -> float:
	var cid: String = String(plot["crop_id"])
	if cid.is_empty():
		return 0.0
	var crop: Dictionary = GameData.get_crop(cid)
	if crop.is_empty():
		return 0.0
	var need: float = get_effective_grow_seconds(plot)
	return clampf(float(plot["elapsed_grow"]) / maxf(1.0, need), 0.0, 1.0)


func get_effective_grow_seconds(plot: Dictionary) -> float:
	var cid: String = String(plot["crop_id"])
	var crop: Dictionary = GameData.get_crop(cid)
	if crop.is_empty():
		return 1.0
	var tier_data: Dictionary = GameData.get_soil_tier(int(plot["soil_tier"]))
	var speed_mult: float = 1.0 + float(tier_data["speed_bonus"])
	return maxf(5.0, float(crop["grow_seconds"]) / speed_mult)


func get_remaining_seconds(plot: Dictionary) -> float:
	if String(plot["crop_id"]).is_empty() or bool(plot["withered"]):
		return 0.0
	var need: float = get_effective_grow_seconds(plot)
	return maxf(0.0, need - float(plot["elapsed_grow"]))


func _advance_farm_plots(plots: Array, delta: float, is_player: bool) -> void:
	var emit_updates: bool = is_player and viewing_owner_id == PLAYER_OWNER
	for i in range(plots.size()):
		var p: Dictionary = plots[i]
		if not bool(p["unlocked"]) or bool(p["withered"]) or int(p["total_yield"]) > 0:
			continue
		var cid: String = String(p["crop_id"])
		if cid.is_empty():
			continue
		var crop: Dictionary = GameData.get_crop(cid)
		if crop.is_empty():
			continue
		var tier_data: Dictionary = GameData.get_soil_tier(int(p["soil_tier"]))
		var need: float = maxf(5.0, float(crop["grow_seconds"]) / (1.0 + float(tier_data["speed_bonus"])))
		var elapsed: float = float(p["elapsed_grow"])
		if elapsed >= need:
			continue

		var speed: float = 1.0
		if not bool(p["watered"]):
			speed *= 0.55
		if bool(p["has_weed"]):
			speed *= 0.85
		if bool(p["has_bug"]):
			speed *= 0.85

		var prev_stage: int = _stage_from_progress(clampf(elapsed / need, 0.0, 1.0))
		elapsed = minf(need, elapsed + delta * speed)
		p["elapsed_grow"] = elapsed
		_save_dirty = true
		var dirty_plot: bool = false

		# Periodic dry / weed / bug events while growing
		var dry_t: float = float(p["dry_timer"]) - delta
		if dry_t <= 0.0:
			dry_t = _rng.randf_range(28.0, 62.0)
			if bool(p["watered"]) and _rng.randf() < 0.35:
				p["watered"] = false
				dirty_plot = true
		p["dry_timer"] = dry_t

		var haz_t: float = float(p["hazard_timer"]) - delta
		if haz_t <= 0.0:
			haz_t = _rng.randf_range(25.0, 55.0)
			var roll: float = _rng.randf()
			if roll < 0.18 and not bool(p["has_weed"]):
				p["has_weed"] = true
				dirty_plot = true
			elif roll >= 0.18 and roll < 0.33 and not bool(p["has_bug"]):
				p["has_bug"] = true
				dirty_plot = true
		p["hazard_timer"] = haz_t

		if elapsed >= need:
			_finalize_maturity(p)
			dirty_plot = true
		else:
			var new_stage: int = _stage_from_progress(clampf(elapsed / need, 0.0, 1.0))
			if new_stage != prev_stage:
				dirty_plot = true

		if dirty_plot and emit_updates:
			plot_updated.emit(PLAYER_OWNER, i)


func _finalize_maturity(plot: Dictionary) -> void:
	var cid: String = String(plot["crop_id"])
	var crop: Dictionary = GameData.get_crop(cid)
	if crop.is_empty():
		return
	var tier_data: Dictionary = GameData.get_soil_tier(int(plot["soil_tier"]))
	var base: int = int(crop["base_yield"])
	var boosted: int = int(round(float(base) * (1.0 + float(tier_data["yield_bonus"]))))
	var penalty: int = 0
	if bool(plot["has_weed"]):
		penalty += 1
	if bool(plot["has_bug"]):
		penalty += 1
	if not bool(plot["watered"]):
		penalty += 1
	var final_yield: int = maxi(int(ceil(float(base) * 0.6)), boosted - penalty)
	plot["total_yield"] = final_yield
	plot["remaining_yield"] = final_yield
	plot["stolen_by"] = []


func _tick_friends(delta: float) -> void:
	for fid in friend_farms:
		var fdata: Dictionary = friend_farms[fid]
		var plots: Array = fdata["plots"]
		_advance_farm_plots(plots, delta, false)

		# Friends occasionally tend & replant withered/empty plots slowly
		var profile: Dictionary = _get_friend_profile(fid)
		var favs: Array = profile.get("favorite_crops", ["radish"])
		for i in range(plots.size()):
			var p: Dictionary = plots[i]
			if not bool(p["unlocked"]):
				continue
			if bool(p["withered"]) and _rng.randf() < 0.04:
				var next_cid: String = favs[_rng.randi_range(0, favs.size() - 1)]
				_seed_plot_direct(p, next_cid, 0.0)
				if viewing_owner_id == fid:
					plot_updated.emit(fid, i)
			elif String(p["crop_id"]).is_empty() and _rng.randf() < 0.08:
				var next_cid2: String = favs[_rng.randi_range(0, favs.size() - 1)]
				_seed_plot_direct(p, next_cid2, 0.0)
				if viewing_owner_id == fid:
					plot_updated.emit(fid, i)
			elif int(p["total_yield"]) > 0 and _rng.randf() < 0.008 and get_plot_stage(p) == GameData.STAGE_MATURE:
				# Friend harvests their own mature crop occasionally and enters next season
				_advance_crop_to_next_season_or_wither(p)
				if viewing_owner_id == fid:
					plot_updated.emit(fid, i)
	_friend_steal_dirty = true


func _simulate_npc_visit_to_player() -> void:
	var mature_indices: Array[int] = []
	for i in range(player_plots.size()):
		var p: Dictionary = player_plots[i]
		if get_plot_stage(p) == GameData.STAGE_MATURE and can_steal_from_plot(p, "npc_check"):
			mature_indices.append(i)
	if mature_indices.is_empty():
		return

	var visitor: Dictionary = GameData.FRIEND_PROFILES[_rng.randi_range(0, GameData.FRIEND_PROFILES.size() - 1)]
	var vname: String = visitor["name"]
	var vid: String = visitor["id"]
	var target_idx: int = mature_indices[_rng.randi_range(0, mature_indices.size() - 1)]
	var plot: Dictionary = player_plots[target_idx]
	if not can_steal_from_plot(plot, vid):
		return

	# Check player's guard dog!
	if is_dog_active():
		var dog_info: Dictionary = GameData.DOG_TIERS[dog_level]
		var catch_rate: float = float(dog_info["catch_rate"])
		if _rng.randf() < catch_rate:
			var fine: int = _rng.randi_range(5, 15)
			gold += fine
			var msg := "旺财出击！抓住了偷菜的 %s，赔付医药费 +%d 金币！" % [vname, fine]
			add_log(msg)
			AudioManager.play_sfx("dog")
			dog_alerted.emit(msg)
			state_changed.emit()
			return

	var steal_amt: int = _compute_steal_amount(plot)
	if steal_amt <= 0:
		return
	plot["remaining_yield"] = int(plot["remaining_yield"]) - steal_amt
	var stolen_list: Array = plot["stolen_by"]
	stolen_list.append(vid)
	var crop_name: String = GameData.get_crop(String(plot["crop_id"]))["name"]
	var log_msg := "%s 悄悄溜进你的农场，偷走了 %d 个 %s！" % [vname, steal_amt, crop_name]
	add_log(log_msg)
	toast_requested.emit(log_msg, "warn")
	if viewing_owner_id == PLAYER_OWNER:
		plot_updated.emit(PLAYER_OWNER, target_idx)
	state_changed.emit()


# ---------------------------------------------------------------------------
# Viewing & Tool Selection
# ---------------------------------------------------------------------------
func switch_farm(owner_id: String) -> void:
	if owner_id != PLAYER_OWNER and not friend_farms.has(owner_id):
		return
	viewing_owner_id = owner_id
	if owner_id != PLAYER_OWNER and current_tool == GameData.ToolMode.SEED:
		set_tool(GameData.ToolMode.HAND)
	elif owner_id == PLAYER_OWNER and (current_tool == GameData.ToolMode.PRANK_WEED or current_tool == GameData.ToolMode.PRANK_BUG):
		set_tool(GameData.ToolMode.HAND)
	AudioManager.play_sfx("click")
	farm_switched.emit(owner_id)
	state_changed.emit()


func set_tool(tool_mode: int, item_id: String = "") -> void:
	current_tool = tool_mode
	if tool_mode == GameData.ToolMode.SEED and not item_id.is_empty():
		selected_seed_id = item_id
	elif tool_mode == GameData.ToolMode.FERTILIZE and not item_id.is_empty():
		selected_fert_id = item_id
	tool_changed.emit(current_tool, item_id)


func get_active_plots() -> Array:
	if viewing_owner_id == PLAYER_OWNER:
		return player_plots
	return friend_farms[viewing_owner_id]["plots"]


func get_active_farm_title() -> String:
	if viewing_owner_id == PLAYER_OWNER:
		return "%s (Lv.%d)" % [farm_name, level]
	var p: Dictionary = _get_friend_profile(viewing_owner_id)
	return "%s 的农场 (Lv.%d)" % [p.get("name", "好友"), int(p.get("level", 1))]


func is_viewing_own_farm() -> bool:
	return viewing_owner_id == PLAYER_OWNER


func is_dog_active() -> bool:
	return dog_level > 0 and Time.get_unix_time_from_system() < dog_fed_until


func is_friend_dog_active(friend_id: String) -> bool:
	if not friend_farms.has(friend_id):
		return false
	return Time.get_unix_time_from_system() < float(friend_farms[friend_id]["dog_fed_until"])


# ---------------------------------------------------------------------------
# Plot Interactions (Own Farm & Friend Farm)
# ---------------------------------------------------------------------------
func can_plant_plot(plot_index: int) -> bool:
	if not is_viewing_own_farm() or plot_index < 0 or plot_index >= player_plots.size():
		return false
	var plot: Dictionary = player_plots[plot_index]
	return bool(plot["unlocked"]) and String(plot["crop_id"]).is_empty()


func plant_seed_at(plot_index: int, crop_id: String) -> bool:
	if not can_plant_plot(plot_index):
		return false
	return bool(_plant_seed_own(plot_index, player_plots[plot_index], crop_id)["ok"])


func interact_plot(plot_index: int) -> Dictionary:
	var plots: Array = get_active_plots()
	if plot_index < 0 or plot_index >= plots.size():
		return {"ok": false}
	var plot: Dictionary = plots[plot_index]

	if is_viewing_own_farm():
		return _interact_own_plot(plot_index, plot)
	return _interact_friend_plot(plot_index, plot)


func _interact_own_plot(idx: int, plot: Dictionary) -> Dictionary:
	if not bool(plot["unlocked"]):
		return unlock_plot(idx)

	var stage: int = get_plot_stage(plot)
	var cid: String = String(plot["crop_id"])

	match current_tool:
		GameData.ToolMode.HAND:
			if stage == GameData.STAGE_MATURE:
				return _harvest_own_plot(idx, plot)
			if not cid.is_empty() and not bool(plot["withered"]):
				if bool(plot["has_weed"]):
					return _clear_weed_own(idx, plot)
				if bool(plot["has_bug"]):
					return _clear_bug_own(idx, plot)
				if not bool(plot["watered"]):
					return _water_own(idx, plot)
			if bool(plot["withered"]):
				return _shovel_own(idx, plot)
			return {"ok": false}

		GameData.ToolMode.SEED:
			if not cid.is_empty():
				AudioManager.play_sfx("error")
				toast_requested.emit("这块地已经种着作物了！", "warn")
				return {"ok": false}
			return _plant_seed_own(idx, plot, selected_seed_id)

		GameData.ToolMode.WATER:
			return _water_own(idx, plot)

		GameData.ToolMode.WEED:
			return _clear_weed_own(idx, plot)

		GameData.ToolMode.BUG:
			return _clear_bug_own(idx, plot)

		GameData.ToolMode.FERTILIZE:
			return _fertilize_own(idx, plot, selected_fert_id)

		GameData.ToolMode.SHOVEL:
			return _shovel_own(idx, plot)

	return {"ok": false}


func _interact_friend_plot(idx: int, plot: Dictionary) -> Dictionary:
	if not bool(plot["unlocked"]):
		return {"ok": false}
	var stage: int = get_plot_stage(plot)
	var cid: String = String(plot["crop_id"])
	if cid.is_empty():
		return {"ok": false}

	match current_tool:
		GameData.ToolMode.HAND:
			if stage == GameData.STAGE_MATURE:
				return _steal_friend_plot(idx, plot)
			if bool(plot["has_weed"]):
				return _help_friend_care(idx, plot, "weed")
			if bool(plot["has_bug"]):
				return _help_friend_care(idx, plot, "bug")
			if not bool(plot["watered"]) and not bool(plot["withered"]):
				return _help_friend_care(idx, plot, "water")
			return {"ok": false}
		GameData.ToolMode.WATER:
			return _help_friend_care(idx, plot, "water")
		GameData.ToolMode.WEED:
			return _help_friend_care(idx, plot, "weed")
		GameData.ToolMode.BUG:
			return _help_friend_care(idx, plot, "bug")
		GameData.ToolMode.PRANK_WEED:
			return _prank_friend_plot(idx, plot, "weed")
		GameData.ToolMode.PRANK_BUG:
			return _prank_friend_plot(idx, plot, "bug")
	return {"ok": false}


func _plant_seed_own(idx: int, plot: Dictionary, crop_id: String) -> Dictionary:
	var count: int = int(seed_bag.get(crop_id, 0))
	if count <= 0:
		AudioManager.play_sfx("error")
		toast_requested.emit("背包里没有该种子了，快去商店补货吧！", "warn")
		return {"ok": false}
	var crop: Dictionary = GameData.get_crop(crop_id)
	if crop.is_empty():
		return {"ok": false}

	seed_bag[crop_id] = count - 1
	if int(seed_bag[crop_id]) <= 0:
		seed_bag.erase(crop_id)
	_seed_plot_direct(plot, crop_id, 0.0)
	_gain_exp(2)
	_inc_task("plant", 1)
	AudioManager.play_sfx("plant")
	vfx_requested.emit(idx, "plant")
	popup_requested.emit(idx, "种下 %s  +2 EXP" % crop["name"], Color(0.55, 0.95, 0.45))
	plot_updated.emit(PLAYER_OWNER, idx)
	state_changed.emit()
	return {"ok": true}


func _water_own(idx: int, plot: Dictionary) -> Dictionary:
	if String(plot["crop_id"]).is_empty() or bool(plot["withered"]):
		return {"ok": false}
	if bool(plot["watered"]):
		toast_requested.emit("土地很湿润，不需要浇水哦。", "info")
		return {"ok": false}
	plot["watered"] = true
	_gain_exp(3)
	_inc_task("care", 1)
	AudioManager.play_sfx("water")
	vfx_requested.emit(idx, "water")
	popup_requested.emit(idx, "已浇水  +3 EXP", Color(0.35, 0.85, 1.0))
	plot_updated.emit(PLAYER_OWNER, idx)
	state_changed.emit()
	return {"ok": true}


func _clear_weed_own(idx: int, plot: Dictionary) -> Dictionary:
	if not bool(plot["has_weed"]):
		return {"ok": false}
	plot["has_weed"] = false
	_gain_exp(4)
	_inc_task("care", 1)
	AudioManager.play_sfx("weed")
	vfx_requested.emit(idx, "weed")
	popup_requested.emit(idx, "已除草  +4 EXP", Color(0.65, 0.98, 0.55))
	plot_updated.emit(PLAYER_OWNER, idx)
	state_changed.emit()
	return {"ok": true}


func _clear_bug_own(idx: int, plot: Dictionary) -> Dictionary:
	if not bool(plot["has_bug"]):
		return {"ok": false}
	plot["has_bug"] = false
	_gain_exp(4)
	_inc_task("care", 1)
	AudioManager.play_sfx("spray")
	vfx_requested.emit(idx, "spray")
	popup_requested.emit(idx, "已杀虫  +4 EXP", Color(1.0, 0.85, 0.35))
	plot_updated.emit(PLAYER_OWNER, idx)
	state_changed.emit()
	return {"ok": true}


func _fertilize_own(idx: int, plot: Dictionary, fert_id: String) -> Dictionary:
	if String(plot["crop_id"]).is_empty() or bool(plot["withered"]):
		AudioManager.play_sfx("error")
		return {"ok": false}
	if get_plot_stage(plot) == GameData.STAGE_MATURE:
		toast_requested.emit("作物已经成熟啦，快收获吧！", "info")
		return {"ok": false}
	var cnt: int = int(item_bag.get(fert_id, 0))
	if cnt <= 0:
		AudioManager.play_sfx("error")
		toast_requested.emit("该化肥已用完，去商店买一些吧！", "warn")
		return {"ok": false}

	var fert: Dictionary = GameData.ITEMS.get(fert_id, {})
	if fert.is_empty():
		return {"ok": false}

	item_bag[fert_id] = cnt - 1
	if int(item_bag[fert_id]) <= 0:
		item_bag.erase(fert_id)

	var need: float = get_effective_grow_seconds(plot)
	plot["elapsed_grow"] = minf(need, float(plot["elapsed_grow"]) + float(fert["reduce_seconds"]))
	if float(plot["elapsed_grow"]) >= need:
		_finalize_maturity(plot)
	_gain_exp(5)
	AudioManager.play_sfx("fert")
	vfx_requested.emit(idx, "fert")
	popup_requested.emit(idx, "加速 -%ds! +5 EXP" % int(fert["reduce_seconds"]), Color(1.0, 0.92, 0.35))
	plot_updated.emit(PLAYER_OWNER, idx)
	state_changed.emit()
	return {"ok": true}


func _shovel_own(idx: int, plot: Dictionary) -> Dictionary:
	if String(plot["crop_id"]).is_empty():
		return {"ok": false}
	var was_withered: bool = bool(plot["withered"])
	plot["crop_id"] = ""
	plot["season"] = 1
	plot["elapsed_grow"] = 0.0
	plot["has_weed"] = false
	plot["has_bug"] = false
	plot["withered"] = false
	plot["remaining_yield"] = 0
	plot["total_yield"] = 0
	plot["stolen_by"] = []
	AudioManager.play_sfx("shovel")
	vfx_requested.emit(idx, "shovel")
	if was_withered:
		_gain_exp(6)
		popup_requested.emit(idx, "翻地清理  +6 EXP", Color(0.85, 0.72, 0.55))
	else:
		popup_requested.emit(idx, "已铲除作物", Color(0.95, 0.65, 0.55))
	plot_updated.emit(PLAYER_OWNER, idx)
	state_changed.emit()
	return {"ok": true}


func _harvest_own_plot(idx: int, plot: Dictionary, play_sound: bool = true, emit_state: bool = true) -> Dictionary:
	if get_plot_stage(plot) != GameData.STAGE_MATURE:
		return {"ok": false}
	var cid: String = String(plot["crop_id"])
	var crop: Dictionary = GameData.get_crop(cid)
	var amt: int = maxi(1, int(plot["remaining_yield"]))
	warehouse[cid] = int(warehouse.get(cid, 0)) + amt
	almanac_counts[cid] = int(almanac_counts.get(cid, 0)) + amt

	var tier_data: Dictionary = GameData.get_soil_tier(int(plot["soil_tier"]))
	var exp_gain: int = int(round(float(crop["exp_reward"]) * (1.0 + float(tier_data["exp_bonus"]))))
	_gain_exp(exp_gain)
	_inc_task("harvest", 1)

	_advance_crop_to_next_season_or_wither(plot)

	if play_sound:
		AudioManager.play_sfx("harvest")
	vfx_requested.emit(idx, "harvest")
	popup_requested.emit(idx, "收获 %s x%d! +%d EXP" % [crop["name"], amt, exp_gain], Color(1.0, 0.90, 0.25))
	plot_updated.emit(PLAYER_OWNER, idx)
	if emit_state:
		state_changed.emit()
	return {"ok": true, "amount": amt}


func harvest_plot(idx: int) -> bool:
	return is_viewing_own_farm() and bool(_harvest_own_plot(idx, player_plots[idx]).get("ok", false))


func harvest_all_own() -> int:
	if not is_viewing_own_farm():
		return 0
	var count: int = 0
	for i in range(player_plots.size()):
		if get_plot_stage(player_plots[i]) == GameData.STAGE_MATURE:
			var res: Dictionary = _harvest_own_plot(i, player_plots[i], false, false)
			if bool(res.get("ok", false)):
				count += 1
	if count > 0:
		AudioManager.play_sfx("harvest")
		toast_requested.emit("一键收获完成！共收获 %d 块成熟作物！" % count, "success")
		state_changed.emit()
	else:
		toast_requested.emit("当前没有成熟的作物可以收获哦。", "info")
	return count


func _advance_crop_to_next_season_or_wither(plot: Dictionary) -> void:
	var cid: String = String(plot["crop_id"])
	var crop: Dictionary = GameData.get_crop(cid)
	var max_seasons: int = int(crop.get("seasons", 1))
	var cur_season: int = int(plot["season"])
	if cur_season < max_seasons:
		plot["season"] = cur_season + 1
		plot["elapsed_grow"] = float(crop["grow_seconds"]) * 0.42
		plot["withered"] = false
		plot["remaining_yield"] = 0
		plot["total_yield"] = 0
		plot["stolen_by"] = []
	else:
		plot["withered"] = true
		plot["remaining_yield"] = 0
		plot["stolen_by"] = []


# ---------------------------------------------------------------------------
# Friend Interactions (Stealing, Helping, Pranking)
# ---------------------------------------------------------------------------
func can_steal_from_plot(plot: Dictionary, thief_id: String = PLAYER_OWNER) -> bool:
	if bool(plot["withered"]) or String(plot["crop_id"]).is_empty():
		return false
	var total: int = int(plot["total_yield"])
	if total <= 0:
		return false
	var rem: int = int(plot["remaining_yield"])
	var min_floor: int = int(ceil(float(total) * 0.55))
	if rem <= min_floor:
		return false
	var stolen_by: Array = plot["stolen_by"]
	if thief_id in stolen_by:
		return false
	return get_plot_stage(plot) == GameData.STAGE_MATURE


func _compute_steal_amount(plot: Dictionary) -> int:
	var total: int = int(plot["total_yield"])
	var rem: int = int(plot["remaining_yield"])
	var min_floor: int = int(ceil(float(total) * 0.55))
	var available: int = rem - min_floor
	if available <= 0:
		return 0
	return mini(available, _rng.randi_range(1, 3))


func _steal_friend_plot(idx: int, plot: Dictionary) -> Dictionary:
	var fid: String = viewing_owner_id
	if get_plot_stage(plot) != GameData.STAGE_MATURE:
		return {"ok": false}
	var stolen_by: Array = plot["stolen_by"]
	if PLAYER_OWNER in stolen_by:
		AudioManager.play_sfx("error")
		toast_requested.emit("这块地你已经偷过一次啦，给好友留点吧！", "warn")
		return {"ok": false}
	if not can_steal_from_plot(plot, PLAYER_OWNER):
		AudioManager.play_sfx("error")
		toast_requested.emit("这片作物已经被大家偷得差不多了，手下留情~", "warn")
		return {"ok": false}

	# Check friend's guard dog!
	if is_friend_dog_active(fid) and _rng.randf() < 0.28:
		var penalty: int = mini(gold, _rng.randi_range(8, 22))
		gold -= penalty
		stolen_by.append(PLAYER_OWNER)
		var fprofile: Dictionary = _get_friend_profile(fid)
		var msg := "被 %s 的看门狗咬了一口！掉落 %d 金币并逃跑了！" % [fprofile["name"], penalty]
		add_log(msg)
		AudioManager.play_sfx("dog")
		popup_requested.emit(idx, "汪汪! 偷菜被抓 -%d 金币" % penalty, Color(1.0, 0.4, 0.35))
		toast_requested.emit(msg, "warn")
		state_changed.emit()
		return {"ok": false}

	var amt: int = _compute_steal_amount(plot)
	if amt <= 0:
		return {"ok": false}

	var cid: String = String(plot["crop_id"])
	var crop: Dictionary = GameData.get_crop(cid)
	plot["remaining_yield"] = int(plot["remaining_yield"]) - amt
	stolen_by.append(PLAYER_OWNER)
	warehouse[cid] = int(warehouse.get(cid, 0)) + amt
	almanac_counts[cid] = int(almanac_counts.get(cid, 0)) + amt
	_inc_task("steal", 1)

	var fprofile2: Dictionary = _get_friend_profile(fid)
	add_log("你去 %s 家偷走了 %d 个 %s！" % [fprofile2["name"], amt, crop["name"]])
	AudioManager.play_sfx("steal")
	vfx_requested.emit(idx, "harvest")
	popup_requested.emit(idx, "偷菜成功! %s +%d" % [crop["name"], amt], Color(1.0, 0.85, 0.3))
	_friend_steal_dirty = true
	plot_updated.emit(fid, idx)
	state_changed.emit()
	return {"ok": true, "amount": amt}


func _help_friend_care(idx: int, plot: Dictionary, kind: String) -> Dictionary:
	var fid: String = viewing_owner_id
	if String(plot["crop_id"]).is_empty() or bool(plot["withered"]):
		return {"ok": false}

	var ok := false
	var label := ""
	match kind:
		"water":
			if not bool(plot["watered"]):
				plot["watered"] = true
				ok = true
				label = "帮忙浇水"
				AudioManager.play_sfx("water")
				vfx_requested.emit(idx, "water")
		"weed":
			if bool(plot["has_weed"]):
				plot["has_weed"] = false
				ok = true
				label = "帮忙除草"
				AudioManager.play_sfx("weed")
				vfx_requested.emit(idx, "weed")
		"bug":
			if bool(plot["has_bug"]):
				plot["has_bug"] = false
				ok = true
				label = "帮忙杀虫"
				AudioManager.play_sfx("spray")
				vfx_requested.emit(idx, "spray")

	if not ok:
		return {"ok": false}

	gold += 10
	_gain_exp(5)
	_inc_task("help_friend", 1)
	var fprofile: Dictionary = _get_friend_profile(fid)
	add_log("你帮 %s %s，获得 +10 金币和 +5 经验！" % [fprofile["name"], label])
	popup_requested.emit(idx, "%s +10金币 +5EXP" % label, Color(0.55, 0.95, 0.95))
	plot_updated.emit(fid, idx)
	state_changed.emit()
	return {"ok": true}


func _prank_friend_plot(idx: int, plot: Dictionary, kind: String) -> Dictionary:
	var fid: String = viewing_owner_id
	if String(plot["crop_id"]).is_empty() or bool(plot["withered"]) or get_plot_stage(plot) == GameData.STAGE_MATURE:
		AudioManager.play_sfx("error")
		return {"ok": false}
	var fprofile: Dictionary = _get_friend_profile(fid)
	if kind == "weed" and not bool(plot["has_weed"]):
		plot["has_weed"] = true
		AudioManager.play_sfx("weed")
		vfx_requested.emit(idx, "weed")
		add_log("你在 %s 的菜地里悄悄种了一撮杂草~" % fprofile["name"])
		popup_requested.emit(idx, "放草成功!", Color(0.75, 0.95, 0.4))
		plot_updated.emit(fid, idx)
		state_changed.emit()
		return {"ok": true}
	if kind == "bug" and not bool(plot["has_bug"]):
		plot["has_bug"] = true
		AudioManager.play_sfx("spray")
		vfx_requested.emit(idx, "spray")
		add_log("你在 %s 的菜地里放了一只小毛虫~" % fprofile["name"])
		popup_requested.emit(idx, "放虫成功!", Color(0.95, 0.78, 0.3))
		plot_updated.emit(fid, idx)
		state_changed.emit()
		return {"ok": true}
	return {"ok": false}


# ---------------------------------------------------------------------------
# Expansion, Soil Upgrade, Shop, Warehouse & Dog Actions
# ---------------------------------------------------------------------------
func unlock_plot(idx: int) -> Dictionary:
	if not is_viewing_own_farm() or idx < 0 or idx >= player_plots.size():
		return {"ok": false}
	var plot: Dictionary = player_plots[idx]
	if bool(plot["unlocked"]):
		return {"ok": false}

	# Sequential or rule-based unlock: let players unlock the next locked plot or any plot meeting level/gold
	var rule: Dictionary = GameData.PLOT_UNLOCK_RULES.get(idx, {"level": 1, "cost": 200})
	var req_lvl: int = int(rule["level"])
	var cost: int = int(rule["cost"])
	if level < req_lvl:
		AudioManager.play_sfx("error")
		toast_requested.emit("开垦第 %d 块土地需要农场达到 Lv.%d！" % [idx + 1, req_lvl], "warn")
		return {"ok": false}
	if gold < cost:
		AudioManager.play_sfx("error")
		toast_requested.emit("金币不足！开垦第 %d 块土地需要 %d 金币。" % [idx + 1, cost], "warn")
		return {"ok": false}

	gold -= cost
	plot["unlocked"] = true
	_gain_exp(15)
	add_log("花费 %d 金币成功开垦了第 %d 块新农田！" % [cost, idx + 1])
	AudioManager.play_sfx("levelup")
	vfx_requested.emit(idx, "levelup")
	popup_requested.emit(idx, "开垦成功! +15 EXP", Color(0.65, 1.0, 0.45))
	plot_updated.emit(PLAYER_OWNER, idx)
	state_changed.emit()
	return {"ok": true}


func upgrade_plot_soil(idx: int) -> Dictionary:
	if not is_viewing_own_farm() or idx < 0 or idx >= player_plots.size():
		return {"ok": false}
	var plot: Dictionary = player_plots[idx]
	if not bool(plot["unlocked"]):
		return {"ok": false}
	var cur_tier: int = int(plot["soil_tier"])
	if cur_tier >= 3:
		toast_requested.emit("这块地已经是顶级金土地啦！", "info")
		return {"ok": false}
	var next_tier: Dictionary = GameData.get_soil_tier(cur_tier + 1)
	var req_lvl: int = int(next_tier["unlock_level"])
	var cost: int = int(next_tier["upgrade_cost"])
	if level < req_lvl:
		AudioManager.play_sfx("error")
		toast_requested.emit("升级到%s需要达到 Lv.%d！" % [next_tier["name"], req_lvl], "warn")
		return {"ok": false}
	if gold < cost:
		AudioManager.play_sfx("error")
		toast_requested.emit("金币不足！升级到%s需要 %d 金币。" % [next_tier["name"], cost], "warn")
		return {"ok": false}

	gold -= cost
	plot["soil_tier"] = cur_tier + 1
	_gain_exp(25)
	add_log("第 %d 块农田升级为【%s】！" % [idx + 1, next_tier["name"]])
	AudioManager.play_sfx("levelup")
	vfx_requested.emit(idx, "levelup")
	popup_requested.emit(idx, "升级%s!" % next_tier["name"], Color(1.0, 0.88, 0.35))
	plot_updated.emit(PLAYER_OWNER, idx)
	state_changed.emit()
	return {"ok": true}


func buy_seed(crop_id: String, count: int = 1) -> Dictionary:
	var crop: Dictionary = GameData.get_crop(crop_id)
	if crop.is_empty() or count <= 0:
		return {"ok": false}
	if level < int(crop["unlock_level"]):
		AudioManager.play_sfx("error")
		toast_requested.emit("需要 Lv.%d 才能购买 %s 种子！" % [int(crop["unlock_level"]), crop["name"]], "warn")
		return {"ok": false}
	var total_cost: int = int(crop["seed_price"]) * count
	if gold < total_cost:
		AudioManager.play_sfx("error")
		toast_requested.emit("金币不足，需要 %d 金币！" % total_cost, "warn")
		return {"ok": false}

	gold -= total_cost
	seed_bag[crop_id] = int(seed_bag.get(crop_id, 0)) + count
	selected_seed_id = crop_id
	AudioManager.play_sfx("coin")
	toast_requested.emit("购入 %s种子 x%d (-%d 金币)" % [crop["name"], count, total_cost], "success")
	state_changed.emit()
	return {"ok": true}


func buy_item(item_id: String, count: int = 1) -> Dictionary:
	var item: Dictionary = GameData.ITEMS.get(item_id, {})
	if item.is_empty() or count <= 0:
		return {"ok": false}
	if level < int(item["unlock_level"]):
		AudioManager.play_sfx("error")
		toast_requested.emit("需要 Lv.%d 解锁 %s！" % [int(item["unlock_level"]), item["name"]], "warn")
		return {"ok": false}
	var total_cost: int = int(item["price"]) * count
	if gold < total_cost:
		AudioManager.play_sfx("error")
		toast_requested.emit("金币不足，需要 %d 金币！" % total_cost, "warn")
		return {"ok": false}

	gold -= total_cost
	item_bag[item_id] = int(item_bag.get(item_id, 0)) + count
	AudioManager.play_sfx("coin")
	toast_requested.emit("购入 %s x%d (-%d 金币)" % [item["name"], count, total_cost], "success")
	state_changed.emit()
	return {"ok": true}


func sell_crop(crop_id: String, count: int = -1) -> Dictionary:
	var owned: int = int(warehouse.get(crop_id, 0))
	if owned <= 0:
		return {"ok": false}
	if bool(warehouse_locked.get(crop_id, false)):
		toast_requested.emit("该果实已锁定，请先解锁再出售。", "info")
		return {"ok": false}
	var sell_cnt: int = owned if count < 0 else mini(owned, count)
	if sell_cnt <= 0:
		return {"ok": false}
	var crop: Dictionary = GameData.get_crop(crop_id)
	var revenue: int = sell_cnt * int(crop["sell_price"])
	gold += revenue
	warehouse[crop_id] = owned - sell_cnt
	if int(warehouse[crop_id]) <= 0:
		warehouse.erase(crop_id)
	_inc_task("sell", 1)
	AudioManager.play_sfx("coin")
	toast_requested.emit("卖出 %s x%d，收入 +%d 金币！" % [crop["name"], sell_cnt, revenue], "success")
	state_changed.emit()
	return {"ok": true, "revenue": revenue}


func sell_all_warehouse() -> int:
	var total_rev: int = 0
	var sold_kinds: int = 0
	var keys: Array = warehouse.keys()
	for cid in keys:
		if bool(warehouse_locked.get(cid, false)):
			continue
		var cnt: int = int(warehouse[cid])
		if cnt <= 0:
			continue
		var crop: Dictionary = GameData.get_crop(cid)
		total_rev += cnt * int(crop["sell_price"])
		warehouse.erase(cid)
		sold_kinds += 1
	if total_rev > 0:
		gold += total_rev
		_inc_task("sell", 1)
		AudioManager.play_sfx("coin")
		toast_requested.emit("一键卖出 %d 种果实，共计收入 +%d 金币！" % [sold_kinds, total_rev], "success")
		state_changed.emit()
	else:
		toast_requested.emit("仓库里没有可卖出的果实哦。", "info")
	return total_rev


func toggle_warehouse_lock(crop_id: String) -> void:
	warehouse_locked[crop_id] = not bool(warehouse_locked.get(crop_id, false))
	AudioManager.play_sfx("click")
	state_changed.emit()


func buy_or_upgrade_dog() -> Dictionary:
	if dog_level >= 3:
		toast_requested.emit("看门狗已经是最高级啦！", "info")
		return {"ok": false}
	var next_tier: Dictionary = GameData.DOG_TIERS[dog_level + 1]
	var req_lvl: int = int(next_tier["unlock_level"])
	var cost: int = int(next_tier["upgrade_cost"])
	if level < req_lvl:
		AudioManager.play_sfx("error")
		toast_requested.emit("领养/升级【%s】需要 Lv.%d！" % [next_tier["name"], req_lvl], "warn")
		return {"ok": false}
	if gold < cost:
		AudioManager.play_sfx("error")
		toast_requested.emit("金币不足！需要 %d 金币。" % cost, "warn")
		return {"ok": false}

	gold -= cost
	dog_level += 1
	dog_fed_until = maxf(dog_fed_until, Time.get_unix_time_from_system()) + 1800.0
	add_log("成功领养【%s】，你的菜园更加安全了！" % next_tier["name"])
	AudioManager.play_sfx("dog")
	toast_requested.emit("恭喜获得看门狗：%s！" % next_tier["name"], "success")
	state_changed.emit()
	return {"ok": true}


func feed_dog() -> Dictionary:
	if dog_level <= 0:
		AudioManager.play_sfx("error")
		toast_requested.emit("你还没有看门狗，先去商店领养一只吧！", "warn")
		return {"ok": false}
	var cnt: int = int(item_bag.get("dog_food", 0))
	if cnt <= 0:
		AudioManager.play_sfx("error")
		toast_requested.emit("狗粮用完啦，去商店买几份香脆狗粮吧！", "warn")
		return {"ok": false}
	item_bag["dog_food"] = cnt - 1
	if int(item_bag["dog_food"]) <= 0:
		item_bag.erase("dog_food")
	var now: float = Time.get_unix_time_from_system()
	dog_fed_until = maxf(dog_fed_until, now) + float(GameData.ITEMS["dog_food"]["duration_seconds"])
	AudioManager.play_sfx("dog")
	toast_requested.emit("喂饱了狗狗！守护时间延长 30 分钟！", "success")
	state_changed.emit()
	return {"ok": true}


func claim_task(task_id: String) -> Dictionary:
	if bool(task_claimed.get(task_id, false)):
		return {"ok": false}
	var target_task: Dictionary = {}
	for t in GameData.DAILY_TASKS:
		if t["id"] == task_id:
			target_task = t
			break
	if target_task.is_empty():
		return {"ok": false}
	var prog: int = int(task_progress.get(target_task["metric"], 0))
	if prog < int(target_task["target"]):
		return {"ok": false}

	task_claimed[task_id] = true
	var rg: int = int(target_task["reward_gold"])
	var re: int = int(target_task["reward_exp"])
	var ri: String = String(target_task["reward_item"])
	var ric: int = int(target_task["reward_item_count"])
	gold += rg
	_gain_exp(re)
	item_bag[ri] = int(item_bag.get(ri, 0)) + ric
	AudioManager.play_sfx("levelup")
	toast_requested.emit("领取任务奖励：+%d 金币, +%d 经验！" % [rg, re], "success")
	state_changed.emit()
	return {"ok": true}


# ---------------------------------------------------------------------------
# Helpers & Query Methods
# ---------------------------------------------------------------------------
func _gain_exp(amount: int) -> void:
	exp += amount
	while exp >= GameData.exp_needed_for_level(level):
		exp -= GameData.exp_needed_for_level(level)
		level += 1
		var bonus: int = level * 60
		gold += bonus
		gems += 5
		add_log("农场升级到 Lv.%d！获得升级奖励 +%d 金币, +5 点券！" % [level, bonus])
		AudioManager.play_sfx("levelup")
		leveled_up.emit(level, bonus)


func _inc_task(metric: String, delta_cnt: int) -> void:
	task_progress[metric] = int(task_progress.get(metric, 0)) + delta_cnt


func add_log(message: String) -> void:
	var dt := Time.get_time_dict_from_system()
	var stamp := "%02d:%02d:%02d" % [dt["hour"], dt["minute"], dt["second"]]
	logs.push_front({"time": stamp, "msg": message})
	if logs.size() > 50:
		logs.resize(50)


func get_total_seeds() -> int:
	var s: int = 0
	for k in seed_bag:
		s += int(seed_bag[k])
	return s


func get_total_warehouse_items() -> int:
	var s: int = 0
	for k in warehouse:
		s += int(warehouse[k])
	return s


func get_warehouse_total_value() -> int:
	var total: int = 0
	for cid in warehouse:
		var crop: Dictionary = GameData.get_crop(cid)
		if not crop.is_empty():
			total += int(warehouse[cid]) * int(crop["sell_price"])
	return total


func get_friend_status(fid: String) -> Dictionary:
	if not friend_farms.has(fid):
		return {}
	var plots: Array = friend_farms[fid]["plots"]
	var stealable := 0
	var helpable := 0
	for p in plots:
		if not bool(p["unlocked"]) or String(p["crop_id"]).is_empty():
			continue
		if can_steal_from_plot(p, PLAYER_OWNER):
			stealable += 1
		if not bool(p["withered"]) and (bool(p["has_weed"]) or bool(p["has_bug"]) or not bool(p["watered"])):
			helpable += 1
	return {"stealable": stealable, "helpable": helpable}


func get_total_friend_stealable() -> int:
	if _friend_steal_dirty:
		var total := 0
		for fid in friend_farms:
			var plots: Array = friend_farms[fid]["plots"]
			for p in plots:
				if bool(p["unlocked"]) and can_steal_from_plot(p, PLAYER_OWNER):
					total += 1
		_cached_total_steal = total
		_friend_steal_dirty = false
	return _cached_total_steal


func get_claimable_task_count() -> int:
	var cnt := 0
	for t in GameData.DAILY_TASKS:
		if not bool(task_claimed.get(t["id"], false)):
			if int(task_progress.get(t["metric"], 0)) >= int(t["target"]):
				cnt += 1
	return cnt


func _get_friend_profile(fid: String) -> Dictionary:
	for p in GameData.FRIEND_PROFILES:
		if p["id"] == fid:
			return p
	return {}


func set_time_scale(scale_val: float) -> void:
	time_scale = clampf(scale_val, 1.0, 5.0)
	state_changed.emit()


func set_display_mode(mode: String) -> void:
	if mode not in DISPLAY_MODES:
		mode = "800x450"
	display_mode = mode
	apply_display_settings()
	state_changed.emit()


func set_vsync_enabled(enabled: bool) -> void:
	vsync_enabled = enabled
	apply_display_settings()
	state_changed.emit()


func apply_display_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var vs_mode := DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(vs_mode)
	_apply_fps_cap()
	if display_mode == "fullscreen":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var target_size := Vector2i(800, 450)
	if display_mode == "1280x720":
		target_size = Vector2i(1280, 720)
	elif display_mode == "1600x900":
		target_size = Vector2i(1600, 900)
	elif display_mode == "1920x1080":
		target_size = Vector2i(1920, 1080)
	var screen_idx: int = DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen_idx)
	if usable.size.x > 0 and usable.size.y > 0:
		target_size.x = mini(target_size.x, usable.size.x)
		target_size.y = mini(target_size.y, usable.size.y)
	if DisplayServer.window_get_size() != target_size:
		DisplayServer.window_set_size(target_size)
		if usable.size.x > 0 and usable.size.y > 0:
			DisplayServer.window_set_position(usable.position + (usable.size - target_size) / 2)


## Uncapped rendering pins the GPU/CPU at 100%, causing uneven frame pacing,
## thermal throttling and a sluggish desktop. Cap to the monitor refresh rate
## (no visible benefit beyond it) and throttle hard while the window is unfocused.
func _apply_fps_cap() -> void:
	if not _window_focused:
		Engine.max_fps = BACKGROUND_FPS
	elif vsync_enabled:
		Engine.max_fps = 0
	else:
		var refresh: float = DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
		Engine.max_fps = clampi(roundi(refresh), 60, 240) if refresh > 0.0 else 120


func select_guest(id: String) -> void:
	if id == guest_id or not FarmGuestArt.GUESTS.has(id):
		return
	guest_id = id
	save_game()
	state_changed.emit()


func apply_guest_blessing(bonus_seconds: float = 5.0, caster: String = FarmGuestArt.DEFAULT_ID) -> void:
	if not is_viewing_own_farm():
		return
	var affected: int = 0
	for i in range(player_plots.size()):
		var p: Dictionary = player_plots[i]
		if not bool(p["unlocked"]) or String(p["crop_id"]).is_empty() or bool(p["withered"]):
			continue
		if get_plot_stage(p) == GameData.STAGE_MATURE:
			continue
		var need: float = get_effective_grow_seconds(p)
		p["elapsed_grow"] = minf(need, float(p["elapsed_grow"]) + bonus_seconds)
		if float(p["elapsed_grow"]) >= need:
			_finalize_maturity(p)
		affected += 1
		plot_updated.emit(PLAYER_OWNER, i)
	if affected > 0:
		AudioManager.play_sfx("fert")
		toast_requested.emit("%s · %d 块作物加速生长 +%ds" % [FarmGuestArt.caption(caster), affected, int(bonus_seconds)], "success")
	else:
		gold += 10
		AudioManager.play_sfx("coin")
		toast_requested.emit("%s · 获得 +10 金币" % FarmGuestArt.caption(caster), "success")
	state_changed.emit()


# ---------------------------------------------------------------------------
# Save / Load & Offline Progression
# ---------------------------------------------------------------------------
func save_game() -> void:
	_last_saved_unix = Time.get_unix_time_from_system()
	var friends_serialized := {}
	for fid in friend_farms:
		friends_serialized[fid] = {
			"plots": friend_farms[fid]["plots"],
			"dog_fed_until": friend_farms[fid]["dog_fed_until"],
		}

	var payload := {
		"version": SAVE_VERSION,
		"saved_unix": _last_saved_unix,
		"farm_name": farm_name,
		"level": level,
		"exp": exp,
		"gold": gold,
		"gems": gems,
		"seed_bag": seed_bag,
		"item_bag": item_bag,
		"warehouse": warehouse,
		"warehouse_locked": warehouse_locked,
		"almanac_counts": almanac_counts,
		"dog_level": dog_level,
		"dog_fed_until": dog_fed_until,
		"player_plots": player_plots,
		"friend_farms": friends_serialized,
		"logs": logs,
		"task_progress": task_progress,
		"task_claimed": task_claimed,
		"time_scale": time_scale,
		"guest_id": guest_id,
		"display_mode": display_mode,
		"vsync_enabled": vsync_enabled,
		"sfx_enabled": AudioManager.sfx_enabled,
		"bgm_enabled": AudioManager.bgm_enabled,
	}

	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload))
		f.close()
	_save_dirty = false


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var raw := f.get_as_text()
	f.close()

	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed

	farm_name = String(data.get("farm_name", "我的开心农场"))
	level = int(data.get("level", 1))
	exp = int(data.get("exp", 0))
	gold = int(data.get("gold", 300))
	gems = int(data.get("gems", 20))
	seed_bag = _to_int_dict(data.get("seed_bag", {}))
	item_bag = _to_int_dict(data.get("item_bag", {}))
	warehouse = _to_int_dict(data.get("warehouse", {}))
	warehouse_locked = data.get("warehouse_locked", {})
	almanac_counts = _to_int_dict(data.get("almanac_counts", {}))
	dog_level = int(data.get("dog_level", 0))
	dog_fed_until = float(data.get("dog_fed_until", 0.0))
	logs = _to_dict_array(data.get("logs", []))
	task_progress = _to_int_dict(data.get("task_progress", {}))
	task_claimed = data.get("task_claimed", {})
	time_scale = float(data.get("time_scale", 1.0))
	var saved_guest := String(data.get("guest_id", FarmGuestArt.DEFAULT_ID))
	guest_id = saved_guest if FarmGuestArt.GUESTS.has(saved_guest) else FarmGuestArt.DEFAULT_ID
	display_mode = String(data.get("display_mode", "800x450"))
	if display_mode not in DISPLAY_MODES:
		display_mode = "800x450"
	vsync_enabled = bool(data.get("vsync_enabled", false))

	AudioManager.set_sfx_enabled(bool(data.get("sfx_enabled", true)))
	AudioManager.set_bgm_enabled(bool(data.get("bgm_enabled", true)))

	player_plots = _sanitize_plots(data.get("player_plots", []))
	if player_plots.size() != GameData.MAX_PLOTS:
		return false

	_init_friend_farms()
	var loaded_friends: Variant = data.get("friend_farms", {})
	if typeof(loaded_friends) == TYPE_DICTIONARY:
		for fid in loaded_friends:
			if friend_farms.has(fid):
				var fentry: Dictionary = loaded_friends[fid]
				var fplots := _sanitize_plots(fentry.get("plots", []))
				if fplots.size() == GameData.MAX_PLOTS:
					friend_farms[fid]["plots"] = fplots
				friend_farms[fid]["dog_fed_until"] = float(fentry.get("dog_fed_until", 0.0))

	_friend_steal_dirty = true
	# Offline progression!
	var saved_unix: float = float(data.get("saved_unix", Time.get_unix_time_from_system()))
	var elapsed_offline: float = clampf(Time.get_unix_time_from_system() - saved_unix, 0.0, 86400.0)
	if elapsed_offline > 3.0:
		_apply_offline_progress(elapsed_offline)
		_save_dirty = true
	else:
		_save_dirty = false

	return true


func _apply_offline_progress(elapsed: float) -> void:
	# Simulate in clean chunks up to 60 steps so hazards/maturity trigger naturally
	var steps: int = clampi(int(elapsed / 10.0), 1, 60)
	var chunk: float = elapsed / float(steps)
	for _s in range(steps):
		_advance_farm_plots(player_plots, chunk, true)
		for fid in friend_farms:
			_advance_farm_plots(friend_farms[fid]["plots"], chunk, false)
	add_log("离线期间经过了 %s，农田的作物仍在茁壮成长！" % GameData.format_duration(elapsed))


func reset_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	_init_new_game()
	viewing_owner_id = PLAYER_OWNER
	current_tool = GameData.ToolMode.HAND
	save_game()
	farm_switched.emit(PLAYER_OWNER)
	state_changed.emit()
	toast_requested.emit("已重置农场存档，开启全新的田园生活！", "info")


func _sanitize_plots(raw_plots: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if typeof(raw_plots) != TYPE_ARRAY:
		return out
	for item in raw_plots:
		if typeof(item) == TYPE_DICTIONARY:
			var base := _create_empty_plot(out.size(), false)
			var src: Dictionary = item
			for k in src:
				base[k] = src[k]
			base["index"] = int(base["index"])
			base["unlocked"] = bool(base["unlocked"])
			base["soil_tier"] = clampi(int(base["soil_tier"]), 0, 3)
			base["crop_id"] = String(base["crop_id"])
			base["season"] = maxi(1, int(base["season"]))
			base["elapsed_grow"] = float(base["elapsed_grow"])
			base["watered"] = bool(base["watered"])
			base["has_weed"] = bool(base["has_weed"])
			base["has_bug"] = bool(base["has_bug"])
			base["withered"] = bool(base["withered"])
			base["remaining_yield"] = int(base["remaining_yield"])
			base["total_yield"] = int(base["total_yield"])
			if typeof(base["stolen_by"]) != TYPE_ARRAY:
				base["stolen_by"] = []
			base["hazard_timer"] = float(base["hazard_timer"])
			base["dry_timer"] = float(base["dry_timer"])
			out.append(base)
	return out


func _to_int_dict(raw: Variant) -> Dictionary:
	var out := {}
	if typeof(raw) == TYPE_DICTIONARY:
		for k in raw:
			out[String(k)] = int(raw[k])
	return out


func _to_dict_array(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if typeof(raw) == TYPE_ARRAY:
		for item in raw:
			if typeof(item) == TYPE_DICTIONARY:
				out.append(item)
	return out
