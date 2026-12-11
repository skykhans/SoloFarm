extends Node

## Static game catalog definitions: crops, soil tiers, plot unlock rules,
## fertilizers, guard dogs, simulated NPC friends, and daily tasks.

enum ToolMode {
	HAND,
	SEED,
	WATER,
	WEED,
	BUG,
	FERTILIZE,
	SHOVEL,
	PRANK_WEED,
	PRANK_BUG,
}

const MAX_PLOTS: int = 18
const INITIAL_UNLOCKED_PLOTS: int = 6

const STAGE_SEED: int = 0
const STAGE_SPROUT: int = 1
const STAGE_GROWING: int = 2
const STAGE_FLOWERING: int = 3
const STAGE_MATURE: int = 4
const STAGE_WITHERED: int = 5

const STAGE_NAMES: Array[String] = [
	"种子期",
	"发芽期",
	"幼苗期",
	"开花期",
	"成熟期",
	"已枯萎",
]

const CROP_ORDER: Array[String] = [
	"radish",
	"carrot",
	"cabbage",
	"corn",
	"potato",
	"strawberry",
	"tomato",
	"eggplant",
	"sunflower",
	"watermelon",
	"blueberry",
	"rose",
	"pineapple",
	"golden_apple",
]

const CROPS: Dictionary = {
	"radish": {
		"id": "radish",
		"name": "白萝卜",
		"category": "蔬菜",
		"unlock_level": 1,
		"seasons": 1,
		"grow_seconds": 25.0,
		"seed_price": 20,
		"sell_price": 4,
		"base_yield": 14,
		"exp_reward": 12,
		"description": "清脆多汁的新手首选作物，成熟快、回本稳。",
	},
	"carrot": {
		"id": "carrot",
		"name": "胡萝卜",
		"category": "蔬菜",
		"unlock_level": 1,
		"seasons": 1,
		"grow_seconds": 40.0,
		"seed_price": 32,
		"sell_price": 5,
		"base_yield": 15,
		"exp_reward": 18,
		"description": "橘红饱满的小萝卜，营养丰富，兔兔的最爱。",
	},
	"cabbage": {
		"id": "cabbage",
		"name": "大白菜",
		"category": "蔬菜",
		"unlock_level": 2,
		"seasons": 1,
		"grow_seconds": 55.0,
		"seed_price": 45,
		"sell_price": 6,
		"base_yield": 16,
		"exp_reward": 24,
		"description": "菜叶层层包裹、水灵脆甜的家常好菜。",
	},
	"corn": {
		"id": "corn",
		"name": "甜玉米",
		"category": "蔬菜",
		"unlock_level": 3,
		"seasons": 2,
		"grow_seconds": 65.0,
		"seed_price": 70,
		"sell_price": 7,
		"base_yield": 15,
		"exp_reward": 28,
		"description": "经典两季作物，金黄玉米粒颗颗饱满香甜。",
	},
	"potato": {
		"id": "potato",
		"name": "黄金土豆",
		"category": "蔬菜",
		"unlock_level": 4,
		"seasons": 1,
		"grow_seconds": 75.0,
		"seed_price": 65,
		"sell_price": 8,
		"base_yield": 18,
		"exp_reward": 34,
		"description": "单季产量极高的地下宝藏，炖煮炸薯条两相宜。",
	},
	"strawberry": {
		"id": "strawberry",
		"name": "红草莓",
		"category": "水果",
		"unlock_level": 5,
		"seasons": 2,
		"grow_seconds": 90.0,
		"seed_price": 110,
		"sell_price": 11,
		"base_yield": 16,
		"exp_reward": 40,
		"description": "QQ农场人气王！酸甜红润，好友最爱半夜来偷。",
	},
	"tomato": {
		"id": "tomato",
		"name": "西红柿",
		"category": "蔬菜",
		"unlock_level": 6,
		"seasons": 2,
		"grow_seconds": 100.0,
		"seed_price": 135,
		"sell_price": 12,
		"base_yield": 18,
		"exp_reward": 46,
		"description": "挂满枝头的红灯笼，两季稳赚高经验。",
	},
	"eggplant": {
		"id": "eggplant",
		"name": "紫茄子",
		"category": "蔬菜",
		"unlock_level": 7,
		"seasons": 2,
		"grow_seconds": 115.0,
		"seed_price": 160,
		"sell_price": 14,
		"base_yield": 18,
		"exp_reward": 52,
		"description": "紫得发亮的长茄子，两季持续产出。",
	},
	"sunflower": {
		"id": "sunflower",
		"name": "向日葵",
		"category": "花卉",
		"unlock_level": 8,
		"seasons": 2,
		"grow_seconds": 125.0,
		"seed_price": 190,
		"sell_price": 18,
		"base_yield": 16,
		"exp_reward": 60,
		"description": "面朝阳光盛开的金黄花盘，照亮整片农田。",
	},
	"watermelon": {
		"id": "watermelon",
		"name": "大西瓜",
		"category": "水果",
		"unlock_level": 9,
		"seasons": 2,
		"grow_seconds": 150.0,
		"seed_price": 240,
		"sell_price": 27,
		"base_yield": 14,
		"exp_reward": 72,
		"description": "夏日解暑神器，圆滚滚大西瓜单价极高！",
	},
	"blueberry": {
		"id": "blueberry",
		"name": "蓝莓果",
		"category": "水果",
		"unlock_level": 10,
		"seasons": 3,
		"grow_seconds": 135.0,
		"seed_price": 300,
		"sell_price": 22,
		"base_yield": 18,
		"exp_reward": 68,
		"description": "超值三季浆果，省去反复播种的麻烦。",
	},
	"rose": {
		"id": "rose",
		"name": "红玫瑰",
		"category": "花卉",
		"unlock_level": 11,
		"seasons": 2,
		"grow_seconds": 165.0,
		"seed_price": 340,
		"sell_price": 36,
		"base_yield": 15,
		"exp_reward": 86,
		"description": "浪漫娇艳的红玫瑰，花店高价抢购品种。",
	},
	"pineapple": {
		"id": "pineapple",
		"name": "金菠萝",
		"category": "水果",
		"unlock_level": 13,
		"seasons": 2,
		"grow_seconds": 190.0,
		"seed_price": 420,
		"sell_price": 44,
		"base_yield": 16,
		"exp_reward": 105,
		"description": "热带黄金菠萝，香气四溢、利润丰厚。",
	},
	"golden_apple": {
		"id": "golden_apple",
		"name": "黄金果",
		"category": "珍稀",
		"unlock_level": 15,
		"seasons": 3,
		"grow_seconds": 210.0,
		"seed_price": 600,
		"sell_price": 62,
		"base_yield": 15,
		"exp_reward": 135,
		"description": "传说中的三季仙果，成熟时金光闪闪！",
	},
}

const SOIL_TIERS: Dictionary = {
	0: {
		"tier": 0,
		"name": "普通黄土",
		"yield_bonus": 0.0,
		"speed_bonus": 0.0,
		"exp_bonus": 0.0,
		"unlock_level": 1,
		"upgrade_cost": 0,
		"color": Color(0.75, 0.52, 0.31),
	},
	1: {
		"tier": 1,
		"name": "红土地",
		"yield_bonus": 0.20,
		"speed_bonus": 0.12,
		"exp_bonus": 0.15,
		"unlock_level": 4,
		"upgrade_cost": 450,
		"color": Color(0.84, 0.42, 0.28),
	},
	2: {
		"tier": 2,
		"name": "黑土地",
		"yield_bonus": 0.40,
		"speed_bonus": 0.25,
		"exp_bonus": 0.30,
		"unlock_level": 8,
		"upgrade_cost": 1200,
		"color": Color(0.35, 0.31, 0.29),
	},
	3: {
		"tier": 3,
		"name": "金土地",
		"yield_bonus": 0.65,
		"speed_bonus": 0.38,
		"exp_bonus": 0.50,
		"unlock_level": 12,
		"upgrade_cost": 2800,
		"color": Color(0.95, 0.75, 0.28),
	},
}

# Plot index 6..17 expansion requirements
const PLOT_UNLOCK_RULES: Dictionary = {
	6: {"level": 2, "cost": 120},
	7: {"level": 2, "cost": 180},
	8: {"level": 3, "cost": 260},
	9: {"level": 4, "cost": 380},
	10: {"level": 5, "cost": 520},
	11: {"level": 6, "cost": 700},
	12: {"level": 7, "cost": 920},
	13: {"level": 8, "cost": 1200},
	14: {"level": 9, "cost": 1550},
	15: {"level": 10, "cost": 1950},
	16: {"level": 12, "cost": 2600},
	17: {"level": 14, "cost": 3500},
}

const ITEMS: Dictionary = {
	"fert_normal": {
		"id": "fert_normal",
		"name": "普通化肥",
		"type": "fertilizer",
		"price": 30,
		"reduce_seconds": 30.0,
		"unlock_level": 1,
		"description": "立即减少作物 30 秒生长时间。",
	},
	"fert_fast": {
		"id": "fert_fast",
		"name": "高速化肥",
		"type": "fertilizer",
		"price": 75,
		"reduce_seconds": 90.0,
		"unlock_level": 3,
		"description": "立即减少作物 90 秒生长时间。",
	},
	"fert_super": {
		"id": "fert_super",
		"name": "极速化肥",
		"type": "fertilizer",
		"price": 150,
		"reduce_seconds": 210.0,
		"unlock_level": 6,
		"description": "高级有机催化肥，立减 210 秒生长时间！",
	},
	"dog_food": {
		"id": "dog_food",
		"name": "香脆狗粮",
		"type": "dog_food",
		"price": 40,
		"duration_seconds": 1800.0,
		"unlock_level": 1,
		"description": "喂给看门狗后，可在 30 分钟内强力看护农田防止偷菜。",
	},
}

const ITEM_ORDER: Array[String] = ["fert_normal", "fert_fast", "fert_super", "dog_food"]

const DOG_TIERS: Dictionary = {
	0: {"level": 0, "name": "暂无狗狗", "catch_rate": 0.0, "upgrade_cost": 0, "unlock_level": 1},
	1: {"level": 1, "name": "小黄狗 · 大黄", "catch_rate": 0.65, "upgrade_cost": 260, "unlock_level": 1},
	2: {"level": 2, "name": "牧羊犬 · 闪电", "catch_rate": 0.82, "upgrade_cost": 880, "unlock_level": 5},
	3: {"level": 3, "name": "金毛巡警 · 旺财", "catch_rate": 0.95, "upgrade_cost": 2000, "unlock_level": 9},
}

const FRIEND_PROFILES: Array[Dictionary] = [
	{
		"id": "friend_xiaomei",
		"name": "邻家小美",
		"motto": "今天也在认真种草莓~",
		"level": 4,
		"unlocked_plots": 9,
		"favorite_crops": ["strawberry", "radish", "carrot", "cabbage"],
		"has_dog": false,
		"avatar_color": Color(0.98, 0.56, 0.68),
	},
	{
		"id": "friend_laowang",
		"name": "隔壁老王",
		"motto": "顺手牵羊也是种田的一环！",
		"level": 6,
		"unlocked_plots": 11,
		"favorite_crops": ["corn", "tomato", "watermelon", "potato"],
		"has_dog": true,
		"avatar_color": Color(0.95, 0.68, 0.30),
	},
	{
		"id": "friend_aqiang",
		"name": "种田达人阿强",
		"motto": "除草杀虫一把好手。",
		"level": 8,
		"unlocked_plots": 13,
		"favorite_crops": ["eggplant", "sunflower", "strawberry", "tomato"],
		"has_dog": true,
		"avatar_color": Color(0.38, 0.76, 0.52),
	},
	{
		"id": "friend_lili",
		"name": "花仙子莉莉",
		"motto": "玫瑰和向日葵开满小院！",
		"level": 10,
		"unlocked_plots": 15,
		"favorite_crops": ["rose", "sunflower", "blueberry", "strawberry"],
		"has_dog": false,
		"avatar_color": Color(0.75, 0.52, 0.94),
	},
	{
		"id": "friend_xiaoming",
		"name": "富豪小明",
		"motto": "全金土地指日可待。",
		"level": 13,
		"unlocked_plots": 18,
		"favorite_crops": ["golden_apple", "pineapple", "watermelon", "rose"],
		"has_dog": true,
		"avatar_color": Color(0.32, 0.68, 0.96),
	},
	{
		"id": "friend_azhai",
		"name": "摸鱼阿宅",
		"motto": "偶尔上线收个菜，欢迎来帮我除草。",
		"level": 3,
		"unlocked_plots": 8,
		"favorite_crops": ["radish", "carrot", "cabbage", "corn"],
		"has_dog": false,
		"avatar_color": Color(0.55, 0.72, 0.85),
	},
]

const DAILY_TASKS: Array[Dictionary] = [
	{
		"id": "task_plant_5",
		"title": "勤劳播种",
		"desc": "在自己农田播种任意作物 5 次",
		"metric": "plant",
		"target": 5,
		"reward_gold": 120,
		"reward_exp": 35,
		"reward_item": "fert_normal",
		"reward_item_count": 1,
	},
	{
		"id": "task_harvest_5",
		"title": "丰收的喜悦",
		"desc": "收获成熟作物 5 块土地",
		"metric": "harvest",
		"target": 5,
		"reward_gold": 180,
		"reward_exp": 50,
		"reward_item": "fert_normal",
		"reward_item_count": 2,
	},
	{
		"id": "task_care_5",
		"title": "田间护理",
		"desc": "浇水、除草或杀虫累计 5 次",
		"metric": "care",
		"target": 5,
		"reward_gold": 140,
		"reward_exp": 45,
		"reward_item": "dog_food",
		"reward_item_count": 1,
	},
	{
		"id": "task_help_3",
		"title": "热心好邻居",
		"desc": "帮助好友浇水、除草或杀虫 3 次",
		"metric": "help_friend",
		"target": 3,
		"reward_gold": 160,
		"reward_exp": 60,
		"reward_item": "fert_fast",
		"reward_item_count": 1,
	},
	{
		"id": "task_steal_3",
		"title": "半夜摸菜",
		"desc": "去好友农场成功偷菜 3 次",
		"metric": "steal",
		"target": 3,
		"reward_gold": 150,
		"reward_exp": 40,
		"reward_item": "fert_fast",
		"reward_item_count": 1,
	},
	{
		"id": "task_sell_1",
		"title": "农贸大卖",
		"desc": "在仓库出售一次果实",
		"metric": "sell",
		"target": 1,
		"reward_gold": 100,
		"reward_exp": 30,
		"reward_item": "fert_normal",
		"reward_item_count": 1,
	},
]


static func exp_needed_for_level(lvl: int) -> int:
	return 40 * lvl + 20 * lvl * lvl


static func get_crop(crop_id: String) -> Dictionary:
	return CROPS.get(crop_id, {})


static func get_soil_tier(tier: int) -> Dictionary:
	return SOIL_TIERS.get(tier, SOIL_TIERS[0])


static func get_soil_texture_path(unlocked: bool, tier: int, watered: bool) -> String:
	if not unlocked:
		return "res://assets/sprites/soil/soil_locked.svg"
	var key := "normal"
	match tier:
		1:
			key = "red"
		2:
			key = "black"
		3:
			key = "gold"
	var suffix := "_wet" if watered else ""
	return "res://assets/sprites/soil/soil_%s%s.svg" % [key, suffix]


static func get_crop_texture_path(crop_id: String, stage: int) -> String:
	match stage:
		STAGE_SEED:
			return "res://assets/sprites/crops/stage_seed.svg"
		STAGE_SPROUT:
			return "res://assets/sprites/crops/stage_sprout_painted.webp"
		STAGE_GROWING:
			return "res://assets/sprites/crops/stage_growing_painted.webp"
		STAGE_FLOWERING:
			return "res://assets/sprites/crops/crop_%s_flowering.svg" % crop_id
		STAGE_MATURE:
			return "res://assets/sprites/crops/crop_%s_mature_painted.webp" % crop_id
		_:
			return "res://assets/sprites/crops/stage_withered.svg"


static func format_duration(seconds: float) -> String:
	var total: int = maxi(0, int(ceil(seconds)))
	var h: int = total / 3600
	var m: int = (total % 3600) / 60
	var s: int = total % 60
	if h > 0:
		return "%d:%02d:%02d" % [h, m, s]
	return "%02d:%02d" % [m, s]
