extends RefCounted
## Centralized M3-D (Phase D1) RPG balance authority.
## Covers 6 non-overlapping Camp plots inside 1280px, dungeon-cycle nodes, individual class baselines/growth,
## curated traits, rarity targets, rebalanced per-hero forging, Barracks catch-up XP, Medical Camp beds,
## distinct Physical Armor (def) vs Magic Resistance (mres), and dungeon stages.

const COMBAT_LEFT_X := 640.0
const COMBAT_RIGHT_X := 1220.0
const MELEE_SKILL_CD := 0.85
const RANGED_SKILL_CD := 1.25
const ENEMY_BASIC_CD := 1.28
const ENEMY_FINISHER_CD := 1.45
const BLOOD_BOLT_CD := 1.45
const HELLFIRE_CD := 1.55

const WORLD_WIDTH := 1280.0
const TOWN_WIDTH := 1600.0
const NODE_MAX_HITS := 3
const NODE_RESPAWN_SECONDS := 11.0 # Legacy constant; M3-C/D use dungeon-clear replenishment

const REGEN_BASE := 3.2
const REGEN_PER_COTTAGE := 0.8
const MEDICAL_REGEN_MULT := 2.0
const MEDICAL_BED_REGEN_MULT := 4.0
const MEDICAL_BED_CAPACITY := 2
const INCAP_REVIVE_HP_RATIO := 0.50

const LEVEL_XP_BASE := 55
const LEVEL_XP_STEP := 45
# Preserve the founder opening. Later levels account for banked Outbreak XP
# and the extra kills that a geared party earns during timed waves.
const EXTENDED_XP_STEP := 100
const LEVEL_HEAL_FRACTION := 0.30
const BARRACKS_CATCHUP_XP_BONUS := 0.15

const MAX_ACTIVE_PARTY := 4
const BASE_ROSTER_CAPACITY := 3
const MAX_ROSTER_HARD_CAP := 30
const COTTAGE_ROSTER_CAPS := [3, 5, 7, 9, 12]
const COTTAGE_INSTANCE_SLOTS := [0, 2, 4, 6, 9]

const COTTAGE_STAGE_NAMES := ["STAKES", "FOOTING", "TIMBER", "PLASTER", "COTTAGE"]
const COTTAGE_COSTS := [
	{"wood": 5, "stone": 3, "gold": 0},
	{"wood": 8, "stone": 3, "gold": 0},
	{"wood": 10, "stone": 4, "gold": 0},
	{"wood": 12, "stone": 6, "gold": 0}
]
const COTTAGE_CLEARS := [1, 1, 1, 2]

const TAVERN_COSTS := [
	{"wood": 10, "stone": 5, "gold": 75},
	{"wood": 14, "stone": 7, "gold": 140},
	{"wood": 18, "stone": 9, "gold": 240},
	{"wood": 24, "stone": 12, "gold": 380}
]
const TAVERN_CLEARS := [2, 2, 3, 3]
const RECRUIT_COSTS := {
	"normal": 100,
	"rare": 250,
	"epic": 600,
	"legendary": 1500,
	"unique": 0
}
const BARRACKS_TRAIN_GOLD := 40
const BARRACKS_TRAIN_CLEARS := 1
const BARRACKS_TRAIN_CAPACITY := 1
const BARRACKS_SLOTS_PER_BUILDING := 1

const BUILDING_META := {
	"cottage": {"kind": "upgradeable", "max_stage": 4, "max_instances": 3, "label": "COTTAGE", "bonus": "+15HP +CAP"},
	"smithy": {"kind": "unique", "max_stage": 1, "max_instances": 1, "label": "SMITHY", "bonus": "FORGE +EQUIP"},
	"town_hall": {"kind": "unique", "max_stage": 1, "max_instances": 1, "label": "TOWN HALL", "bonus": "+25%G CAP20"},
	"barracks": {"kind": "repeatable", "max_stage": 1, "max_instances": 2, "label": "BARRACKS", "bonus": "TRAIN +15%XP"},
	"medical_camp": {"kind": "unique", "max_stage": 1, "max_instances": 1, "label": "MED CAMP", "bonus": "+30HP 2 BEDS"},
	"tavern": {"kind": "upgradeable", "max_stage": 4, "max_instances": 1, "label": "TAVERN", "bonus": "RECRUITS 1-4"}
}

const BUILDING_COSTS := {
	"smithy": {"wood": 8, "stone": 4, "gold": 0},
	"town_hall": {"wood": 12, "stone": 6, "gold": 60},
	"barracks": {"wood": 12, "stone": 6, "gold": 100},
	"medical_camp": {"wood": 10, "stone": 5, "gold": 90}
}

const BUILDING_CLEARS := {
	"smithy": 1,
	"town_hall": 2,
	"barracks": 2,
	"medical_camp": 2
}

const MAX_ACTIVE_PROJECTS := 4

# Spacious permanent Town HQ plots inside 1280px (148px guild spacing; open east meadow + Expedition Portal at x=1150)
# Resource nodes live exclusively inside Expedition maps (ExpeditionCatalog.EXPEDITION_NODE_SPECS).
const NODE_SPECS := {
	"oak_1": {"kind": "oak", "res_type": "wood", "x": 165.0, "max_yield": 4, "replenish_clears": 1, "respawn_sec": 13.0},
	"stone_deposit_1": {"kind": "stone_deposit", "res_type": "stone", "x": 235.0, "max_yield": 3, "replenish_clears": 2, "respawn_sec": 14.0},
	"oak_2": {"kind": "oak", "res_type": "wood", "x": 305.0, "max_yield": 4, "replenish_clears": 1, "respawn_sec": 13.0},
	"mine_shaft_1": {"kind": "mine_entrance", "res_type": "stone", "rich_biome": true, "x": 380.0, "max_yield": 4, "replenish_clears": 2, "respawn_sec": 16.0},
	"stone_deposit_2": {"kind": "stone_deposit", "res_type": "stone", "x": 455.0, "max_yield": 3, "replenish_clears": 2, "respawn_sec": 14.0},
	"oak_3": {"kind": "oak", "res_type": "wood", "x": 525.0, "max_yield": 4, "replenish_clears": 1, "respawn_sec": 13.0},
	"stone_deposit_3": {"kind": "stone_deposit", "res_type": "stone", "x": 690.0, "max_yield": 3, "replenish_clears": 2, "respawn_sec": 14.0},
	"oak_4": {"kind": "oak", "res_type": "wood", "x": 760.0, "max_yield": 4, "replenish_clears": 1, "respawn_sec": 13.0},
	"stone_deposit_4": {"kind": "stone_deposit", "res_type": "stone", "x": 830.0, "max_yield": 3, "replenish_clears": 2, "respawn_sec": 14.0},
	"mine_shaft_2": {"kind": "mine_entrance", "res_type": "stone", "rich_biome": true, "x": 905.0, "max_yield": 4, "replenish_clears": 2, "respawn_sec": 16.0}
}

# Spacious permanent Town HQ plots inside 1600px (148px spacing; plot_0..plot_5 preserved identically; Expedition Portal at x=1548)
const PLOT_SPECS := {
	"plot_0": {"label": "P0", "x": 64.0, "stand_x": 100.0, "cottage_only": true, "span": [-47.0, 94.0]},
	"plot_1": {"label": "P1", "x": 204.0, "stand_x": 228.0, "cottage_only": false, "span": [-58.0, 116.0]},
	"plot_2": {"label": "P2", "x": 352.0, "stand_x": 376.0, "cottage_only": false, "span": [-58.0, 116.0]},
	"plot_3": {"label": "P3", "x": 500.0, "stand_x": 524.0, "cottage_only": false, "span": [-58.0, 116.0]},
	"plot_4": {"label": "P4", "x": 648.0, "stand_x": 672.0, "cottage_only": false, "span": [-58.0, 116.0]},
	"plot_5": {"label": "P5", "x": 796.0, "stand_x": 820.0, "cottage_only": false, "span": [-58.0, 116.0]},
	"plot_6": {"label": "P6", "x": 944.0, "stand_x": 968.0, "cottage_only": false, "span": [-58.0, 116.0]},
	"plot_7": {"label": "P7", "x": 1092.0, "stand_x": 1116.0, "cottage_only": false, "span": [-58.0, 116.0]},
	"plot_8": {"label": "P8", "x": 1240.0, "stand_x": 1264.0, "cottage_only": false, "span": [-58.0, 116.0]}
}

# Individual Class Baselines & Per-Level Growth (M3-F Phase F1: K=100 Hyperbolic Defense Calibration)
const Abilities = preload("res://rpg/CombatAbilities.gd")
const TOWN_MP_REGEN_BASE := 10.0

static func basic_attack_cd(class_id: String) -> float:
	return float(CLASS_SPECS.get(class_id, CLASS_SPECS["paladin"]).base_cd)

# Skill costs stay fixed as equipment and levels increase storage.
static func skill_cost(class_id: String) -> int:
	return int(Abilities.active(class_id).get("cost", 0))

const CLASS_SPECS := {
	"civilian": {
		"label": "CIVILIAN", "short": "CIV", "combat_role": "melee", "accent": Color("c4ccd4"),
		"base_hp": 50.0, "base_patk": 4.0, "base_mpow": 0.0, "base_armor": 2.0, "base_mres": 2.0,
		"grow_hp": 5.0, "grow_patk": 0.5, "grow_mpow": 0.0, "grow_armor": 0.40, "grow_mres": 0.40,
		"base_mp": 20.0, "grow_mp": 2.0,
		"base_crit": 0.0, "base_cdmg": 1.50, "base_aspd": 1.0, "base_cd": 1.50, "walk_speed": 54.0,
		"sig_stats": [],
		"default_weapon": "civilian_tool", "default_offhand": ""
	},
	"paladin": {
		"label": "PALADIN", "short": "PAL", "combat_role": "melee", "accent": Color("ffe082"),
		"base_hp": 100.0, "base_patk": 12.0, "base_mpow": 0.0, "base_armor": 12.0, "base_mres": 8.0,
		"grow_hp": 13.5, "grow_patk": 2.2, "grow_mpow": 0.0, "grow_armor": 2.40, "grow_mres": 1.40,
		"base_mp": 80.0, "grow_mp": 6.0,
		"base_crit": 0.08, "base_cdmg": 1.50, "base_aspd": 1.0, "base_cd": 0.72, "walk_speed": 56.0,
		"sig_stats": ["hp", "armor"],
		"default_weapon": "starter_mace", "default_offhand": "paladin_sunshield"
	},
	"ranger": {
		"label": "RANGER", "short": "RNG", "combat_role": "ranged_bow", "accent": Color("9ee69a"),
		"base_hp": 72.0, "base_patk": 8.0, "base_mpow": 0.0, "base_armor": 5.0, "base_mres": 8.0,
		"grow_hp": 8.5, "grow_patk": 1.6, "grow_mpow": 0.0, "grow_armor": 1.10, "grow_mres": 1.20,
		"base_mp": 90.0, "grow_mp": 6.5,
		"base_crit": 0.14, "base_cdmg": 1.55, "base_aspd": 1.0, "base_cd": 1.55, "walk_speed": 58.0,
		"sig_stats": ["patk"],
		"default_weapon": "starter_bow", "default_offhand": ""
	},
	"mage": {
		"label": "MAGE", "short": "MAG", "combat_role": "ranged_magic", "accent": Color("8ce8ff"),
		"base_hp": 62.0, "base_patk": 3.0, "base_mpow": 10.0, "base_armor": 4.0, "base_mres": 14.0,
		"grow_hp": 7.5, "grow_patk": 0.3, "grow_mpow": 1.9, "grow_armor": 0.90, "grow_mres": 2.20,
		"base_mp": 120.0, "grow_mp": 10.0,
		"base_crit": 0.08, "base_cdmg": 1.55, "base_aspd": 1.0, "base_cd": 2.05, "walk_speed": 55.0,
		"sig_stats": ["mpow", "mres"],
		"default_weapon": "starter_staff", "default_offhand": ""
	},
	"dragoon": {
		"label":"DRAGOON", "short":"DRG", "combat_role":"melee", "accent":Color("86dcff"),
		"base_hp":86.0, "base_patk":11.0, "base_mpow":0.0, "base_armor":8.0, "base_mres":7.0,
		"grow_hp":10.8, "grow_patk":2.0, "grow_mpow":0.0, "grow_armor":1.65, "grow_mres":1.25,
		"base_mp":85.0, "grow_mp":6.0, "base_crit":0.11, "base_cdmg":1.55, "base_aspd":1.05,
		"base_cd":0.70, "walk_speed":59.0, "sig_stats":["patk","armor"],
		"default_weapon":"iron_pike", "default_offhand":""
	},
	"assassin": {
		"label": "ASSASSIN", "short": "ASN", "combat_role": "melee_assassin", "accent": Color("ff6b81"),
		"base_hp": 68.0, "base_patk": 11.0, "base_mpow": 0.0, "base_armor": 5.0, "base_mres": 6.0,
		"grow_hp": 8.0, "grow_patk": 2.1, "grow_mpow": 0.0, "grow_armor": 1.00, "grow_mres": 1.10,
		"base_mp": 70.0, "grow_mp": 5.0,
		"base_crit": 0.22, "base_cdmg": 1.75, "base_aspd": 1.25, "base_cd": 0.54, "walk_speed": 66.0,
		"sig_stats": ["patk"],
		"default_weapon": "starter_dirks", "default_offhand": "parry_dirk"
	}
}

## F1 TEMPORARY ARMOR BRIDGE — RETIRED IN PHASE F2!
## Replaced 1:1 by equippable, protected T0 Starter Armor items in EquipmentCatalog.gd
## (Squire Iron Hauberk +28/+16, Scout Leather Jerkin +12/+10, Apprentice Cloth Robe +10/+16).
## Kept as reference constants only; disabled so unequipped heroes never receive invisible defenses.
const F1_TEMP_ARMOR_BRIDGE_ENABLED := false
const F1_TEMP_ARMOR_BRIDGE := {
	"paladin": {"armor": 28, "mres": 16},
	"ranger": {"armor": 12, "mres": 10},
	"mage": {"armor": 10, "mres": 16}
}

# Approved v2 Rarity Targets (signature stat growth bonus only; permanent natural rarity)
const POTENTIAL_START_MIN := -0.03
const POTENTIAL_START_MAX := 0.03
const POTENTIAL_GROWTH_MIN := -0.02
const POTENTIAL_GROWTH_MAX := 0.02
const POTENTIAL_START_KEYS := ["start_hp", "start_patk", "start_mpow", "start_armor", "start_mres"]
const POTENTIAL_GROWTH_KEYS := ["growth_hp", "growth_patk", "growth_mpow", "growth_armor", "growth_mres"]

const RARITY_ORDER := ["normal", "rare", "epic", "legendary"]
const TAVERN_RARITY_WEIGHTS := {
	"normal": 65,
	"rare": 25,
	"epic": 8,
	"legendary": 2
} # Unique is strictly excluded (0%) from RNG rolls

const RARITY_SPECS := {
	"normal": {"label": "NORMAL", "short": "NRM", "sig_growth": 0.00, "color": Color("c8d0d8"), "min_traits": 1, "max_traits": 1},
	"rare": {"label": "RARE", "short": "RAR", "sig_growth": 0.03, "color": Color("7cc6ff"), "min_traits": 1, "max_traits": 2},
	"epic": {"label": "EPIC", "short": "EPC", "sig_growth": 0.05, "color": Color("c896ff"), "min_traits": 2, "max_traits": 2},
	"legendary": {"label": "LEGENDARY", "short": "LEG", "sig_growth": 0.08, "color": Color("ffd866"), "min_traits": 2, "max_traits": 3},
	"unique": {"label": "UNIQUE", "short": "UNQ", "sig_growth": 0.10, "color": Color("ff9468"), "min_traits": 2, "max_traits": 3}
}

# Curated Trait Catalog (contradiction-free conflict groups; anti-dead-roll forbidden pairs)
const TRAIT_ORDER := ["strong", "agile", "hardy", "resilient", "arcane_gifted", "precise", "quick_learner", "industrious"]
const TRAIT_FORBIDDEN_PAIRS := [
	["strong", "arcane_gifted"]
]
const TRAIT_CATALOG := {
	"strong": {"label": "STRONG", "short": "STRONG", "summary": "+8% PATK -5% SPD", "conflict": "attack_tempo", "fit": ["paladin", "ranger", "assassin", "dragoon"], "mods": {"patk_pct": 0.08, "aspd_pct": -0.05}},
	"agile": {"label": "AGILE", "short": "AGILE", "summary": "+10% SPD -8% HP", "conflict": "attack_tempo", "fit": ["ranger", "assassin"], "mods": {"aspd_pct": 0.10, "hp_pct": -0.08}},
	"hardy": {"label": "HARDY", "short": "HARDY", "summary": "+10% HP -8% MOVE", "conflict": "mobility", "fit": ["paladin", "dragoon"], "mods": {"hp_pct": 0.10, "move_pct": -0.08}},
	"resilient": {"label": "RESILIENT", "short": "RESIL", "summary": "+8% DEF -5% OFF", "conflict": "armor_trade", "fit": ["paladin", "dragoon"], "mods": {"armor_pct": 0.08, "mres_pct": 0.08, "patk_pct": -0.05, "mpow_pct": -0.05}},
	"arcane_gifted": {"label": "ARCANE GIFTED", "short": "ARCANE", "summary": "+10% MAG -10% ARM", "conflict": "armor_trade", "fit": ["mage"], "mods": {"mpow_pct": 0.10, "armor_pct": -0.10}},
	"precise": {"label": "PRECISE", "short": "PRECISE", "summary": "+6% CRIT -6% HP", "conflict": "crit_focus", "fit": ["ranger", "mage", "paladin", "assassin"], "mods": {"crit_add": 0.06, "hp_pct": -0.06}},
	"quick_learner": {"label": "QUICK LEARNER", "short": "Q.LEARN", "summary": "+15% COMBAT XP", "conflict": "utility_xp", "fit": [], "mods": {"xp_pct": 0.15}},
	"industrious": {"label": "INDUSTRIOUS", "short": "INDUST", "summary": "FAST GATHER/BUILD", "conflict": "utility_labor", "fit": [], "mods": {"gather_hits_delta": -1, "build_swings_delta": -1, "safe_move_pct": 0.15}}
}

# Pixel-safe (A-Z only, 4-7 chars) Medieval-Fantasy Recruit Name Pool
const RECRUIT_NAME_POOL := [
	"BRAM", "CORIN", "ELARA", "FEN", "GARR", "HALEN", "IRIS", "JOREN",
	"KARA", "LIRA", "MAREN", "NILS", "ORIN", "PIPA", "QUINN", "ROWAN",
	"SABLE", "TARN", "UNA", "VAREN", "WREN", "YARA", "ZANE", "CEDRIC",
	"DARA", "EDRIC", "FREYA", "GIDEON", "HELENA", "IVAR", "KAEL", "MIRA"
]

# Fixed Founding Hero Definitions (Alden, Lyra, Soren)
const FOUNDER_SPECS := [
	{"id": "founder_paladin", "name": "ALDEN", "class_id": "paladin", "traits": ["hardy"], "party_slot": 0},
	{"id": "founder_ranger", "name": "LYRA", "class_id": "ranger", "traits": ["precise"], "party_slot": 1},
	{"id": "founder_mage", "name": "SOREN", "class_id": "mage", "traits": ["arcane_gifted"], "party_slot": 2}
]

# Prototype Item Shop (placeholder_price = true; temporary 150G economy values)
const ITEM_ORDER := ["sunforged_mace", "whisperwood_bow", "azure_focus_staff"]
const ITEM_CATALOG := {
	"sunforged_mace": {
		"id": "sunforged_mace",
		"name": "SUNFORGED MACE",
		"short": "SUN MACE",
		"hero": "paladin",
		"class_id": "paladin",
		"slot": "weapon",
		"price": 150,
		"placeholder_price": true,
		"phys_atk": 8,
		"armor": 18,
		"attack_speed_pct": 0.0,
		"magic_power": 0,
		"armor_pen_pct": 0.0,
		"magic_pen_pct": 0.0,
		"summary": "+8 ATK +18 ARM",
		"icon": "sword",
		"tint": Color("ffe27a")
	},
	"whisperwood_bow": {
		"id": "whisperwood_bow",
		"name": "WHISPERWOOD BOW",
		"short": "WHISP BOW",
		"hero": "ranger",
		"class_id": "ranger",
		"slot": "weapon",
		"price": 150,
		"placeholder_price": true,
		"phys_atk": 6,
		"armor": 0,
		"attack_speed_pct": 0.15,
		"magic_power": 0,
		"armor_pen_pct": 0.08,
		"magic_pen_pct": 0.0,
		"summary": "+6 ATK +15%SPD 8%APEN",
		"icon": "sword",
		"tint": Color("9ef098")
	},
	"azure_focus_staff": {
		"id": "azure_focus_staff",
		"name": "AZURE FOCUS STAFF",
		"short": "AZURE STF",
		"hero": "mage",
		"class_id": "mage",
		"slot": "weapon",
		"price": 150,
		"placeholder_price": true,
		"phys_atk": 0,
		"armor": 0,
		"attack_speed_pct": 0.0,
		"magic_power": 10,
		"armor_pen_pct": 0.0,
		"magic_pen_pct": 0.10,
		"summary": "+10 MAG 10%MPEN",
		"icon": "star",
		"tint": Color("7be8ff")
	}
}

const GEAR_CAP_BASE := 5
const GEAR_CAP_TOWN_HALL := 20
const TOWN_HALL_GOLD_MULT := 1.25
const MEDICAL_MAX_HP_BONUS := 30
const MAX_STAGE_ID := 99

const RAID_START_MP_RATIO := 0.35
const OUTBREAK_GAUGE_PER_CLEAR := 35
const OUTBREAK_GAUGE_MAX := 100

const POTION_COSTS := {
	"hp_potion": 25,
	"mp_potion": 25,
}
const POTION_START_STOCK := {
	"hp_potion": 3,
	"mp_potion": 3,
}
const POTION_MAX_STACK := 9
const HP_POTION_PCT := 0.35
const HP_POTION_FLAT := 45
const HP_POTION_CD := 12.0
const HP_POTION_TRIGGER := 0.40
const MP_POTION_PCT := 0.45
const MP_POTION_FLAT := 25
const MP_POTION_CD := 15.0
const MP_POTION_TRIGGER := 0.30

# Distinct Physical Armor (def) vs Magic Resistance (mres) calibrated for K=100 hyperbolic defense
const ENEMY_TABLE := {
	"goblin": {
		"label": "GOBLIN", "actor": "goblin", "kill_key": "goblin",
		"tint": Color(1.0, 1.0, 1.0, 1.0), "scale": 1.0,
		"max_hp": 140, "max_mp": 60, "atk": 16, "def": 16, "mres": 10, "crit_chance": 0.06, "crit_dmg": 1.30,
		"xp": 12, "gold": 5, "speed": 44.0, "reach": 28.0,
		"special": "",
		"weapons": ["goblin_dagger", "goblin_club"]
	},
	"orc": {
		"label": "ORC", "actor": "orc", "kill_key": "orc",
		"tint": Color(1.0, 1.0, 1.0, 1.0), "scale": 1.0,
		"max_hp": 420, "max_mp": 80, "atk": 31, "def": 42, "mres": 24, "crit_chance": 0.08, "crit_dmg": 1.35,
		"xp": 20, "gold": 9, "speed": 38.0, "reach": 30.0,
		"special": "",
		"weapons": ["orc_axe", "orc_cleaver"]
	},
	"blood_monster": {
		"label": "BLOOD", "actor": "blood_monster", "kill_key": "blood_monster",
		"tint": Color(1.0, 1.0, 1.0, 1.0), "scale": 1.0,
		"max_hp": 740, "max_mp": 90, "atk": 43, "def": 52, "mres": 56, "crit_chance": 0.10, "crit_dmg": 1.35,
		"xp": 36, "gold": 16, "speed": 40.0, "reach": 29.0,
		"special": "blood_bolt",
		"weapons": ["blood_scythe"]
	},
	"demon": {
		"label": "DEMON", "actor": "demon", "kill_key": "demon",
		"tint": Color(1.0, 1.0, 1.0, 1.0), "scale": 1.0,
		"max_hp": 1200, "max_mp": 100, "atk": 56, "def": 66, "mres": 72, "crit_chance": 0.12, "crit_dmg": 1.35,
		"xp": 65, "gold": 28, "speed": 36.0, "reach": 32.0,
		"special": "hellfire_wave",
		"weapons": ["demon_greatsword"]
	},
	"demon_boss": {
		"label": "OVERLORD", "actor": "demon", "kill_key": "demon",
		"tint": Color(1.22, 0.78, 0.78, 1.0), "scale": 1.18,
		"max_hp": 3000, "max_mp": 120, "atk": 68, "def": 55, "mres": 70, "crit_chance": 0.15, "crit_dmg": 1.35,
		"xp": 140, "gold": 65, "speed": 34.0, "reach": 36.0,
		"special": "hellfire_wave",
		"weapons": ["demon_boss_blade"]
	}
}

static func cottage_instance_slots(stage: int) -> int:
	var idx := clampi(stage, 0, COTTAGE_INSTANCE_SLOTS.size() - 1)
	return int(COTTAGE_INSTANCE_SLOTS[idx])

static func max_instances_for(bkey: String) -> int:
	return maxi(1, int(BUILDING_META.get(bkey, {}).get("max_instances", 1)))

static func cottage_roster_cap(cottage_stage: int) -> int:
	var idx := clampi(cottage_stage, 0, COTTAGE_ROSTER_CAPS.size() - 1)
	return int(COTTAGE_ROSTER_CAPS[idx])

static func tavern_visitor_cap(tavern_stage: int) -> int:
	return clampi(tavern_stage, 0, 4)

static func tavern_clears_per_visitor(tavern_stage: int) -> int:
	return 2 if tavern_stage >= 3 else 3

static func recruit_cost(rarity: String) -> int:
	return int(RECRUIT_COSTS.get(rarity, 100))

static func building_clears_required(key: String, current_stage := 0) -> int:
	if key == "cottage":
		var idx := clampi(current_stage, 0, COTTAGE_CLEARS.size() - 1)
		return int(COTTAGE_CLEARS[idx])
	if key == "tavern":
		var idx := clampi(current_stage, 0, TAVERN_CLEARS.size() - 1)
		return int(TAVERN_CLEARS[idx])
	return int(BUILDING_CLEARS.get(key, 1))

static func xp_for_level(level: int) -> int:
	return LEVEL_XP_BASE + maxi(0, level - 1) * LEVEL_XP_STEP + maxi(0, level - 6) * EXTENDED_XP_STEP

static func forge_cost(forge_tier: int) -> Dictionary:
	# Rebalanced per-hero forge cost (20 + 15*tier Gold; Wood/Stone at tier >= 5)
	var n := maxi(0, forge_tier)
	var gold := 20 + n * 15
	if n < GEAR_CAP_BASE:
		return {"gold": gold, "wood": 0, "stone": 0}
	var over := n - GEAR_CAP_BASE + 1
	return {
		"gold": gold,
		"wood": 1 + int(over / 3),
		"stone": 1 + int(over / 4)
	}

static func stage_tag(stage_id: int) -> String:
	var s := clampi(stage_id, 1, MAX_STAGE_ID)
	return "D%d" % s if s <= 4 else "D4+%d" % (s - 4)

static func dungeon_stage(stage_id: int) -> Dictionary:
	var s := clampi(stage_id, 1, MAX_STAGE_ID)
	if s == 1:
		return {
			"stage_id": 1, "tag": "D1", "label": "GOBLINS", "role": "farm",
			"spawn_interval": 2.0,
			"roster": ["goblin", "goblin", "goblin", "goblin", "goblin"],
			"clear_gold": 18, "clear_xp": 20, "hp_mult": 1.0, "atk_mult": 1.0, "gold_mult": 1.0
		}
	if s == 2:
		return {
			"stage_id": 2, "tag": "D2", "label": "ORCS", "role": "progression",
			"spawn_interval": 2.2,
			"roster": ["goblin", "goblin", "orc", "orc", "orc", "orc", "orc", "orc", "orc"],
			"clear_gold": 38, "clear_xp": 40, "hp_mult": 1.0, "atk_mult": 1.0, "gold_mult": 1.0
		}
	if s == 3:
		return {
			"stage_id": 3, "tag": "D3", "label": "BLOOD", "role": "progression",
			"spawn_interval": 2.2,
			"roster": ["orc", "orc", "blood_monster", "blood_monster", "blood_monster", "blood_monster", "blood_monster", "blood_monster", "blood_monster"],
			"clear_gold": 65, "clear_xp": 65, "hp_mult": 1.0, "atk_mult": 1.0, "gold_mult": 1.0
		}
	var extra := maxi(0, s - 4)
	var tag := stage_tag(s)
	return {
		"stage_id": s, "tag": tag, "label": "BOSS" if extra == 0 else "BOSS +%d" % extra, "role": "boss",
		"spawn_interval": 2.4,
		"roster": ["blood_monster", "blood_monster", "demon", "demon", "demon", "demon", "demon", "demon", "demon_boss"],
		"clear_gold": int(round(110.0 * (1.0 + float(extra) * 0.20))),
		"clear_xp": 120 + extra * 30,
		"hp_mult": 1.0 + float(extra) * 0.15,
		"atk_mult": 1.0 + float(extra) * 0.10,
		"gold_mult": 1.0 + float(extra) * 0.20
	}

static func scaled_enemy_spec(kind: String, hp_mult: float, atk_mult: float, gold_mult := 1.0) -> Dictionary:
	var base: Dictionary = ENEMY_TABLE.get(kind, ENEMY_TABLE["goblin"]).duplicate(true)
	base["max_hp"] = maxi(1, int(round(float(base.max_hp) * hp_mult)))
	base["atk"] = maxi(1, int(round(float(base.atk) * atk_mult)))
	base["gold"] = maxi(1, int(round(float(base.gold) * gold_mult)))
	return base

static func default_weapon_for_class(class_id: String) -> String:
	var spec: Dictionary = CLASS_SPECS.get(class_id, CLASS_SPECS["paladin"])
	return str(spec.get("default_weapon", "starter_mace"))

static func default_offhand_for_class(class_id: String) -> String:
	var spec: Dictionary = CLASS_SPECS.get(class_id, CLASS_SPECS["paladin"])
	return str(spec.get("default_offhand", ""))

static func enemy_weapon_for_spawn(kind: String, spawn_serial: int) -> String:
	var spec: Dictionary = ENEMY_TABLE.get(kind, ENEMY_TABLE["goblin"])
	var pool: Array = spec.get("weapons", [])
	if pool.is_empty():
		return ""
	return str(pool[posmod(spawn_serial, pool.size())])
