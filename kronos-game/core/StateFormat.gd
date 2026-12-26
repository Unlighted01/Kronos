extends RefCounted
## Validated RPG save schema v7 with seamless v1->v2->v3->v4->v5->v6->v7 migration; strict finite bounds.
## Phase E1 adds Town vs Expedition world separation, Expedition Cargo (cap 20), banked clears, and campaign regions.
const Balance = preload("res://rpg/RpgBalance.gd")
const Stats = preload("res://rpg/CharacterStats.gd")
const ExpCatalog = preload("res://rpg/ExpeditionCatalog.gd")
const Equip = preload("res://rpg/EquipmentCatalog.gd")

const VERSION := 10
const MAX_CATCHUP_SECONDS := 28800.0
const MAX_WORLD_X := 1600.0
const VIEW_MODES := ["ground", "scene", "clear"]
const PHASES := ["safe", "dungeon"]
const WORLD_IDS := ["town", "expedition"]
const WORLD_SUBSTATES := ["town_safe", "expedition_explore", "expedition_combat"]
const CARGO_KEYS := ["wood", "stone"]
const CAMERA_MODES := ["follow", "free"]
const CLASS_IDS := ["civilian", "paladin", "ranger", "mage", "assassin", "dragoon"]
const RARITY_IDS := ["normal", "rare", "epic", "legendary", "unique"]
const ASSIGNMENTS := ["active_party", "reserve", "training", "recovery", "town_duty"]
const ENEMY_KEYS := ["goblin", "orc", "blood_monster", "demon"]
const RESOURCE_KEYS := ["wood", "stone", "gold"]
const NODE_KEYS := ["oak_1", "oak_2", "oak_3", "oak_4", "stone_deposit_1", "stone_deposit_2", "stone_deposit_3", "stone_deposit_4", "mine_shaft_1", "mine_shaft_2"]
const PLOT_KEYS := ["plot_0", "plot_1", "plot_2", "plot_3", "plot_4", "plot_5", "plot_6", "plot_7", "plot_8"]
const BUILDING_KEYS := ["cottage", "smithy", "town_hall", "barracks", "medical_camp", "tavern"]
const PROJECT_STATUSES := ["approved", "under_construction"]
const VALID_SCALES := [1.0, 2.0, 3.0]
const MAX_COTTAGE_STAGE := 4
const MAX_SMITHY_STAGE := 1
const MAX_TOWN_HALL_STAGE := 1
const MAX_BARRACKS_STAGE := 1
const MAX_MEDICAL_CAMP_STAGE := 1
const MAX_TAVERN_STAGE := 4
const MAX_GEAR_LEVEL := 20
const MAX_STAGE_ID := 99

static func fresh(now: int) -> Dictionary:
	return {
		"last_seen_unix": now,
		"elapsed_world_seconds": 0.0,
		"preferences": {
			"ui_scale": 1.0,
			"pinned": true,
			"last_visible_mode": 0,
			"view_mode": "ground",
			"reduced_motion": false,
			"camera_mode": "follow",
			"camera_target": "founder_paladin"
		},
		"rpg": fresh_rpg()
	}

static func fresh_nodes() -> Dictionary:
	return {
		"oak_1": {"remaining": 4, "max_yield": 4, "clears_since_depleted": 0, "replenish_clears": 1},
		"oak_2": {"remaining": 4, "max_yield": 4, "clears_since_depleted": 0, "replenish_clears": 1},
		"oak_3": {"remaining": 4, "max_yield": 4, "clears_since_depleted": 0, "replenish_clears": 1},
		"oak_4": {"remaining": 4, "max_yield": 4, "clears_since_depleted": 0, "replenish_clears": 1},
		"stone_deposit_1": {"remaining": 3, "max_yield": 3, "clears_since_depleted": 0, "replenish_clears": 2},
		"stone_deposit_2": {"remaining": 3, "max_yield": 3, "clears_since_depleted": 0, "replenish_clears": 2},
		"stone_deposit_3": {"remaining": 3, "max_yield": 3, "clears_since_depleted": 0, "replenish_clears": 2},
		"stone_deposit_4": {"remaining": 3, "max_yield": 3, "clears_since_depleted": 0, "replenish_clears": 2},
		"mine_shaft_1": {"remaining": 4, "max_yield": 4, "clears_since_depleted": 0, "replenish_clears": 2},
		"mine_shaft_2": {"remaining": 4, "max_yield": 4, "clears_since_depleted": 0, "replenish_clears": 2}
	}

static func backfill_nodes_inplace(state: Dictionary) -> void:
	if not state is Dictionary or not state.get("rpg") is Dictionary:
		return
	var rpg: Dictionary = state.rpg
	if not rpg.has("nodes") or not rpg.nodes is Dictionary:
		rpg["nodes"] = fresh_nodes()
		return
	var defaults := fresh_nodes()
	var nodes: Dictionary = rpg.nodes
	for k: String in NODE_KEYS:
		if not nodes.has(k) or not nodes[k] is Dictionary:
			nodes[k] = defaults[k].duplicate(true)

static func fresh_plots() -> Dictionary:
	return {
		"plot_0": "cottage",
		"plot_1": "",
		"plot_2": "",
		"plot_3": "",
		"plot_4": "",
		"plot_5": "",
		"plot_6": "",
		"plot_7": "",
		"plot_8": ""
	}

static func fresh_barracks_service() -> Dictionary:
	return {
		"trainee_id": "",
		"target_class": "",
		"clears_done": 0,
		"clears_required": 0,
		"raid_eligible": false,
		"banked_clears": 0
	}

static func make_building(instance_id: String, bkey: String, plot_id: String, stage := 0) -> Dictionary:
	var svc: Dictionary = fresh_barracks_service() if bkey == "barracks" else {}
	return {
		"id": instance_id,
		"type": bkey,
		"plot_id": plot_id,
		"stage": maxi(0, stage),
		"service": svc
	}

static func fresh_buildings() -> Dictionary:
	return {
		"bldg_cottage_0": make_building("bldg_cottage_0", "cottage", "plot_0", 0)
	}

static func neutral_potential() -> Dictionary:
	return {
		"start_hp": 0.0, "start_patk": 0.0, "start_mpow": 0.0, "start_armor": 0.0, "start_mres": 0.0,
		"growth_hp": 0.0, "growth_patk": 0.0, "growth_mpow": 0.0, "growth_armor": 0.0, "growth_mres": 0.0
	}

static func make_character(
	char_id: String,
	char_name: String,
	cls_id: String,
	rarity := "normal",
	traits: Array = [],
	origin := "founder",
	assignment := "active_party",
	party_slot := 0,
	level := 1,
	xp := 0,
	forge_tier := 0,
	weapon_id := "",
	rpg_context: Dictionary = {}
) -> Dictionary:
	var c := {
		"id": char_id,
		"name": char_name,
		"origin": origin,
		"class_id": cls_id,
		"evolution_id": "",
		"rarity": rarity,
		"level": clampi(level, 1, 999),
		"xp": maxi(0, xp),
		"hp": 100,
		"max_hp": 100,
		"potential": neutral_potential(),
		"traits": traits.duplicate(),
		"assignment": assignment,
		"party_slot": party_slot,
		"equipment": {"weapon": weapon_id, "armor": "", "accessory": "", "head": "", "gloves": "", "boots": "", "cape": ""},
		"forge_tier": clampi(forge_tier, 0, MAX_GEAR_LEVEL),
		"skills": [],
		"visual_tint": "#ffffff",
		"status": {
			"incapacitated": false,
			"training_building_id": "",
			"training_target_class": "",
			"training_clears_done": 0,
			"training_clears_required": 0,
			"training_raid_eligible": false,
			"training_banked_clears": 0,
			"in_med_bed": false
		}
	}
	var computed: Dictionary = Stats.compute(c, rpg_context)
	c.max_hp = int(computed.max_hp)
	c.hp = c.max_hp
	return c

static func fresh_characters(rpg_context: Dictionary = {}) -> Dictionary:
	var chars: Dictionary = {}
	for f: Dictionary in Balance.FOUNDER_SPECS:
		var cid := str(f.id)
		chars[cid] = make_character(
			cid,
			str(f.name),
			str(f.class_id),
			"normal",
			f.traits,
			"founder",
			"active_party",
			int(f.party_slot),
			1,
			0,
			0,
			"",
			rpg_context
		)
	return chars

static func fresh_cargo() -> Dictionary:
	return {"wood": 0, "stone": 0}

static func fresh_world() -> Dictionary:
	return {
		"active_world": "town",
		"substate": "town_safe",
		"region_id": "goblin_forest",
		"stage_index": 1,
		"objective": "balanced",
		"pending_return_clears": 0
	}

static func fresh_campaign(legacy_unlocked := 1) -> Dictionary:
	# Conservative unlock mapping: preserves earned region access, NEVER fabricates boss_defeated!
	var regions: Dictionary = {}
	for rid: String in ExpCatalog.REGION_ORDER:
		var rspec: Dictionary = ExpCatalog.region_spec(rid)
		var ridx := int(rspec.index)
		regions[rid] = {
			"unlocked": (ridx == 1) or (legacy_unlocked >= ridx),
			"highest_stage_unlocked": 1,
			"highest_stage_cleared": 0,
			"boss_defeated": false,
			"stage_clears": {"1": 0}
		}
	return {"regions": regions}

static func fresh_inventory() -> Dictionary:
	return {
		"next_uid": 1,
		"capacity": Equip.STASH_CAPACITY,
		"items": {}
	}

static func fresh_workshop() -> Dictionary:
	return {"sequence": 0, "crafts": 0, "milestone": 0, "receipt": {}}

static func fresh_wares() -> Dictionary:
	return {
		"seed": randi() % 2147483646 + 1,
		"refresh_index": 0,
		"clears_since_refresh": 0,
		"stock": []
	}

static func _valid_wares(wares: Variant) -> bool:
	if wares == null:
		return true  # optional (F2 saves)
	if not wares is Dictionary:
		return false
	if not _is_int(wares.get("seed"), 1, 2147483647):
		return false
	if not _is_int(wares.get("refresh_index"), 0, 10000000):
		return false
	if not _is_int(wares.get("clears_since_refresh"), 0, 50):
		return false
	var stock: Variant = wares.get("stock")
	if not stock is Array or stock.size() > Equip.WARES_SLOTS:
		return false
	for s_v: Variant in stock:
		if not s_v is Dictionary:
			return false
		var tid := str(s_v.get("template_id", ""))
		if not Equip.has_template(tid) or bool(Equip.template(tid).get("starter", false)) or not bool(Equip.template(tid).get("shop", false)):
			return false
		if not Equip.WARES_WEIGHTS.has(str(s_v.get("rarity", ""))):
			return false
		if not _is_int(s_v.get("gen_seed"), 0, 4294967295) or not _is_int(s_v.get("price"), 1, 100000):
			return false
		if not s_v.get("sold") is bool:
			return false
	return true

static func sync_owned_items_mirror(rpg: Dictionary) -> void:
	var seen: Dictionary = {}
	var out: Array = []
	var inv: Variant = rpg.get("inventory", {})
	if inv is Dictionary and inv.get("items") is Dictionary:
		for uid_v: Variant in inv.items:
			var rec: Variant = inv.items[uid_v]
			if rec is Dictionary:
				var tid := str(rec.get("template_id", ""))
				if not tid.is_empty() and not Equip.is_starter_template(tid) and not seen.has(tid):
					seen[tid] = true
					out.append(tid)
	rpg.owned_items = out

static func _grant_starter_armor_into(rpg: Dictionary, char_id: String, cls_id: String) -> String:
	var tpl_id := Equip.starter_armor_template_for(cls_id)
	if tpl_id.is_empty():
		return ""
	var inv: Dictionary = rpg.inventory
	var seq := maxi(1, int(inv.get("next_uid", 1)))
	var uid := "itm_%d" % seq
	while inv.items.has(uid):
		seq += 1
		uid = "itm_%d" % seq
	inv.next_uid = seq + 1
	inv.items[uid] = Equip.make_instance(uid, tpl_id, char_id, "starter", char_id)
	rpg.characters[char_id].equipment.armor = uid
	return uid

static func fresh_rpg() -> Dictionary:
	var base := {
		"version": VERSION,
		"phase": "safe",
		"world": fresh_world(),
		"expedition_cargo": fresh_cargo(),
		"campaign": fresh_campaign(1),
		"dungeon_clears": 0,
		"last_clear_reward_id": 0,
		"highest_dungeon_unlocked": 1,
		"selected_dungeon": 1,
		"highest_dungeon_cleared": 0,
		"stage_clears": {"1": 0, "2": 0, "3": 0, "4": 0},
		"current_progression_objective": "ready_dungeon",
		"lead_x": 160.0,
		"active_party": ["founder_paladin", "founder_ranger", "founder_mage"],
		"characters": {},
		"next_char_seq": 1,
		"resources": {"wood": 0, "stone": 0, "gold": 0},
		"nodes": fresh_nodes(),
		"plots": fresh_plots(),
		"buildings": fresh_buildings(),
		"next_building_seq": 1,
		"projects": {},
		"inventory": fresh_inventory(),
		"workshop": fresh_workshop(),
		"wares": fresh_wares(),
		"owned_items": [],
		"cottage_stage": 0,
		"smithy_stage": 0,
		"town_hall_stage": 0,
		"barracks_stage": 0,
		"medical_camp_stage": 0,
		"tavern_stage": 0,
		"tavern_clear_counter": 0,
		"tavern_visitors": [],
		"kills": {"goblin": 0, "orc": 0, "blood_monster": 0, "demon": 0},
		"wave": 1
	}
	base.characters = fresh_characters(base)
	for f: Dictionary in Balance.FOUNDER_SPECS:
		var cid := str(f.id)
		_grant_starter_armor_into(base, cid, str(f.class_id))
	sync_owned_items_mirror(base)
	return base

static func migrate_v1(state: Dictionary) -> Dictionary:
	if not state is Dictionary or not state.get("preferences") is Dictionary or not state.get("rpg") is Dictionary:
		return {}
	var next := state.duplicate(true)
	if not next.preferences.has("reduced_motion"):
		next.preferences.reduced_motion = false
	next.rpg.version = 2
	if not next.rpg.has("smithy_stage"):
		next.rpg.smithy_stage = 0
	if not next.rpg.has("gear_level"):
		next.rpg.gear_level = 0
	return migrate_v2(next)

static func migrate_v2(state: Dictionary) -> Dictionary:
	if not state is Dictionary or not state.get("preferences") is Dictionary or not state.get("rpg") is Dictionary:
		return {}
	var next := state.duplicate(true)
	if not next.preferences.has("reduced_motion"):
		next.preferences.reduced_motion = false
	next.rpg.version = 3
	next.rpg.phase = "safe"
	if not next.rpg.has("dungeon_clears"):
		next.rpg.dungeon_clears = 0
	if not next.rpg.has("last_clear_reward_id"):
		next.rpg.last_clear_reward_id = int(next.rpg.dungeon_clears)
	if not next.rpg.has("town_hall_stage"):
		next.rpg.town_hall_stage = 0
	if not next.rpg.has("barracks_stage"):
		next.rpg.barracks_stage = 0
	if not next.rpg.has("medical_camp_stage"):
		next.rpg.medical_camp_stage = 0
	if next.rpg.get("kills") is Dictionary and not next.rpg.kills.has("goblin"):
		next.rpg.kills.goblin = 0
	return migrate_v3(next)

static func migrate_v3(state: Dictionary) -> Dictionary:
	if not state is Dictionary or not state.get("preferences") is Dictionary or not state.get("rpg") is Dictionary:
		return {}
	var next := state.duplicate(true)
	next.rpg.version = 4
	next.rpg.phase = "safe"
	var clears := maxi(0, int(next.rpg.get("dungeon_clears", 0)))
	var unlocked := 1
	var cleared := 0
	if clears >= 1:
		cleared = 1
		if int(next.rpg.get("gear_level", 0)) >= 1 or int(next.rpg.get("hero", {}).get("level", 1)) >= 3:
			unlocked = 2
	if clears >= 3 and unlocked >= 2:
		cleared = 2
		if int(next.rpg.get("town_hall_stage", 0)) >= 1 or int(next.rpg.get("gear_level", 0)) >= 3 or int(next.rpg.get("hero", {}).get("level", 1)) >= 6:
			unlocked = 3
	if clears >= 6 and unlocked >= 3:
		cleared = 3
		if int(next.rpg.get("barracks_stage", 0)) >= 1 or int(next.rpg.get("medical_camp_stage", 0)) >= 1 or int(next.rpg.get("gear_level", 0)) >= 5:
			unlocked = 4
	if not next.rpg.has("highest_dungeon_unlocked"):
		next.rpg.highest_dungeon_unlocked = unlocked
	if not next.rpg.has("highest_dungeon_cleared"):
		next.rpg.highest_dungeon_cleared = cleared
	if not next.rpg.has("selected_dungeon"):
		next.rpg.selected_dungeon = clampi(unlocked, 1, int(next.rpg.highest_dungeon_unlocked))
	if not next.rpg.has("stage_clears"):
		next.rpg.stage_clears = {"1": clears, "2": 0, "3": 0, "4": 0}
	if not next.rpg.has("current_progression_objective"):
		next.rpg.current_progression_objective = "ready_dungeon"
	return migrate_v4(next)

static func migrate_v4(state: Dictionary) -> Dictionary:
	if not state is Dictionary or not state.get("preferences") is Dictionary or not state.get("rpg") is Dictionary:
		return {}
	var next := state.duplicate(true)
	var sc := float(next.preferences.get("ui_scale", 1.0))
	if sc not in VALID_SCALES:
		next.preferences.ui_scale = 2.0 if sc > 1.0 and sc < 2.5 else (3.0 if sc >= 2.5 else 1.0)
	if not next.preferences.has("camera_mode") or str(next.preferences.camera_mode) not in CAMERA_MODES:
		next.preferences.camera_mode = "follow"
	if not next.preferences.has("camera_target"):
		next.preferences.camera_target = "paladin"

	next.rpg.version = 5
	next.rpg.phase = "safe"
	if not next.rpg.has("nodes") or not next.rpg.nodes is Dictionary:
		next.rpg.nodes = fresh_nodes()
	if not next.rpg.has("plots") or not next.rpg.plots is Dictionary:
		var plots := fresh_plots()
		if int(next.rpg.get("smithy_stage", 0)) >= 1:
			plots.plot_1 = "smithy"
		if int(next.rpg.get("town_hall_stage", 0)) >= 1:
			plots.plot_2 = "town_hall"
		if int(next.rpg.get("barracks_stage", 0)) >= 1:
			plots.plot_3 = "barracks"
		if int(next.rpg.get("medical_camp_stage", 0)) >= 1:
			plots.plot_4 = "medical_camp"
		next.rpg.plots = plots
	if not next.rpg.has("projects") or not next.rpg.projects is Dictionary:
		next.rpg.projects = {}
	else:
		for pid: Variant in next.rpg.projects:
			if next.rpg.projects[pid] is Dictionary:
				next.rpg.projects[pid].raid_eligible = false
	if not next.rpg.has("owned_items") or not next.rpg.owned_items is Array:
		next.rpg.owned_items = []
	if not next.rpg.has("equipped_items") or not next.rpg.equipped_items is Dictionary:
		next.rpg.equipped_items = {"paladin": "", "ranger": "", "mage": ""}
	return migrate_v5(next)

static func migrate_v5(state: Dictionary) -> Dictionary:
	if not state is Dictionary or not state.get("preferences") is Dictionary or not state.get("rpg") is Dictionary:
		return {}
	var next := state.duplicate(true)
	# Map legacy camera_target class keys to founder character IDs
	var legacy_cam_map := {
		"paladin": "founder_paladin",
		"ranger": "founder_ranger",
		"mage": "founder_mage"
	}
	var ct := str(next.preferences.get("camera_target", "founder_paladin"))
	if legacy_cam_map.has(ct):
		next.preferences.camera_target = legacy_cam_map[ct]
	elif ct.is_empty():
		next.preferences.camera_target = "founder_paladin"

	var rpg: Dictionary = next.rpg
	rpg.version = 6
	rpg.phase = "safe"

	# Ensure 6 Camp plots (plot_0..plot_5)
	if not rpg.has("plots") or not rpg.plots is Dictionary:
		rpg.plots = fresh_plots()
	else:
		for pk: String in PLOT_KEYS:
			if not rpg.plots.has(pk):
				rpg.plots[pk] = "cottage" if pk == "plot_0" else ""

	# Reset any stale raid_eligible flags
	if rpg.get("projects") is Dictionary:
		for pid: Variant in rpg.projects:
			if rpg.projects[pid] is Dictionary:
				rpg.projects[pid].raid_eligible = false

	# Migrate shared hero + gear_level + equipped_items into all 3 founding heroes (100% inheritance!)
	var old_hero: Dictionary = rpg.get("hero", {}) if rpg.get("hero") is Dictionary else {}
	var old_lv := maxi(1, int(old_hero.get("level", 1)))
	var old_xp := maxi(0, int(old_hero.get("xp", 0)))
	var old_hp := maxi(1, int(old_hero.get("hp", 100)))
	var old_max_hp := maxi(1, int(old_hero.get("max_hp", 100)))
	var hp_ratio := clampf(float(old_hp) / float(old_max_hp), 0.1, 1.0)
	var old_x := clampf(float(old_hero.get("x", 160.0)), 0.0, MAX_WORLD_X)
	var old_gear := clampi(int(rpg.get("gear_level", 0)), 0, MAX_GEAR_LEVEL)
	var old_eq: Dictionary = rpg.get("equipped_items", {}) if rpg.get("equipped_items") is Dictionary else {}
	var owned: Array = rpg.get("owned_items", []) if rpg.get("owned_items") is Array else []

	rpg.lead_x = old_x
	if not rpg.has("characters") or not rpg.characters is Dictionary or rpg.characters.is_empty():
		var chars: Dictionary = {}
		for f: Dictionary in Balance.FOUNDER_SPECS:
			var cid := str(f.id)
			var cls_id := str(f.class_id)
			var eq_w := str(old_eq.get(cls_id, ""))
			if not eq_w.is_empty() and not (eq_w in owned):
				eq_w = ""
			var ch := make_character(
				cid,
				str(f.name),
				cls_id,
				"normal",
				f.traits,
				"founder",
				"active_party",
				int(f.party_slot),
				old_lv,
				old_xp,
				old_gear,
				eq_w,
				rpg
			)
			ch.hp = clampi(int(roundf(float(ch.max_hp) * hp_ratio)), 1, int(ch.max_hp))
			chars[cid] = ch
		rpg.characters = chars
	if not rpg.has("active_party") or not rpg.active_party is Array or rpg.active_party.is_empty():
		rpg.active_party = ["founder_paladin", "founder_ranger", "founder_mage"]
	if not rpg.has("next_char_seq"):
		rpg.next_char_seq = 1
	if not rpg.has("tavern_stage"):
		rpg.tavern_stage = 0
	if not rpg.has("tavern_clear_counter"):
		rpg.tavern_clear_counter = 0
	if not rpg.has("tavern_visitors") or not rpg.tavern_visitors is Array:
		rpg.tavern_visitors = []

	rpg.erase("hero")
	rpg.erase("gear_level")
	rpg.erase("equipped_items")

	return migrate_v6(next)

static func migrate_v6(state: Dictionary) -> Dictionary:
	if not state is Dictionary or not state.get("preferences") is Dictionary or not state.get("rpg") is Dictionary:
		return {}
	var next := state.duplicate(true)
	var rpg: Dictionary = next.rpg
	rpg.version = 7
	rpg.phase = "safe"
	var unlocked := clampi(int(rpg.get("highest_dungeon_unlocked", 1)), 1, MAX_STAGE_ID)
	var sel := clampi(int(rpg.get("selected_dungeon", 1)), 1, unlocked)
	if not rpg.has("world") or not rpg.world is Dictionary:
		var w := fresh_world()
		w.region_id = ExpCatalog.region_id_for_legacy_stage(sel)
		rpg.world = w
	else:
		rpg.world.active_world = "town"
		rpg.world.substate = "town_safe"
		if not rpg.world.has("pending_return_clears"):
			rpg.world.pending_return_clears = 0
		if not rpg.world.has("objective") or str(rpg.world.objective) not in ExpCatalog.OBJECTIVE_ORDER:
			rpg.world.objective = "balanced"
	if not rpg.has("expedition_cargo") or not rpg.expedition_cargo is Dictionary:
		rpg.expedition_cargo = fresh_cargo()
	if not rpg.has("campaign") or not rpg.campaign is Dictionary:
		rpg.campaign = fresh_campaign(unlocked)
	if rpg.get("projects") is Dictionary:
		for pid: Variant in rpg.projects:
			if rpg.projects[pid] is Dictionary:
				rpg.projects[pid].raid_eligible = false
				if not rpg.projects[pid].has("banked_clears"):
					rpg.projects[pid].banked_clears = 0
	if rpg.get("characters") is Dictionary:
		for cid: Variant in rpg.characters:
			var ch: Variant = rpg.characters[cid]
			if ch is Dictionary and ch.get("status") is Dictionary:
				ch.status.training_raid_eligible = false
				if not ch.status.has("training_banked_clears"):
					ch.status.training_banked_clears = 0
	return migrate_v7(next)

static func migrate_v7(state: Dictionary) -> Dictionary:
	if not state is Dictionary or not state.get("preferences") is Dictionary or not state.get("rpg") is Dictionary:
		return {}
	var next := state.duplicate(true)
	var rpg: Dictionary = next.rpg
	rpg.version = VERSION
	rpg.phase = "safe"
	# 1. Expand Town plots cleanly from plot_0..plot_5 to plot_0..plot_8 (preserving plot_0..plot_5!)
	var old_plots: Dictionary = rpg.get("plots", {}) if rpg.get("plots") is Dictionary else {}
	var new_plots := fresh_plots()
	for pid: String in PLOT_KEYS:
		if pid == "plot_0":
			new_plots[pid] = "cottage"
		elif old_plots.has(pid) and str(old_plots[pid]) in BUILDING_KEYS:
			new_plots[pid] = str(old_plots[pid])
	rpg.plots = new_plots

	# 2. Build authoritative multi-instance buildings dictionary from existing plot ownership & stages
	var buildings: Dictionary = {}
	var seq := 1
	var cot_stage := clampi(int(rpg.get("cottage_stage", 0)), 0, MAX_COTTAGE_STAGE)
	buildings["bldg_cottage_0"] = make_building("bldg_cottage_0", "cottage", "plot_0", cot_stage)
	var stage_map := {
		"smithy": clampi(int(rpg.get("smithy_stage", 0)), 0, MAX_SMITHY_STAGE),
		"town_hall": clampi(int(rpg.get("town_hall_stage", 0)), 0, MAX_TOWN_HALL_STAGE),
		"barracks": clampi(int(rpg.get("barracks_stage", 0)), 0, MAX_BARRACKS_STAGE),
		"medical_camp": clampi(int(rpg.get("medical_camp_stage", 0)), 0, MAX_MEDICAL_CAMP_STAGE),
		"tavern": clampi(int(rpg.get("tavern_stage", 0)), 0, MAX_TAVERN_STAGE)
	}
	var plot_to_bid: Dictionary = {"plot_0": "bldg_cottage_0"}
	var first_barracks_id := ""
	for pid: String in PLOT_KEYS:
		if pid == "plot_0":
			continue
		var bkey := str(new_plots.get(pid, ""))
		if bkey.is_empty():
			continue
		var bid := "bldg_%s_%d" % [bkey, seq]
		seq += 1
		var st := int(stage_map.get(bkey, 0)) if bkey != "cottage" else 1
		buildings[bid] = make_building(bid, bkey, pid, st)
		plot_to_bid[pid] = bid
		if bkey == "barracks" and first_barracks_id.is_empty():
			first_barracks_id = bid

	# Safety: if a legacy save had a built building stage > 0 without a plot entry, assign first free plot
	for bkey: String in ["smithy", "town_hall", "barracks", "medical_camp", "tavern"]:
		var st := int(stage_map[bkey])
		if st <= 0:
			continue
		var found := false
		for bid_v: Variant in buildings:
			if str(buildings[bid_v].type) == bkey:
				found = true
				break
		if not found:
			for pid: String in PLOT_KEYS:
				if pid != "plot_0" and str(new_plots.get(pid, "")).is_empty():
					new_plots[pid] = bkey
					var bid := "bldg_%s_%d" % [bkey, seq]
					seq += 1
					buildings[bid] = make_building(bid, bkey, pid, st)
					plot_to_bid[pid] = bid
					if bkey == "barracks" and first_barracks_id.is_empty():
						first_barracks_id = bid
					break

	rpg.buildings = buildings
	rpg.next_building_seq = seq

	# 3. Bind any active trainee safely into the first built Barracks instance
	if rpg.get("characters") is Dictionary:
		for cid_v: Variant in rpg.characters:
			var ch: Variant = rpg.characters[cid_v]
			if ch is Dictionary and ch.get("status") is Dictionary:
				ch.status.training_raid_eligible = false
				if not ch.status.has("training_banked_clears"):
					ch.status.training_banked_clears = 0
				if not ch.status.has("training_building_id"):
					ch.status.training_building_id = ""
				if str(ch.get("assignment", "")) == "training" and not first_barracks_id.is_empty():
					var svc: Dictionary = buildings[first_barracks_id].service
					if str(svc.get("trainee_id", "")).is_empty():
						svc.trainee_id = str(cid_v)
						svc.target_class = str(ch.status.get("training_target_class", "paladin"))
						svc.clears_done = maxi(0, int(ch.status.get("training_clears_done", 0)))
						svc.clears_required = maxi(1, int(ch.status.get("training_clears_required", Balance.BARRACKS_TRAIN_CLEARS)))
						svc.raid_eligible = false
						svc.banked_clears = maxi(0, int(ch.status.get("training_banked_clears", 0)))
						ch.status.training_building_id = first_barracks_id

	# 4. Attach building_id to any existing construction projects
	if rpg.get("projects") is Dictionary:
		for pid_v: Variant in rpg.projects:
			var pid := str(pid_v)
			if rpg.projects[pid] is Dictionary:
				rpg.projects[pid].raid_eligible = false
				if not rpg.projects[pid].has("banked_clears"):
					rpg.projects[pid].banked_clears = 0
				rpg.projects[pid].building_id = str(plot_to_bid.get(pid, ""))

	return migrate_v8(next)

static func migrate_v8(state: Dictionary) -> Dictionary:
	## Idempotent Schema v8 -> v9 migration (M3-F Phase F2 Equipment Foundation):
	##  1. Converts legacy owned_items catalog IDs into persistent unique item_uid instances.
	##  2. Preserves exact weapon ownership & stats for Sunforged Mace, Whisperwood Bow & Azure Focus Staff.
	##  3. Grants free T0 Starter Armor to trained characters with an empty armor slot (exact F1 parity).
	##  4. Preserves all forge_tier ranks, buildings, characters, traits, and progression untouched.
	if not state is Dictionary or not state.get("preferences") is Dictionary or not state.get("rpg") is Dictionary:
		return {}
	if int(state.rpg.get("version", 0)) == VERSION and valid(state):
		return state.duplicate(true)
	var next := state.duplicate(true)
	var rpg: Dictionary = next.rpg
	rpg.version = 9

	var inv: Dictionary = fresh_inventory()
	var existing_inv: Variant = rpg.get("inventory")
	if existing_inv is Dictionary and existing_inv.get("items") is Dictionary:
		inv.next_uid = maxi(1, int(existing_inv.get("next_uid", 1)))
		inv.capacity = clampi(int(existing_inv.get("capacity", Equip.STASH_CAPACITY)), 1, 200)
		inv.items = (existing_inv.items as Dictionary).duplicate(true)
	rpg.inventory = inv
	if not (rpg.get("wares") is Dictionary):
		rpg.wares = fresh_wares()

	var _alloc_uid := func() -> String:
		var seq := maxi(1, int(inv.get("next_uid", 1)))
		var u := "itm_%d" % seq
		while inv.items.has(u):
			seq += 1
			u = "itm_%d" % seq
		inv.next_uid = seq + 1
		return u

	# 1. Track already-migrated template_ids (for strict idempotency!)
	var migrated_tpl_to_uid: Dictionary = {}
	for uid_v: Variant in inv.items:
		var rec: Variant = inv.items[uid_v]
		if rec is Dictionary:
			var tid := str(rec.get("template_id", ""))
			if not tid.is_empty() and not migrated_tpl_to_uid.has(tid):
				migrated_tpl_to_uid[tid] = str(uid_v)

	# 2. Convert legacy owned_items strings into item_uid instances (only if not already present)
	var legacy_owned: Array = rpg.get("owned_items", []) if rpg.get("owned_items") is Array else []
	for tid_v: Variant in legacy_owned:
		var tid := str(tid_v)
		if Equip.has_template(tid) and not Equip.is_starter_template(tid) and not migrated_tpl_to_uid.has(tid):
			var uid: String = _alloc_uid.call()
			inv.items[uid] = Equip.make_instance(uid, tid, "", "migration", "")
			migrated_tpl_to_uid[tid] = uid

	# 3. Remap any character equipment slots holding legacy template_ids -> item_uid & enforce single-owner
	var chars: Dictionary = rpg.get("characters", {}) if rpg.get("characters") is Dictionary else {}
	var starter_owned_by_char: Dictionary = {}
	for uid_v: Variant in inv.items:
		var rec: Variant = inv.items[uid_v]
		if rec is Dictionary:
			var so := str(rec.get("starter_owner", ""))
			if not so.is_empty():
				starter_owned_by_char[so] = str(uid_v)

	for cid_v: Variant in chars.keys():
		var cid := str(cid_v)
		var ch: Dictionary = chars[cid]
		var cls_id := str(ch.get("class_id", "paladin"))
		if not ch.get("equipment") is Dictionary:
			ch.equipment = {"weapon": "", "armor": "", "accessory": "", "head": "", "gloves": "", "boots": "", "cape": ""}
		var eq: Dictionary = ch.equipment
		for sk: String in Equip.SLOTS:
			var ref := str(eq.get(sk, ""))
			if ref.is_empty():
				continue
			if inv.items.has(ref):
				var rec: Dictionary = inv.items[ref]
				var tid := str(rec.get("template_id", ""))
				if Equip.slot_of(tid) == sk and Equip.can_class_equip(tid, cls_id):
					var prev_owner := str(rec.get("equipped_by", ""))
					if prev_owner.is_empty() or prev_owner == cid:
						rec.equipped_by = cid
					else:
						eq[sk] = ""
				else:
					eq[sk] = ""
			elif Equip.has_template(ref) and Equip.slot_of(ref) == sk and Equip.can_class_equip(ref, cls_id):
				var target_uid := str(migrated_tpl_to_uid.get(ref, ""))
				if not target_uid.is_empty() and inv.items.has(target_uid) and str(inv.items[target_uid].get("equipped_by", "")).is_empty():
					inv.items[target_uid].equipped_by = cid
					eq[sk] = target_uid
				else:
					var uid: String = _alloc_uid.call()
					inv.items[uid] = Equip.make_instance(uid, ref, cid, "migration", "")
					eq[sk] = uid
			else:
				eq[sk] = ""

		# 4. Grant protected T0 Starter Armor to trained heroes lacking armor (idempotent via starter_owned_by_char)
		if cls_id != "civilian" and str(eq.get("armor", "")).is_empty() and not starter_owned_by_char.has(cid):
			var st_tpl := Equip.starter_armor_template_for(cls_id)
			if not st_tpl.is_empty():
				var st_uid: String = _alloc_uid.call()
				inv.items[st_uid] = Equip.make_instance(st_uid, st_tpl, cid, "starter", cid)
				eq.armor = st_uid
				starter_owned_by_char[cid] = st_uid

	# 5. Reconcile max_hp cleanly without altering existing HP ratios
	for cid_v: Variant in chars.keys():
		var ch: Dictionary = chars[cid_v]
		var cs := Stats.compute(ch, rpg)
		ch.max_hp = int(cs.max_hp)
		ch.hp = clampi(int(ch.hp), 0, int(ch.max_hp))

	sync_owned_items_mirror(rpg)
	return migrate_v9(next)

static func migrate_v9(state: Dictionary) -> Dictionary:
	if not state.get("rpg") is Dictionary:
		return {}
	if int(state.rpg.get("version", 0)) == VERSION:
		var same_v := state.duplicate(true)
		backfill_nodes_inplace(same_v)
		return same_v if valid(same_v) else {}
	if not valid_rpg(state.rpg, 9):
		return {}
	var next := state.duplicate(true)
	var rpg: Dictionary = next.rpg
	rpg.workshop = fresh_workshop()
	for item: Dictionary in rpg.inventory.items.values():
		if int(item.get("enhance_level", 0)) != 0:
			return {}  # Ambiguous v9 rank requires recovery.
		item.erase("paid")
	for c: Dictionary in rpg.characters.values():
		var rank := int(c.forge_tier)
		c.erase("veteran")
		var before := Stats.compute(c, rpg)
		if rank > 0:
			c.veteran = {"rank": rank, "off": before.equipment_off, "def": before.equipment_def}
		c.forge_tier = 0
		rpg.workshop.milestone = maxi(int(rpg.workshop.milestone), rank)
		if Stats.compute(c, rpg) != before:
			return {}
	rpg.version = VERSION
	backfill_nodes_inplace(next)
	return next if valid(next) else {}

static func _is_int(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value)) and float(value) >= low and float(value) <= high

static func _is_num(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= low and float(value) <= high

static func valid(state: Dictionary) -> bool:
	if not _is_int(state.get("last_seen_unix"), 0, 253402300799):
		return false
	if not _is_num(state.get("elapsed_world_seconds"), 0.0, 1.0e12):
		return false
	if not state.get("preferences") is Dictionary or not state.get("rpg") is Dictionary:
		return false
	if not valid_preferences(state.preferences):
		return false
	return valid_rpg(state.rpg)

static func valid_preferences(prefs: Dictionary) -> bool:
	if not prefs.get("scale_150", false) is bool:
		return false
	if not _is_num(prefs.get("ui_scale"), 1.0, 3.0) or float(prefs.ui_scale) not in VALID_SCALES:
		return false
	if not prefs.get("pinned") is bool:
		return false
	if not _is_int(prefs.get("last_visible_mode"), 0, 1):
		return false
	if not prefs.get("view_mode") is String or prefs.view_mode not in VIEW_MODES:
		return false
	if not prefs.get("reduced_motion") is bool:
		return false
	if not prefs.get("camera_mode") is String or prefs.camera_mode not in CAMERA_MODES:
		return false
	var ct: Variant = prefs.get("camera_target")
	if not ct is String or str(ct).is_empty() or str(ct).length() > 40:
		return false
	if prefs.has("window_position"):
		var pos: Variant = prefs.window_position
		if not pos is Array or pos.size() != 2:
			return false
		for value: Variant in pos:
			if not _is_num(value, -100000.0, 100000.0):
				return false
	return true

static func _valid_nodes(nodes: Variant) -> bool:
	if not nodes is Dictionary or nodes.size() != NODE_KEYS.size():
		return false
	for k: String in NODE_KEYS:
		var entry: Variant = nodes.get(k)
		if not entry is Dictionary:
			return false
		if not _is_int(entry.get("max_yield"), 1, 20):
			return false
		var my := int(entry.max_yield)
		if not _is_int(entry.get("remaining"), 0, my):
			return false
		if not _is_int(entry.get("replenish_clears"), 1, 10):
			return false
		if not _is_int(entry.get("clears_since_depleted"), 0, 100):
			return false
	return true

static func _valid_plots(plots: Variant) -> bool:
	if not plots is Dictionary or plots.size() != PLOT_KEYS.size():
		return false
	var counts: Dictionary = {}
	for k: String in PLOT_KEYS:
		var val: Variant = plots.get(k)
		if not val is String:
			return false
		var bkey := str(val)
		if k == "plot_0":
			if bkey != "cottage":
				return false
			counts["cottage"] = int(counts.get("cottage", 0)) + 1
		elif not bkey.is_empty():
			if bkey not in BUILDING_KEYS:
				return false
			var next_c := int(counts.get(bkey, 0)) + 1
			if next_c > Balance.max_instances_for(bkey):
				return false
			counts[bkey] = next_c
	return true

static func _max_stage_for(bkey: String) -> int:
	match bkey:
		"cottage": return MAX_COTTAGE_STAGE
		"smithy": return MAX_SMITHY_STAGE
		"town_hall": return MAX_TOWN_HALL_STAGE
		"barracks": return MAX_BARRACKS_STAGE
		"medical_camp": return MAX_MEDICAL_CAMP_STAGE
		"tavern": return MAX_TAVERN_STAGE
		_: return 1

static func _valid_buildings(buildings: Variant, plots: Variant, chars: Variant) -> bool:
	if not buildings is Dictionary or buildings.is_empty() or buildings.size() > PLOT_KEYS.size():
		return false
	if not plots is Dictionary:
		return false
	var counts: Dictionary = {}
	var seen_plots: Dictionary = {}
	var seen_trainees: Dictionary = {}
	for bid_v: Variant in buildings.keys():
		if not bid_v is String or str(bid_v).is_empty() or str(bid_v).length() > 48:
			return false
		var b: Variant = buildings[bid_v]
		if not b is Dictionary:
			return false
		if str(b.get("id", "")) != str(bid_v):
			return false
		var bkey := str(b.get("type", ""))
		if bkey not in BUILDING_KEYS:
			return false
		var pid := str(b.get("plot_id", ""))
		if pid not in PLOT_KEYS or seen_plots.has(pid):
			return false
		if str(plots.get(pid, "")) != bkey:
			return false
		seen_plots[pid] = true
		var next_c := int(counts.get(bkey, 0)) + 1
		if next_c > Balance.max_instances_for(bkey):
			return false
		counts[bkey] = next_c
		if not _is_int(b.get("stage"), 0, _max_stage_for(bkey)):
			return false
		var svc: Variant = b.get("service")
		if not svc is Dictionary:
			return false
		if bkey == "barracks":
			var tid := str(svc.get("trainee_id", ""))
			if not tid.is_empty():
				if seen_trainees.has(tid):
					return false
				if chars is Dictionary and not chars.has(tid):
					return false
				seen_trainees[tid] = true
			if not _is_int(svc.get("clears_done", 0), 0, 20):
				return false
			if not _is_int(svc.get("clears_required", 0), 0, 20):
				return false
			if not _is_int(svc.get("banked_clears", 0), 0, 20):
				return false
			if not svc.get("raid_eligible", false) is bool:
				return false
	# Every occupied plot must have a corresponding building instance
	for pid: String in PLOT_KEYS:
		if not str(plots.get(pid, "")).is_empty() and not seen_plots.has(pid):
			return false
	return true

static func _valid_projects(projects: Variant) -> bool:
	if not projects is Dictionary or projects.size() > PLOT_KEYS.size():
		return false
	var counts: Dictionary = {}
	for pid: Variant in projects.keys():
		if not pid is String or str(pid) not in PLOT_KEYS:
			return false
		var proj: Variant = projects[pid]
		if not proj is Dictionary:
			return false
		var bkey: Variant = proj.get("building")
		if not bkey is String or str(bkey) not in BUILDING_KEYS:
			return false
		if str(pid) == "plot_0" and str(bkey) != "cottage":
			return false
		var next_c := int(counts.get(str(bkey), 0)) + 1
		if next_c > Balance.max_instances_for(str(bkey)):
			return false
		counts[str(bkey)] = next_c
		if proj.has("building_id") and not proj.get("building_id") is String:
			return false
		if not _is_int(proj.get("stage_target"), 1, 10):
			return false
		if not proj.get("status") is String or str(proj.status) not in PROJECT_STATUSES:
			return false
		if not proj.get("cost_paid") is bool:
			return false
		if not _is_int(proj.get("clears_required"), 1, 20):
			return false
		if not _is_int(proj.get("clears_done"), 0, 20):
			return false
		if not proj.get("raid_eligible") is bool:
			return false
		if proj.has("banked_clears") and not _is_int(proj.get("banked_clears"), 0, 20):
			return false
	return true

static func _valid_inventory(inventory: Variant, chars: Variant) -> bool:
	if not inventory is Dictionary or not chars is Dictionary:
		return false
	if not _is_int(inventory.get("next_uid"), 1, 10000000):
		return false
	if not _is_int(inventory.get("capacity"), 1, 200):
		return false
	var items: Variant = inventory.get("items")
	if not items is Dictionary or items.size() > 300:
		return false
	var cap := int(inventory.capacity)
	var stash_count := 0
	for uid_v: Variant in items.keys():
		if not uid_v is String or str(uid_v).is_empty() or str(uid_v).length() > 48:
			return false
		var rec: Variant = items[uid_v]
		if not rec is Dictionary:
			return false
		if str(rec.get("uid", "")) != str(uid_v):
			return false
		var tid := str(rec.get("template_id", ""))
		if not Equip.has_template(tid):
			return false
		var rar := str(rec.get("rarity", ""))
		if rar not in RARITY_IDS:
			return false
		if not _is_int(rec.get("item_level", 0), 0, 99):
			return false
		if not _is_int(rec.get("enhance_level", 0), 0, 20):
			return false
		if not _is_num(rec.get("roll_mult", 1.0), 0.50, 2.00):
			return false
		if not rec.get("affixes", []) is Array:
			return false
		if not rec.get("locked", false) is bool:
			return false
		if not Equip.valid_instance(rec):
			return false
		var owner_id := str(rec.get("equipped_by", ""))
		if owner_id.is_empty():
			stash_count += 1
		else:
			if not chars.has(owner_id):
				return false
			var ch: Dictionary = chars[owner_id]
			var slot := Equip.slot_of(tid)
			if not Equip.can_class_equip(tid, str(ch.get("class_id", ""))):
				return false
			if str(ch.get("equipment", {}).get(slot, "")) != str(uid_v):
				return false
	if stash_count > cap:
		return false
	return true

# Presets hold references, never item copies. Missing UIDs are allowed here
# because an item can be dismantled after the player saves a build.
static func valid_guard(rpg: Dictionary, cid: Variant) -> bool:
	if not cid is String:
		return false
	if cid.is_empty():
		return true
	if cid not in rpg.active_party or not rpg.characters.has(cid):
		return false
	return not Balance.Abilities.passive(rpg.characters[cid].class_id, "shield").is_empty()

static func valid_support_pair(rpg: Dictionary, pair: Variant) -> bool:
	if not pair is Array:
		return false
	if pair.is_empty():
		return true
	if pair.size() != 2:
		return false
	var classes := {}
	for cid in pair:
		if not cid is String or cid not in rpg.active_party or not rpg.characters.has(cid):
			return false
		var cls := str(rpg.characters[cid].class_id)
		if classes.has(cls) or not Balance.Abilities.SUPPORT.has(cls):
			return false
		classes[cls] = true
	return true

static func _valid_builds(c: Dictionary) -> bool:
	if not c.get("extra_build", false) is bool or not c.get("builds", {}) is Dictionary:
		return false
	var paths: Dictionary = Stats.PATHS.get(c.class_id, {})
	var selected: Variant = c.get("specialization", "")
	if not selected is String or (selected != "" and (not paths.has(selected) or int(c.level) < 5)):
		return false
	if paths.is_empty() and (c.get("extra_build", false) or not c.get("builds", {}).is_empty()):
		return false
	for name in c.get("builds", {}):
		if name not in ["A","B","C"] or (name == "C" and not c.get("extra_build", false)):
			return false
		var entry: Variant = c.builds[name]
		if not entry is Dictionary or entry.size() != 2 or not entry.get("path") is String or not entry.get("gear") is Dictionary:
			return false
		if entry.path != "" and (not paths.has(entry.path) or int(c.level) < 5):
			return false
		if entry.gear.size() != Equip.SLOTS.size():
			return false
		var seen := {}
		for slot in Equip.SLOTS:
			var uid: Variant = entry.gear.get(slot)
			if not uid is String or uid.length() > 48 or seen.has(uid):
				return false
			if uid != "":
				seen[uid] = true
	return true

static func _valid_characters(chars: Variant, active_party: Variant, owned_items: Variant, inventory: Variant = {}) -> bool:
	if not chars is Dictionary or chars.is_empty() or chars.size() > Balance.MAX_ROSTER_HARD_CAP:
		return false
	if not active_party is Array or active_party.is_empty() or active_party.size() > Balance.MAX_ACTIVE_PARTY:
		return false
	if not owned_items is Array or owned_items.size() > 64:
		return false
	var inv_items: Dictionary = inventory.items if (inventory is Dictionary and inventory.get("items") is Dictionary) else {}
	var owned_set: Dictionary = {}
	for it: Variant in owned_items:
		if not it is String or str(it).is_empty() or str(it).length() > 48 or owned_set.has(str(it)):
			return false
		owned_set[str(it)] = true

	var active_set: Dictionary = {}
	for aid: Variant in active_party:
		if not aid is String or not chars.has(str(aid)) or active_set.has(str(aid)):
			return false
		active_set[str(aid)] = true

	var seen_equipped_uids: Dictionary = {}
	for cid: Variant in chars.keys():
		if not cid is String or str(cid).is_empty() or str(cid).length() > 40:
			return false
		var c: Variant = chars[cid]
		if not c is Dictionary:
			return false
		if str(c.get("id", "")) != str(cid):
			return false
		if not c.get("name") is String or str(c.name).is_empty() or str(c.name).length() > 24:
			return false
		if not c.get("class_id") is String or str(c.class_id) not in CLASS_IDS:
			return false
		if not c.get("rarity") is String or str(c.rarity) not in RARITY_IDS:
			return false
		if not c.get("assignment") is String or str(c.assignment) not in ASSIGNMENTS:
			return false
		if not _is_int(c.get("level"), 1, 999) or not _valid_builds(c):
			return false
		if not _is_int(c.get("xp"), 0, 100000000):
			return false
		if not _is_int(c.get("max_hp"), 1, 100000):
			return false
		if c.has("gear_hp_share") and not _is_num(c.gear_hp_share, 0.0, 1.0):
			return false
		if not _is_int(c.get("hp"), 0, int(c.max_hp)):
			return false
		if not _is_int(c.get("forge_tier"), 0, MAX_GEAR_LEVEL):
			return false
		if not c.get("potential") is Dictionary or not c.get("traits") is Array or not c.get("equipment") is Dictionary or not c.get("status") is Dictionary:
			return false
		var pot: Dictionary = c.potential
		for pk: String in Balance.POTENTIAL_START_KEYS:
			if not _is_num(pot.get(pk), Balance.POTENTIAL_START_MIN - 0.0001, Balance.POTENTIAL_START_MAX + 0.0001):
				return false
		for pk: String in Balance.POTENTIAL_GROWTH_KEYS:
			if not _is_num(pot.get(pk), Balance.POTENTIAL_GROWTH_MIN - 0.0001, Balance.POTENTIAL_GROWTH_MAX + 0.0001):
				return false
		if not Stats.are_traits_compatible(c.traits):
			return false
		var eq: Dictionary = c.equipment
		for sk: String in Equip.SLOTS:
			var item_v: Variant = eq.get(sk, "")
			if not item_v is String or str(item_v).length() > 48:
				return false
			var uid := str(item_v)
			if not uid.is_empty():
				if seen_equipped_uids.has(uid) or not inv_items.has(uid):
					return false
				var rec: Dictionary = inv_items[uid]
				var tid := str(rec.get("template_id", ""))
				if Equip.slot_of(tid) != sk or not Equip.can_class_equip(tid, str(c.class_id)):
					return false
				if str(rec.get("equipped_by", "")) != str(cid):
					return false
				seen_equipped_uids[uid] = str(cid)
		if active_set.has(str(cid)) and str(c.assignment) != "active_party":
			return false
	return true

static func _valid_visitors(visitors: Variant) -> bool:
	if not visitors is Array or visitors.size() > 4:
		return false
	var seen_ids: Dictionary = {}
	for v: Variant in visitors:
		if not v is Dictionary:
			return false
		var vd: Dictionary = v
		var vid := str(vd.get("id", ""))
		if vid.is_empty() or vid.length() > 40 or seen_ids.has(vid):
			return false
		seen_ids[vid] = true
		if not vd.get("name") is String or str(vd.name).is_empty() or str(vd.name).length() > 24:
			return false
		if str(vd.get("class_id", "")) != "civilian":
			return false
		if str(vd.get("rarity", "")) not in Balance.RARITY_ORDER:
			return false
		if not vd.get("potential") is Dictionary or not vd.get("traits") is Array:
			return false
		var pot: Dictionary = vd.potential
		for pk: String in Balance.POTENTIAL_START_KEYS:
			if not _is_num(pot.get(pk), Balance.POTENTIAL_START_MIN - 0.0001, Balance.POTENTIAL_START_MAX + 0.0001):
				return false
		for pk: String in Balance.POTENTIAL_GROWTH_KEYS:
			if not _is_num(pot.get(pk), Balance.POTENTIAL_GROWTH_MIN - 0.0001, Balance.POTENTIAL_GROWTH_MAX + 0.0001):
				return false
		if not Stats.are_traits_compatible(vd.traits):
			return false
	return true

static func _valid_world(world: Variant) -> bool:
	if not world is Dictionary:
		return false
	if not world.get("active_world") is String or str(world.active_world) not in WORLD_IDS:
		return false
	if not world.get("substate") is String or str(world.substate) not in WORLD_SUBSTATES:
		return false
	if not world.get("region_id") is String or str(world.region_id) not in ExpCatalog.REGION_ORDER:
		return false
	if not _is_int(world.get("stage_index"), 1, 20):
		return false
	if not world.get("greater_ward", false) is bool or (world.get("greater_ward", false) and world.get("ward_requested") != true):
		return false
	if not world.get("hard_rematch", false) is bool or not world.get("ward_requested", false) is bool:
		return false
	if not world.get("objective") is String or str(world.objective) not in ExpCatalog.OBJECTIVE_ORDER:
		return false
	if not _is_int(world.get("encounter_id", 0), 0, 9007199254740991):
		return false
	if not _is_int(world.get("pending_return_clears"), 0, 100):
		return false
	return true

static func _valid_cargo(cargo: Variant) -> bool:
	if not cargo is Dictionary or cargo.size() != CARGO_KEYS.size():
		return false
	var total := 0
	for k: String in CARGO_KEYS:
		if not _is_int(cargo.get(k), 0, ExpCatalog.EXPEDITION_CARGO_MAX_CAP):
			return false
		total += int(cargo[k])
	return total <= ExpCatalog.EXPEDITION_CARGO_MAX_CAP

const FESTIVAL_GOALS := [1, 5, 10, 15, 20, 30, 50]

static func festival_themes(count: int) -> int:
	for i in FESTIVAL_GOALS.size():
		if count < FESTIVAL_GOALS[i]:
			return i
	return FESTIVAL_GOALS.size()

static func _valid_campaign(campaign: Variant) -> bool:
	if not campaign is Dictionary or not campaign.get("regions") is Dictionary:
		return false
	if not _is_int(campaign.get("postgame_wins", 0), 0, 15):
		return false
	if not _is_int(campaign.get("hard_wins", 0), 0, 100000):
		return false
	if not _is_int(campaign.get("trophies", 0), 0, int(campaign.get("hard_wins", 0))):
		return false
	var festivals: Variant = campaign.get("festivals", 0)
	if not _is_int(festivals, 0, int(campaign.get("hard_wins", 0))):
		return false
	if not _is_int(campaign.get("festival_trim", 0), 0, mini(int(festivals), 3)):
		return false
	if not _is_int(campaign.get("festival_theme", 0), 0, festival_themes(int(festivals))):
		return false
	var points: Variant = campaign.get("contract_points", 0)
	if not _is_int(points, 0, int(campaign.get("hard_wins", 0)) * 2):
		return false
	if not _is_int(campaign.get("contract_claims", 0), 0, floori(float(points) / 4.0)):
		return false
	var regions: Dictionary = campaign.regions
	if regions.size() != ExpCatalog.REGION_ORDER.size():
		return false
	for rid: String in ExpCatalog.REGION_ORDER:
		if not regions.has(rid) or not regions[rid] is Dictionary:
			return false
		var r: Dictionary = regions[rid]
		if not r.get("unlocked") is bool or not r.get("boss_defeated") is bool:
			return false
		if not _is_int(r.get("highest_stage_unlocked"), 1, 20):
			return false
		if not _is_int(r.get("highest_stage_cleared"), 0, 20):
			return false
		if not r.get("stage_clears") is Dictionary:
			return false
		for sk: Variant in r.stage_clears.keys():
			if not sk is String or not str(sk).is_valid_int() or not _is_int(r.stage_clears[sk], 0, 100000):
				return false
	return true

static func valid_rpg(rpg: Dictionary, version := VERSION) -> bool:
	if not _is_int(rpg.get("version"), version, version):
		return false
	if not rpg.get("phase") is String or rpg.phase not in PHASES:
		return false
	if not _valid_world(rpg.get("world")):
		return false
	if not _valid_cargo(rpg.get("expedition_cargo")):
		return false
	if not _valid_campaign(rpg.get("campaign")):
		return false
	if not _is_int(rpg.get("dungeon_clears"), 0, 100000):
		return false
	if not _is_int(rpg.get("last_clear_reward_id"), 0, 100000):
		return false
	if not _is_int(rpg.get("highest_dungeon_unlocked"), 1, MAX_STAGE_ID):
		return false
	var max_unlocked := int(rpg.highest_dungeon_unlocked)
	if not _is_int(rpg.get("selected_dungeon"), 1, max_unlocked):
		return false
	if not _is_int(rpg.get("highest_dungeon_cleared"), 0, MAX_STAGE_ID):
		return false
	if not rpg.get("stage_clears") is Dictionary:
		return false
	var sc: Dictionary = rpg.stage_clears
	if sc.is_empty() or sc.size() > MAX_STAGE_ID:
		return false
	for k: Variant in sc.keys():
		if not k is String or not str(k).is_valid_int():
			return false
		var sid := int(str(k))
		if sid < 1 or sid > MAX_STAGE_ID or not _is_int(sc[k], 0, 100000):
			return false
	var obj: Variant = rpg.get("current_progression_objective")
	if not obj is String or str(obj).is_empty() or str(obj).length() > 48:
		return false
	if not _is_num(rpg.get("lead_x"), 0.0, MAX_WORLD_X):
		return false
	if not rpg.get("resources") is Dictionary or not rpg.get("kills") is Dictionary:
		return false
	for key: String in RESOURCE_KEYS:
		if not _is_int(rpg.resources.get(key), 0, 100000000):
			return false
	if rpg.resources.size() != RESOURCE_KEYS.size():
		return false
	if not _valid_nodes(rpg.get("nodes")):
		return false
	if not _valid_plots(rpg.get("plots")):
		return false
	if not _valid_buildings(rpg.get("buildings"), rpg.get("plots"), rpg.get("characters")):
		return false
	if not _is_int(rpg.get("next_building_seq"), 1, 1000000):
		return false
	if not _valid_projects(rpg.get("projects")):
		return false
	if not _valid_inventory(rpg.get("inventory"), rpg.get("characters")):
		return false
	if not _valid_wares(rpg.get("wares")):
		return false
	if not _valid_characters(rpg.get("characters"), rpg.get("active_party"), rpg.get("owned_items"), rpg.get("inventory")):
		return false
	if not valid_guard(rpg, rpg.get("preferred_guard", "")) or not rpg.get("cast_first", false) is bool:
		return false
	if not valid_support_pair(rpg, rpg.get("support_pair", [])):
		return false
	if version == VERSION and not _valid_workshop(rpg):
		return false
	for key: String in ENEMY_KEYS:
		if not _is_int(rpg.kills.get(key), 0, 100000000):
			return false
	if rpg.kills.size() != ENEMY_KEYS.size():
		return false
	if not _is_int(rpg.get("cottage_stage"), 0, MAX_COTTAGE_STAGE):
		return false
	if not _is_int(rpg.get("smithy_stage"), 0, MAX_SMITHY_STAGE):
		return false
	if not _is_int(rpg.get("town_hall_stage"), 0, MAX_TOWN_HALL_STAGE):
		return false
	if not _is_int(rpg.get("barracks_stage"), 0, MAX_BARRACKS_STAGE):
		return false
	if not _is_int(rpg.get("medical_camp_stage"), 0, MAX_MEDICAL_CAMP_STAGE):
		return false
	if not _is_int(rpg.get("tavern_stage"), 0, MAX_TAVERN_STAGE):
		return false
	if not _is_int(rpg.get("tavern_clear_counter"), 0, 20):
		return false
	if not _valid_visitors(rpg.get("tavern_visitors")):
		return false
	if not _is_int(rpg.get("next_char_seq"), 1, 1000000):
		return false
	if not _is_int(rpg.get("wave"), 1, 100000):
		return false
	return true

static func _valid_workshop(rpg: Dictionary) -> bool:
	var w: Variant = rpg.get("workshop")
	if not w is Dictionary or not _is_int(w.get("sequence"), 0, 100000000) or not _is_int(w.get("crafts"), 0, int(w.sequence)) or not _is_int(w.get("milestone"), 0, 20) or not w.get("receipt") is Dictionary:
		return false
	var receipt: Dictionary = w.receipt
	if int(w.sequence) == 0:
		if not receipt.is_empty():
			return false
	elif receipt.get("ok") != true or not _is_int(receipt.get("seq"), int(w.sequence) - 1, int(w.sequence) - 1) or receipt.get("action") not in ["craft", "enhance", "unlock", "dismantle", "graduate", "mentor"] or not receipt.get("key") is String:
		return false
	for c: Dictionary in rpg.characters.values():
		if int(c.forge_tier) != 0:
			return false
		if c.has("veteran"):
			var v: Variant = c.veteran
			if not v is Dictionary or not _is_int(v.get("rank"), 1, 20) or not _is_int(v.get("off"), 0, 100000) or not _is_int(v.get("def"), 0, 100000):
				return false
	for rec: Dictionary in rpg.inventory.items.values():
		var cap := int(Equip.ENHANCE_CAP.get(rec.rarity, 0))
		if Equip.is_starter_template(str(rec.template_id)):
			cap = 0
		if int(rec.get("enhance_level", 0)) > cap:
			return false
		var paid: Variant = rec.get("paid", {})
		if not paid is Dictionary:
			return false
		for key in paid:
			if key not in RESOURCE_KEYS or not _is_int(paid[key], 0, 100000000):
				return false
	return true
