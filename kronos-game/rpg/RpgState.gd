extends RefCounted
## Durable RPG progression authority (M3-D Phase D1 — Schema v6):
## Individual character records, derived 6-layer stats, equal active-party XP (w/ additive Barracks catch-up),
## independent HP/incapacitation/recovery, Medical Camp beds, per-hero Blacksmith forging,
## 6 Camp plots, dungeon-cycle resource nodes & strict raid_eligible construction.
const Format = preload("res://core/StateFormat.gd")
const Balance = preload("res://rpg/RpgBalance.gd")
const Stats = preload("res://rpg/CharacterStats.gd")
const Combat = preload("res://rpg/CombatResolver.gd")
const Gen = preload("res://rpg/CharacterGenerator.gd")
const ExpCatalog = preload("res://rpg/ExpeditionCatalog.gd")
const Equip = preload("res://rpg/EquipmentCatalog.gd")
const ItemGen = preload("res://rpg/ItemGenerator.gd")
const Loot = preload("res://rpg/LootCatalog.gd")

const COTTAGE_STAGE_NAMES := Balance.COTTAGE_STAGE_NAMES
const COTTAGE_COSTS := Balance.COTTAGE_COSTS
const SMITHY_COST := Balance.BUILDING_COSTS.smithy
const ENEMY_TABLE := Balance.ENEMY_TABLE

signal state_changed

var data: Dictionary
var writer: Callable
var read_only := false
var _rng := RandomNumberGenerator.new()
var _crit_streaks: Dictionary = {}
var _stats_cache: Dictionary = {}

func _init(initial: Dictionary = {}, persist: Callable = Callable()) -> void:
	data = Format.fresh_rpg() if initial.is_empty() else initial.duplicate(true)
	if not data.has("wares") or not data.wares is Dictionary:
		data["wares"] = Format.fresh_wares()
	if not data.has("potions") or not data.potions is Dictionary:
		data["potions"] = Balance.POTION_START_STOCK.duplicate(true)
	if not data.has("materials") or not data.materials is Dictionary:
		data["materials"] = {}
	if not data.has("expedition_satchel") or not data.expedition_satchel is Dictionary:
		data["expedition_satchel"] = {}
	if not data.has("outbreak") or not data.outbreak is Dictionary:
		data["outbreak"] = {"gauge": 0, "active": false, "clears": 0}
	if data.get("characters") is Dictionary:
		_sync_all_max_hp(data, 0)
		_sync_town_recovery(data)
	# Older saves could select a locked stage. Keep earned access and repair
	# the destination before a cold restart can launch an invalid raid.
	_sync_campaign_unlocks(data)
	if data.has("world") and is_safe_phase():
		if not is_region_unlocked(selected_region_id()):
			data.world.region_id = ExpCatalog.REGION_ORDER[0]
			data.world.stage_index = 1
			data.selected_dungeon = 1
			data.wave = 1
		data.world.stage_index = clampi(selected_stage_index(), 1, maxi(1, highest_unlocked_stage_in_region(selected_region_id())))
	data.current_progression_objective = str(compute_objective(data).id)
	writer = persist
	_rng.randomize()
	_stats_cache.clear()

# Transition IDs advance on entry, start and settlement, even for aborted raids.
# The lifetime reward count remains independent of the encounter identity.
var _pending_settlement: Dictionary = {}

func encounter_id() -> int:
	return int(data.world.get("encounter_id", 0))

func wipe_due() -> bool:
	return is_in_expedition() and not any_active_alive()

func pending_outcome() -> String:
	return str(_pending_settlement.get("kind", ""))

func _settle(kind: String, candidate: Dictionary, receipt: Dictionary) -> Dictionary:
	_pending_settlement = {"kind": kind, "id": encounter_id(), "candidate": candidate, "receipt": receipt}
	return _retry_outcome(kind)

func _retry_outcome(kind: String) -> Dictionary:
	if pending_outcome() != kind or _pending_settlement.id != encounter_id():
		return {"ok": false, "reason": "different_outcome"}
	var receipt: Dictionary = _pending_settlement.receipt
	if not _commit(_pending_settlement.candidate, true):
		return {"ok": false, "reason": "commit_failed"}
	return receipt

func _commit(candidate: Dictionary, settling := false) -> bool:
	if not _pending_settlement.is_empty() and not settling:
		return false
	if candidate.phase != data.phase or candidate.world.active_world != data.world.active_world:
		candidate.world["encounter_id"] = encounter_id() + 1
	_sync_building_summary_scalars(candidate)
	Format.sync_owned_items_mirror(candidate)
	if not candidate.has("potions") or not candidate.potions is Dictionary:
		candidate["potions"] = Balance.POTION_START_STOCK.duplicate(true)
	if not candidate.has("materials") or not candidate.materials is Dictionary:
		candidate["materials"] = {}
	if not candidate.has("expedition_satchel") or not candidate.expedition_satchel is Dictionary:
		candidate["expedition_satchel"] = {}
	if not candidate.has("outbreak") or not candidate.outbreak is Dictionary:
		candidate["outbreak"] = {"gauge": 0, "active": false, "clears": 0}
	_sync_all_max_hp(candidate, 0)
	if not is_safe_phase() or active_world() != "town":
		_sync_town_recovery(candidate)
	candidate.highest_dungeon_unlocked = _compute_unlocked_stage(candidate)
	candidate.selected_dungeon = clampi(int(candidate.selected_dungeon), 1, int(candidate.highest_dungeon_unlocked))
	_sync_campaign_unlocks(candidate)
	candidate.current_progression_objective = str(compute_objective(candidate).id)
	if read_only or not Format.valid_rpg(candidate):
		return false
	if writer.is_valid() and not writer.call(candidate):
		return false
	data = candidate
	if settling:
		_pending_settlement = {}
	_stats_cache.clear()
	state_changed.emit()
	return true

func _sync_building_summary_scalars(candidate: Dictionary) -> void:
	var bldgs: Variant = candidate.get("buildings")
	if not bldgs is Dictionary:
		return
	var max_stages := {"cottage": 0, "smithy": 0, "town_hall": 0, "barracks": 0, "medical_camp": 0, "tavern": 0}
	for bid_v: Variant in bldgs:
		var b: Variant = bldgs[bid_v]
		if b is Dictionary:
			var bkey := str(b.get("type", ""))
			if max_stages.has(bkey):
				max_stages[bkey] = maxi(int(max_stages[bkey]), int(b.get("stage", 0)))
	# Non-stacking summary mirrors: highest Cottage stage drives HP/regen; highest Barracks stage drives +15% catch-up XP
	candidate.cottage_stage = int(max_stages.cottage)
	candidate.smithy_stage = int(max_stages.smithy)
	candidate.town_hall_stage = int(max_stages.town_hall)
	candidate.barracks_stage = int(max_stages.barracks)
	candidate.medical_camp_stage = int(max_stages.medical_camp)
	candidate.tavern_stage = int(max_stages.tavern)

func _sync_campaign_unlocks(candidate: Dictionary) -> void:
	if not candidate.has("campaign") or not candidate.campaign is Dictionary:
		return
	var regions: Dictionary = candidate.campaign.get("regions", {})
	# Legacy saves import their access once in StateFormat.fresh_campaign.
	# A forge upgrade or level gain must never unlock another region.
	var available := true
	for rid: String in ExpCatalog.REGION_ORDER:
		var rec: Dictionary = regions.get(rid, {})
		if rec.is_empty():
			return
		if available:
			rec.unlocked = true
		rec.highest_stage_unlocked = _stage_limit(rid, rec)
		available = rec.unlocked and rec.boss_defeated
		if rec.unlocked:
			var legacy := int(ExpCatalog.region_spec(rid).legacy_stage_id)
			candidate.highest_dungeon_unlocked = maxi(int(candidate.highest_dungeon_unlocked), legacy)

func _stage_limit(region_id: String, rec: Dictionary) -> int:
	return clampi(int(rec.get("highest_stage_cleared", 0)) + 1, 1, int(ExpCatalog.region_spec(region_id).stage_count))

func is_safe_phase() -> bool:
	return str(data.get("phase", "safe")) == "safe"

func is_dungeon_phase() -> bool:
	return str(data.get("phase", "safe")) == "dungeon"

func active_world() -> String:
	return str(data.get("world", {}).get("active_world", "town"))

func world_substate() -> String:
	return str(data.get("world", {}).get("substate", "town_safe"))

func is_in_town() -> bool:
	return active_world() == "town"

func is_in_expedition() -> bool:
	return active_world() == "expedition"

func selected_region_id() -> String:
	return str(data.get("world", {}).get("region_id", "goblin_forest"))

func selected_stage_index() -> int:
	return clampi(int(data.get("world", {}).get("stage_index", 1)), 1, 5)

func expedition_objective() -> String:
	return str(data.get("world", {}).get("objective", "balanced"))

func pending_return_clears() -> int:
	return int(data.get("world", {}).get("pending_return_clears", 0))

func region_data(region_id: String) -> Dictionary:
	return data.get("campaign", {}).get("regions", {}).get(region_id, {})

func is_region_unlocked(region_id: String) -> bool:
	var r := region_data(region_id)
	return region_id in ExpCatalog.REGION_ORDER and bool(r.get("unlocked", false))

func cargo_wood() -> int:
	return int(data.get("expedition_cargo", {}).get("wood", 0))

func cargo_stone() -> int:
	return int(data.get("expedition_cargo", {}).get("stone", 0))

func cargo_total() -> int:
	return cargo_wood() + cargo_stone()

func cargo_capacity() -> int:
	return mini(ExpCatalog.EXPEDITION_CARGO_MAX_CAP, ExpCatalog.EXPEDITION_CARGO_CAP + int(data.get("town_hall_stage", 0)) * ExpCatalog.EXPEDITION_CARGO_TOWN_HALL_BONUS)

func cargo_free() -> int:
	return maxi(0, cargo_capacity() - cargo_total())

func _can_afford(cost: Dictionary) -> bool:
	return (
		int(data.resources.wood) >= int(cost.get("wood", 0))
		and int(data.resources.stone) >= int(cost.get("stone", 0))
		and int(data.resources.gold) >= int(cost.get("gold", 0))
	)

func _spend(next: Dictionary, cost: Dictionary) -> void:
	next.resources.wood = int(next.resources.wood) - int(cost.get("wood", 0))
	next.resources.stone = int(next.resources.stone) - int(cost.get("stone", 0))
	next.resources.gold = int(next.resources.gold) - int(cost.get("gold", 0))

# =============================================================================
# INDIVIDUAL CHARACTERS, DERIVED STATS & ROSTER CAPACITY
# =============================================================================
func active_party_ids() -> Array[String]:
	var out: Array[String] = []
	for cid_v: Variant in data.get("active_party", []):
		var cid := str(cid_v)
		if data.characters.has(cid):
			out.append(cid)
	return out

func all_character_ids() -> Array[String]:
	var out: Array[String] = []
	for cid: String in active_party_ids():
		out.append(cid)
	for cid_v: Variant in data.characters.keys():
		var cid := str(cid_v)
		if not (cid in out):
			out.append(cid)
	return out

func lead_character_id() -> String:
	var ids := active_party_ids()
	return ids[0] if not ids.is_empty() else "founder_paladin"

func character(char_id: String) -> Dictionary:
	return data.get("characters", {}).get(char_id, {})

func character_stats(char_id: String) -> Dictionary:
	if _stats_cache.has(char_id):
		return _stats_cache[char_id]
	var c := character(char_id)
	if c.is_empty():
		return {}
	var computed: Dictionary = Stats.compute(c, data)
	_stats_cache[char_id] = computed
	return computed

func xp_to_next(char_id := "") -> int:
	var cid := lead_character_id() if char_id.is_empty() else char_id
	var c := character(cid)
	return Balance.xp_for_level(int(c.get("level", 1)))

func roster_count() -> int:
	return data.get("characters", {}).size()

func roster_capacity() -> int:
	var total := Balance.BASE_ROSTER_CAPACITY
	for b: Dictionary in buildings_of_type("cottage"):
		total += Balance.cottage_instance_slots(int(b.get("stage", 0)))
	return mini(Balance.MAX_ROSTER_HARD_CAP, total)

func highest_trained_level() -> int:
	return Stats.highest_trained_level(data)

func _sync_all_max_hp(next: Dictionary, bonus_heal := 0) -> void:
	for cid_v: Variant in next.characters:
		var c: Dictionary = next.characters[cid_v]
		var st: Dictionary = Stats.compute(c, next)
		var new_max := int(st.max_hp)
		var prev_max := int(c.get("max_hp", new_max))
		c.max_hp = new_max
		var gain := maxi(0, new_max - prev_max) + bonus_heal
		var previous: Dictionary = data.get("characters", {}).get(cid_v, {})
		var changed_gear: bool = not previous.is_empty() and (previous.get("equipment", {}) != c.get("equipment", {}) or previous.get("specialization", "") != c.get("specialization", ""))
		# Reuse the unrounded share only while it still represents current HP.
		# Recomputing it from rounded HP on every swap can heal a 1 HP hero.
		var share := float(c.get("gear_hp_share", 0.0))
		if share <= 0.0 or clampi(roundi(share * prev_max + 0.0000001), 1, prev_max) != int(c.hp) or (new_max != prev_max and not changed_gear):
			c.erase("gear_hp_share")
			share = 0.0
		if changed_gear and prev_max > 0 and new_max != prev_max and int(c.hp) > 0:
			if share <= 0.0:
				share = float(c.hp) / prev_max
			c.gear_hp_share = share
			c.hp = clampi(roundi(share * new_max + 0.0000001), 1, new_max)
		elif gain > 0 and int(c.hp) > 0:
			c.hp = mini(new_max, int(c.hp) + gain)
		else:
			c.hp = clampi(int(c.hp), 0, new_max)
		var new_max_mp := maxi(1, int(st.get("max_mp", 80)))
		var prev_max_mp := int(c.get("max_mp", 0))
		c.max_mp = new_max_mp
		if not c.has("mp"):
			c.mp = new_max_mp
		else:
			var mp_gain := maxi(0, new_max_mp - prev_max_mp) if prev_max_mp > 0 else 0
			if mp_gain > 0 and int(c.hp) > 0 and not changed_gear:
				c.mp = mini(new_max_mp, int(c.mp) + mp_gain)
			else:
				c.mp = clampi(int(c.mp), 0, new_max_mp)

func set_formation(preferred: String, cast_first: bool) -> bool:
	if not is_in_town() or not is_safe_phase() or read_only or not pending_outcome().is_empty() or not Format.valid_guard(data, preferred):
		return false
	var next := data.duplicate(true)
	next.preferred_guard = preferred
	next.cast_first = cast_first
	return _commit(next)

# One substitute defender, chosen at raid entry. Solo heroes get no formation bonus.
func substitute_guard() -> String:
	return guard_for(data.get("preferred_guard", ""))

func guard_for(preferred: String) -> String:
	var eligible := {}
	var chosen := ""
	var count := 0
	for cid in active_party_ids():
		var c := character(cid)
		if c.hp <= 0 or c.status.incapacitated or c.class_id == "civilian":
			continue
		if c.class_id == "paladin":
			return ""
		count += 1
		if cid == preferred:
			chosen = cid
		if not eligible.has(c.class_id):
			eligible[c.class_id] = cid
	if count >= 2:
		if not chosen.is_empty():
			return chosen
		for cls in ["dragoon", "assassin", "ranger", "mage"]:
			if eligible.has(cls):
				return eligible[cls]
	return ""

func any_active_alive() -> bool:
	for cid: String in active_party_ids():
		var c := character(cid)
		if int(c.get("hp", 0)) > 0 and not bool(c.get("status", {}).get("incapacitated", false)):
			return true
	return false

# =============================================================================
# DUNGEON-CYCLE RESOURCE NODES
# =============================================================================
func node_data(node_key: String) -> Dictionary:
	return data.get("nodes", {}).get(node_key, {})

func is_node_harvestable(node_key: String) -> bool:
	var n: Dictionary = node_data(node_key)
	return not n.is_empty() and int(n.get("remaining", 0)) > 0

func refill_node(node_key: String) -> bool:
	if not data.get("nodes", {}).has(node_key):
		return false
	var next := data.duplicate(true)
	var n: Dictionary = next.nodes[node_key]
	var my := maxi(1, int(n.get("max_yield", 4)))
	if int(n.get("remaining", 0)) >= my and int(n.get("clears_since_depleted", 0)) == 0:
		return true
	n.remaining = my
	n.clears_since_depleted = 0
	return _commit(next)

func refill_all_nodes() -> bool:
	var next := data.duplicate(true)
	var nodes: Dictionary = next.get("nodes", {})
	var defaults := Format.fresh_nodes()
	var changed := false
	for k: String in Format.NODE_KEYS:
		if not nodes.has(k) or not nodes[k] is Dictionary:
			nodes[k] = defaults[k].duplicate(true)
			changed = true
		var n: Dictionary = nodes[k]
		var my := maxi(1, int(n.get("max_yield", 4)))
		if int(n.get("remaining", 0)) < my or int(n.get("clears_since_depleted", 0)) != 0:
			n.remaining = my
			n.clears_since_depleted = 0
			changed = true
	return _commit(next) if changed else true

func gather_hits_for(char_id: String, node_key: String) -> int:
	var hits := int(character_stats(char_id).get("gather_hits", Balance.NODE_MAX_HITS))
	var cls_id := str(character(char_id).get("class_id", ""))
	var spec: Dictionary = Balance.NODE_SPECS.get(node_key, {})
	var nkind := str(spec.get("kind", ""))
	if cls_id == "paladin" and nkind in ["stone_deposit", "mine_entrance"]:
		hits -= 1
	elif cls_id == "ranger" and nkind == "oak":
		hits -= 1
	elif cls_id == "mage" and nkind in ["stone_deposit", "mine_entrance"]:
		hits -= 1
	return maxi(1, hits)

func harvest_node(node_key: String, harvester_cid := "") -> Dictionary:
	if not is_node_harvestable(node_key) or not Balance.NODE_SPECS.has(node_key):
		return {"ok": false}
	var spec: Dictionary = Balance.NODE_SPECS[node_key]
	var res_type := str(spec.res_type)
	var nkind := str(spec.get("kind", ""))
	var is_rich := bool(spec.get("rich_biome", false))
	var in_exp := is_in_expedition()
	var cap := cargo_capacity()
	if in_exp and cargo_free() <= 0:
		return {"ok": false, "reason": "cargo_full"}
	var next := data.duplicate(true)
	var n: Dictionary = next.nodes[node_key]
	n.remaining = maxi(0, int(n.remaining) - 1)
	if int(n.remaining) == 0:
		n.clears_since_depleted = 0
	var yield_qty := 1
	var bonus_gold := 0
	var bonus_mat := ""
	var cls_id := str(character(harvester_cid).get("class_id", "")) if not harvester_cid.is_empty() else ""
	if in_exp:
		if is_rich:
			bonus_gold += 4
			bonus_mat = str(ExpCatalog.region_spec(selected_region_id()).get("biome_mat", ""))
		if not cls_id.is_empty():
			if cls_id == "paladin" and nkind in ["stone_deposit", "mine_entrance"] and _rng.randf() < 0.25:
				yield_qty += 1
			elif cls_id == "assassin" and _rng.randf() < 0.25:
				yield_qty += 1
				bonus_gold += 5
		var added := mini(yield_qty, cargo_free())
		next.expedition_cargo[res_type] = mini(cap, int(next.expedition_cargo.get(res_type, 0)) + added)
		if bonus_gold > 0:
			next.resources.gold = mini(100000000, int(next.resources.gold) + bonus_gold)
		if bonus_mat.is_empty():
			var mat_prob := 0.40
			if (cls_id == "ranger" and nkind == "oak") or (cls_id == "mage" and nkind in ["stone_deposit", "mine_entrance"]):
				mat_prob += 0.30
			if _rng.randf() <= mat_prob:
				bonus_mat = str(ExpCatalog.region_spec(selected_region_id()).get("biome_mat", ""))
		if not bonus_mat.is_empty():
			if not next.has("expedition_satchel") or not next.expedition_satchel is Dictionary:
				next.expedition_satchel = {}
			next.expedition_satchel[bonus_mat] = mini(9999, int(next.expedition_satchel.get(bonus_mat, 0)) + 1)
		yield_qty = added
	else:
		next.resources[res_type] = mini(100000000, int(next.resources[res_type]) + 1)
	if not _commit(next):
		return {"ok": false}
	return {"ok": true, "resource": res_type, "qty": yield_qty, "dest": "cargo" if in_exp else "storage", "remaining": int(data.nodes[node_key].remaining), "bonus_mat": bonus_mat, "bonus_gold": bonus_gold}

# =============================================================================
# MULTI-INSTANCE BUILDINGS, 9 TOWN PLOTS & DUNGEON-CYCLE CONSTRUCTION PROJECTS
# =============================================================================
func building_meta(key: String) -> Dictionary:
	return Balance.BUILDING_META.get(key, {})

func building_instance(instance_id: String) -> Dictionary:
	if instance_id.is_empty():
		return {}
	return data.get("buildings", {}).get(instance_id, {})

func building_id_on_plot(plot_id: String) -> String:
	var bldgs: Dictionary = data.get("buildings", {})
	for bid_v: Variant in bldgs:
		var b: Dictionary = bldgs[bid_v]
		if str(b.get("plot_id", "")) == plot_id:
			return str(bid_v)
	return ""

func building_on_plot(plot_id: String) -> Dictionary:
	var bid := building_id_on_plot(plot_id)
	return building_instance(bid) if not bid.is_empty() else {}

func buildings_of_type(bkey: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pid: String in Format.PLOT_KEYS:
		var b := building_on_plot(pid)
		if not b.is_empty() and str(b.get("type", "")) == bkey:
			out.append(b)
	return out

func building_instance_number(instance_id: String) -> int:
	var target := building_instance(instance_id)
	if target.is_empty():
		return 1
	var list := buildings_of_type(str(target.get("type", "")))
	for i: int in list.size():
		if str(list[i].get("id", "")) == instance_id:
			return i + 1
	return 1

func building_count(bkey: String) -> int:
	return buildings_of_type(bkey).size()

func built_building_count(bkey: String) -> int:
	var count := 0
	for b: Dictionary in buildings_of_type(bkey):
		if int(b.get("stage", 0)) >= 1:
			count += 1
	return count

func pending_new_projects_of(bkey: String) -> int:
	var count := 0
	var projs: Dictionary = data.get("projects", {})
	for pid_v: Variant in projs:
		var p: Dictionary = projs[pid_v]
		if str(p.get("building", "")) == bkey and str(p.get("building_id", "")).is_empty() and building_id_on_plot(str(pid_v)).is_empty():
			count += 1
	return count

func max_building_stage(bkey: String) -> int:
	var best := 0
	for b: Dictionary in buildings_of_type(bkey):
		best = maxi(best, int(b.get("stage", 0)))
	return best

func building_stage(key: String, instance_id := "") -> int:
	if not instance_id.is_empty():
		var inst := building_instance(instance_id)
		return int(inst.get("stage", 0)) if not inst.is_empty() else 0
	match key:
		"cottage": return int(data.cottage_stage)
		"smithy": return int(data.smithy_stage)
		"town_hall": return int(data.town_hall_stage)
		"barracks": return int(data.barracks_stage)
		"medical_camp": return int(data.medical_camp_stage)
		"tavern": return int(data.tavern_stage)
		_: return 0

func cost_for_stage(key: String, cur_stage: int) -> Dictionary:
	if key == "cottage":
		return COTTAGE_COSTS[cur_stage] if cur_stage >= 0 and cur_stage < COTTAGE_COSTS.size() else {}
	if key == "tavern":
		return Balance.TAVERN_COSTS[cur_stage] if cur_stage >= 0 and cur_stage < Balance.TAVERN_COSTS.size() else {}
	return Balance.BUILDING_COSTS.get(key, {}) if cur_stage < Format._max_stage_for(key) else {}

func building_cost(key: String, instance_id := "") -> Dictionary:
	if not instance_id.is_empty():
		var inst := building_instance(instance_id)
		return cost_for_stage(key, int(inst.get("stage", 0))) if not inst.is_empty() else cost_for_stage(key, 0)
	if key == "cottage":
		return next_cottage_cost()
	if key == "tavern":
		return next_tavern_cost()
	return Balance.BUILDING_COSTS.get(key, {})

func cost_for_plot_build(plot_id: String, bkey: String) -> Dictionary:
	var existing := building_on_plot(plot_id)
	if not existing.is_empty() and str(existing.get("type", "")) == bkey:
		return cost_for_stage(bkey, int(existing.get("stage", 0)))
	return cost_for_stage(bkey, 0)

func next_cottage_cost(instance_id := "bldg_cottage_0") -> Dictionary:
	var inst := building_instance(instance_id)
	var stage := int(inst.get("stage", int(data.cottage_stage))) if not inst.is_empty() else int(data.cottage_stage)
	return cost_for_stage("cottage", stage)

func next_tavern_cost() -> Dictionary:
	var stage := int(data.tavern_stage)
	return cost_for_stage("tavern", stage)

func can_place_new_instance(bkey: String) -> bool:
	if bkey not in Format.BUILDING_KEYS:
		return false
	var cap := Balance.max_instances_for(bkey)
	if building_count(bkey) + pending_new_projects_of(bkey) >= cap:
		return false
	match bkey:
		"cottage": return int(data.town_hall_stage) >= 1
		"smithy": return smithy_unlocked()
		"town_hall": return town_hall_unlocked()
		"barracks": return barracks_unlocked()
		"medical_camp": return medical_camp_unlocked()
		"tavern": return tavern_unlocked()
		_: return false

func building_unlocked(key: String) -> bool:
	match key:
		"cottage":
			if int(building_on_plot("plot_0").get("stage", data.cottage_stage)) < Format.MAX_COTTAGE_STAGE:
				return true
			for b: Dictionary in buildings_of_type("cottage"):
				if int(b.get("stage", 0)) < Format.MAX_COTTAGE_STAGE:
					return true
			return can_place_new_instance("cottage")
		"smithy": return smithy_unlocked() and can_place_new_instance("smithy")
		"town_hall": return town_hall_unlocked() and can_place_new_instance("town_hall")
		"barracks": return barracks_unlocked() and can_place_new_instance("barracks")
		"medical_camp": return medical_camp_unlocked() and can_place_new_instance("medical_camp")
		"tavern": return tavern_unlocked() and int(data.tavern_stage) < Format.MAX_TAVERN_STAGE
		_: return false

func can_build_cottage(instance_id := "bldg_cottage_0") -> bool:
	var cost := next_cottage_cost(instance_id)
	return not cost.is_empty() and _can_afford(cost)

func smithy_unlocked() -> bool:
	# Paid projects cannot be cancelled. Both can earn the same next clear.
	var foundation: Dictionary = data.projects.get("plot_0", {})
	return int(data.cottage_stage) >= 1 or (foundation.get("building") == "cottage" and foundation.get("status") == "under_construction" and bool(foundation.get("cost_paid", false)))

func can_build_smithy() -> bool:
	return smithy_unlocked() and can_place_new_instance("smithy") and _can_afford(Balance.BUILDING_COSTS.smithy)

func town_hall_unlocked() -> bool:
	return int(data.smithy_stage) >= 1

func can_build_town_hall() -> bool:
	return town_hall_unlocked() and can_place_new_instance("town_hall") and _can_afford(Balance.BUILDING_COSTS.town_hall)

func barracks_unlocked() -> bool:
	return int(data.town_hall_stage) >= 1

func can_build_barracks() -> bool:
	return barracks_unlocked() and can_place_new_instance("barracks") and _can_afford(Balance.BUILDING_COSTS.barracks)

func medical_camp_unlocked() -> bool:
	return int(data.town_hall_stage) >= 1

func can_build_medical_camp() -> bool:
	return medical_camp_unlocked() and can_place_new_instance("medical_camp") and _can_afford(Balance.BUILDING_COSTS.medical_camp)

func tavern_unlocked() -> bool:
	return int(data.town_hall_stage) >= 1

func can_build_tavern() -> bool:
	var cost := next_tavern_cost()
	return tavern_unlocked() and not cost.is_empty() and _can_afford(cost)

func can_build(key: String) -> bool:
	match key:
		"cottage": return can_build_cottage()
		"smithy": return can_build_smithy()
		"town_hall": return can_build_town_hall()
		"barracks": return can_build_barracks()
		"medical_camp": return can_build_medical_camp()
		"tavern": return can_build_tavern()
		_: return false

func plot_building(plot_id: String) -> String:
	return str(data.get("plots", {}).get(plot_id, ""))

func building_plot(bkey: String, instance_id := "") -> String:
	if not instance_id.is_empty():
		var inst := building_instance(instance_id)
		return str(inst.get("plot_id", "")) if not inst.is_empty() else ""
	var plots: Dictionary = data.get("plots", {})
	for pid: String in Format.PLOT_KEYS:
		if str(plots.get(pid, "")) == bkey:
			return pid
	var projs: Dictionary = data.get("projects", {})
	for pid: String in projs:
		if str(projs[pid].get("building", "")) == bkey:
			return pid
	return ""

func building_has_project(bkey: String, plot_id := "") -> bool:
	var projs: Dictionary = data.get("projects", {})
	if not plot_id.is_empty():
		return projs.has(plot_id) and str(projs[plot_id].get("building", "")) == bkey
	for pid: String in projs:
		if str(projs[pid].get("building", "")) == bkey:
			return true
	return false

func guild_plot_keys() -> Array[String]:
	return ["plot_1", "plot_2", "plot_3", "plot_4", "plot_5", "plot_6", "plot_7", "plot_8"]

func available_plots_for(bkey: String) -> Array[String]:
	var out: Array[String] = []
	for pid: String in Format.PLOT_KEYS:
		if can_approve_build(pid, bkey):
			out.append(pid)
	return out

func available_buildings_for_plot(plot_id: String) -> Array[String]:
	var out: Array[String] = []
	for bkey: String in Format.BUILDING_KEYS:
		if can_approve_build(plot_id, bkey):
			out.append(bkey)
	return out

func can_approve_build(plot_id: String, bkey: String) -> bool:
	if not is_in_town():
		return false
	if plot_id not in Format.PLOT_KEYS or bkey not in Format.BUILDING_KEYS:
		return false
	if data.projects.size() >= Balance.MAX_ACTIVE_PROJECTS:
		return false
	if data.projects.has(plot_id):
		return false
	var existing := building_on_plot(plot_id)
	# Case A: In-place upgrade of an existing building instance on this plot
	if not existing.is_empty():
		if str(existing.get("type", "")) != bkey:
			return false
		var st := int(existing.get("stage", 0))
		if st >= Format._max_stage_for(bkey):
			return false
		if bkey == "tavern" and not tavern_unlocked():
			return false
		return true
	# Case B: New building instance on an empty flexible plot (plot_0 is reserved for Cottage #1)
	if plot_id == "plot_0":
		return false
	if not plot_building(plot_id).is_empty():
		return false
	return can_place_new_instance(bkey)

func approve_build(plot_id: String, bkey: String) -> bool:
	if not can_approve_build(plot_id, bkey):
		return false
	var existing := building_on_plot(plot_id)
	var bid := str(existing.get("id", ""))
	var cur_stage := int(existing.get("stage", 0)) if not existing.is_empty() else 0
	var next := data.duplicate(true)
	next.projects[plot_id] = {
		"building": bkey,
		"building_id": bid,
		"stage_target": cur_stage + 1,
		"status": "approved",
		"cost_paid": false,
		"clears_done": 0,
		"clears_required": Balance.building_clears_required(bkey, cur_stage),
		"raid_eligible": false,
		"banked_clears": 0
	}
	return _commit(next)

func cancel_project(plot_id: String) -> bool:
	if not data.projects.has(plot_id):
		return false
	var proj: Dictionary = data.projects[plot_id]
	if bool(proj.get("cost_paid", false)):
		return false
	var next := data.duplicate(true)
	next.projects.erase(plot_id)
	return _commit(next)

func can_break_ground(plot_id: String) -> bool:
	if not is_in_town() or not data.projects.has(plot_id):
		return false
	var proj: Dictionary = data.projects[plot_id]
	if str(proj.get("status", "")) != "approved" or bool(proj.get("cost_paid", false)):
		return false
	var bkey := str(proj.building)
	var cost := cost_for_plot_build(plot_id, bkey)
	return not cost.is_empty() and _can_afford(cost)

func break_ground(plot_id: String) -> bool:
	if not can_break_ground(plot_id):
		return false
	var proj: Dictionary = data.projects[plot_id]
	var bkey := str(proj.building)
	var cost := cost_for_plot_build(plot_id, bkey)
	var next := data.duplicate(true)
	_spend(next, cost)
	next.projects[plot_id].status = "under_construction"
	next.projects[plot_id].cost_paid = true
	next.projects[plot_id].raid_eligible = false
	var bid := str(next.projects[plot_id].get("building_id", ""))
	if bid.is_empty():
		bid = _find_or_create_building_on_plot(next, bkey, plot_id)
		next.projects[plot_id].building_id = bid
	if plot_id != "plot_0":
		next.plots[plot_id] = bkey
	return _commit(next)

func _find_or_create_building_on_plot(next: Dictionary, bkey: String, plot_id: String) -> String:
	for bid_v: Variant in next.buildings:
		var b: Dictionary = next.buildings[bid_v]
		if str(b.get("plot_id", "")) == plot_id:
			return str(bid_v)
	var seq := int(next.get("next_building_seq", 1))
	next.next_building_seq = mini(1000000, seq + 1)
	var new_id := "bldg_%s_%d" % [bkey, seq]
	next.buildings[new_id] = Format.make_building(new_id, bkey, plot_id, 0)
	if plot_id != "plot_0":
		next.plots[plot_id] = bkey
	return new_id

func _apply_completed_building(next: Dictionary, bkey: String, plot_id: String, building_id := "") -> void:
	if plot_id != "plot_0":
		next.plots[plot_id] = bkey
	var bid := building_id
	if bid.is_empty() or not next.buildings.has(bid):
		bid = _find_or_create_building_on_plot(next, bkey, plot_id)
	var inst: Dictionary = next.buildings[bid]
	var max_st := Format._max_stage_for(bkey)
	inst.stage = mini(max_st, int(inst.get("stage", 0)) + 1)
	_sync_building_summary_scalars(next)
	if bkey == "cottage":
		_sync_all_max_hp(next, 10)
	elif bkey == "medical_camp":
		_sync_all_max_hp(next, 0)

# =============================================================================
# M3-F PHASE F2: INSTANCE-BASED EQUIPMENT, TRANSFERS, STASH & STARTER RECOVERY
# =============================================================================
func inventory_items() -> Dictionary:
	var inv: Variant = data.get("inventory", {})
	if inv is Dictionary and inv.get("items") is Dictionary:
		return inv.items
	return {}

func item_instance(uid: String) -> Dictionary:
	return inventory_items().get(uid, {})

func item_template(uid_or_tpl: String) -> Dictionary:
	var inst := item_instance(uid_or_tpl)
	if not inst.is_empty():
		return Equip.template(str(inst.get("template_id", "")))
	return Equip.template(uid_or_tpl)

func stash_used() -> int:
	return Equip.stash_used(data.get("inventory", {}))

func stash_capacity() -> int:
	return Equip.stash_capacity(data.get("inventory", {}))

func equipped_item_uid(char_id: String, slot: String) -> String:
	var c := character(char_id)
	return str(c.get("equipment", {}).get(slot, ""))

func equipped_item_instance(char_id: String, slot: String) -> Dictionary:
	var uid := equipped_item_uid(char_id, slot)
	return {} if uid.is_empty() else item_instance(uid)

func equipped_item_template_id(char_id: String, slot: String) -> String:
	var inst := equipped_item_instance(char_id, slot)
	return str(inst.get("template_id", ""))

func is_item_owned(template_id: String) -> bool:
	for uid_v: Variant in inventory_items():
		var rec: Dictionary = inventory_items()[uid_v]
		if str(rec.get("template_id", "")) == template_id:
			return true
	return false

func owned_count_for_template(template_id: String) -> int:
	var n := 0
	for uid_v: Variant in inventory_items():
		var rec: Dictionary = inventory_items()[uid_v]
		if str(rec.get("template_id", "")) == template_id:
			n += 1
	return n

func item_owner_id(uid_or_tpl: String) -> String:
	var direct := item_instance(uid_or_tpl)
	if not direct.is_empty():
		return str(direct.get("equipped_by", ""))
	for uid_v: Variant in inventory_items():
		var rec: Dictionary = inventory_items()[uid_v]
		if str(rec.get("template_id", "")) == uid_or_tpl and not str(rec.get("equipped_by", "")).is_empty():
			return str(rec.get("equipped_by", ""))
	return ""

func is_item_equipped(uid_or_tpl: String) -> bool:
	return not item_owner_id(uid_or_tpl).is_empty()

func equipped_weapon_spec(char_id: String) -> Dictionary:
	var tid := equipped_item_template_id(char_id, "weapon")
	if tid.is_empty():
		return {}
	if Equip.has_template(tid):
		return Equip.template(tid)
	return Balance.ITEM_CATALOG.get(tid, {})

func _default_char_for_item(template_id: String) -> String:
	if not Equip.has_template(template_id):
		return ""
	for cid: String in active_party_ids():
		var cls_id := str(character(cid).get("class_id", ""))
		if Equip.can_class_equip(template_id, cls_id):
			return cid
	for cid: String in all_character_ids():
		var cls_id := str(character(cid).get("class_id", ""))
		if Equip.can_class_equip(template_id, cls_id):
			return cid
	return ""

func compatible_items_for_slot(char_id: String, slot: String) -> Array[Dictionary]:
	var c := character(char_id)
	if c.is_empty() or slot not in Equip.SLOTS:
		return []
	var cls_id := str(c.get("class_id", "civilian"))
	if cls_id == "civilian":
		return []
	var current_uid := equipped_item_uid(char_id, slot)
	var unequipped: Array[Dictionary] = []
	var worn_other: Array[Dictionary] = []
	var items := inventory_items()
	var uids := items.keys()
	uids.sort()
	for uid_v: Variant in uids:
		var uid := str(uid_v)
		if uid == current_uid:
			continue
		var rec: Dictionary = items[uid]
		var tid := str(rec.get("template_id", ""))
		if Equip.slot_of(tid) != slot or not Equip.can_class_equip(tid, cls_id):
			continue
		if str(rec.get("equipped_by", "")).is_empty():
			unequipped.append(rec)
		else:
			worn_other.append(rec)
	var out: Array[Dictionary] = []
	out.append_array(unequipped)
	out.append_array(worn_other)
	return out

func _allocate_uid(next: Dictionary) -> String:
	var inv: Dictionary = next.inventory
	var seq := maxi(1, int(inv.get("next_uid", 1)))
	var uid := "itm_%d" % seq
	while inv.items.has(uid):
		seq += 1
		uid = "itm_%d" % seq
	inv.next_uid = seq + 1
	return uid

# Catalog tier 2 denotes rare weapons and the visible T3 armor sets.
# Previously unlocked regions count, even on migrated profiles.
static func _gear_lock(profile: Dictionary, tid: String) -> String:
	if int(profile.smithy_stage) < 1:
		return "need_smithy"
	var tpl := Equip.template(tid)
	var rare_gear: bool = int(tpl.get("tier", 0)) == 2 and tpl.get("slot") != "accessory"
	if (rare_gear or tpl.get("requires_town_hall", false)) and int(profile.town_hall_stage) < 1:
		return "need_town_hall"
	if rare_gear:
		var modular := tid in Equip.MODULAR_ARMOR_ORDER
		var rid := "blood_caverns" if modular else "orc_highlands"
		if not profile.campaign.regions[rid].unlocked:
			return "need_r3" if modular else "need_r2"
	return ""

func can_buy_equipment(template_id: String, auto_equip_char_id := "") -> Dictionary:
	if not is_safe_phase() or not is_in_town():
		return {"ok": false, "reason": "not_in_town"}
	if not Equip.has_template(template_id):
		return {"ok": false, "reason": "invalid"}
	var tpl: Dictionary = Equip.template(template_id)
	if not bool(tpl.get("shop", false)):
		return {"ok": false, "reason": "not_for_sale"}
	var lock := _gear_lock(data, template_id)
	if not lock.is_empty():
		return {"ok": false, "reason": lock}
	var price := int(tpl.get("price", 0))
	if int(data.resources.gold) < price:
		return {"ok": false, "reason": "need_gold"}
	# Check whether auto-equip into an empty compatible slot avoids consuming a stash slot
	var direct_equip_ok := false
	if not auto_equip_char_id.is_empty() and data.characters.has(auto_equip_char_id):
		var c: Dictionary = data.characters[auto_equip_char_id]
		var slot := str(tpl.slot)
		if Equip.can_class_equip(template_id, str(c.get("class_id", ""))) and str(c.equipment.get(slot, "")).is_empty():
			direct_equip_ok = true
	if not direct_equip_ok and stash_used() >= stash_capacity():
		return {"ok": false, "reason": "stash_full"}
	return {"ok": true, "reason": "", "direct_equip": direct_equip_ok}

func buy_equipment(template_id: String, auto_equip_char_id := "") -> Dictionary:
	var chk := can_buy_equipment(template_id, auto_equip_char_id)
	if not bool(chk.get("ok", false)):
		return chk
	var tpl: Dictionary = Equip.template(template_id)
	var next := data.duplicate(true)
	next.resources.gold = int(next.resources.gold) - int(tpl.price)
	var uid := _allocate_uid(next)
	var slot := str(tpl.slot)
	var equip_to := ""
	if bool(chk.get("direct_equip", false)):
		equip_to = auto_equip_char_id
	elif not auto_equip_char_id.is_empty() and next.characters.has(auto_equip_char_id):
		var tc: Dictionary = next.characters[auto_equip_char_id]
		if Equip.can_class_equip(template_id, str(tc.get("class_id", ""))):
			var prev_uid := str(tc.equipment.get(slot, ""))
			if not prev_uid.is_empty() and next.inventory.items.has(prev_uid):
				next.inventory.items[prev_uid].equipped_by = ""
			equip_to = auto_equip_char_id
	next.inventory.items[uid] = Equip.make_instance(uid, template_id, equip_to, "shop", "")
	next.inventory.items[uid].paid = {"gold": int(tpl.price)}
	if not equip_to.is_empty():
		next.characters[equip_to].equipment[slot] = uid
	if not _commit(next):
		return {"ok": false, "reason": "commit_failed"}
	return {"ok": true, "uid": uid, "template_id": template_id, "equipped_by": equip_to}

# =============================================================================
# PHASE F3: SMITHY ROTATING WARES (DETERMINISTIC, CLEAR-DRIVEN, NORMAL/RARE/EPIC)
# =============================================================================
static func _roll_wares_rarity(rng: RandomNumberGenerator) -> String:
	var total := 0
	for r: String in ["normal", "rare", "epic"]:
		total += int(Equip.WARES_WEIGHTS.get(r, 0))
	var roll := rng.randi_range(0, maxi(0, total - 1))
	var acc := 0
	for r: String in ["normal", "rare", "epic"]:
		acc += int(Equip.WARES_WEIGHTS.get(r, 0))
		if roll < acc:
			return r
	return "normal"

static func _build_wares_stock(wares_seed: int, refresh_index: int, profile: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	var s_val := (absi(wares_seed * 1000003 + refresh_index * 7919 + 424242) % 2147483646) + 1
	rng.seed = s_val
	var pool: Array[String] = []
	for tid: String in Equip.SHOP_ORDER:
		var tpl: Dictionary = Equip.template(tid)
		if not bool(tpl.get("shop", false)):
			continue
		if not _gear_lock(profile, tid).is_empty():
			continue
		pool.append(tid)
	var out: Array = []
	var picks := mini(Equip.WARES_SLOTS, pool.size())
	for i: int in picks:
		var swap_idx := rng.randi_range(i, pool.size() - 1)
		var tmp := pool[i]
		pool[i] = pool[swap_idx]
		pool[swap_idx] = tmp
		var tid := pool[i]
		var tpl: Dictionary = Equip.template(tid)
		var rarity := _roll_wares_rarity(rng)
		var slot_seed := (absi(wares_seed * 65537 + refresh_index * 131 + i * 977 + 17) % 2147483646) + 1
		var mult := float(Equip.WARES_PRICE_MULT.get(rarity, 1.0))
		var price := maxi(1, int(roundf(float(int(tpl.get("price", 50))) * mult)))
		out.append({
			"template_id": tid,
			"rarity": rarity,
			"gen_seed": slot_seed,
			"price": price,
			"sold": false
		})
	return out

func _ensure_wares_dict(d: Dictionary) -> Dictionary:
	if not d.has("wares") or not d.wares is Dictionary:
		d["wares"] = Format.fresh_wares()
	var w: Dictionary = d.wares
	if not w.has("seed") or int(w.seed) < 1:
		w["seed"] = 1337
	if not w.has("refresh_index") or int(w.refresh_index) < 0:
		w["refresh_index"] = 0
	if not w.has("clears_since_refresh") or int(w.clears_since_refresh) < 0:
		w["clears_since_refresh"] = 0
	if not w.has("stock") or not w.stock is Array:
		w["stock"] = []
	if int(d.get("smithy_stage", 0)) >= 1 and w.stock.is_empty():
		w.stock = _build_wares_stock(int(w.seed), int(w.refresh_index), d)
	return w

func _advance_wares_clear(next: Dictionary) -> bool:
	if int(next.get("smithy_stage", 0)) < 1:
		return false
	var w := _ensure_wares_dict(next)
	w.clears_since_refresh = int(w.clears_since_refresh) + 1
	if int(w.clears_since_refresh) >= Equip.WARES_REFRESH_CLEARS:
		w.clears_since_refresh = 0
		w.refresh_index = int(w.refresh_index) + 1
		w.stock = _build_wares_stock(int(w.seed), int(w.refresh_index), next)
		return true
	return false

func wares_info() -> Dictionary:
	var ready := int(data.get("smithy_stage", 0)) >= 1
	var w_raw: Dictionary = data.get("wares", Format.fresh_wares()) if data.get("wares") is Dictionary else Format.fresh_wares()
	var w_seed := maxi(1, int(w_raw.get("seed", 1337)))
	var r_idx := maxi(0, int(w_raw.get("refresh_index", 0)))
	var csr := clampi(int(w_raw.get("clears_since_refresh", 0)), 0, Equip.WARES_REFRESH_CLEARS)
	var raw_stock: Array = w_raw.get("stock", []) if w_raw.get("stock") is Array else []
	if ready and raw_stock.is_empty():
		raw_stock = _build_wares_stock(w_seed, r_idx, data)
	var stock_view: Array[Dictionary] = []
	for i: int in raw_stock.size():
		var entry: Dictionary = raw_stock[i]
		var tid := str(entry.get("template_id", ""))
		var rar := str(entry.get("rarity", "normal"))
		var gseed := maxi(1, int(entry.get("gen_seed", 1)))
		var preview: Dictionary = ItemGen.generate("wares_prev_%d" % i, tid, rar, gseed, "wares", "")
		stock_view.append({
			"slot_idx": i,
			"template_id": tid,
			"rarity": rar,
			"gen_seed": gseed,
			"price": int(entry.get("price", 0)),
			"sold": bool(entry.get("sold", false)),
			"preview": preview
		})
	return {
		"ready": ready,
		"seed": w_seed,
		"refresh_index": r_idx,
		"clears_since_refresh": csr,
		"clears_required": Equip.WARES_REFRESH_CLEARS,
		"clears_remaining": maxi(0, Equip.WARES_REFRESH_CLEARS - csr),
		"stock": stock_view
	}

func can_buy_wares(slot_idx: int, auto_equip_char_id := "") -> Dictionary:
	if not is_safe_phase() or not is_in_town():
		return {"ok": false, "reason": "not_in_town"}
	if int(data.get("smithy_stage", 0)) < 1:
		return {"ok": false, "reason": "need_smithy"}
	var info := wares_info()
	var stock: Array = info.get("stock", [])
	if slot_idx < 0 or slot_idx >= stock.size():
		return {"ok": false, "reason": "invalid"}
	var entry: Dictionary = stock[slot_idx]
	if bool(entry.get("sold", false)):
		return {"ok": false, "reason": "sold"}
	var tid := str(entry.get("template_id", ""))
	if not Equip.has_template(tid):
		return {"ok": false, "reason": "invalid"}
	var lock := _gear_lock(data, tid)
	if not lock.is_empty():
		return {"ok": false, "reason": lock}
	var price := int(entry.get("price", 0))
	if int(data.resources.gold) < price:
		return {"ok": false, "reason": "need_gold"}
	var tpl: Dictionary = Equip.template(tid)
	var direct_equip_ok := false
	if not auto_equip_char_id.is_empty() and data.characters.has(auto_equip_char_id):
		var c: Dictionary = data.characters[auto_equip_char_id]
		var slot := str(tpl.slot)
		if Equip.can_class_equip(tid, str(c.get("class_id", ""))) and str(c.equipment.get(slot, "")).is_empty():
			direct_equip_ok = true
	if not direct_equip_ok and stash_used() >= stash_capacity():
		return {"ok": false, "reason": "stash_full"}
	return {"ok": true, "reason": "", "direct_equip": direct_equip_ok, "price": price}

func buy_wares(slot_idx: int, auto_equip_char_id := "") -> Dictionary:
	var chk := can_buy_wares(slot_idx, auto_equip_char_id)
	if not bool(chk.get("ok", false)):
		return chk
	var next := data.duplicate(true)
	var w := _ensure_wares_dict(next)
	if slot_idx < 0 or slot_idx >= w.stock.size():
		return {"ok": false, "reason": "invalid"}
	var entry: Dictionary = w.stock[slot_idx]
	if bool(entry.get("sold", false)):
		return {"ok": false, "reason": "sold"}
	var tid := str(entry.template_id)
	var rar := str(entry.rarity)
	var gseed := int(entry.gen_seed)
	var price := int(entry.price)
	var tpl: Dictionary = Equip.template(tid)
	var slot := str(tpl.slot)
	var uid := _allocate_uid(next)
	var equip_to := ""
	if bool(chk.get("direct_equip", false)):
		equip_to = auto_equip_char_id
	elif not auto_equip_char_id.is_empty() and next.characters.has(auto_equip_char_id):
		var tc: Dictionary = next.characters[auto_equip_char_id]
		if Equip.can_class_equip(tid, str(tc.get("class_id", ""))):
			var prev_uid := str(tc.equipment.get(slot, ""))
			if not prev_uid.is_empty() and next.inventory.items.has(prev_uid):
				next.inventory.items[prev_uid].equipped_by = ""
			equip_to = auto_equip_char_id
	var generated: Dictionary = ItemGen.generate(uid, tid, rar, gseed, "wares", equip_to)
	if generated.is_empty():
		return {"ok": false, "reason": "gen_failed"}
	next.resources.gold = int(next.resources.gold) - price
	generated.paid = {"gold": price}
	next.inventory.items[uid] = generated
	if not equip_to.is_empty():
		next.characters[equip_to].equipment[slot] = uid
	entry.sold = true
	if not _commit(next):
		return {"ok": false, "reason": "commit_failed"}
	return {"ok": true, "uid": uid, "template_id": tid, "rarity": rar, "equipped_by": equip_to, "price": price}

const EXTRA_BUILD_COST := 5000

func build_snapshot(cid: String) -> Dictionary:
	var c := character(cid)
	var gear := {}
	for slot in Equip.SLOTS:
		gear[slot] = c.get("equipment", {}).get(slot, "")
	return {"path": c.get("specialization", ""), "gear": gear}

# Quote the whole transaction. Loading never takes another hero's equipment.
func build_quote(cid: String, action: String, key: String) -> Dictionary:
	var q := {"cid": cid, "action": action, "key": key, "ok": false, "reason": "TOWN ONLY"}
	var c := character(cid)
	if not is_in_town() or not is_safe_phase() or read_only or not pending_outcome().is_empty():
		return q
	if c.is_empty() or not Stats.PATHS.has(c.class_id):
		q.reason = "TRAIN A CLASS FIRST"
		return q
	q.current = build_snapshot(cid)
	q.target = q.current.duplicate(true)
	q.reason = "INVALID BUILD"
	if action == "path":
		if key != "" and not Stats.PATHS[c.class_id].has(key):
			return q
		q.target.path = key
	elif key not in ["A","B","C"]:
		return q
	elif action == "unlock":
		if key != "C" or c.get("extra_build", false):
			return q
		if int(data.campaign.get("hard_wins", 0)) == 0:
			q.reason = "WIN A HARD RAID FIRST"
			return q
		q.cost = EXTRA_BUILD_COST
		q.gold = int(data.resources.gold)
		q.held = (GREATER_COST.gold if greater_ward() else WARD_COST.gold) if ward_selected() else 0
		if q.gold < q.cost + q.held:
			q.reason = "WARD RESERVED" if q.gold >= q.cost else "NEED 5000 GOLD"
			return q
	elif action in ["save","load"]:
		if key == "C" and not c.get("extra_build", false):
			q.reason = "SLOT C LOCKED"
			return q
		q.saved = c.get("builds", {}).get(key, {}).duplicate(true)
		if action == "load":
			if q.saved.is_empty():
				q.reason = "EMPTY PRESET"
				return q
			q.target = q.saved.duplicate(true)
	else:
		return q
	if q.target.path != "" and int(c.level) < 5:
		q.reason = "UNLOCKS AT LEVEL 5"
		return q
	if action == "load":
		var used := stash_used()
		for slot: String in Equip.SLOTS:
			var uid := str(q.target.gear[slot])
			if uid == q.current.gear[slot]:
				continue
			if q.current.gear[slot] != "":
				used += 1
			if uid == "":
				continue
			var item := item_instance(uid)
			if item.is_empty():
				q.reason = "MISSING " + slot.to_upper()
				return q
			if item.equipped_by != "":
				q.reason = slot.to_upper() + " ON " + str(character(item.equipped_by).get("name","HERO"))
				return q
			if Equip.slot_of(item.template_id) != slot or not Equip.can_class_equip(item.template_id, c.class_id):
				q.reason = "INVALID " + slot.to_upper()
				return q
			used -= 1
		if used > stash_capacity():
			q.reason = "STASH FULL"
			return q
	var preview := c.duplicate(true)
	preview.equipment = q.target.gear
	preview.specialization = q.target.path
	q.before = Stats.compute(c, data)
	q.after = Stats.compute(preview, data)
	q.ok = true
	q.reason = ""
	return q

func confirm_build(quote: Dictionary) -> bool:
	var q := build_quote(str(quote.get("cid", "")), str(quote.get("action", "")), str(quote.get("key", "")))
	if not q.ok or q != quote:
		return false
	var next := data.duplicate(true)
	var c: Dictionary = next.characters[q.cid]
	match q.action:
		"unlock":
			next.resources.gold -= q.cost
			c.extra_build = true
		"save":
			if not c.has("builds"):
				c.builds = {}
			c.builds[q.key] = q.current.duplicate(true)
		"load", "path":
			if q.action == "load":
				for slot in Equip.SLOTS:
					var old_uid: String = q.current.gear[slot]
					var uid: String = q.target.gear[slot]
					if old_uid != "":
						next.inventory.items[old_uid].equipped_by = ""
					if uid != "":
						next.inventory.items[uid].equipped_by = q.cid
				c.equipment = q.target.gear.duplicate(true)
			c.specialization = q.target.path
	return _commit(next)

func can_equip_item(char_id: String, item_uid: String) -> Dictionary:
	if not is_safe_phase():
		return {"ok": false, "reason": "in_combat"}
	if not data.characters.has(char_id):
		return {"ok": false, "reason": "no_char"}
	var items := inventory_items()
	if not items.has(item_uid):
		return {"ok": false, "reason": "no_item"}
	var c: Dictionary = data.characters[char_id]
	var cls_id := str(c.get("class_id", "civilian"))
	var rec: Dictionary = items[item_uid]
	var tid := str(rec.get("template_id", ""))
	if not Equip.can_class_equip(tid, cls_id):
		return {"ok": false, "reason": "wrong_class"}
	var slot := Equip.slot_of(tid)
	if str(c.equipment.get(slot, "")) == item_uid:
		return {"ok": false, "reason": "already_equipped"}
	var prev_owner := str(rec.get("equipped_by", ""))
	var displaced_uid := str(c.equipment.get(slot, ""))
	var swap_to_prev := false
	if not prev_owner.is_empty() and not displaced_uid.is_empty():
		if stash_used() >= stash_capacity():
			# Full stash edge case: swap displaced item onto prev_owner if compatible, else refuse safely!
			var disp_tpl := str(items.get(displaced_uid, {}).get("template_id", ""))
			var prev_cls := str(data.characters.get(prev_owner, {}).get("class_id", ""))
			if Equip.can_class_equip(disp_tpl, prev_cls):
				swap_to_prev = true
			else:
				return {"ok": false, "reason": "stash_full"}
	return {"ok": true, "reason": "", "slot": slot, "prev_owner": prev_owner, "displaced_uid": displaced_uid, "swap_to_prev": swap_to_prev}

func equip_item(char_id: String, item_uid: String) -> Dictionary:
	var chk := can_equip_item(char_id, item_uid)
	if not bool(chk.get("ok", false)):
		return chk
	var slot := str(chk.slot)
	var prev_owner := str(chk.prev_owner)
	var displaced_uid := str(chk.displaced_uid)
	var swap_to_prev := bool(chk.swap_to_prev)
	var next := data.duplicate(true)
	# 1. Detach item from previous wearer (atomic cross-hero transfer)
	if not prev_owner.is_empty() and next.characters.has(prev_owner):
		next.characters[prev_owner].equipment[slot] = ""
	# 2. Handle target hero's displaced item (to stash OR atomic swap onto prev_owner if stash full)
	if not displaced_uid.is_empty() and next.inventory.items.has(displaced_uid):
		if swap_to_prev and not prev_owner.is_empty() and next.characters.has(prev_owner):
			next.characters[prev_owner].equipment[slot] = displaced_uid
			next.inventory.items[displaced_uid].equipped_by = prev_owner
		else:
			next.inventory.items[displaced_uid].equipped_by = ""
	# 3. Equip item onto target hero
	next.characters[char_id].equipment[slot] = item_uid
	next.inventory.items[item_uid].equipped_by = char_id
	if not _commit(next):
		return {"ok": false, "reason": "commit_failed"}
	return {"ok": true, "slot": slot, "uid": item_uid, "transferred_from": prev_owner, "displaced_uid": displaced_uid, "swapped": swap_to_prev}

func can_unequip_slot(char_id: String, slot: String) -> Dictionary:
	if not is_safe_phase():
		return {"ok": false, "reason": "in_combat"}
	if not data.characters.has(char_id) or slot not in Equip.SLOTS:
		return {"ok": false, "reason": "invalid"}
	var uid := equipped_item_uid(char_id, slot)
	if uid.is_empty():
		return {"ok": false, "reason": "empty"}
	if stash_used() >= stash_capacity():
		return {"ok": false, "reason": "stash_full"}
	return {"ok": true, "reason": "", "uid": uid}

func unequip_slot(char_id: String, slot: String) -> Dictionary:
	var chk := can_unequip_slot(char_id, slot)
	if not bool(chk.get("ok", false)):
		return chk
	var uid := str(chk.uid)
	var next := data.duplicate(true)
	next.characters[char_id].equipment[slot] = ""
	if next.inventory.items.has(uid):
		next.inventory.items[uid].equipped_by = ""
	if not _commit(next):
		return {"ok": false, "reason": "commit_failed"}
	return {"ok": true, "uid": uid, "slot": slot}

func can_discard_item(item_uid: String) -> bool:
	var rec := item_instance(item_uid)
	if rec.is_empty():
		return false
	if not str(rec.get("equipped_by", "")).is_empty():
		return false
	return not Equip.is_protected_item(rec)

func can_recover_starter_armor(char_id: String) -> bool:
	if not is_safe_phase() or not data.characters.has(char_id):
		return false
	var c: Dictionary = data.characters[char_id]
	var cls_id := str(c.get("class_id", "civilian"))
	var st_tpl := Equip.starter_armor_template_for(cls_id)
	if st_tpl.is_empty():
		return false
	# Only recoverable when hero has NO starter armor owned for them AND no unequipped copy in stash
	for uid_v: Variant in inventory_items():
		var rec: Dictionary = inventory_items()[uid_v]
		if str(rec.get("template_id", "")) == st_tpl:
			var so := str(rec.get("starter_owner", ""))
			var eb := str(rec.get("equipped_by", ""))
			if so == char_id or eb == char_id or eb.is_empty():
				return false
	# Need either an empty armor slot or stash space
	if not str(c.equipment.get("armor", "")).is_empty() and stash_used() >= stash_capacity():
		return false
	return true

func recover_starter_armor(char_id: String) -> Dictionary:
	if not can_recover_starter_armor(char_id):
		return {"ok": false, "reason": "not_missing"}
	var c: Dictionary = data.characters[char_id]
	var cls_id := str(c.get("class_id", "civilian"))
	var st_tpl := Equip.starter_armor_template_for(cls_id)
	var next := data.duplicate(true)
	var uid := _allocate_uid(next)
	var equip_direct := str(next.characters[char_id].equipment.get("armor", "")).is_empty()
	next.inventory.items[uid] = Equip.make_instance(uid, st_tpl, char_id if equip_direct else "", "starter_recovery", char_id)
	if equip_direct:
		next.characters[char_id].equipment.armor = uid
	if not _commit(next):
		return {"ok": false, "reason": "commit_failed"}
	return {"ok": true, "uid": uid, "equipped": equip_direct}

func preview_equip_delta(char_id: String, slot: String, candidate_uid := "") -> Dictionary:
	var c := character(char_id)
	if c.is_empty() or slot not in Equip.SLOTS:
		return {}
	if not candidate_uid.is_empty():
		var tid := str(item_instance(candidate_uid).get("template_id", ""))
		if Equip.slot_of(tid) != slot or not Equip.can_class_equip(tid, str(c.class_id)):
			return {}
	var before := character_stats(char_id)
	var sim_char := c.duplicate(true)
	sim_char.equipment[slot] = candidate_uid
	var after: Dictionary = Stats.compute(sim_char, data)
	var lost_signatures: Array[String] = []
	var gained_signatures: Array[String] = []
	for sig: String in before.signatures:
		if sig not in after.signatures:
			lost_signatures.append(sig)
	for sig: String in after.signatures:
		if sig not in before.signatures:
			gained_signatures.append(sig)
	return {
		"lost_set": before.set_bonus.threshold > after.set_bonus.threshold or (before.set_bonus.threshold > 0 and before.set_bonus.set_id != after.set_bonus.set_id),
		"gained_set": after.set_bonus.threshold > before.set_bonus.threshold or (after.set_bonus.threshold > 0 and before.set_bonus.set_id != after.set_bonus.set_id),
		"lost_signatures": lost_signatures, "gained_signatures": gained_signatures,
		"before": before,
		"after": after,
		"max_hp": int(after.max_hp) - int(before.max_hp),
		"patk": int(after.patk) - int(before.patk),
		"mpow": int(after.mpow) - int(before.mpow),
		"armor": int(after.armor) - int(before.armor),
		"mres": int(after.mres) - int(before.mres),
		"crit_chance": float(after.crit_chance) - float(before.crit_chance),
		"crit_dmg": float(after.crit_dmg) - float(before.crit_dmg),
		"attack_speed": float(after.attack_speed) - float(before.attack_speed),
		"armor_pen": float(after.armor_pen) - float(before.armor_pen),
		"magic_pen": float(after.magic_pen) - float(before.magic_pen)
	}

# Legacy convenience facades (routed atomically through F2 item_uid inventory!)
func can_buy_item(template_id: String) -> bool:
	var cid := _default_char_for_item(template_id)
	return bool(can_buy_equipment(template_id, cid).get("ok", false))

func buy_item(template_id: String, target_char_id := "") -> bool:
	var cid := target_char_id
	if cid.is_empty() or not data.characters.has(cid) or not Equip.can_class_equip(template_id, str(character(cid).get("class_id", ""))):
		cid = _default_char_for_item(template_id)
	return bool(buy_equipment(template_id, cid).get("ok", false))

func toggle_equip(uid_or_tpl: String, target_char_id := "") -> bool:
	# Resolve either an exact item_uid or the first matching owned template_id
	var uid := uid_or_tpl
	if not inventory_items().has(uid):
		uid = ""
		for u_v: Variant in inventory_items():
			if str(inventory_items()[u_v].get("template_id", "")) == uid_or_tpl:
				uid = str(u_v)
				break
	if uid.is_empty():
		return false
	var rec := item_instance(uid)
	var tid := str(rec.get("template_id", ""))
	var slot := Equip.slot_of(tid)
	var cid := target_char_id if not target_char_id.is_empty() else _default_char_for_item(tid)
	if cid.is_empty() or not data.characters.has(cid):
		return false
	if equipped_item_uid(cid, slot) == uid:
		return bool(unequip_slot(cid, slot).get("ok", false))
	return bool(equip_item(cid, uid).get("ok", false))

func workshop_quote(action: String, key: String) -> Dictionary:
	var q := {"action": action, "key": key, "seq": int(data.workshop.sequence), "ok": false, "reason": "", "cost": {}}
	if read_only or not is_in_town() or not is_safe_phase() or int(data.smithy_stage) < 1:
		q.reason = "Smithy unavailable"
		return q
	if action == "craft":
		q.cost = Equip.recipe_cost(key)
		if q.cost.is_empty():
			q.reason = "Unknown recipe"
		elif not _gear_lock(data, key).is_empty():
			q.reason = _gear_lock(data, key).replace("_", " ")
		elif stash_used() >= stash_capacity():
			q.reason = "Stash full"
	elif action == "mentor":
		var c := character(key)
		if key not in reserve_character_ids() or c.get("class_id", "civilian") == "civilian" or c.assignment != "reserve":
			q.reason = "Need a trained reserve"
			return q
		# Keep the last level earned in combat. No reserve can raise the ceiling.
		var lead := 1
		for cid in active_party_ids():
			lead = maxi(lead, int(character(cid).level))
		q.level = int(c.level)
		q.limit = maxi(1, lead - 5 + int(data.tavern_stage))
		q.target = maxi(q.level, mini(q.limit, q.level + 5))
		if int(data.barracks_stage) < 1 or int(data.tavern_stage) < 1:
			q.reason = "Build Barracks and Tavern"
		elif c.status.incapacitated or c.status.in_med_bed or int(c.hp) <= 0:
			q.reason = "Recover in town first"
		elif q.target == q.level:
			q.reason = "At limit - raise party or Tavern" if int(data.tavern_stage) < 4 else "At limit - raise party level"
		else:
			var gold := 0
			for lv in range(q.level + 1, q.target + 1):
				gold += 60 + lv * 12
			q.cost = {"gold": gold, "wood": q.target - q.level, "stone": 2 * (q.target - q.level)}
	elif action == "graduate":
		var c := character(key)
		if not c.has("veteran"):
			q.reason = "No veteran record"
		else:
			var stats := character_stats(key)
			q.remaining = [stats.legacy_off, stats.legacy_def]
			q.rank = int(c.veteran.rank)
			if int(stats.legacy_off) + int(stats.legacy_def) > 0:
				q.reason = "Legacy power still active"
	else:
		var item := item_instance(key)
		if item.is_empty():
			q.reason = "Item unavailable"
			return q
		var tid := str(item.template_id)
		q.owner = str(item.equipped_by)
		q.level = int(item.enhance_level)
		q.rarity = str(item.rarity)
		q.cap = int(Equip.ENHANCE_CAP.get(item.rarity, 0))
		if Equip.is_starter_template(tid) or item.rarity == "unique":
			q.reason = "Protected item"
		elif action == "enhance":
			if int(q.level) >= int(q.cap):
				q.reason = "Maximum enhancement"
			else:
				q.cost = Equip.enhance_cost(int(Equip.template(tid).tier), int(q.level) + 1)
				q.delta = Equip.enhancement_track(tid)
				if not str(q.owner).is_empty():
					var preview := data.duplicate(true)
					preview.inventory.items[key].enhance_level = int(q.level) + 1
					var after := Stats.compute(preview.characters[q.owner], preview)
					var before := character_stats(q.owner)
					q.wearer_delta = {}
					for stat in ["patk", "mpow", "armor", "mres", "max_hp"]:
						if after[stat] != before[stat]:
							q.wearer_delta[stat] = int(after[stat]) - int(before[stat])
		elif action == "dismantle":
			var paid: Dictionary = item.get("paid", {})
			q.salvage = {"gold": floori(int(paid.get("gold", 0)) * 35 / 100.0), "wood": int(paid.get("wood", 0)) >> 1, "stone": int(paid.get("stone", 0)) >> 1}
			if not str(q.owner).is_empty():
				q.reason = "Unequip first"
			elif bool(item.locked):
				q.reason = "Unlock first"
			for resource in q.salvage:
				if int(data.resources[resource]) + int(q.salvage[resource]) > 100000000:
					q.reason = "Storage full"
		elif action == "unlock":
			if not bool(item.locked):
				q.reason = "Already unlocked"
		else:
			q.reason = "Unknown action"
	if q.reason == "" and not _can_afford(q.cost):
		q.reason = "Insufficient resources"
	if not q.cost.is_empty():
		q.balance_after = {}
		for resource in q.cost:
			q.balance_after[resource] = int(data.resources[resource]) - int(q.cost[resource])
	q.ok = q.reason == ""
	return q

func workshop_confirm(quote: Dictionary, confirmed_rare := false) -> Dictionary:
	var action := str(quote.get("action", ""))
	var key := str(quote.get("key", ""))
	var seq := int(quote.get("seq", -1))
	var receipt: Dictionary = data.workshop.receipt
	if not receipt.is_empty() and int(receipt.seq) == seq and receipt.action == action and receipt.key == key:
		return receipt.duplicate(true)
	var q := workshop_quote(action, key)
	if not bool(q.ok) or q != quote:
		return {"ok": false, "reason": "Preview expired"}
	if action == "dismantle" and q.rarity != "normal" and not confirmed_rare:
		return {"ok": false, "reason": "Confirm rare salvage"}
	var next := data.duplicate(true)
	var result := {"ok": true, "action": action, "key": key, "seq": seq}
	var cost: Dictionary = q.cost
	_spend(next, cost)
	match action:
		"craft":
			var rng := RandomNumberGenerator.new()
			rng.seed = int(next.wares.seed) + int(next.workshop.crafts) * 1000003
			var floor_rarity := str(Equip.template(key).rarity)
			var promoted := rng.randi_range(0, 99) < 12
			var rarity := str(Equip.GENERATABLE_RARITIES[Equip.GENERATABLE_RARITIES.find(floor_rarity) + int(promoted)])
			var uid := _allocate_uid(next)
			var item := ItemGen.generate(uid, key, rarity, rng.randi(), "craft")
			if item.is_empty():
				return {"ok": false, "reason": "Invalid recipe"}
			next.inventory.items[uid] = item
			item.paid = cost.duplicate()
			next.workshop.crafts = int(next.workshop.crafts) + 1
			result.uid = uid
			result.masterwork = promoted
		"enhance":
			var item: Dictionary = next.inventory.items[key]
			item.enhance_level = int(q.level) + 1
			next.workshop.milestone = maxi(int(next.workshop.milestone), int(item.enhance_level))
			var paid: Dictionary = item.get("paid", {})
			for resource in cost:
				paid[resource] = int(paid.get(resource, 0)) + int(cost[resource])
			item.paid = paid
		"dismantle":
			next.inventory.items.erase(key)
			for resource in q.salvage:
				next.resources[resource] = int(next.resources[resource]) + int(q.salvage[resource])
		"unlock":
			next.inventory.items[key].locked = false
		"mentor":
			next.characters[key].level = q.target
		"graduate":
			next.characters[key].erase("veteran")
	next.workshop.sequence = seq + 1
	next.workshop.receipt = result.duplicate(true)
	if not _commit(next):
		return {"ok": false, "reason": "Save failed"}
	return result

# =============================================================================
# MEDICAL CAMP ACTIVE SERVICE (2 TREATMENT BEDS) & INDIVIDUAL DAMAGE / HEAL
# =============================================================================
func med_bed_ids() -> Array[String]:
	var out: Array[String] = []
	for cid: String in all_character_ids():
		if bool(character(cid).get("status", {}).get("in_med_bed", false)):
			out.append(cid)
	return out

func can_assign_med_bed(char_id: String) -> bool:
	if not is_in_town() or not is_safe_phase() or int(data.medical_camp_stage) < 1:
		return false
	var c := character(char_id)
	if c.is_empty() or bool(c.status.get("in_med_bed", false)) or str(c.get("assignment", "")) == "training":
		return false
	if med_bed_ids().size() >= Balance.MEDICAL_BED_CAPACITY:
		return false
	return int(c.hp) < int(c.max_hp) or bool(c.status.get("incapacitated", false))

func assign_med_bed(char_id: String) -> bool:
	if not can_assign_med_bed(char_id):
		return false
	var next := data.duplicate(true)
	next.characters[char_id].status.in_med_bed = true
	return _commit(next)

func remove_med_bed(char_id: String) -> bool:
	var c := character(char_id)
	if c.is_empty() or not bool(c.status.get("in_med_bed", false)):
		return false
	var next := data.duplicate(true)
	next.characters[char_id].status.in_med_bed = false
	return _commit(next)

func camp_regen_per_sec(char_id := "") -> float:
	var base := Balance.REGEN_BASE + float(int(data.cottage_stage)) * Balance.REGEN_PER_COTTAGE
	if int(data.medical_camp_stage) >= 1:
		if not char_id.is_empty() and bool(character(char_id).get("status", {}).get("in_med_bed", false)):
			return base * Balance.MEDICAL_BED_REGEN_MULT
		return base * Balance.MEDICAL_REGEN_MULT
	return base

func crit_miss_streak(char_id: String) -> int:
	return maxi(0, int(_crit_streaks.get(char_id, 0)))

func _update_crit_streak(char_id: String, did_crit: bool) -> void:
	_crit_streaks[char_id] = 0 if did_crit else (crit_miss_streak(char_id) + 1)

func gain_mana(char_id: String, amount: int) -> int:
	if amount <= 0 or not data.characters.has(char_id):
		return 0
	var c: Dictionary = data.characters[char_id]
	var max_mp := maxi(1, int(c.get("max_mp", 80)))
	var before := clampi(int(c.get("mp", 0)), 0, max_mp)
	c.mp = mini(max_mp, before + amount)
	var gained := int(c.mp) - before
	if gained > 0:
		state_changed.emit()
	return gained

func consume_mana(char_id: String, amount: int) -> bool:
	if amount <= 0 or not data.characters.has(char_id):
		return false
	var c: Dictionary = data.characters[char_id]
	var max_mp := maxi(1, int(c.get("max_mp", 80)))
	var cur := clampi(int(c.get("mp", 0)), 0, max_mp)
	if cur < amount:
		return false
	c.mp = cur - amount
	state_changed.emit()
	return true

func skill_cost(char_id: String) -> int:
	return Balance.skill_cost(str(character(char_id).get("class_id", "")))

func can_cast_skill(char_id: String) -> bool:
	if not data.characters.has(char_id):
		return false
	var c: Dictionary = data.characters[char_id]
	if int(c.get("hp", 0)) <= 0 or bool(c.get("status", {}).get("incapacitated", false)):
		return false
	var cost := skill_cost(char_id)
	return cost > 0 and int(c.get("mp", 0)) >= cost

# Auto-use spends shared stock and restores MP in one durable transaction.
func use_combat_mp_potion(char_id: String) -> int:
	if not is_dungeon_phase() or potion_count("mp_potion") <= 0 or char_id not in active_party_ids():
		return 0
	var c := character(char_id)
	var cost := skill_cost(char_id)
	var current := int(c.mp)
	if cost <= 0 or current > cost * Balance.MP_POTION_TRIGGER or int(c.hp) <= 0 or c.status.incapacitated:
		return 0
	var amount := maxi(Balance.MP_POTION_FLAT, roundi(cost * Balance.MP_POTION_PCT))
	var gained := mini(amount, int(c.max_mp) - current)
	if gained <= 0:
		return 0
	var next := data.duplicate(true)
	next.potions.mp_potion -= 1
	next.characters[char_id].mp += gained
	return gained if _commit(next) else 0

func potion_count(kind: String) -> int:
	if not data.has("potions") or not data.potions is Dictionary:
		return 0
	return int(data.potions.get(kind, 0)) if kind in Balance.POTION_COSTS else 0

func material_count(mat_id: String) -> int:
	if not data.has("materials") or not data.materials is Dictionary:
		return 0
	return maxi(0, int(data.materials.get(mat_id, 0)))

func satchel_count(mat_id: String) -> int:
	if not data.has("expedition_satchel") or not data.expedition_satchel is Dictionary:
		return 0
	return maxi(0, int(data.expedition_satchel.get(mat_id, 0)))

func satchel_total() -> int:
	if not data.has("expedition_satchel") or not data.expedition_satchel is Dictionary:
		return 0
	var total := 0
	for k: Variant in data.expedition_satchel:
		total += maxi(0, int(data.expedition_satchel[k]))
	return total

func all_materials() -> Dictionary:
	return data.get("materials", {}).duplicate()

func add_material(mat_id: String, qty: int, to_satchel := false) -> bool:
	if not Loot.MATERIALS.has(mat_id) or qty <= 0:
		return false
	var next := data.duplicate(true)
	var key := "expedition_satchel" if to_satchel else "materials"
	if not next.has(key) or not next[key] is Dictionary:
		next[key] = {}
	next[key][mat_id] = mini(9999, int(next[key].get(mat_id, 0)) + qty)
	return _commit(next)

func highest_unlocked_stage_in_region(region_id: String) -> int:
	if not is_region_unlocked(region_id):
		return 0
	return _stage_limit(region_id, region_data(region_id))

func can_select_stage(region_id: String, stage: int) -> bool:
	return stage >= 1 and stage <= highest_unlocked_stage_in_region(region_id)

func select_expedition_stage(stage_idx: int) -> bool:
	if not is_safe_phase() or not can_select_stage(selected_region_id(), stage_idx):
		return false
	var next := data.duplicate(true)
	if stage_idx != selected_stage_index():
		next.world.erase("hard_rematch")
		next.world.erase("ward_requested")
		next.world.erase("greater_ward")
	next.world.stage_index = stage_idx
	return _commit(next)

func outbreak_gauge() -> int:
	return clampi(int(data.get("outbreak", {}).get("gauge", 0)), 0, Balance.OUTBREAK_GAUGE_MAX)

func is_outbreak_ready() -> bool:
	return outbreak_gauge() >= Balance.OUTBREAK_GAUGE_MAX

func is_outbreak_active() -> bool:
	return is_dungeon_phase() and bool(data.get("outbreak", {}).get("active", false))

func monster_craft_quote(template_id: String, target_char_id := "") -> Dictionary:
	var recipe: Dictionary = Loot.recipe_for(template_id)
	var tpl: Dictionary = Equip.template(template_id)
	if recipe.is_empty() or tpl.is_empty():
		return {"ok": false, "reason": "unknown_recipe"}
	var gold_cost := int(recipe.get("gold", 0))
	var mats: Dictionary = recipe.get("mats", {})
	var missing: Dictionary = {}
	var has_mats := true
	for mid_v: Variant in mats:
		var mid := str(mid_v)
		var req := int(mats[mid_v])
		var have := material_count(mid)
		if have < req:
			has_mats = false
			missing[mid] = req - have
	var direct_equip := false
	if not target_char_id.is_empty() and data.characters.has(target_char_id):
		var tc: Dictionary = data.characters[target_char_id]
		var slot := str(tpl.slot)
		if Equip.can_class_equip(template_id, str(tc.get("class_id", ""))) and str(tc.equipment.get(slot, "")).is_empty():
			direct_equip = true
	var reason := ""
	if not is_safe_phase() or not is_in_town():
		reason = "not_in_town"
	elif not _gear_lock(data, template_id).is_empty():
		reason = _gear_lock(data, template_id)
	elif int(data.resources.get("gold", 0)) < gold_cost:
		reason = "need_gold"
	elif not has_mats:
		reason = "need_mats"
	elif not direct_equip and stash_used() >= stash_capacity():
		reason = "stash_full"
	return {
		"ok": reason.is_empty(),
		"reason": reason,
		"template_id": template_id,
		"gold": gold_cost,
		"mats": mats.duplicate(),
		"missing": missing,
		"direct_equip": direct_equip
	}

func monster_craft_item(template_id: String, target_char_id := "") -> Dictionary:
	var q := monster_craft_quote(template_id, target_char_id)
	if not bool(q.get("ok", false)):
		return q
	var recipe: Dictionary = Loot.recipe_for(template_id)
	var tpl: Dictionary = Equip.template(template_id)
	var next := data.duplicate(true)
	next.resources.gold = int(next.resources.gold) - int(q.gold)
	var mats: Dictionary = q.mats
	for mid_v: Variant in mats:
		var mid := str(mid_v)
		var rem := int(next.materials.get(mid, 0)) - int(mats[mid_v])
		if rem <= 0:
			next.materials.erase(mid)
		else:
			next.materials[mid] = rem
	var uid := _allocate_uid(next)
	var equip_to := target_char_id if bool(q.direct_equip) else ""
	var uses_essence := mats.has("outbreak_essence")
	var mw_chance := 0.35 if uses_essence else 0.14
	var is_mw := _rng.randf() <= mw_chance
	var base_rar := str(tpl.get("rarity", "normal"))
	var out_rar := "epic" if (is_mw and base_rar == "rare") else ("rare" if is_mw else base_rar)
	var rec: Dictionary = {}
	if is_mw and out_rar in Equip.GENERATABLE_RARITIES:
		rec = ItemGen.generate(uid, template_id, out_rar, _rng.randi_range(1, 999999), "monster_craft", equip_to)
	if rec.is_empty():
		rec = Equip.make_instance(uid, template_id, equip_to, "monster_craft", "")
	rec.paid = {"gold": int(q.gold)}
	next.inventory.items[uid] = rec
	if not equip_to.is_empty():
		next.characters[equip_to].equipment[str(tpl.slot)] = uid
	if not _commit(next):
		return {"ok": false, "reason": "commit_failed"}
	return {
		"ok": true,
		"uid": uid,
		"template_id": template_id,
		"rarity": str(rec.get("rarity", base_rar)),
		"masterwork": is_mw,
		"equipped": not equip_to.is_empty(),
		"equipped_by": equip_to
	}

# Explicit town purchases. Recompute the quote at confirmation so spending,
# changing wards or consuming a potion invalidates an old confirmation.
const TROPHY_COST := 2200
const FESTIVAL_COST := 2000
const FESTIVAL_WOOD := 100
const FESTIVAL_STONE := 80
const FESTIVAL_NAMES := ["OFF", "EMBER", "TIDE", "ORCHID", "GROVE", "DAWN", "FROST", "ROYAL"]
const TROPHY_LIMIT := 100000

# Hard wins advance a shared track. Rewards can wait in town while the next
# objective progresses. A party can always finish without matching the bonus.
const CONTRACT_GOALS := ["3 DIFFERENT CLASSES", "3 RANGED HEROES", "2 HEROES WITH 3PC SETS", "ASSASSIN WITHOUT PALADIN"]
const CONTRACT_TARGET := 4
const CONTRACT_MATERIAL := 25
const CONTRACT_SUPPLY := 5

# RpgState survives tray suspension. Cold recovery always starts a new fight.
# Keep the earned formation bonus through casualties, retries and tray restore.
var _contract_encounter := -1
var _contract_gain := 1

func _formation_gain(index: int) -> int:
	var classes := {}
	var ranged := 0
	var sets := 0
	for cid in active_party_ids():
		var c := character(cid)
		if c.hp <= 0 or c.status.incapacitated or c.class_id == "civilian":
			continue
		classes[c.class_id] = true
		if c.class_id in ["mage", "ranger"]:
			ranged += 1
		if index == 2 and Equip.active_set_bonus(c, data).threshold >= 3:
			sets += 1
	var qualifies: bool = [classes.size() >= 3, ranged >= 3, sets >= 2,
		classes.has("assassin") and not classes.has("paladin")][index]
	return 2 if qualifies else 1

func contract_status() -> Dictionary:
	var points := int(data.campaign.get("contract_points", 0))
	var completed := floori(float(points) / CONTRACT_TARGET)
	var index := completed % CONTRACT_GOALS.size()
	var locked := is_dungeon_phase() and _contract_encounter == encounter_id()
	var gain := _contract_gain if locked else _formation_gain(index)
	var claimed := int(data.campaign.get("contract_claims", 0))
	return {"goal": CONTRACT_GOALS[index], "points": points, "progress": points % CONTRACT_TARGET,
		"gain": gain, "available": completed - claimed, "claimed": claimed}

func contract_quote(choice: String) -> Dictionary:
	var status := contract_status()
	var q := {"choice": choice, "points": status.points, "claimed": status.claimed,
		"ok": false, "reason": "", "reward": {}}
	if not is_in_town() or not is_safe_phase() or read_only or not pending_outcome().is_empty():
		q.reason = "TOWN ONLY"
	elif status.available <= 0:
		q.reason = "NO REWARD"
	elif choice == "supplies":
		for kind: String in Balance.POTION_COSTS:
			q.reward[kind] = mini(CONTRACT_SUPPLY, Balance.POTION_MAX_STACK - potion_count(kind))
		if q.reward.hp_potion + q.reward.mp_potion == 0:
			q.reason = "BELT FULL"
	elif choice in ["wood", "stone"]:
		if int(data.resources[choice]) > 100000000 - CONTRACT_MATERIAL:
			q.reason = "STORAGE FULL"
		else:
			q.reward[choice] = CONTRACT_MATERIAL
	else:
		q.reason = "INVALID"
	q.ok = q.reason == ""
	return q

func claim_contract(quote: Dictionary) -> bool:
	var q := contract_quote(str(quote.get("choice", "")))
	if not q.ok or q != quote:
		return false
	var next := data.duplicate(true)
	var target: Dictionary = next.potions if q.choice == "supplies" else next.resources
	for key in q.reward:
		target[key] = int(target[key]) + int(q.reward[key])
	next.campaign.contract_claims = q.claimed + 1
	return _commit(next)

func expedition_quote(action: String) -> Dictionary:
	var wins := int(data.campaign.get("hard_wins", 0))
	var trophies := int(data.campaign.get("trophies", 0))
	var q := {"action": action, "ok": false, "reason": "", "gold": int(data.resources.gold),
		"held": 0, "cost": 0, "wins": wins, "trophies": trophies,
		"hp": potion_count("hp_potion"), "mp": potion_count("mp_potion")}
	if not is_in_town() or not is_safe_phase() or read_only or not pending_outcome().is_empty():
		q.reason = "TOWN ONLY"
		return q
	if ward_selected():
		q.held = GREATER_COST.gold if greater_ward() else WARD_COST.gold
	if action in ["refill", "pack"]:
		q.additions = {}
		for kind: String in Balance.POTION_COSTS:
			var missing := Balance.POTION_MAX_STACK - potion_count(kind)
			q.additions[kind] = mini(3, missing) if action == "pack" else missing
			q.cost += q.additions[kind] * int(Balance.POTION_COSTS[kind])
		if data.medical_camp_stage < 1:
			q.reason = "NEED MED CAMP"
		elif q.cost == 0:
			q.reason = "BELT FULL"
	elif action in ["festival", "trim", "theme"]:
		q.count = int(data.campaign.get("festivals", 0))
		q.trim = int(data.campaign.get("festival_trim", 0))
		q.theme = int(data.campaign.get("festival_theme", 0))
		q.themes = Format.festival_themes(q.count)
		q.next_theme = Format.FESTIVAL_GOALS[q.themes] if q.themes < Format.FESTIVAL_GOALS.size() else 0
		q.wood = int(data.resources.wood)
		q.stone = int(data.resources.stone)
		q.stone_held = (GREATER_COST.stone if greater_ward() else WARD_COST.stone) if ward_selected() else 0
		if action == "festival":
			q.cost = FESTIVAL_COST
			if not region_data("demon_wastes").boss_defeated or wins <= q.count:
				q.reason = "WIN HARD RAID"
		elif action == "trim":
			if q.trim >= 3:
				q.reason = "MAX TRIM"
			elif q.trim >= q.count:
				q.reason = "SPONSOR FIRST"
			elif q.wood < FESTIVAL_WOOD or q.stone < FESTIVAL_STONE:
				q.reason = "NEED MATERIALS"
			elif q.stone < FESTIVAL_STONE + q.stone_held:
				q.reason = "WARD RESERVED"
		elif q.count == 0:
			q.reason = "SPONSOR FIRST"
	elif action == "trophy":
		q.cost = TROPHY_COST
		if not region_data("demon_wastes").boss_defeated or wins <= trophies:
			q.reason = "WIN HARD RAID"
	else:
		q.reason = "INVALID"
	if q.reason == "" and q.cost > 0 and q.gold < q.held + q.cost:
		q.reason = "WARD RESERVED" if q.gold >= q.cost else "NEED GOLD"
	q.ok = q.reason == ""
	return q

func buy_expedition_order(quote: Dictionary) -> bool:
	var q := expedition_quote(str(quote.get("action", "")))
	if not q.ok or q != quote:
		return false
	var candidate := data.duplicate(true)
	candidate.resources.gold -= q.cost
	if q.action in ["refill", "pack"]:
		for kind: String in Balance.POTION_COSTS:
			candidate.potions[kind] += q.additions[kind]
	elif q.action == "festival":
		candidate.campaign.festivals = q.count + 1
		if q.count == 0:
			candidate.campaign.festival_theme = 1
	elif q.action == "theme":
		candidate.campaign.festival_theme = (q.theme + 1) % (q.themes + 1)
	elif q.action == "trim":
		candidate.resources.wood -= FESTIVAL_WOOD
		candidate.resources.stone -= FESTIVAL_STONE
		candidate.campaign.festival_trim = q.trim + 1
	else:
		candidate.campaign.trophies = q.trophies + 1
	return _commit(candidate)

func trophy_title() -> String:
	var count := int(data.campaign.get("trophies", 0))
	if count >= 30:
		return "LEGEND +%d" % floori((count - 25) / 5.0)
	if count >= 25:
		return "WASTES LEGEND"
	if count >= 10:
		return "CHAMPION"
	if count >= 3:
		return "VETERAN"
	return "CHALLENGER" if count > 0 else "UNRANKED"

func buy_potion(kind: String) -> Dictionary:
	if not Balance.POTION_COSTS.has(kind):
		return {"ok": false, "reason": "Unknown potion"}
	var cur := potion_count(kind)
	if cur >= Balance.POTION_MAX_STACK:
		return {"ok": false, "reason": "Belt full"}
	var cost := int(Balance.POTION_COSTS.get(kind, 25))
	if int(data.resources.get("gold", 0)) < cost:
		return {"ok": false, "reason": "Need %dG" % cost}
	var candidate := data.duplicate(true)
	if not candidate.has("potions") or not candidate.potions is Dictionary:
		candidate["potions"] = Balance.POTION_START_STOCK.duplicate(true)
	if not candidate.has("materials") or not candidate.materials is Dictionary:
		candidate["materials"] = {}
	if not candidate.has("expedition_satchel") or not candidate.expedition_satchel is Dictionary:
		candidate["expedition_satchel"] = {}
	if not candidate.has("outbreak") or not candidate.outbreak is Dictionary:
		candidate["outbreak"] = {"gauge": 0, "active": false, "clears": 0}
	candidate.resources["gold"] = int(candidate.resources.get("gold", 0)) - cost
	candidate.potions[kind] = mini(Balance.POTION_MAX_STACK, int(candidate.potions.get(kind, 0)) + 1)
	if not _commit(candidate):
		return {"ok": false, "reason": "Save failed"}
	return {"ok": true, "count": potion_count(kind), "gold": int(data.resources.get("gold", 0))}

func consume_potion(kind: String) -> bool:
	if not Balance.POTION_COSTS.has(kind):
		return false
	var cur := potion_count(kind)
	if cur <= 0:
		return false
	var candidate := data.duplicate(true)
	if not candidate.has("potions") or not candidate.potions is Dictionary:
		return false
	candidate.potions[kind] = maxi(0, cur - 1)
	return _commit(candidate)

func grant_combat_hit_mana(char_id: String, is_crit := false, is_finisher := false, is_skill := false) -> int:
	# A signature spends mana once. Its damage never earns basic attack rewards.
	if is_skill:
		return 0
	if not data.characters.has(char_id):
		return 0
	var c: Dictionary = data.characters[char_id]
	if int(c.get("hp", 0)) <= 0 or bool(c.get("status", {}).get("incapacitated", false)):
		return 0
	var amt := Balance.Abilities.hit_mana(str(c.class_id), is_crit, is_finisher)
	return gain_mana(char_id, amt)

func damage_character_detailed(char_id: String, raw: int, damage_type := "physical", extra_ctx: Dictionary = {}) -> Dictionary:
	if not data.characters.has(char_id):
		return {"final_damage": 0, "crit": false, "shield_absorbed": 0, "remaining_shield": int(extra_ctx.get("defender_shield", 0)), "reduced": false}
	var c: Dictionary = data.characters[char_id]
	var st := character_stats(char_id)
	var ctx := {
		"raw_override": float(raw),
		"attacker_stats": extra_ctx.get("attacker_stats", {}),
		"defender_stats": st,
		"damage_type": damage_type,
		"can_crit": bool(extra_ctx.get("can_crit", false)),
		"is_enemy_attack": bool(extra_ctx.get("is_enemy_attack", false)),
		"skill_coeff": float(extra_ctx.get("skill_coeff", 1.0)),
		"flat_shred": float(extra_ctx.get("flat_shred", 0.0)),
		"armor_pen": float(extra_ctx.get("armor_pen", 0.0)),
		"magic_pen": float(extra_ctx.get("magic_pen", 0.0)),
		"defender_shield": int(extra_ctx.get("defender_shield", 0)),
		"defender_immune": bool(extra_ctx.get("defender_immune", false)),
		"dmg_taken_mult": float(extra_ctx.get("dmg_taken_mult", 1.0)),
		"attack_tag": str(extra_ctx.get("attack_tag", ""))
	}
	var res: Dictionary = Combat.resolve_hit(ctx, _rng)
	var dealt := int(res.final_damage)
	var absorbed := int(res.get("shield_absorbed", 0))
	var changed := false
	if dealt > 0:
		c.hp = maxi(0, int(c.hp) - dealt)
		if int(c.hp) <= 0:
			c.status.incapacitated = true
		changed = true
	if int(c.hp) > 0 and (dealt > 0 or absorbed > 0) and not bool(extra_ctx.get("periodic", false)):
		var mp_taken := Balance.Abilities.defend_mana(str(c.class_id), bool(extra_ctx.get("holds_line", extra_ctx.get("ranged_guard", false))))
		if mp_taken > 0:
			var max_mp := maxi(1, int(c.get("max_mp", 80)))
			var cur_mp := clampi(int(c.get("mp", 0)), 0, max_mp)
			if cur_mp < max_mp:
				c.mp = mini(max_mp, cur_mp + mp_taken)
				changed = true
	if changed:
		state_changed.emit()
	return res

func damage_character(char_id: String, raw: int, damage_type := "physical", extra_ctx: Dictionary = {}) -> int:
	return int(damage_character_detailed(char_id, raw, damage_type, extra_ctx).get("final_damage", 0))

func heal_character(char_id: String, amount: int) -> int:
	if amount <= 0 or not data.characters.has(char_id) or wipe_due() or not _pending_settlement.is_empty():
		return 0
	var c: Dictionary = data.characters[char_id]
	var before := int(c.hp)
	var max_hp := int(c.max_hp)
	c.hp = mini(max_hp, before + amount)
	var gained := int(c.hp) - before
	_update_recovery(c)
	if gained > 0 or not bool(c.status.get("incapacitated", false)):
		state_changed.emit()
	return gained

# Level-up healing can cross the revive threshold before town regeneration runs.
func _sync_town_recovery(snapshot: Dictionary) -> void:
	if snapshot.get("phase") != "safe" or snapshot.get("world", {}).get("active_world") != "town":
		return
	for c in snapshot.characters.values():
		if c is Dictionary and c.get("status") is Dictionary and c.status.get("incapacitated", false):
			_update_recovery(c)

func _update_recovery(c: Dictionary) -> void:
	var max_hp := int(c.max_hp)
	var revive_threshold := int(ceil(float(max_hp) * Balance.INCAP_REVIVE_HP_RATIO))
	if bool(c.status.get("incapacitated", false)) and int(c.hp) >= revive_threshold:
		c.status.incapacitated = false
	if bool(c.status.get("in_med_bed", false)) and int(c.hp) >= max_hp:
		c.status.in_med_bed = false

func set_lead_x(x: float) -> void:
	data.lead_x = clampf(x, 0.0, Format.MAX_WORLD_X)

func respawn_party_after_wipe() -> bool:
	if is_in_expedition():
		var res := return_to_town(true)
		return bool(res.get("ok", false))
	var next := data.duplicate(true)
	next.phase = "safe"
	for pid: String in next.projects:
		next.projects[pid].raid_eligible = false
	for cid_v: Variant in next.characters:
		next.characters[cid_v].status.training_raid_eligible = false
	for bid_v: Variant in next.get("buildings", {}):
		var b: Dictionary = next.buildings[bid_v]
		if str(b.get("type", "")) == "barracks" and b.get("service") is Dictionary:
			b.service.raid_eligible = false
	var med_pid := building_plot("medical_camp")
	var med_x := float(Balance.PLOT_SPECS.get(med_pid, {}).get("x", 648.0)) if not med_pid.is_empty() else 648.0
	next.lead_x = med_x if int(next.medical_camp_stage) >= 1 else 136.0
	var pct := 0.85 if int(next.medical_camp_stage) >= 1 else 0.65
	for cid: String in active_party_ids():
		var c: Dictionary = next.characters[cid]
		c.hp = maxi(1, int(round(float(int(c.max_hp)) * pct)))
		c.mp = maxi(0, int(round(float(maxi(1, int(c.get("max_mp", 80)))) * pct)))
		c.status.incapacitated = false
		c.status.in_med_bed = false
	return _commit(next)

# =============================================================================
# INDIVIDUAL COMBAT ROLLS & GOLD MULTIPLIER
# =============================================================================
func roll_character_attack(char_id: String, force_crit := -1, skill_coeff := 1.0, damage_type_override := "", extra_ctx: Dictionary = {}) -> Dictionary:
	var c := character(char_id)
	if c.is_empty():
		return {"damage": 1, "raw_post_crit": 1.0, "crit": false, "damage_type": "physical", "armor_pen": 0.0, "magic_pen": 0.0}
	var st := character_stats(char_id)
	var is_magic := str(c.class_id) == "mage"
	var dtype := ("magic" if is_magic else "physical") if damage_type_override.is_empty() else damage_type_override
	var res: Dictionary = Combat.resolve_hit({
		"attacker_stats": st,
		"defender_stats": {"armor": 0, "mres": 0},
		"damage_type": dtype,
		"stat_source": "mpow" if is_magic else "patk",
		"skill_coeff": skill_coeff,
		"can_crit": true,
		"force_crit": force_crit,
		"crit_miss_streak": crit_miss_streak(char_id),
		"bonus_crit_chance": float(extra_ctx.get("bonus_crit_chance", 0.0)),
		"apply_variance": bool(extra_ctx.get("apply_variance", false))
	}, _rng)
	if force_crit == -1 and float(res.effective_crit_chance) > 0.0:
		_update_crit_streak(char_id, bool(res.crit))
	return {
		"damage": int(res.final_damage),
		"raw_pre_crit": float(res.raw_pre_crit),
		"crit_multiplier": float(res.crit_multiplier),
		"effective_crit_chance": float(res.effective_crit_chance),
		"raw_post_crit": float(res.raw_post_crit),
		"crit": bool(res.crit),
		"damage_type": str(res.damage_type),
		"armor_pen": float(st.get("armor_pen", 0.0)) if dtype == "physical" else 0.0,
		"magic_pen": float(st.get("magic_pen", 0.0)) if dtype == "magic" else 0.0,
		"signatures": st.get("signatures", []).duplicate(),
		"skill_coeff": skill_coeff
	}

func resolve_character_hit(char_id: String, defender_stats: Dictionary, skill_coeff := 1.0, force_crit := -1, damage_type_override := "", extra_ctx: Dictionary = {}) -> Dictionary:
	var c := character(char_id)
	if c.is_empty():
		return Combat.resolve_hit({"raw_override": 1.0, "defender_stats": defender_stats, "can_crit": false}, _rng)
	var st := character_stats(char_id)
	var is_magic := str(c.class_id) == "mage"
	var dtype := ("magic" if is_magic else "physical") if damage_type_override.is_empty() else damage_type_override
	var ctx := {
		"attacker_stats": st,
		"defender_stats": defender_stats,
		"damage_type": dtype,
		"stat_source": "mpow" if is_magic else "patk",
		"skill_coeff": skill_coeff,
		"can_crit": true,
		"allow_true_crit": bool(extra_ctx.get("allow_true_crit", false)),
		"force_crit": force_crit,
		"crit_miss_streak": crit_miss_streak(char_id),
		"bonus_crit_chance": float(extra_ctx.get("bonus_crit_chance", 0.0)),
		"flat_shred": float(extra_ctx.get("flat_shred", 0.0)),
		"apply_variance": bool(extra_ctx.get("apply_variance", false)),
		"defender_shield": int(extra_ctx.get("defender_shield", 0)),
		"defender_immune": bool(extra_ctx.get("defender_immune", false)),
		"damage_dealt_mult": float(extra_ctx.get("damage_dealt_mult", 1.0)),
		"defender_hp_ratio": float(extra_ctx.get("defender_hp_ratio", 1.0)),
		"dmg_taken_mult": float(extra_ctx.get("dmg_taken_mult", 1.0))
	}
	var res := Combat.resolve_hit(ctx, _rng)
	if force_crit == -1 and float(res.effective_crit_chance) > 0.0:
		_update_crit_streak(char_id, bool(res.crit))
	return res

func gold_multiplier() -> float:
	return Balance.TOWN_HALL_GOLD_MULT if int(data.town_hall_stage) >= 1 else 1.0

# Use the same payout and rounding for the portal preview and settlement.
func clear_gold_for(spec: Dictionary) -> int:
	return floori(int(spec.clear_gold) * gold_multiplier())

func total_kills() -> int:
	return int(data.kills.goblin) + int(data.kills.orc) + int(data.kills.blood_monster) + int(data.kills.demon)

# =============================================================================
# DUNGEON STAGE UNLOCKS, OBJECTIVES & RESERVATIONS
# =============================================================================
func _compute_unlocked_stage(d: Dictionary) -> int:
	var unlocked := clampi(int(d.get("highest_dungeon_unlocked", 1)), 1, Balance.MAX_STAGE_ID)
	var cleared := maxi(0, int(d.get("highest_dungeon_cleared", 0)))
	var lv := Stats.highest_trained_level(d)
	var gear := int(d.workshop.milestone)
	var hall := int(d.town_hall_stage)
	var brks := int(d.barracks_stage)
	var med := int(d.medical_camp_stage)

	if unlocked < 2 and cleared >= 1 and (gear >= 1 or lv >= 3):
		unlocked = 2
	if unlocked >= 2 and unlocked < 3 and cleared >= 2 and (hall >= 1 or gear >= 3 or lv >= 6):
		unlocked = 3
	if unlocked >= 3 and unlocked < 4 and cleared >= 3 and (brks >= 1 or med >= 1 or gear >= 5):
		unlocked = 4
	if unlocked >= 4 and cleared >= unlocked and unlocked < Balance.MAX_STAGE_ID:
		unlocked = mini(Balance.MAX_STAGE_ID, cleared + 1)
	return unlocked

func next_unlock_hint() -> String:
	var unlocked := int(data.highest_dungeon_unlocked)
	var cleared := int(data.highest_dungeon_cleared)
	if unlocked == 1:
		return "CLR D1 + +1/LV3" if cleared < 1 else "ENHANCE +1 OR LV3"
	if unlocked == 2:
		return "CLR D2 + HALL/+3" if cleared < 2 else "HALL/+3/LV6: D3"
	if unlocked == 3:
		return "CLR D3 + BRKS/MED" if cleared < 3 else "BRKS/MED/+5: D4"
	return "CLR %s FOR +1" % Balance.stage_tag(unlocked)

func select_dungeon(stage_id: int) -> bool:
	if not is_safe_phase() or not is_in_town():
		return false
	var clamped := clampi(stage_id, 1, int(data.highest_dungeon_unlocked))
	if clamped != stage_id:
		return false
	var next := data.duplicate(true)
	next.selected_dungeon = clamped
	next.wave = clamped
	var rid := ExpCatalog.region_id_for_legacy_stage(clamped)
	if is_region_unlocked(rid):
		next.world.region_id = rid
		next.world.stage_index = 1
		next.world.erase("hard_rematch")
		next.world.erase("ward_requested")
		next.world.erase("greater_ward")
	return _commit(next)

func select_expedition_region(region_id: String, stage_index := 1) -> bool:
	if not is_safe_phase() or not is_in_town() or not can_select_stage(region_id, stage_index):
		return false
	var rspec: Dictionary = ExpCatalog.region_spec(region_id)
	var next := data.duplicate(true)
	if region_id != selected_region_id() or stage_index != selected_stage_index():
		next.world.erase("hard_rematch")
		next.world.erase("ward_requested")
		next.world.erase("greater_ward")
	next.world.region_id = region_id
	next.world.stage_index = stage_index
	var leg := clampi(int(rspec.legacy_stage_id), 1, int(next.highest_dungeon_unlocked))
	next.selected_dungeon = leg
	next.wave = leg
	return _commit(next)

func set_expedition_objective(obj_id: String) -> bool:
	if obj_id not in ExpCatalog.OBJECTIVE_ORDER or is_dungeon_phase():
		return false
	if expedition_objective() == obj_id:
		return true
	var next := data.duplicate(true)
	next.world.objective = obj_id
	return _commit(next)

func departure_stage(region_id: String, stage_index: int) -> int:
	if stage_index != -1:
		return stage_index
	return selected_stage_index() if region_id == selected_region_id() else 1

func can_enter_expedition(region_id := "", stage_index := -1) -> bool:
	if not is_in_town() or not is_safe_phase() or not any_active_alive() or not pending_outcome().is_empty():
		return false
	var rid := selected_region_id() if region_id.is_empty() else region_id
	var stage := departure_stage(rid, stage_index)
	# Do not silently discard a promised ward when another purchase spent its funds.
	if ward_selected() and rid == selected_region_id() and stage == selected_stage_index() and not is_outbreak_ready() and not can_pay_ward():
		return false
	return can_select_stage(rid, stage)

func enter_expedition(region_id := "", stage_index := -1, objective := "") -> Dictionary:
	var rid := selected_region_id() if region_id.is_empty() else region_id
	if not can_enter_expedition(rid, stage_index):
		return {"ok": false}
	var rspec: Dictionary = ExpCatalog.region_spec(rid)
	var sidx := departure_stage(rid, stage_index)
	var next := data.duplicate(true)
	next.phase = "safe"
	if rid != selected_region_id() or sidx != selected_stage_index() or is_outbreak_ready():
		next.world.erase("hard_rematch")
		next.world.erase("ward_requested")
		next.world.erase("greater_ward")
	next.world.active_world = "expedition"
	next.world.substate = "expedition_explore"
	next.world.region_id = rid
	next.world.stage_index = sidx
	if not objective.is_empty() and objective in ExpCatalog.OBJECTIVE_ORDER:
		next.world.objective = objective
	next.world.pending_return_clears = 0
	next.expedition_cargo = Format.fresh_cargo()
	var leg := clampi(int(rspec.legacy_stage_id), 1, int(next.highest_dungeon_unlocked))
	next.selected_dungeon = leg
	next.wave = leg
	next.lead_x = ExpCatalog.EXPEDITION_SPAWN_X
	for cid: String in active_party_ids():
		next.characters[cid].status.in_med_bed = false
	if not _commit(next):
		return {"ok": false}
	return {"ok": true, "region_id": rid, "stage_index": sidx, "objective": expedition_objective()}

func return_to_town(is_wipe := false, expected_id := -1) -> Dictionary:
	if not is_in_expedition() or (expected_id >= 0 and expected_id != encounter_id()):
		return {"ok": false}
	if not _pending_settlement.is_empty():
		return _retry_outcome("return")
	is_wipe = is_wipe or wipe_due()
	if read_only:
		return {"ok": false}
	var next := data.duplicate(true)
	# 1. Cargo Transfer (100% on manual/victory return; 50% rounded down per resource on party wipe; zeroed atomically!)
	var cw := int(next.expedition_cargo.get("wood", 0))
	var cs := int(next.expedition_cargo.get("stone", 0))
	var tw := int(cw / 2) if is_wipe else cw
	var ts := int(cs / 2) if is_wipe else cs
	next.resources.wood = mini(100000000, int(next.resources.wood) + tw)
	next.resources.stone = mini(100000000, int(next.resources.stone) + ts)
	next.expedition_cargo = Format.fresh_cargo()
	var transferred_mats: Dictionary = {}
	var sat: Dictionary = next.get("expedition_satchel", {})
	if not next.has("materials") or not next.materials is Dictionary:
		next["materials"] = {}
	for mid_v: Variant in sat:
		var mid := str(mid_v)
		var qty := int(sat[mid_v])
		var keep := int(qty / 2) if is_wipe else qty
		if keep > 0:
			next.materials[mid] = mini(9999, int(next.materials.get(mid, 0)) + keep)
			transferred_mats[mid] = keep
	next.expedition_satchel = {}
	if next.has("outbreak") and next.outbreak is Dictionary:
		next.outbreak["active"] = false

	# 2. Switch world back to Town HQ & clear any active encounter eligibility
	next.phase = "safe"
	next.world.active_world = "town"
	next.world.erase("hard_rematch")
	next.world.erase("ward_requested")
	next.world.erase("greater_ward")
	next.world.substate = "town_safe"
	var banked_total := int(next.world.get("pending_return_clears", 0))
	next.world.pending_return_clears = 0

	# 3. Apply banked construction clears (ONLY upon returning to Town!)
	var completed_buildings: Array[String] = []
	for pid: String in next.projects.keys():
		var p: Dictionary = next.projects[pid]
		p.raid_eligible = false
		var b_clrs := int(p.get("banked_clears", 0))
		p.banked_clears = 0
		if b_clrs > 0 and str(p.get("status", "")) == "under_construction":
			p.clears_done = mini(int(p.clears_required), int(p.clears_done) + b_clrs)
			if int(p.clears_done) >= int(p.clears_required):
				var bkey := str(p.building)
				_apply_completed_building(next, bkey, pid, str(p.get("building_id", "")))
				next.projects.erase(pid)
				completed_buildings.append(bkey)

	# 4. Apply banked Barracks training clears independently per Barracks instance (ONLY upon returning to Town!)
	var graduated_ids: Array[String] = _apply_barracks_return_clears(next)

	# 5. Apply banked Tavern visitor arrival progress (ONLY upon returning to Town!)
	var arrived_visitors: Array[Dictionary] = []
	if banked_total > 0 and int(next.tavern_stage) >= 1:
		for _k: int in banked_total:
			var vis := _try_spawn_tavern_visitor(next)
			if not vis.is_empty():
				arrived_visitors.append(vis)
	var wares_refreshed := false
	if banked_total > 0 and int(next.smithy_stage) >= 1:
		for _k: int in banked_total:
			if _advance_wares_clear(next):
				wares_refreshed = true

	# 6. Position heroes in Town & preserve HP (or revive at Medical Camp/Cottage on wipe)
	if is_wipe:
		var med_pid := building_plot("medical_camp")
		var med_x := float(Balance.PLOT_SPECS.get(med_pid, {}).get("x", 648.0)) if not med_pid.is_empty() else 648.0
		next.lead_x = med_x if int(next.medical_camp_stage) >= 1 else 136.0
		var pct := 0.85 if int(next.medical_camp_stage) >= 1 else 0.65
		for cid: String in active_party_ids():
			var c: Dictionary = next.characters[cid]
			c.hp = maxi(1, int(round(float(int(c.max_hp)) * pct)))
			c.status.incapacitated = false
			c.status.in_med_bed = false
	else:
		next.lead_x = ExpCatalog.TOWN_PORTAL_STAND_X
		for cid_v: Variant in next.get("active_party", []):
			var cid := str(cid_v)
			if next.characters.has(cid) and int(next.characters[cid].hp) <= 0:
				next.characters[cid].hp = 1
				next.characters[cid].status.incapacitated = true

	return _settle("return", next, {
		"ok": true,
		"is_wipe": is_wipe,
		"transferred": {"wood": tw, "stone": ts},
		"transferred_materials": transferred_mats,
		"lost": {"wood": cw - tw, "stone": cs - ts},
		"applied_clears": banked_total,
		"completed_buildings": completed_buildings,
		"graduated_ids": graduated_ids,
		"arrived_visitors": arrived_visitors,
		"wares_refreshed": wares_refreshed
	})

func _try_spawn_tavern_visitor(next: Dictionary) -> Dictionary:
	if int(next.tavern_stage) < 1:
		return {}
	var v_cap := Balance.tavern_visitor_cap(int(next.tavern_stage))
	var v_need := Balance.tavern_clears_per_visitor(int(next.tavern_stage))
	next.tavern_clear_counter = mini(v_need, int(next.tavern_clear_counter) + 1)
	if int(next.tavern_clear_counter) >= v_need and next.tavern_visitors.size() < v_cap:
		var used_names: Array = []
		for cid_v: Variant in next.characters:
			used_names.append(str(next.characters[cid_v].get("name", "")))
		for tv: Variant in next.tavern_visitors:
			if tv is Dictionary:
				used_names.append(str(tv.get("name", "")))
		var seq := int(next.next_char_seq)
		next.next_char_seq = mini(1000000, seq + 1)
		var vid := "rec_%d" % seq
		var seed_val := seq * 7919 + int(next.dungeon_clears) * 104729 + 31337
		var vis: Dictionary = Gen.generate_civilian(vid, seed_val, used_names, next)
		if not vis.is_empty():
			next.tavern_visitors.append(vis)
			next.tavern_clear_counter = 0
			return vis
	return {}

func cycle_selected_dungeon(delta_step: int) -> bool:
	if not is_safe_phase():
		return false
	var max_u := int(data.highest_dungeon_unlocked)
	if max_u <= 1:
		return false
	var cur := int(data.selected_dungeon)
	var target := ((cur - 1 + delta_step) % max_u + max_u) % max_u + 1
	return select_dungeon(target)

# =============================================================================
# PHASE D3: TAVERN VISITORS, RECRUITMENT, BARRACKS TRAINING & ROSTER SWAPPING
# =============================================================================
func tavern_visitor_cap() -> int:
	return Balance.tavern_visitor_cap(int(data.tavern_stage))

func tavern_clears_required() -> int:
	return Balance.tavern_clears_per_visitor(int(data.tavern_stage))

func is_tavern_full() -> bool:
	var cap := tavern_visitor_cap()
	return cap > 0 and data.tavern_visitors.size() >= cap

func tavern_visitors() -> Array:
	return data.get("tavern_visitors", [])

func can_recruit_visitor(visitor_id: String) -> bool:
	if not is_in_town() or not is_safe_phase() or int(data.tavern_stage) < 1:
		return false
	if roster_count() >= roster_capacity() or roster_count() >= Balance.MAX_ROSTER_HARD_CAP:
		return false
	for v: Variant in data.tavern_visitors:
		if v is Dictionary and str(v.get("id", "")) == visitor_id:
			var cost := Balance.recruit_cost(str(v.get("rarity", "normal")))
			return int(data.resources.gold) >= cost
	return false

func recruit_visitor(visitor_id: String) -> Dictionary:
	if not can_recruit_visitor(visitor_id):
		return {"ok": false}
	var next := data.duplicate(true)
	var picked: Dictionary = {}
	var picked_idx := -1
	for i: int in next.tavern_visitors.size():
		var v: Variant = next.tavern_visitors[i]
		if v is Dictionary and str(v.get("id", "")) == visitor_id:
			picked = (v as Dictionary).duplicate(true)
			picked_idx = i
			break
	if picked_idx < 0:
		return {"ok": false}
	var cost := Balance.recruit_cost(str(picked.get("rarity", "normal")))
	next.resources.gold = int(next.resources.gold) - cost
	next.tavern_visitors.remove_at(picked_idx)
	picked.assignment = "reserve"
	picked.party_slot = -1
	picked.origin = "recruit"
	next.characters[visitor_id] = picked
	if not _commit(next):
		return {"ok": false}
	return {"ok": true, "char_id": visitor_id, "cost": cost, "character": character(visitor_id)}

func dismiss_visitor(visitor_id: String) -> bool:
	if not is_in_town() or not is_safe_phase() or int(data.tavern_stage) < 1:
		return false
	var next := data.duplicate(true)
	var found := -1
	for i: int in next.tavern_visitors.size():
		var v: Variant = next.tavern_visitors[i]
		if v is Dictionary and str(v.get("id", "")) == visitor_id:
			found = i
			break
	if found < 0:
		return false
	next.tavern_visitors.remove_at(found)
	return _commit(next)

func training_character_ids() -> Array[String]:
	var out: Array[String] = []
	for cid: String in all_character_ids():
		if str(character(cid).get("assignment", "")) == "training":
			out.append(cid)
	return out

func total_training_capacity() -> int:
	return built_building_count("barracks") * Balance.BARRACKS_SLOTS_PER_BUILDING

func barracks_slot_info(barracks_id: String) -> Dictionary:
	var b := building_instance(barracks_id)
	if b.is_empty() or str(b.get("type", "")) != "barracks":
		return {}
	return b.get("service", {})

func first_free_barracks_id() -> String:
	for b: Dictionary in buildings_of_type("barracks"):
		if int(b.get("stage", 0)) >= 1:
			var svc: Dictionary = b.get("service", {})
			if str(svc.get("trainee_id", "")).is_empty():
				return str(b.get("id", ""))
	return ""

func trainable_civilian_ids() -> Array[String]:
	var out: Array[String] = []
	for cid: String in all_character_ids():
		var c := character(cid)
		if str(c.get("class_id", "")) == "civilian" and str(c.get("assignment", "")) == "reserve" and not bool(c.get("status", {}).get("in_med_bed", false)):
			out.append(cid)
	return out

func can_start_training(char_id: String, target_class: String, barracks_id := "") -> bool:
	if not is_in_town() or not is_safe_phase() or built_building_count("barracks") < 1:
		return false
	if target_class not in Balance.Abilities.LOADOUTS:
		return false
	var target_bid := barracks_id if not barracks_id.is_empty() else first_free_barracks_id()
	if target_bid.is_empty():
		return false
	var b := building_instance(target_bid)
	if b.is_empty() or str(b.get("type", "")) != "barracks" or int(b.get("stage", 0)) < 1:
		return false
	var svc: Dictionary = b.get("service", {})
	if not str(svc.get("trainee_id", "")).is_empty():
		return false
	if int(data.resources.gold) < Balance.BARRACKS_TRAIN_GOLD:
		return false
	var c := character(char_id)
	if c.is_empty():
		return false
	return str(c.get("class_id", "")) == "civilian" and str(c.get("assignment", "")) == "reserve" and not bool(c.get("status", {}).get("in_med_bed", false))

func start_training(char_id: String, target_class: String, barracks_id := "") -> bool:
	var target_bid := barracks_id if not barracks_id.is_empty() else first_free_barracks_id()
	if not can_start_training(char_id, target_class, target_bid):
		return false
	var next := data.duplicate(true)
	next.resources.gold = int(next.resources.gold) - Balance.BARRACKS_TRAIN_GOLD
	var c: Dictionary = next.characters[char_id]
	c.assignment = "training"
	c.party_slot = -1
	c.status.training_building_id = target_bid
	c.status.training_target_class = target_class
	c.status.training_clears_done = 0
	c.status.training_clears_required = Balance.BARRACKS_TRAIN_CLEARS
	c.status.training_raid_eligible = false
	c.status.training_banked_clears = 0
	var svc: Dictionary = next.buildings[target_bid].service
	svc.trainee_id = char_id
	svc.target_class = target_class
	svc.clears_done = 0
	svc.clears_required = Balance.BARRACKS_TRAIN_CLEARS
	svc.raid_eligible = false
	svc.banked_clears = 0
	return _commit(next)

func _graduate_trainee_in_barracks(next: Dictionary, bid: String, cid: String) -> bool:
	if not next.characters.has(cid):
		if next.buildings.has(bid):
			next.buildings[bid].service = Format.fresh_barracks_service()
		return false
	var c: Dictionary = next.characters[cid]
	var target_cls := str(c.status.get("training_target_class", "paladin"))
	if next.buildings.has(bid):
		var b_cls := str(next.buildings[bid].service.get("target_class", ""))
		if not b_cls.is_empty():
			target_cls = b_cls
		next.buildings[bid].service = Format.fresh_barracks_service()
	if target_cls in Balance.Abilities.LOADOUTS:
		c.class_id = target_cls
		# Grant free protected T0 Starter Armor to newly graduated recruits (replaces F1 bridge!)
		if str(c.equipment.get("armor", "")).is_empty():
			var st_tpl := Equip.starter_armor_template_for(target_cls)
			if not st_tpl.is_empty():
				var st_uid := _allocate_uid(next)
				next.inventory.items[st_uid] = Equip.make_instance(st_uid, st_tpl, cid, "starter", cid)
				c.equipment.armor = st_uid
	c.assignment = "reserve"
	c.party_slot = -1
	c.status.training_building_id = ""
	c.status.training_target_class = ""
	c.status.training_clears_done = 0
	c.status.training_clears_required = 0
	c.status.training_raid_eligible = false
	c.status.training_banked_clears = 0
	var new_st: Dictionary = Stats.compute(c, next)
	c.max_hp = int(new_st.max_hp)
	c.hp = c.max_hp
	return true

func _apply_barracks_return_clears(next: Dictionary) -> Array[String]:
	var graduated_ids: Array[String] = []
	var handled_chars: Dictionary = {}
	for bid_v: Variant in next.get("buildings", {}).keys():
		var b: Dictionary = next.buildings[bid_v]
		if str(b.get("type", "")) != "barracks" or not b.get("service") is Dictionary:
			continue
		var svc: Dictionary = b.service
		svc.raid_eligible = false
		var tid := str(svc.get("trainee_id", ""))
		var tb := int(svc.get("banked_clears", 0))
		svc.banked_clears = 0
		if tid.is_empty() or not next.characters.has(tid):
			continue
		handled_chars[tid] = true
		var c: Dictionary = next.characters[tid]
		c.status.training_raid_eligible = false
		c.status.training_banked_clears = 0
		if tb > 0 and str(c.get("assignment", "")) == "training":
			svc.clears_done = int(svc.get("clears_done", 0)) + tb
			c.status.training_clears_done = int(svc.clears_done)
			var req := maxi(1, int(svc.get("clears_required", Balance.BARRACKS_TRAIN_CLEARS)))
			if int(svc.clears_done) >= req:
				if _graduate_trainee_in_barracks(next, str(bid_v), tid):
					graduated_ids.append(tid)
	for cid_v: Variant in next.characters:
		var cid := str(cid_v)
		if handled_chars.has(cid):
			continue
		var c: Dictionary = next.characters[cid]
		c.status.training_raid_eligible = false
		c.status.training_banked_clears = 0
	return graduated_ids

func reserve_character_ids() -> Array[String]:
	var out: Array[String] = []
	var active := active_party_ids()
	for cid: String in all_character_ids():
		if not (cid in active):
			out.append(cid)
	return out

func support_partner(cid: String) -> String:
	var pair: Array = data.get("support_pair", [])
	if pair.size() != 2 or cid not in pair:
		return ""
	return pair[1] if pair[0] == cid else pair[0]

func set_support_pair(pair: Array) -> bool:
	if not is_in_town() or not is_safe_phase() or read_only or not pending_outcome().is_empty() or not Format.valid_support_pair(data, pair):
		return false
	var next := data.duplicate(true)
	if pair.is_empty():
		next.erase("support_pair")
	else:
		next.support_pair = pair.duplicate()
	return _commit(next)

func can_swap_into_party(reserve_id: String, active_slot_idx: int) -> bool:
	if not is_in_town() or not is_safe_phase():
		return false
	if active_slot_idx < 0 or active_slot_idx >= Balance.MAX_ACTIVE_PARTY:
		return false
	if reserve_id in active_party_ids():
		return false
	var c := character(reserve_id)
	if c.is_empty():
		return false
	if str(c.get("assignment", "")) != "reserve":
		return false
	if bool(c.get("status", {}).get("in_med_bed", false)) or bool(c.get("status", {}).get("incapacitated", false)):
		return false
	return int(c.get("hp", 0)) > 0

func swap_party_member(reserve_id: String, active_slot_idx: int) -> bool:
	if not can_swap_into_party(reserve_id, active_slot_idx):
		return false
	var next := data.duplicate(true)
	var ap: Array = next.active_party
	if active_slot_idx < ap.size():
		var out_id := str(ap[active_slot_idx])
		if out_id == next.get("preferred_guard", ""):
			next.erase("preferred_guard")
		if out_id in next.get("support_pair", []):
			next.erase("support_pair")
		if next.characters.has(out_id):
			next.characters[out_id].assignment = "reserve"
			next.characters[out_id].party_slot = -1
		ap[active_slot_idx] = reserve_id
		next.characters[reserve_id].assignment = "active_party"
		next.characters[reserve_id].party_slot = active_slot_idx
	else:
		ap.append(reserve_id)
		next.characters[reserve_id].assignment = "active_party"
		next.characters[reserve_id].party_slot = ap.size() - 1
	return _commit(next)

func remove_from_party(char_id: String) -> bool:
	if not is_in_town() or not is_safe_phase() or active_party_ids().size() <= 1:
		return false
	var idx := active_party_ids().find(char_id)
	if idx < 0:
		return false
	var next := data.duplicate(true)
	next.active_party.remove_at(idx)
	if char_id == next.get("preferred_guard", ""):
		next.erase("preferred_guard")
	if char_id in next.get("support_pair", []):
		next.erase("support_pair")
	if next.characters.has(char_id):
		next.characters[char_id].assignment = "reserve"
		next.characters[char_id].party_slot = -1
	for i: int in next.active_party.size():
		var cid := str(next.active_party[i])
		if next.characters.has(cid):
			next.characters[cid].party_slot = i
	return _commit(next)

func _cost_for_dict(d: Dictionary, bkey: String, plot_id := "") -> Dictionary:
	var cur_st := 0
	if not plot_id.is_empty() and d.get("buildings") is Dictionary:
		for bid_v: Variant in d.buildings:
			var b: Dictionary = d.buildings[bid_v]
			if str(b.get("plot_id", "")) == plot_id and str(b.get("type", "")) == bkey:
				cur_st = int(b.get("stage", 0))
				break
	elif bkey == "cottage":
		cur_st = int(d.get("cottage_stage", 0))
	elif bkey == "tavern":
		cur_st = int(d.get("tavern_stage", 0))
	return cost_for_stage(bkey, cur_st)

func compute_objective(d: Dictionary) -> Dictionary:
	var projs: Dictionary = d.get("projects", {})
	var unpaid_w := 0
	var unpaid_s := 0
	var unpaid_g := 0
	var primary_pid := ""
	var primary_bkey := ""

	for pid: String in Format.PLOT_KEYS:
		if not projs.has(pid):
			continue
		var p: Dictionary = projs[pid]
		if str(p.get("status", "")) == "approved" and not bool(p.get("cost_paid", false)):
			var bkey := str(p.building)
			var c := _cost_for_dict(d, bkey, pid)
			unpaid_w += int(c.get("wood", 0))
			unpaid_s += int(c.get("stone", 0))
			unpaid_g += int(c.get("gold", 0))
			if primary_pid.is_empty():
				primary_pid = pid
				primary_bkey = bkey

	if not primary_pid.is_empty():
		var title := str(Balance.BUILDING_META.get(primary_bkey, {}).get("label", primary_bkey.to_upper()))
		var mw := maxi(0, unpaid_w - int(d.resources.wood))
		var ms := maxi(0, unpaid_s - int(d.resources.stone))
		var mg := maxi(0, unpaid_g - int(d.resources.gold))
		var total_cost := {"wood": unpaid_w, "stone": unpaid_s, "gold": unpaid_g}
		var oid := "project:%s" % primary_bkey
		if mw > 0:
			return {"id": oid, "kind": primary_bkey, "building": primary_bkey, "plot_id": primary_pid, "label": "NEED %dW: %s" % [mw, title], "need": "wood", "cost": total_cost, "missing_wood": mw, "missing_stone": ms, "missing_gold": mg}
		if ms > 0:
			return {"id": oid, "kind": primary_bkey, "building": primary_bkey, "plot_id": primary_pid, "label": "NEED %dS: %s" % [ms, title], "need": "stone", "cost": total_cost, "missing_wood": mw, "missing_stone": ms, "missing_gold": mg}
		if mg > 0:
			return {"id": oid, "kind": primary_bkey, "building": primary_bkey, "plot_id": primary_pid, "label": "RAID %dG: %s" % [mg, title], "need": "gold", "cost": total_cost, "missing_wood": mw, "missing_stone": ms, "missing_gold": mg}
		return {"id": oid, "kind": primary_bkey, "building": primary_bkey, "plot_id": primary_pid, "label": "BREAK GROUND %s" % title, "need": "", "cost": total_cost, "missing_wood": 0, "missing_stone": 0, "missing_gold": 0}

	for pid: String in Format.PLOT_KEYS:
		if projs.has(pid) and str(projs[pid].get("status", "")) == "under_construction":
			var p: Dictionary = projs[pid]
			var bkey := str(p.building)
			var title := str(Balance.BUILDING_META.get(bkey, {}).get("label", bkey.to_upper()))
			return {"id": "construct:" + bkey, "kind": "construct", "building": "", "plot_id": pid, "label": "RAID %s %d/%d" % [title, int(p.clears_done), int(p.clears_required)], "need": "", "cost": {}, "missing_wood": 0, "missing_stone": 0, "missing_gold": 0}

	return {"id": "ready_dungeon", "kind": "ready", "building": "", "plot_id": "", "label": "BUILD OR RAID %s" % Balance.stage_tag(int(d.selected_dungeon)), "need": "", "cost": {}, "missing_wood": 0, "missing_stone": 0, "missing_gold": 0}

func next_safe_goal() -> Dictionary:
	return compute_objective(data)

func reserved_resources() -> Dictionary:
	var obj := compute_objective(data)
	var cost: Dictionary = obj.get("cost", {})
	return {
		"wood": int(cost.get("wood", 0)),
		"stone": int(cost.get("stone", 0)),
		"gold": int(cost.get("gold", 0))
	}

func can_auto_build(building_key: String) -> bool:
	for pid: String in data.projects:
		var p: Dictionary = data.projects[pid]
		if str(p.get("building", "")) == building_key and str(p.get("status", "")) == "approved" and not bool(p.get("cost_paid", false)):
			return can_break_ground(pid)
	return false

func next_dungeon_spec() -> Dictionary:
	return Balance.dungeon_stage(int(data.selected_dungeon))

func stage_clear_count(stage_id: int) -> int:
	return int(data.stage_clears.get(str(stage_id), 0))

# =============================================================================
# DUNGEON START / COMPLETE / ABORT & EQUAL ACTIVE-PARTY XP
# =============================================================================
const WARD_COST := {"gold": 1500, "stone": 20}
const WARD_ATK_PERCENT := 20
const GREATER_COST := {"gold": 2700, "stone": 30}

func greater_ward() -> bool:
	return ward_selected() and data.world.get("greater_ward", false)

func ward_discount() -> int:
	return 25 if greater_ward() else WARD_ATK_PERCENT

func ward_selected() -> bool:
	return data.world.get("ward_requested", false)

func can_pay_ward() -> bool:
	return _can_afford(GREATER_COST if greater_ward() else WARD_COST)

func set_rematch_ward(enabled: bool, greater := false) -> bool:
	if not can_choose_rematch() or (enabled and not _can_afford(GREATER_COST if greater else WARD_COST)):
		return false
	var next := data.duplicate(true)
	next.world.ward_requested = enabled
	if enabled and greater:
		next.world.greater_ward = true
	else:
		next.world.erase("greater_ward")
	return _commit(next)

func can_choose_rematch() -> bool:
	return is_in_town() and is_safe_phase() and not read_only and not is_outbreak_ready() and selected_region_id() == "demon_wastes" and selected_stage_index() == 5 and region_data("demon_wastes").boss_defeated and can_select_stage("demon_wastes", 5)

func set_hard_rematch(enabled: bool) -> bool:
	if not can_choose_rematch():
		return false
	var next := data.duplicate(true)
	next.world.hard_rematch = enabled
	return _commit(next)

# Six full postgame wins, then five points per win down to half.
func campaign_gold_percent() -> int:
	if not region_data("demon_wastes").get("boss_defeated", false):
		return 100
	return 100 - 5 * clampi(int(data.campaign.get("postgame_wins", 0)) - 5, 0, 10)

func campaign_spec(rid: String, stage: int, legacy: int, outbreak: bool) -> Dictionary:
	var spec := ExpCatalog.stage_spec(rid, stage, legacy, outbreak)
	var rate := campaign_gold_percent()
	if rate < 100:
		spec.clear_gold = floori(float(spec.clear_gold) * rate / 100.0)
		spec.gold_mult *= rate / 100.0
	if data.world.get("hard_rematch", false) and rid == "demon_wastes" and not outbreak and spec.is_boss_stage and region_data(rid).boss_defeated:
		spec.hp_mult *= 1.4
		spec.atk_mult *= 1.4
		spec.elite_times = [25.0, 50.0, 75.0]
		spec.clear_xp = roundi(float(spec.clear_xp) * 1.25)
		spec.tag += "+"
		spec.rematch = true
	return spec

func start_dungeon(force_outbreak := false) -> Dictionary:
	if not _pending_settlement.is_empty() or not is_safe_phase() or not any_active_alive():
		return {"ok": false}
	var in_exp := is_in_expedition()
	var stage_id := clampi(int(data.selected_dungeon), 1, int(data.highest_dungeon_unlocked))
	if in_exp and not can_select_stage(selected_region_id(), int(data.world.stage_index)):
		return {"ok": false, "reason": "locked_stage"}
	var ob := in_exp and force_outbreak and is_outbreak_ready()
	var spec := campaign_spec(selected_region_id(), selected_stage_index(), stage_id, ob) if in_exp else Balance.dungeon_stage(stage_id)
	var next := data.duplicate(true)
	# Charge once in the same write as combat entry. Abandoned departures are free.
	next.world.erase("ward_requested")
	next.world.erase("greater_ward")
	if ward_selected() and in_exp and not ob and selected_region_id() == "demon_wastes" and selected_stage_index() == 5 and region_data("demon_wastes").boss_defeated and can_pay_ward():
		_spend(next, GREATER_COST if greater_ward() else WARD_COST)
		spec.atk_mult *= 1.0 - ward_discount() / 100.0
		spec.ward = true
	next.phase = "dungeon"
	if str(next.world.get("active_world", "town")) == "expedition":
		next.world.substate = "expedition_combat"
	if not next.has("outbreak") or not next.outbreak is Dictionary:
		next["outbreak"] = {"gauge": 0, "active": false, "clears": 0}
	next.outbreak["active"] = ob
	if ob:
		next.outbreak["gauge"] = 0
	next.selected_dungeon = stage_id
	next.wave = stage_id
	# Pull active heroes out of Medical Camp beds & cap opener MP at 35% of one cast so heroes build into skills
	for cid: String in active_party_ids():
		next.characters[cid].status.in_med_bed = false
		var m_mp := skill_cost(cid)
		if m_mp <= 0:
			continue
		var open_cap := maxi(1, int(roundf(float(m_mp) * Balance.RAID_START_MP_RATIO)))
		next.characters[cid].mp = mini(int(next.characters[cid].get("mp", open_cap)), open_cap)
	for pid: String in next.projects:
		var p: Dictionary = next.projects[pid]
		p.raid_eligible = (str(p.get("status", "")) == "under_construction" and bool(p.get("cost_paid", false)))
	# Snapshot strict raid_eligible per Barracks instance (aborts/wipes never advance training!)
	for bid_v: Variant in next.get("buildings", {}):
		var b: Dictionary = next.buildings[bid_v]
		if str(b.get("type", "")) == "barracks" and b.get("service") is Dictionary:
			var svc: Dictionary = b.service
			var tid := str(svc.get("trainee_id", ""))
			var elig: bool = (not tid.is_empty() and next.characters.has(tid) and str(next.characters[tid].get("assignment", "")) == "training")
			svc.raid_eligible = elig
			if elig:
				next.characters[tid].status.training_raid_eligible = true
	for cid_v: Variant in next.characters:
		var c: Dictionary = next.characters[cid_v]
		if str(c.get("assignment", "")) != "training":
			c.status.training_raid_eligible = false
	if not _commit(next):
		return {"ok": false}
	_crit_streaks.clear()
	_contract_gain = contract_status().gain
	_contract_encounter = encounter_id()
	spec["ok"] = true
	spec["clear_id"] = encounter_id()
	return spec

func _apply_party_xp(next: Dictionary, base_xp: int) -> Array[String]:
	# Equal base combat XP to every active party member (0 to reserves), scaled additively per hero!
	var leveled_ids: Array[String] = []
	for cid_v: Variant in next.get("active_party", []):
		var cid := str(cid_v)
		if not next.characters.has(cid):
			continue
		var c: Dictionary = next.characters[cid]
		var st: Dictionary = Stats.compute(c, next)
		var gained := maxi(1, int(roundf(float(base_xp) * float(st.xp_mult))))
		c.xp = int(c.xp) + gained
		var did_level := false
		while int(c.xp) >= Balance.xp_for_level(int(c.level)) and int(c.level) < 999:
			c.xp = int(c.xp) - Balance.xp_for_level(int(c.level))
			c.level = int(c.level) + 1
			var new_st: Dictionary = Stats.compute(c, next)
			c.max_hp = int(new_st.max_hp)
			c.max_mp = maxi(1, int(new_st.get("max_mp", 80)))
			if int(c.hp) > 0:
				var burst := int(roundf(float(int(c.max_hp)) * Balance.LEVEL_HEAL_FRACTION))
				c.hp = mini(int(c.max_hp), int(c.hp) + maxi(10, burst))
				var mp_burst := roundi(Balance.skill_cost(str(c.class_id)) * Balance.LEVEL_HEAL_FRACTION)
				c.mp = mini(int(c.max_mp), int(c.get("mp", 0)) + maxi(8, mp_burst))
			did_level = true
		if did_level:
			leveled_ids.append(cid)
	return leveled_ids

func complete_dungeon(clear_id: int) -> Dictionary:
	if not is_dungeon_phase():
		return {"ok": false, "reason": "not_in_dungeon"}
	if not _pending_settlement.is_empty() and clear_id == encounter_id():
		return _retry_outcome("clear")
	if wipe_due():
		return {"ok": false, "reason": "wipe"}
	if clear_id != encounter_id():
		return {"ok": false, "reason": "duplicate_clear"}
	var stage_id := int(data.selected_dungeon)
	var in_exp := is_in_expedition()
	var rid := str(data.get("world", {}).get("region_id", "goblin_forest"))
	var sidx := selected_stage_index()
	if in_exp and not can_select_stage(rid, int(data.world.stage_index)):
		return {"ok": false, "reason": "locked_stage"}
	var was_ob := bool(data.get("outbreak", {}).get("active", false))
	var unlock_tag := ""
	var spec := campaign_spec(rid, sidx, stage_id, was_ob) if in_exp else Balance.dungeon_stage(stage_id)
	var bonus_gold := clear_gold_for(spec)
	var bonus_xp := int(spec.clear_xp)
	var unlocked_before := int(data.highest_dungeon_unlocked)
	var next := data.duplicate(true)
	next.phase = "safe"
	if not next.has("outbreak") or not next.outbreak is Dictionary:
		next["outbreak"] = {"gauge": 0, "active": false, "clears": 0}
	var clear_drops: Dictionary = {}
	if in_exp:
		next.world.substate = "expedition_explore"
		if spec.get("rematch", false) and not was_ob:
			next.campaign.hard_wins = mini(TROPHY_LIMIT, int(data.campaign.get("hard_wins", 0)) + 1)
			var contract := contract_status()
			next.campaign.contract_points = mini(TROPHY_LIMIT * 2, contract.points + contract.gain)
		if region_data("demon_wastes").boss_defeated:
			next.campaign.postgame_wins = mini(15, int(next.campaign.get("postgame_wins", 0)) + 1)
		next.world.pending_return_clears = mini(100, int(next.world.get("pending_return_clears", 0)) + 1)
		if not was_ob and next.campaign.regions.has(rid):
			var rrec: Dictionary = next.campaign.regions[rid]
			rrec.highest_stage_cleared = maxi(int(rrec.highest_stage_cleared), sidx)
			var sk := str(sidx)
			rrec.stage_clears[sk] = mini(100000, int(rrec.stage_clears.get(sk, 0)) + 1)
			if sidx == int(ExpCatalog.region_spec(rid).stage_count):
				rrec.boss_defeated = true
				var next_rid := ExpCatalog.next_region_id(rid)
				if not next_rid.is_empty() and not is_region_unlocked(next_rid):
					unlock_tag = str(ExpCatalog.region_spec(next_rid).short)
			elif sidx == highest_unlocked_stage_in_region(rid):
				unlock_tag = "R%d-%d" % [int(ExpCatalog.region_spec(rid).index), sidx + 1]
		if was_ob:
			next.outbreak["active"] = false
			next.outbreak["clears"] = mini(100000, int(next.outbreak.get("clears", 0)) + 1)
		else:
			next.outbreak["gauge"] = mini(Balance.OUTBREAK_GAUGE_MAX, int(next.outbreak.get("gauge", 0)) + Balance.OUTBREAK_GAUGE_PER_CLEAR)
		clear_drops = Loot.roll_clear_bonus_drops(rid, sidx, was_ob, _rng)
		if not next.has("expedition_satchel") or not next.expedition_satchel is Dictionary:
			next["expedition_satchel"] = {}
		for dmid_v: Variant in clear_drops:
			var dmid := str(dmid_v)
			next.expedition_satchel[dmid] = mini(9999, int(next.expedition_satchel.get(dmid, 0)) + int(clear_drops[dmid_v]))
	next.dungeon_clears = mini(100000, int(next.dungeon_clears) + 1)
	next.last_clear_reward_id = mini(100000, int(data.last_clear_reward_id) + 1)
	# Outbreaks count toward lifetime wins and town services only.
	if not was_ob:
		next.highest_dungeon_cleared = maxi(int(next.highest_dungeon_cleared), stage_id)
		var key := str(stage_id)
		next.stage_clears[key] = mini(100000, int(next.stage_clears.get(key, 0)) + 1)
	bonus_gold = mini(bonus_gold, 100000000 - int(next.resources.gold))
	next.resources.gold += bonus_gold
	var leveled_ids := _apply_party_xp(next, bonus_xp)

	# Any active hero downed during a victorious raid returns to SAFE at 1 HP (incapacitated -> auto-heals in SAFE!)
	for cid_v: Variant in next.get("active_party", []):
		var cid := str(cid_v)
		if next.characters.has(cid) and int(next.characters[cid].hp) <= 0:
			next.characters[cid].hp = 1
			next.characters[cid].status.incapacitated = true

	# 1. Dungeon-cycle resource node replenishment
	var replenished_nodes: Array[String] = []
	for nkey: String in Format.NODE_KEYS:
		var n: Dictionary = next.nodes[nkey]
		var rep := int(n.replenish_clears)
		var my := int(n.max_yield)
		if rep == 1:
			if int(n.remaining) < my:
				n.remaining = my
				n.clears_since_depleted = 0
				replenished_nodes.append(nkey)
		else:
			if int(n.remaining) == 0:
				n.clears_since_depleted = int(n.clears_since_depleted) + 1
				if int(n.clears_since_depleted) >= rep:
					n.remaining = my
					n.clears_since_depleted = 0
					replenished_nodes.append(nkey)

	# 2. Strict raid_eligible construction progress (BANKED while in Expedition; applied on Return to Town!)
	var completed_buildings: Array[String] = []
	var banked_projects := 0
	for pid: String in next.projects.keys():
		var p: Dictionary = next.projects[pid]
		var was_eligible := bool(p.get("raid_eligible", false))
		p.raid_eligible = false
		if was_eligible and str(p.get("status", "")) == "under_construction":
			if in_exp:
				p.banked_clears = mini(20, int(p.get("banked_clears", 0)) + 1)
				banked_projects += 1
			else:
				p.clears_done = int(p.clears_done) + 1
				if int(p.clears_done) >= int(p.clears_required):
					var bkey := str(p.building)
					_apply_completed_building(next, bkey, pid, str(p.get("building_id", "")))
					next.projects.erase(pid)
					completed_buildings.append(bkey)

	# 3. Strict per-Barracks training graduation (BANKED while in Expedition; applied on Return to Town!)
	var graduated_ids: Array[String] = []
	for bid_v: Variant in next.get("buildings", {}).keys():
		var b: Dictionary = next.buildings[bid_v]
		if str(b.get("type", "")) != "barracks" or not b.get("service") is Dictionary:
			continue
		var svc: Dictionary = b.service
		var was_t_elig := bool(svc.get("raid_eligible", false))
		svc.raid_eligible = false
		var tid := str(svc.get("trainee_id", ""))
		if tid.is_empty() or not next.characters.has(tid):
			continue
		var c: Dictionary = next.characters[tid]
		c.status.training_raid_eligible = false
		if was_t_elig and str(c.get("assignment", "")) == "training":
			if in_exp:
				svc.banked_clears = mini(20, int(svc.get("banked_clears", 0)) + 1)
				c.status.training_banked_clears = int(svc.banked_clears)
			else:
				svc.clears_done = int(svc.get("clears_done", 0)) + 1
				c.status.training_clears_done = int(svc.clears_done)
				var req := maxi(1, int(svc.get("clears_required", Balance.BARRACKS_TRAIN_CLEARS)))
				if int(svc.clears_done) >= req:
					if _graduate_trainee_in_barracks(next, str(bid_v), tid):
						graduated_ids.append(tid)

	# 4. Clear-driven Tavern visitor arrival & Smithy WARES refresh (BANKED while in Expedition; applied on Return to Town!)
	var arrived_visitor: Dictionary = {}
	var wares_refreshed := false
	if not in_exp and int(next.tavern_stage) >= 1:
		arrived_visitor = _try_spawn_tavern_visitor(next)
	if not in_exp and int(next.smithy_stage) >= 1:
		wares_refreshed = _advance_wares_clear(next)

	var unlocked_after := _compute_unlocked_stage(next)
	return _settle("clear", next, {
		"ok": true,
		"banked": in_exp,
		"stage_id": stage_id,
		"gold": bonus_gold,
		"xp": bonus_xp,
		"leveled": not leveled_ids.is_empty(),
		"leveled_ids": leveled_ids,
		"clears": int(next.dungeon_clears),
		"campaign_unlock": unlock_tag,
		"unlocked_stage": unlocked_after if not in_exp and unlocked_after > unlocked_before else 0,
		"completed_buildings": completed_buildings,
		"banked_projects": banked_projects,
		"pending_return_clears": int(next.world.pending_return_clears),
		"replenished_nodes": replenished_nodes,
		"graduated_ids": graduated_ids,
		"arrived_visitor": arrived_visitor,
		"wares_refreshed": wares_refreshed,
		"drops": clear_drops,
		"was_outbreak": was_ob
	})

func abort_dungeon(expected_id := -1) -> bool:
	if not is_dungeon_phase() or (expected_id >= 0 and expected_id != encounter_id()):
		return false
	if wipe_due():
		return bool(return_to_town(true, expected_id).ok)
	if not _pending_settlement.is_empty():
		return bool(_retry_outcome("abort").ok)
	var next := data.duplicate(true)
	next.phase = "safe"
	next.outbreak.active = false
	if str(next.world.get("active_world", "town")) == "expedition":
		next.world.substate = "expedition_explore"
	for pid: String in next.projects:
		next.projects[pid].raid_eligible = false
	for cid_v: Variant in next.characters:
		next.characters[cid_v].status.training_raid_eligible = false
	for bid_v: Variant in next.get("buildings", {}):
		var b: Dictionary = next.buildings[bid_v]
		if str(b.get("type", "")) == "barracks" and b.get("service") is Dictionary:
			b.service.raid_eligible = false
	for cid_v: Variant in next.get("active_party", []):
		var cid := str(cid_v)
		if next.characters.has(cid) and int(next.characters[cid].hp) <= 0:
			next.characters[cid].hp = 1
			next.characters[cid].status.incapacitated = true
	return bool(_settle("abort", next, {"ok": true}).ok)

func award_kill(kind: String, stage_gold_mult := 1.0, is_elite := false, is_boss := false) -> Dictionary:
	if not _pending_settlement.is_empty():
		return {"ok": false}
	if wipe_due() or not ENEMY_TABLE.has(kind):
		return {"ok": false}
	var spec: Dictionary = ENEMY_TABLE[kind]
	var kill_key := str(spec.get("kill_key", kind))
	var elite_mult := 2.2 if is_boss else (1.5 if is_elite else 1.0)
	var base_gold := float(int(spec.gold)) * stage_gold_mult * elite_mult
	var earned_gold := maxi(1, int(floor(base_gold * gold_multiplier())))
	var next := data.duplicate(true)
	if next.kills.has(kill_key):
		next.kills[kill_key] = mini(100000000, int(next.kills[kill_key]) + 1)
	earned_gold = mini(earned_gold, 100000000 - int(next.resources.gold))
	next.resources.gold += earned_gold
	var xp_gain := maxi(1, int(roundf(float(int(spec.xp)) * elite_mult)))
	var leveled_ids := _apply_party_xp(next, xp_gain)
	var drops: Dictionary = Loot.roll_mob_drops(kind, selected_region_id(), selected_stage_index(), is_elite or is_boss, is_outbreak_active(), _rng)
	var dest_key := "expedition_satchel" if is_in_expedition() else "materials"
	if not next.has(dest_key) or not next[dest_key] is Dictionary:
		next[dest_key] = {}
	for mid_v: Variant in drops:
		var mid := str(mid_v)
		next[dest_key][mid] = mini(9999, int(next[dest_key].get(mid, 0)) + int(drops[mid_v]))
	return _settle("kill", next, {"ok": true, "xp": xp_gain, "gold": earned_gold, "drops": drops, "leveled": not leveled_ids.is_empty(), "leveled_ids": leveled_ids})

func retry_kill() -> Dictionary:
	return _retry_outcome("kill")

func add_resource(kind: String, amount: int) -> bool:
	if kind not in Format.RESOURCE_KEYS or amount <= 0:
		return false
	var next := data.duplicate(true)
	next.resources[kind] = mini(100000000, int(next.resources[kind]) + amount)
	return _commit(next)

# Direct advance helpers preserved for tests
func advance_cottage(plot_id := "plot_0") -> bool:
	var cost := cost_for_plot_build(plot_id, "cottage")
	if cost.is_empty() or not _can_afford(cost):
		return false
	if plot_id != "plot_0" and building_on_plot(plot_id).is_empty() and not can_place_new_instance("cottage"):
		return false
	var next := data.duplicate(true)
	_spend(next, cost)
	_apply_completed_building(next, "cottage", plot_id, building_id_on_plot(plot_id))
	next.projects.erase(plot_id)
	return _commit(next)

func advance_smithy(plot_id := "plot_1") -> bool:
	if int(data.cottage_stage) < 1 or not can_build_smithy():
		return false
	var next := data.duplicate(true)
	_spend(next, Balance.BUILDING_COSTS.smithy)
	_apply_completed_building(next, "smithy", plot_id)
	next.projects.erase(plot_id)
	return _commit(next)

func advance_town_hall(plot_id := "plot_2") -> bool:
	if not can_build_town_hall():
		return false
	var next := data.duplicate(true)
	_spend(next, Balance.BUILDING_COSTS.town_hall)
	_apply_completed_building(next, "town_hall", plot_id)
	next.projects.erase(plot_id)
	return _commit(next)

func advance_barracks(plot_id := "plot_3") -> bool:
	if not can_build_barracks():
		return false
	var next := data.duplicate(true)
	_spend(next, Balance.BUILDING_COSTS.barracks)
	_apply_completed_building(next, "barracks", plot_id)
	next.projects.erase(plot_id)
	return _commit(next)

func advance_medical_camp(plot_id := "plot_5") -> bool:
	if not can_build_medical_camp():
		return false
	var next := data.duplicate(true)
	_spend(next, Balance.BUILDING_COSTS.medical_camp)
	_apply_completed_building(next, "medical_camp", plot_id)
	next.projects.erase(plot_id)
	return _commit(next)

func advance_tavern(plot_id := "plot_4") -> bool:
	if not can_build_tavern():
		return false
	var target_pid := building_plot("tavern") if int(data.tavern_stage) >= 1 else plot_id
	if target_pid.is_empty():
		target_pid = plot_id
	var cost := next_tavern_cost()
	var next := data.duplicate(true)
	_spend(next, cost)
	_apply_completed_building(next, "tavern", target_pid)
	next.projects.erase(target_pid)
	return _commit(next)

func apply_offline(seconds: float) -> Dictionary:
	var payout := {"gold": 0, "wood": 0, "stone": 0}
	if read_only or not is_finite(seconds) or seconds < 30.0 or not is_in_town() or not is_safe_phase() or not _pending_settlement.is_empty():
		return payout
	var elapsed := minf(seconds, Format.MAX_CATCHUP_SECONDS)
	if int(data.town_hall_stage) >= 1:
		var tax := floori(floorf(elapsed / 60.0) * gold_multiplier())
		payout.gold = mini(mini(240, tax), maxi(0, 100000000 - int(data.resources.gold)))
		data.resources.gold += payout.gold
	for cid in data.characters:
		var c: Dictionary = data.characters[cid]
		c.hp = mini(int(c.max_hp), int(c.hp) + floori(elapsed * camp_regen_per_sec(cid)))
		c.mp = mini(int(c.max_mp), int(c.mp) + floori(elapsed * Balance.TOWN_MP_REGEN_BASE))
		_update_recovery(c)
	_stats_cache.clear()
	state_changed.emit()
	return payout

func reset_run() -> bool:
	_crit_streaks.clear()
	return _commit(Format.fresh_rpg())
