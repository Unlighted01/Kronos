extends RefCounted
## Pure deterministic 6-layer derived stat calculator for individual Kronos characters (M3-D Phase D1).
## Layers: Class Base -> Start Potential -> Level Growth (+Rarity sig) -> Additive Trait Sum ->
## Equipment + Per-Hero Forge + Town HP Passives -> Rate Clamps.
const Balance = preload("res://rpg/RpgBalance.gd")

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

	# Equipment bonuses (weapon slot active in D1; armor/accessory slots reserved)
	var eq_dict: Dictionary = char_dict.get("equipment", {})
	var eq_patk := 0
	var eq_mpow := 0
	var eq_arm := 0
	var eq_mres := 0
	var eq_aspd := 0.0
	var eq_mpen := 0.0
	var eq_crit := 0.0
	for slot_key: String in ["weapon", "armor", "accessory"]:
		var item_id := str(eq_dict.get(slot_key, ""))
		if not item_id.is_empty() and Balance.ITEM_CATALOG.has(item_id):
			var it: Dictionary = Balance.ITEM_CATALOG[item_id]
			eq_patk += int(it.get("phys_atk", 0))
			eq_mpow += int(it.get("magic_power", 0))
			eq_arm += int(it.get("armor", 0))
			eq_mres += int(it.get("mres", 0))
			eq_aspd += float(it.get("attack_speed_pct", 0.0))
			eq_mpen += float(it.get("magic_pen_pct", 0.0))
			eq_crit += float(it.get("crit_add", 0.0))

	# Per-hero Forge Tier (+2 Primary Offense per tier; +1 Primary Defense every 2nd tier)
	var ft := maxi(0, int(char_dict.get("forge_tier", 0)))
	var forge_off := ft * 2
	var forge_def := int((ft + 1) / 2)
	var is_magic_cls := cls_id == "mage"

	# Town passive HP bonuses (Cottage +15/stage, Medical Camp +30; Barracks generic ATK/Crit REMOVED!)
	var cot_st := int(rpg_data.get("cottage_stage", 0))
	var med_st := int(rpg_data.get("medical_camp_stage", 0))
	var town_hp := cot_st * 15 + (Balance.MEDICAL_MAX_HP_BONUS if med_st >= 1 else 0)

	# Core 5 stats through strict bounded pipeline
	var max_hp := maxi(1, int(roundf(_layer_stat(float(cls.base_hp), float(cls.grow_hp), lv, float(pot.get("start_hp", 0.0)), float(pot.get("growth_hp", 0.0)), r_sig if "hp" in sig_stats else 0.0, t_hp))) + town_hp)
	var patk := maxi(1, int(roundf(_layer_stat(float(cls.base_patk), float(cls.grow_patk), lv, float(pot.get("start_patk", 0.0)), float(pot.get("growth_patk", 0.0)), r_sig if "patk" in sig_stats else 0.0, t_patk))) + eq_patk + (0 if is_magic_cls else forge_off))
	var mpow := maxi(0, int(roundf(_layer_stat(float(cls.base_mpow), float(cls.grow_mpow), lv, float(pot.get("start_mpow", 0.0)), float(pot.get("growth_mpow", 0.0)), r_sig if "mpow" in sig_stats else 0.0, t_mpow))) + eq_mpow + (forge_off if is_magic_cls else 0))
	var armor := maxi(0, int(roundf(_layer_stat(float(cls.base_armor), float(cls.grow_armor), lv, float(pot.get("start_armor", 0.0)), float(pot.get("growth_armor", 0.0)), r_sig if "armor" in sig_stats else 0.0, t_arm))) + eq_arm + (0 if is_magic_cls else forge_def))
	var mres := maxi(0, int(roundf(_layer_stat(float(cls.base_mres), float(cls.grow_mres), lv, float(pot.get("start_mres", 0.0)), float(pot.get("growth_mres", 0.0)), r_sig if "mres" in sig_stats else 0.0, t_mres))) + eq_mres + (forge_def if is_magic_cls else 0))

	# Additive capped rate stats
	var crit_chance := clampf(float(cls.base_crit) + t_crit + eq_crit, 0.0, 0.65)
	var crit_dmg := clampf(float(cls.base_cdmg), 1.25, 2.50)
	var attack_speed := clampf(float(cls.base_aspd) + t_aspd + eq_aspd, 0.50, 2.50)
	var magic_pen := clampf(eq_mpen, 0.0, 0.50)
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
		"patk": patk,
		"mpow": mpow,
		"armor": armor,
		"mres": mres,
		"crit_chance": crit_chance,
		"crit_dmg": crit_dmg,
		"attack_speed": attack_speed,
		"magic_pen": magic_pen,
		"walk_speed": walk_speed,
		"safe_walk_speed": safe_walk_speed,
		"xp_mult": xp_mult,
		"has_catchup_xp": catchup_xp > 0.0,
		"gather_hits": maxi(1, Balance.NODE_MAX_HITS + gather_delta),
		"build_swings": maxi(1, 3 + build_delta)
	}

static func _layer_stat(base_v: float, grow_v: float, lv: int, p_start: float, p_grow: float, r_sig: float, trait_pct: float) -> float:
	var s := base_v * (1.0 + clampf(p_start, -0.05, 0.05))
	var g := float(lv - 1) * grow_v * (1.0 + clampf(p_grow, -0.04, 0.04) + r_sig)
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

static func potential_grade(pot: Dictionary) -> String:
	var sum := 0.0
	var count := 0
	for k: String in ["start_hp", "start_patk", "start_mpow", "start_armor", "start_mres", "growth_hp", "growth_patk", "growth_mpow", "growth_armor", "growth_mres"]:
		sum += float(pot.get(k, 0.0))
		count += 1
	var avg := sum / float(maxi(1, count))
	if avg >= 0.018:
		return "S"
	if avg >= 0.008:
		return "A"
	if avg >= -0.004:
		return "B"
	if avg >= -0.014:
		return "C"
	return "D"
