extends RefCounted
## Data-driven Town & Expedition World configuration (M3-E Phase E1).
## Defines the 4 initial campaign regions, visual backdrop tint palettes (0 new atlases!),
## Expedition objectives, and shared spatial landmarks for Town HQ & Expedition maps.
const Balance = preload("res://rpg/RpgBalance.gd")

const TOWN_WIDTH := 1600.0
const EXPEDITION_WIDTH := 1280.0
const TOWN_PORTAL_X := 1548.0
const TOWN_PORTAL_STAND_X := 1498.0
const EXPEDITION_RETURN_X := 50.0
const EXPEDITION_SPAWN_X := 104.0
const EXPEDITION_STAGING_X := 585.0
const EXPEDITION_BEACON_X := 620.0
const MONSTER_PORTAL_X := 1228.0
const MONSTER_SPAWN_X := Balance.COMBAT_RIGHT_X
const EXPEDITION_CARGO_CAP := 45
const EXPEDITION_CARGO_TOWN_HALL_BONUS := 10
const EXPEDITION_CARGO_MAX_CAP := 80

const REGION_ORDER := ["goblin_forest", "orc_highlands", "blood_caverns", "demon_wastes"]

const OBJECTIVE_ORDER := ["balanced", "gather_wood", "gather_stone", "hunt", "xp"]
const OBJECTIVES := {
	"balanced": {"label": "BALANCED", "short": "BAL", "desc": "GATHER + STAGE FOR FIGHT"},
	"gather_wood": {"label": "LUMBER", "short": "WOOD", "desc": "PRIORITIZE OAK TREES"},
	"gather_stone": {"label": "STONE", "short": "STN", "desc": "PRIORITIZE STONE DEPOSITS"},
	"hunt": {"label": "HUNT", "short": "HUNT", "desc": "STAGE AT BEACON FOR COMBAT"},
	"xp": {"label": "GAIN XP", "short": "XP", "desc": "STAGE FOR COMBAT XP RUNS"}
}

const REGIONS := {
	"goblin_forest": {
		"id": "goblin_forest",
		"index": 1,
		"label": "GOBLIN FOREST",
		"short": "R1 FOREST",
		"boss_name": "GOBLIN KING",
		"boss_kind": "goblin",
		"biome_mat": "wild_herb",
		"legacy_stage_id": 1,
		"stage_count": 5,
		"resources": ["wood", "stone"],
		"sky_tint": Color(1.0, 1.0, 1.0, 1.0),
		"mountain_tint": Color(1.0, 1.0, 1.0, 1.0),
		"foliage_tint": Color(1.0, 1.0, 1.0, 1.0),
		"ground_tint": Color(1.0, 1.0, 1.0, 1.0),
		"accent": Color("9ee69a")
	},
	"orc_highlands": {
		"id": "orc_highlands",
		"index": 2,
		"label": "ORC HIGHLANDS",
		"short": "R2 HIGHLAND",
		"boss_name": "ORC WARLORD",
		"boss_kind": "orc",
		"biome_mat": "iron_ore",
		"legacy_stage_id": 2,
		"stage_count": 5,
		"resources": ["wood", "stone"],
		"sky_tint": Color(1.08, 0.88, 0.72, 1.0),
		"mountain_tint": Color(0.95, 0.80, 0.68, 1.0),
		"foliage_tint": Color(0.88, 0.78, 0.56, 1.0),
		"ground_tint": Color(1.02, 0.90, 0.76, 1.0),
		"accent": Color("f0b468")
	},
	"blood_caverns": {
		"id": "blood_caverns",
		"index": 3,
		"label": "BLOOD CAVERNS",
		"short": "R3 CAVERNS",
		"boss_name": "BLOOD OVERLORD",
		"boss_kind": "blood_monster",
		"biome_mat": "blood_crystal",
		"legacy_stage_id": 3,
		"stage_count": 5,
		"resources": ["wood", "stone"],
		"sky_tint": Color(0.58, 0.34, 0.42, 1.0),
		"mountain_tint": Color(0.68, 0.38, 0.46, 1.0),
		"foliage_tint": Color(0.62, 0.34, 0.42, 1.0),
		"ground_tint": Color(0.84, 0.62, 0.68, 1.0),
		"accent": Color("ff7a8a")
	},
	"demon_wastes": {
		"id": "demon_wastes",
		"index": 4,
		"label": "DEMON WASTES",
		"short": "R4 WASTES",
		"boss_name": "DEMON OVERLORD",
		"boss_kind": "demon_boss",
		"biome_mat": "obsidian_ore",
		"legacy_stage_id": 4,
		"stage_count": 5,
		"resources": ["wood", "stone"],
		"sky_tint": Color(0.46, 0.24, 0.28, 1.0),
		"mountain_tint": Color(0.56, 0.30, 0.32, 1.0),
		"foliage_tint": Color(0.52, 0.28, 0.26, 1.0),
		"ground_tint": Color(0.72, 0.54, 0.52, 1.0),
		"accent": Color("ff9f5a")
	}
}

const EXPEDITION_NODE_SPECS := {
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

static func region_spec(region_id: String) -> Dictionary:
	return REGIONS.get(region_id, REGIONS["goblin_forest"])

static func region_id_for_legacy_stage(stage_id: int) -> String:
	if stage_id <= 1:
		return "goblin_forest"
	if stage_id == 2:
		return "orc_highlands"
	if stage_id == 3:
		return "blood_caverns"
	return "demon_wastes"

# Stages 1-5, then Outbreak. Later enemies have higher base defenses
# and area attacks. Pay the extra bounty on victory, independent of kill speed.
# Forest retains its original kill scaling. From Highlands onward, use
# one regional multiplier on base kill gold, paying stage growth on clear.
# This keeps income independent of time spent stalling a boss.
const CAMPAIGN_CURVES := {
	"goblin_forest": {
		"hp": [1.28, 1.46, 1.64, 1.82, 2.05, 1.95],
		"atk": [0.62, 0.82, 1.0, 1.15, 1.28, 1.22],
		"cap": [3, 4, 5, 6, 6, 8],
		"gold": [0, 0, 0, 0, 0, 9], "xp": [0, 0, 0, 0, 0, 12]},
	"orc_highlands": {
		"hp": [0.88, 1.04, 1.25, 1.44, 1.64, 1.58],
		"atk": [0.78, 0.87, 0.98, 1.08, 1.16, 1.11],
		"cap": [3, 4, 5, 6, 6, 8],
		"kill_rate": 1.0, "gold": [0, 25, 65, 390, 540, 810], "xp": [0, 0, 40, 320, 400, 480]},
	"blood_caverns": {
		"hp": [0.88, 1.05, 1.19, 1.34, 1.49, 1.44],
		"atk": [0.74, 0.83, 0.91, 1.0, 1.07, 1.02],
		"cap": [3, 4, 5, 5, 5, 6],
		"kill_rate": 0.80, "gold": [10, 45, 180, 365, 705, 1480], "xp": [0, 15, 60, 300, 810, 1010]},
	"demon_wastes": {
		"hp": [0.84, 0.95, 1.08, 1.21, 1.35, 1.30],
		"atk": [0.72, 0.78, 0.86, 0.92, 1.0, 0.95],
		"cap": [3, 4, 4, 5, 5, 6],
		"kill_rate": 0.75, "gold": [25, 80, 220, 595, 1610, 2570], "xp": [0, 25, 80, 230, 750, 1020]}
}

static func stage_spec(region_id: String, stage_index: int, legacy_selected := 0, is_outbreak := false) -> Dictionary:
	var reg := region_spec(region_id)
	var legacy_id := int(reg.legacy_stage_id)
	if region_id == "demon_wastes" and legacy_selected > 4:
		legacy_id = legacy_selected
	var base := Balance.dungeon_stage(legacy_id).duplicate(true)
	var sidx := clampi(stage_index, 1, maxi(1, int(reg.stage_count)))
	var core_kind := "goblin" if legacy_id <= 1 else ("orc" if legacy_id == 2 else ("blood_monster" if legacy_id == 3 else "demon"))
	var sub_kind := "goblin" if legacy_id <= 2 else ("orc" if legacy_id == 3 else "blood_monster")
	var boss_kind := str(reg.get("boss_kind", core_kind))
	var roster: Array = []
	var elite_slots: Array = []
	var curve: Dictionary = CAMPAIGN_CURVES[reg.id]
	var column := 5 if is_outbreak else sidx - 1
	var max_conc := int(curve.cap[column])
	var hp_mult := float(base.get("hp_mult", 1.0))
	var atk_mult := float(base.get("atk_mult", 1.0))
	var gold_mult := float(base.get("gold_mult", 1.0))

	var farm_dur := 60.0
	var combat_dur := 45.0
	var spawn_start := 4.2
	var spawn_end := 2.8
	var elite_times: Array[float] = []
	var spawns_boss := false
	var allow_pairs := false

	if is_outbreak:
		for _i: int in 4:
			roster.append(sub_kind)
		for _j: int in 7:
			roster.append(core_kind)
		roster.append(boss_kind)
		elite_slots = [2, 6, 9]
		farm_dur = 30.0
		combat_dur = 120.0
		spawn_start = 2.2
		spawn_end = 1.3
		elite_times = [30.0, 60.0, 90.0]
		allow_pairs = true
		spawns_boss = true
		gold_mult *= float(curve.get("kill_rate", 1.65))
		base["spawn_interval"] = 1.45
		base["clear_gold"] = int(roundf(float(int(base.clear_gold)) * 1.85))
		base["clear_xp"] = int(roundf(float(int(base.clear_xp)) * 1.80))
		base["label"] = "OUTBREAK"
	else:
		var count := 5 if sidx == 1 else (7 if sidx == 2 else (8 if sidx == 3 else 9))
		for mi: int in count:
			if sidx == 5 and mi == count - 1:
				roster.append(boss_kind)
			elif sidx >= 2 and mi < 2:
				roster.append(sub_kind)
			else:
				roster.append(core_kind)
		var combat_durations := [45.0, 60.0, 75.0, 90.0, 90.0]
		var spawn_starts := [4.2, 3.5, 3.1, 2.8, 2.8]
		var spawn_ends := [3.0, 2.2, 1.9, 1.7, 1.7]
		combat_dur = float(combat_durations[clampi(sidx - 1, 0, 4)])
		spawn_start = float(spawn_starts[clampi(sidx - 1, 0, 4)])
		spawn_end = float(spawn_ends[clampi(sidx - 1, 0, 4)])
		allow_pairs = (sidx >= 2)
		if sidx == 3:
			elite_slots = [4]
			elite_times = [45.0]
		elif sidx == 4:
			elite_slots = [3, 7]
			elite_times = [35.0, 65.0]
		elif sidx >= 5:
			elite_slots = [4]
			elite_times = [40.0]
			spawns_boss = true
		if sidx >= 2:
			base["spawn_interval"] = 1.8
		gold_mult *= float(curve.get("kill_rate", 1.0 + float(sidx - 1) * 0.18))
		base["clear_gold"] = int(roundf(float(int(base.clear_gold)) * (1.0 + float(sidx - 1) * 0.25)))
		base["clear_xp"] = int(roundf(float(int(base.clear_xp)) * (1.0 + float(sidx - 1) * 0.22)))
		if sidx >= 5:
			base["label"] = str(reg.boss_name)
		else:
			base["label"] = "%s %d" % [str(base.label), sidx]

	hp_mult *= float(curve.hp[column])
	atk_mult *= float(curve.atk[column])
	base.clear_gold += int(curve.gold[column])
	base.clear_xp += int(curve.xp[column])
	base["roster"] = roster
	base["elite_slots"] = elite_slots
	base["max_concurrent"] = max_conc
	base["timed_mode"] = true
	base["core_kind"] = core_kind
	base["sub_kind"] = sub_kind
	base["boss_kind"] = boss_kind
	base["farm_duration"] = farm_dur
	base["combat_duration"] = combat_dur
	base["spawn_start"] = spawn_start
	base["spawn_end"] = spawn_end
	base["elite_times"] = elite_times
	base["allow_pairs"] = allow_pairs
	base["spawns_boss_at_end"] = spawns_boss
	base["hp_mult"] = hp_mult
	base["atk_mult"] = atk_mult
	base["gold_mult"] = gold_mult
	base["region_id"] = str(reg.id)
	base["region_index"] = int(reg.index)
	base["stage_index"] = sidx
	base["stage_code"] = ("R%d-OB" % int(reg.index)) if is_outbreak else ("R%d-%d" % [int(reg.index), sidx])
	base["tag"] = str(base["stage_code"])
	base["is_boss_stage"] = (sidx >= 5 or is_outbreak)
	base["is_outbreak"] = is_outbreak
	base["boss_name"] = str(reg.boss_name)
	return base

static func next_region_id(region_id: String) -> String:
	var idx := REGION_ORDER.find(region_id)
	if idx < 0 or idx + 1 >= REGION_ORDER.size():
		return ""
	return str(REGION_ORDER[idx + 1])

static func objective_spec(obj_id: String) -> Dictionary:
	return OBJECTIVES.get(obj_id, OBJECTIVES["balanced"])
