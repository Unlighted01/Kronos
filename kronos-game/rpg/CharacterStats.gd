extends RefCounted
## Pure deterministic 6-layer derived stat calculator for individual Kronos characters (M3-D Phase D1).
## Layers: Class Base -> Start Potential -> Level Growth (+Rarity sig) -> Additive Trait Sum ->
## Equipment + Per-Hero Forge + Town HP Passives -> Rate Clamps.
const Balance = preload("res://rpg/RpgBalance.gd")
const Combat = preload("res://rpg/CombatResolver.gd")
const Equip = preload("res://rpg/EquipmentCatalog.gd")

# Per-rank bonuses. Keep the untrained choice identical to pre-specialization saves.
const PATHS := {
	"paladin": {"guard": ["BASTION", "armor", 4, "ARM"], "strike": ["CRUSADER", "patk", 2, "ATK"]},
	"ranger": {"guard": ["SCOUT", "max_hp", 9, "HP"], "strike": ["SNIPER", "armor_pen", 0.02, "AP"]},
	"mage": {"guard": ["WARDEN", "mres", 5, "MR"], "strike": ["SAGE", "mpow", 2, "MAG"]},
	"dragoon": {"guard":["SENTINEL","armor",3,"ARM"],"strike":["LANCER","patk",2,"ATK"]},
	"assassin": {"guard": ["DUELIST", "max_hp", 12, "HP"], "strike": ["REAPER", "crit_dmg", 0.04, "CD"]},
}

static func path_rank(level: int) -> int:
	return int(level >= 5) + int(level >= 15) + int(level >= 25)

static func path_label(c: Dictionary, path: String) -> String:
	if path == "":
		return "BASE"
	var rule: Array = PATHS[c.class_id][path]
	var amount := float(rule[2]) * maxi(1, path_rank(int(c.level)))
	var pct: bool = rule[1] in ["armor_pen", "crit_dmg"]
	return "%s +%d%s%s" % [rule[0], roundi(amount * (100 if pct else 1)), "%" if pct else "", rule[3]]

static func compute(char_dict: Dictionary, rpg_data: Dictionary = {}) -> Dictionary:
	var cls_id := str(char_dict.get("class_id", "paladin"))
	var cls: Dictionary = Balance.CLASS_SPECS.get(cls_id, Balance.CLASS_SPECS["paladin"])
	var rar_id := str(char_dict.get("rarity", "normal"))
	var rar: Dictionary = Balance.RARITY_SPECS.get(rar_id, Balance.RARITY_SPECS["normal"])
	var lv := maxi(1, int(char_dict.get("level", 1)))
	var pot: Dictionary = char_dict.get("potential", {})
	var sig_stats: Array = cls.get("sig_stats", [])
	var r_sig := float(rar.get("sig_growth", 0.0))

	# Aggregate additive trait modifiers
	var t_hp := 0.0
	var t_patk := 0.0
	var t_mpow := 0.0
	var t_arm := 0.0
	var t_mres := 0.0
	var t_crit := 0.0
	var t_aspd := 0.0
	var t_move := 0.0
	var t_safe_move := 0.0
	var t_xp := 0.0
	var gather_delta := 0
	var build_delta := 0

	var traits: Array = char_dict.get("traits", [])
	for tid_v: Variant in traits:
		var tid := str(tid_v)
		var tspec: Dictionary = Balance.TRAIT_CATALOG.get(tid, {})
		var mods: Dictionary = tspec.get("mods", {})
		t_hp += float(mods.get("hp_pct", 0.0))
		t_patk += float(mods.get("patk_pct", 0.0))
		t_mpow += float(mods.get("mpow_pct", 0.0))
		t_arm += float(mods.get("armor_pct", 0.0))
		t_mres += float(mods.get("mres_pct", 0.0))
		t_crit += float(mods.get("crit_add", 0.0))
		t_aspd += float(mods.get("aspd_pct", 0.0))
		t_move += float(mods.get("move_pct", 0.0))
		t_safe_move += float(mods.get("safe_move_pct", 0.0))
		t_xp += float(mods.get("xp_pct", 0.0))
		gather_delta += int(mods.get("gather_hits_delta", 0))
		build_delta += int(mods.get("build_swings_delta", 0))

	# Equipment bonuses across all 3 functional slots (weapon, armor, accessory) via item_uid instances
	var eq_dict: Dictionary = char_dict.get("equipment", {})
	var inv_items: Dictionary = {}
	var inv_v: Variant = rpg_data.get("inventory", {})
	if inv_v is Dictionary and inv_v.get("items") is Dictionary:
		inv_items = inv_v.items
	var eq_hp := 0
	var eq_mp := 0
	var eq_patk := 0
	var eq_mpow := 0
	var eq_arm := 0
	var eq_mres := 0
	var eq_aspd := 0.0
	var eq_apen := 0.0
	var eq_mpen := 0.0
	var eq_crit := 0.0
	var eq_cdmg := 0.0
	var signatures: Array[String] = []
	for slot_key: String in Equip.SLOTS:
		var ref_id := str(eq_dict.get(slot_key, ""))
		if ref_id.is_empty():
			continue
		var st_src: Dictionary = {}
		if inv_items.has(ref_id) and inv_items[ref_id] is Dictionary:
			var inst_rec: Dictionary = inv_items[ref_id]
			st_src = Equip.instance_stats(inst_rec)
			for sig_id: String in Equip.instance_signatures(inst_rec):
				if not (sig_id in signatures):
					signatures.append(sig_id)
		elif Equip.has_template(ref_id):
			st_src = Equip.template(ref_id).get("stats", {})
		elif Balance.ITEM_CATALOG.has(ref_id):
			st_src = Balance.ITEM_CATALOG[ref_id]
		if not st_src.is_empty():
			eq_hp += int(st_src.get("max_hp", 0))
			eq_mp += int(st_src.get("max_mp", 0))
			eq_patk += int(st_src.get("phys_atk", 0))
			eq_mpow += int(st_src.get("magic_power", 0))
			eq_arm += int(st_src.get("armor", 0))
			eq_mres += int(st_src.get("mres", 0))
			eq_aspd += float(st_src.get("attack_speed_pct", 0.0))
			eq_apen += float(st_src.get("armor_pen_pct", 0.0))
			eq_mpen += float(st_src.get("magic_pen_pct", 0.0))
			eq_crit += float(st_src.get("crit_add", 0.0))
			eq_cdmg += float(st_src.get("crit_dmg_add", 0.0))

	# Apply the highest earned threshold once. Only complete sets grant signatures.
	var set_bonus: Dictionary = Equip.active_set_bonus(char_dict, rpg_data)
	for sb_spec: Dictionary in [set_bonus.applied, set_bonus.get("synergy", {})]:
		var sb_stats: Dictionary = sb_spec.get("stats", {})
		eq_hp += int(sb_stats.get("max_hp", 0))
		eq_mp += int(sb_stats.get("max_mp", 0))
		eq_patk += int(sb_stats.get("phys_atk", 0))
		eq_mpow += int(sb_stats.get("magic_power", 0))
		eq_arm += int(sb_stats.get("armor", 0))
		eq_mres += int(sb_stats.get("mres", 0))
		eq_aspd += float(sb_stats.get("attack_speed_pct", 0.0))
		eq_apen += float(sb_stats.get("armor_pen_pct", 0.0))
		eq_mpen += float(sb_stats.get("magic_pen_pct", 0.0))
		eq_crit += float(sb_stats.get("crit_add", 0.0))
		eq_cdmg += float(sb_stats.get("crit_dmg_add", 0.0))
		var sb_sig := str(sb_spec.get("signature", ""))
		if not sb_sig.is_empty() and not (sb_sig in signatures):
			signatures.append(sb_sig)

	# F1 temporary armor bridge is RETIRED in F2 (replaced 1:1 by real T0 Starter Armor items).
	# Zero invisible defensive bonuses when armor slot is empty.

	var is_magic_cls := cls_id == "mage"
	var eq_off := eq_mpow if is_magic_cls else eq_patk
	var eq_def := eq_mres if is_magic_cls else eq_arm
	var veteran: Dictionary = char_dict.get("veteran", {})
	var ft := int(veteran.get("rank", char_dict.get("forge_tier", 0)))
	var forge_off := remaining_legacy(ft * 2, eq_off, int(veteran.get("off", eq_off)))
	var forge_def := remaining_legacy(ft * 3, eq_def, int(veteran.get("def", eq_def)))

	# Town passive HP bonuses (Cottage +15/stage, Medical Camp +30; Barracks generic ATK/Crit REMOVED!)
	var cot_st := int(rpg_data.get("cottage_stage", 0))
	var med_st := int(rpg_data.get("medical_camp_stage", 0))
	var town_hp := cot_st * 15 + (Balance.MEDICAL_MAX_HP_BONUS if med_st >= 1 else 0)

	# Core 5 stats + Level-scaling Mana through strict bounded pipeline
	var max_hp := maxi(1, int(roundf(_layer_stat(float(cls.base_hp), float(cls.grow_hp), lv, float(pot.get("start_hp", 0.0)), float(pot.get("growth_hp", 0.0)), r_sig if "hp" in sig_stats else 0.0, t_hp))) + eq_hp + town_hp)
	var max_mp := maxi(1, int(roundf(float(cls.get("base_mp", 60.0)) + float(lv - 1) * float(cls.get("grow_mp", 5.0)))) + eq_mp)
	var patk := maxi(1, int(roundf(_layer_stat(float(cls.base_patk), float(cls.grow_patk), lv, float(pot.get("start_patk", 0.0)), float(pot.get("growth_patk", 0.0)), r_sig if "patk" in sig_stats else 0.0, t_patk))) + eq_patk + (0 if is_magic_cls else forge_off))
	var mpow := maxi(0, int(roundf(_layer_stat(float(cls.base_mpow), float(cls.grow_mpow), lv, float(pot.get("start_mpow", 0.0)), float(pot.get("growth_mpow", 0.0)), r_sig if "mpow" in sig_stats else 0.0, t_mpow))) + eq_mpow + (forge_off if is_magic_cls else 0))
	var armor := maxi(0, int(roundf(_layer_stat(float(cls.base_armor), float(cls.grow_armor), lv, float(pot.get("start_armor", 0.0)), float(pot.get("growth_armor", 0.0)), r_sig if "armor" in sig_stats else 0.0, t_arm))) + eq_arm + (0 if is_magic_cls else forge_def))
	var mres := maxi(0, int(roundf(_layer_stat(float(cls.base_mres), float(cls.grow_mres), lv, float(pot.get("start_mres", 0.0)), float(pot.get("growth_mres", 0.0)), r_sig if "mres" in sig_stats else 0.0, t_mres))) + eq_mres + (forge_def if is_magic_cls else 0))

	# Apply once after legacy conversion and before combat caps.
	var path := str(char_dict.get("specialization", ""))
	var rule: Array = PATHS.get(cls_id, {}).get(path, [])
	if not rule.is_empty():
		var extra := float(rule[2]) * path_rank(lv)
		match rule[1]:
			"armor": armor += int(extra)
			"patk": patk += int(extra)
			"max_hp": max_hp += int(extra)
			"mres": mres += int(extra)
			"mpow": mpow += int(extra)
			"armor_pen": eq_apen += extra
			"crit_dmg": eq_cdmg += extra

	# Additive capped rate stats (caps owned authoritatively by CombatResolver)
	var crit_chance := Combat.clamp_crit_chance(float(cls.base_crit) + t_crit + eq_crit)
	var crit_dmg := Combat.clamp_crit_dmg(float(cls.base_cdmg) + eq_cdmg)
	var attack_speed := Combat.clamp_attack_speed(float(cls.base_aspd) + t_aspd + eq_aspd)
	var armor_pen := Combat.clamp_penetration(eq_apen)
	var magic_pen := Combat.clamp_penetration(eq_mpen)
	var walk_speed := clampf(float(cls.walk_speed) * (1.0 + t_move), 30.0, 96.0)
	var safe_walk_speed := clampf(walk_speed * (1.0 + t_safe_move), 30.0, 110.0)

	# Additive XP bonus: Barracks +15% catch-up (if level < highest trained level) + Quick Learner (+15%)
	var catchup_xp := 0.0
	if int(rpg_data.get("barracks_stage", 0)) >= 1 and cls_id != "civilian":
		var highest_lv := highest_trained_level(rpg_data)
		if lv < highest_lv:
			catchup_xp = Balance.BARRACKS_CATCHUP_XP_BONUS
	var xp_mult := 1.0 + catchup_xp + t_xp

	return {
		"max_hp": max_hp,
		"max_mp": max_mp,
		"patk": patk,
		"mpow": mpow,
		"armor": armor,
		"mres": mres,
		"crit_chance": crit_chance,
		"crit_dmg": crit_dmg,
		"attack_speed": attack_speed,
		"armor_pen": armor_pen,
		"magic_pen": magic_pen,
		"mp_regen_combat": float(Balance.Abilities.passive(cls_id, "regen").get("rate", 0.0)),
		"skill_id": Balance.Abilities.active_id(cls_id),
		"skill_name": str(Balance.Abilities.active(cls_id).get("name", "")),
		"signatures": signatures,
		"set_bonus": set_bonus,
		"f1_armor_bridge_active": false,
		"equipment_off": eq_off, "equipment_def": eq_def,
		"legacy_off": forge_off, "legacy_def": forge_def,
		"walk_speed": walk_speed,
		"safe_walk_speed": safe_walk_speed,
		"xp_mult": xp_mult,
		"has_catchup_xp": catchup_xp > 0.0,
		"gather_hits": maxi(1, Balance.NODE_MAX_HITS + gather_delta),
		"build_swings": maxi(1, 3 + build_delta)
	}

static func _layer_stat(base_v: float, grow_v: float, lv: int, p_start: float, p_grow: float, r_sig: float, trait_pct: float) -> float:
	var s := base_v * (1.0 + clampf(p_start, Balance.POTENTIAL_START_MIN, Balance.POTENTIAL_START_MAX))
	var g := float(lv - 1) * grow_v * (1.0 + clampf(p_grow, Balance.POTENTIAL_GROWTH_MIN, Balance.POTENTIAL_GROWTH_MAX) + r_sig)
	return (s + g) * (1.0 + clampf(trait_pct, -0.50, 0.80))

static func highest_trained_level(rpg_data: Dictionary) -> int:
	var chars: Variant = rpg_data.get("characters", {})
	if not chars is Dictionary or chars.is_empty():
		return 1
	var best := 1
	for cid: Variant in chars:
		var c: Variant = chars[cid]
		if c is Dictionary and str(c.get("class_id", "civilian")) != "civilian":
			best = maxi(best, int(c.get("level", 1)))
	return best

static func potential_score(pot: Dictionary) -> float:
	# Normalized mean potential in [-1.0, +1.0] across 5 start (+-3%) and 5 growth (+-2%) rolls.
	var total := 0.0
	var count := 0
	for k: String in Balance.POTENTIAL_START_KEYS:
		var v := clampf(float(pot.get(k, 0.0)), Balance.POTENTIAL_START_MIN, Balance.POTENTIAL_START_MAX)
		total += v / Balance.POTENTIAL_START_MAX
		count += 1
	for k: String in Balance.POTENTIAL_GROWTH_KEYS:
		var v := clampf(float(pot.get(k, 0.0)), Balance.POTENTIAL_GROWTH_MIN, Balance.POTENTIAL_GROWTH_MAX)
		total += v / Balance.POTENTIAL_GROWTH_MAX
		count += 1
	return total / float(maxi(1, count))

static func potential_grade(pot: Dictionary) -> String:
	var norm := potential_score(pot)
	if norm >= 0.26:
		return "S"
	if norm >= 0.10:
		return "A"
	if norm >= -0.10:
		return "B"
	if norm >= -0.26:
		return "C"
	return "D"

static func are_traits_compatible(traits: Array) -> bool:
	if traits.size() > 3:
		return false
	var seen: Dictionary = {}
	var groups: Dictionary = {}
	for tv: Variant in traits:
		if not tv is String:
			return false
		var tid := str(tv)
		if not Balance.TRAIT_CATALOG.has(tid) or seen.has(tid):
			return false
		seen[tid] = true
		var grp := str(Balance.TRAIT_CATALOG[tid].get("conflict", ""))
		if not grp.is_empty():
			if groups.has(grp):
				return false
			groups[grp] = tid
	for pair: Array in Balance.TRAIT_FORBIDDEN_PAIRS:
		if pair.size() == 2 and seen.has(str(pair[0])) and seen.has(str(pair[1])):
			return false
	return true

static func best_fit_class_hint(traits: Array) -> String:
	var scores := {"paladin": 0, "ranger": 0, "mage": 0, "assassin": 0, "dragoon": 0}
	var any_combat_fit := false
	for tv: Variant in traits:
		var tid := str(tv)
		if not Balance.TRAIT_CATALOG.has(tid):
			continue
		var fits: Array = Balance.TRAIT_CATALOG[tid].get("fit", [])
		if fits.is_empty():
			continue
		any_combat_fit = true
		for idx: int in fits.size():
			var cls := str(fits[idx])
			if scores.has(cls):
				scores[cls] = int(scores[cls]) + (3 if idx == 0 else (2 if idx == 1 else 1))
	if not any_combat_fit:
		return "ANY"
	var best_score := 0
	for k: String in scores:
		best_score = maxi(best_score, int(scores[k]))
	var winners: Array[String] = []
	for k: String in scores:
		if int(scores[k]) == best_score:
			winners.append(str(Balance.CLASS_SPECS[k].short))
	if winners.size() == scores.size():
		return "ANY"
	return "/".join(winners)


static func remaining_legacy(earned: int, current: int, baseline: int) -> int:
	return maxi(0, earned - floori(maxi(0, current - baseline) / 2.0))
