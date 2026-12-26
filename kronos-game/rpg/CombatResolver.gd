extends RefCounted
## Authoritative M3-F (Phase F1) RPG Combat Mathematics Pipeline.
## Pure deterministic static resolver — zero scene-tree dependencies.
## Pipeline:
##   1. Attacker derived stats -> 2. Skill/attack coefficient -> 3. Damage type tag ->
##   4. Seeded critical-hit roll -> 5. Isolated penetration & effective defense ->
##   6. K=100 hyperbolic mitigation -> 7. Immunity, temp damage multipliers & shields ->
##   8. Final integer rounding -> 9. Telemetry result dict.

const DEFENSE_K := 100.0
const PENETRATION_CAP := 0.50
const CRIT_CHANCE_CAP := 0.65
const CRIT_DMG_BASE := 1.50
const CRIT_DMG_MIN := 1.25
const CRIT_DMG_MAX := 2.50
const ATTACK_SPEED_MIN := 0.50
const ATTACK_SPEED_MAX := 2.50
const CRIT_PEN_BONUS := 0.10
const FINISHER_CRIT_BONUS := 0.10
const PRD_STREAK_STEP := 0.25
const PRD_MAX_MISSES := 4
static var _crit_starts: Dictionary = {}
const HIT_VARIANCE_PCT := 0.05
const ENEMY_CRIT_DMG_CAP := 1.35

const PALADIN_ATTACK01_COEFF := 1.00
const PALADIN_ATTACK02_COEFF := 1.08
const ASSASSIN_ATTACK01_COEFF := 1.00
const ASSASSIN_ATTACK02_COEFF := 1.18
const ASSASSIN_ATTACK03_COEFF := 1.10
const BLOOD_BOLT_COEFF := 0.85
const HELLFIRE_WAVE_COEFF := 0.80

const HERO_COMBO_COEFFS := {
	"paladin":  {"attack01": 1.00, "attack02": 1.10, "attack03": 1.20, "attack04": 1.70},
	"ranger":   {"attack01": 1.00, "attack02": 1.10, "attack03": 1.20, "attack04": 1.65},
	"mage":     {"attack01": 1.00, "attack02": 1.10, "attack03": 1.20, "attack04": 1.75},
	"dragoon": {"attack01":1.00,"attack02":1.10,"attack03":1.25,"attack04":1.65},
	"assassin": {"attack01": 1.00, "attack02": 1.15, "attack03": 1.25, "attack04": 1.75}
}
const MOB_COMBO_COEFFS := {"attack01": 1.00, "attack02": 1.15, "attack03": 1.25, "attack04": 1.65}

const SIG_SUNDER_DEF_THRESHOLD := 40.0
const SIG_SUNDER_PEN_BONUS := 0.08
const SIG_EXECUTIONER_HP_RATIO := 0.35
const SIG_EXECUTIONER_DMG_MULT := 1.10
const SIG_BULWARK_RESOLVE_MULT := 0.85

static func clamp_penetration(pen: float) -> float:
	return clampf(pen, 0.0, PENETRATION_CAP)

static func clamp_crit_chance(chance: float) -> float:
	return clampf(chance, 0.0, CRIT_CHANCE_CAP)

static func clamp_crit_dmg(mult: float) -> float:
	return clampf(mult, CRIT_DMG_MIN, CRIT_DMG_MAX)

static func clamp_attack_speed(mult: float) -> float:
	return clampf(mult, ATTACK_SPEED_MIN, ATTACK_SPEED_MAX)

static func effective_crit_chance(base_crit: float, miss_streak := 0, bonus_crit := 0.0, crit_resist := 0.0) -> float:
	var target := clamp_crit_chance(base_crit + bonus_crit - maxf(0.0, crit_resist))
	if target <= 0.0 or target >= CRIT_CHANCE_CAP:
		return target
	if not _crit_starts.has(target):
		if _crit_starts.size() >= 256:
			_crit_starts.clear()
		_crit_starts[target] = _calibrate_crit_start(target)
	return _streak_chance(float(_crit_starts[target]), clampi(miss_streak, 0, PRD_MAX_MISSES))

static func _streak_chance(start: float, misses: int) -> float:
	return clamp_crit_chance(start * (1.0 + PRD_STREAK_STEP * misses))

# For a constant target rate, the mean wait must be 1/target rolls.
# After the last ramp step the wait is geometric. Work backwards through
# earlier steps using E[n] = 1 + P(miss at n) * E[n+1].
static func _calibrate_crit_start(target: float) -> float:
	var low := 0.0
	var high := target
	for iteration in 24:
		var start := (low + high) * 0.5
		var wait := 1.0 / _streak_chance(start, PRD_MAX_MISSES)
		for misses in range(PRD_MAX_MISSES - 1, -1, -1):
			wait = 1.0 + (1.0 - _streak_chance(start, misses)) * wait
		if wait * target > 1.0:
			low = start
		else:
			high = start
	return (low + high) * 0.5

static func effective_defense(base_defense: float, penetration_pct: float) -> float:
	var d := maxf(0.0, base_defense)
	var p := clamp_penetration(penetration_pct)
	return maxf(0.0, d * (1.0 - p))

static func effective_defense_with_shred(base_defense: float, flat_shred: float, penetration_pct: float) -> float:
	var post_shred := maxf(0.0, maxf(0.0, base_defense) - maxf(0.0, flat_shred))
	return effective_defense(post_shred, penetration_pct)

static func mitigation_multiplier(eff_def: float) -> float:
	return DEFENSE_K / (DEFENSE_K + maxf(0.0, eff_def))

static func mitigation_ratio(eff_def: float) -> float:
	return 1.0 - mitigation_multiplier(eff_def)

static func attack_cooldown(base_cd: float, attack_speed_mult: float) -> float:
	return maxf(0.05, base_cd) / clamp_attack_speed(attack_speed_mult)

static func expected_hit_damage(normal_hit: float, crit_chance: float, crit_dmg: float) -> float:
	var c := clamp_crit_chance(crit_chance)
	var cm := clamp_crit_dmg(crit_dmg)
	return maxf(0.0, normal_hit) * (1.0 + c * (cm - 1.0))

static func paladin_melee_coeff(clip_name: String) -> float:
	return PALADIN_ATTACK02_COEFF if clip_name == "attack02" else PALADIN_ATTACK01_COEFF

static func assassin_melee_coeff(clip_name: String) -> float:
	if clip_name == "attack02":
		return ASSASSIN_ATTACK02_COEFF
	if clip_name == "attack03":
		return ASSASSIN_ATTACK03_COEFF
	return ASSASSIN_ATTACK01_COEFF

static func hero_combo_coeff(class_id: String, clip_name: String) -> float:
	var table: Dictionary = HERO_COMBO_COEFFS.get(class_id, HERO_COMBO_COEFFS["paladin"])
	return float(table.get(clip_name, 1.0))

static func mob_combo_coeff(clip_name: String) -> float:
	return float(MOB_COMBO_COEFFS.get(clip_name, 1.0))

static func resolve_hit(ctx: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	var atk: Dictionary = ctx.get("attacker_stats", {})
	var def_st: Dictionary = ctx.get("defender_stats", {})
	var damage_type := str(ctx.get("damage_type", "physical"))
	if not (damage_type in ["physical", "magic", "true"]):
		damage_type = "physical"

	# Step 1-2: Base offensive stat + attack/skill coefficient + optional flat bonus
	var coeff := maxf(0.0, float(ctx.get("skill_coeff", 1.0)))
	var flat_bonus := float(ctx.get("flat_bonus", 0.0))
	var raw_pre_crit := 0.0
	if ctx.has("raw_override"):
		raw_pre_crit = maxf(0.0, float(ctx.get("raw_override", 0.0)) * coeff + flat_bonus)
	else:
		var stat_source := str(ctx.get("stat_source", "mpow" if damage_type == "magic" else "patk"))
		var base_off := 0.0
		if stat_source == "mpow":
			base_off = float(atk.get("mpow", 0.0))
		elif stat_source == "flat":
			base_off = 0.0
		else:
			base_off = float(atk.get("patk", atk.get("atk", 0.0)))
		raw_pre_crit = maxf(0.0, base_off * coeff + flat_bonus)
	if bool(ctx.get("apply_variance", false)) and rng != null and raw_pre_crit > 0.0:
		raw_pre_crit *= rng.randf_range(1.0 - HIT_VARIANCE_PCT, 1.0 + HIT_VARIANCE_PCT)

	# Step 3-4: Critical-hit calculation with PRD bad-luck protection (ordinary physical/magic may crit; true requires explicit authorization)
	var can_crit := bool(ctx.get("can_crit", true))
	var allow_true_crit := bool(ctx.get("allow_true_crit", false))
	var crit_permitted := can_crit and (damage_type != "true" or allow_true_crit)
	var base_crit := float(atk.get("crit_chance", 0.0))
	var miss_streak := int(ctx.get("crit_miss_streak", 0))
	var bonus_crit := float(ctx.get("bonus_crit_chance", 0.0))
	var crit_resist := float(def_st.get("crit_resist", ctx.get("crit_resist", 0.0)))
	# Only attackers tracking a streak use protection. Enemy rolls stay independent.
	var crit_chance := 0.0
	if crit_permitted:
		crit_chance = effective_crit_chance(base_crit, miss_streak, bonus_crit, crit_resist) if ctx.has("crit_miss_streak") else clamp_crit_chance(base_crit + bonus_crit - maxf(0.0, crit_resist))
	var crit_dmg := clamp_crit_dmg(float(atk.get("crit_dmg", CRIT_DMG_BASE)))
	if bool(ctx.get("is_enemy_attack", false)):
		crit_dmg = minf(crit_dmg, ENEMY_CRIT_DMG_CAP)
	var is_crit := false
	if crit_permitted:
		var force_crit := int(ctx.get("force_crit", -1))
		if force_crit == 1:
			is_crit = true
		elif force_crit == 0:
			is_crit = false
		elif crit_chance > 0.0:
			var roll := rng.randf() if rng != null else randf()
			is_crit = roll < crit_chance
	var raw_post_crit := raw_pre_crit * crit_dmg if is_crit else raw_pre_crit

	return resolve_impact(ctx, {
		"raw_pre_crit": raw_pre_crit, "raw_post_crit": raw_post_crit,
		"crit": is_crit, "crit_multiplier": crit_dmg if is_crit else 1.0,
		"effective_crit_chance": crit_chance, "damage_type": damage_type
	})

# Direct attacks and projectiles enter mitigation with a completed offensive roll.
# The launch amount already includes variance, coefficient and critical damage.
static func resolve_impact(ctx: Dictionary, roll: Dictionary) -> Dictionary:
	var atk: Dictionary = ctx.get("attacker_stats", {})
	var def_st: Dictionary = ctx.get("defender_stats", {})
	var damage_type := str(roll.get("damage_type", "physical"))
	var raw_post_crit := float(roll.get("raw_post_crit", roll.get("damage", 0)))
	var is_crit := bool(roll.get("crit", false))
	# Step 5-6: Flat Shred -> isolated % Penetration (+10% Crit Piercing) -> K=100 hyperbolic defense mitigation
	var atk_sigs: Array = ctx.get("attacker_signatures", atk.get("signatures", []))
	var def_sigs: Array = ctx.get("defender_signatures", def_st.get("signatures", []))
	var sigs_triggered: Array[String] = []
	var flat_shred := maxf(0.0, float(ctx.get("flat_shred", 0.0)))
	var pen_used := 0.0
	var eff_def := 0.0
	var mit_mult := 1.0
	if damage_type == "magic":
		var mres := maxf(0.0, float(def_st.get("mres", 0.0)))
		var raw_pen := float(ctx.get("magic_pen", atk.get("magic_pen", 0.0)))
		if is_crit:
			raw_pen += CRIT_PEN_BONUS
		if "sunder_edge" in atk_sigs and mres > SIG_SUNDER_DEF_THRESHOLD:
			raw_pen += SIG_SUNDER_PEN_BONUS
			sigs_triggered.append("sunder_edge")
		pen_used = clamp_penetration(raw_pen)
		eff_def = effective_defense_with_shred(mres, flat_shred, pen_used)
		mit_mult = mitigation_multiplier(eff_def)
	elif damage_type == "physical":
		var armor := maxf(0.0, float(def_st.get("armor", def_st.get("def", 0.0))))
		var raw_pen := float(ctx.get("armor_pen", atk.get("armor_pen", 0.0)))
		if is_crit:
			raw_pen += CRIT_PEN_BONUS
		if "sunder_edge" in atk_sigs and armor > SIG_SUNDER_DEF_THRESHOLD:
			raw_pen += SIG_SUNDER_PEN_BONUS
			sigs_triggered.append("sunder_edge")
		pen_used = clamp_penetration(raw_pen)
		eff_def = effective_defense_with_shred(armor, flat_shred, pen_used)
		mit_mult = mitigation_multiplier(eff_def)
	# True damage leaves eff_def = 0.0, pen_used = 0.0, mit_mult = 1.0

	# Step 7-8: Explicit immunity, temporary damage modifiers, shields & final integer rounding
	var shield := maxi(0, int(ctx.get("defender_shield", 0)))
	var immune := bool(ctx.get("defender_immune", false))
	var damage_dealt_mult := maxf(0.0, float(ctx.get("damage_dealt_mult", 1.0)))
	var defender_hp_ratio := float(ctx.get("defender_hp_ratio", 1.0))
	if "executioner" in atk_sigs and defender_hp_ratio < SIG_EXECUTIONER_HP_RATIO:
		damage_dealt_mult *= SIG_EXECUTIONER_DMG_MULT
		sigs_triggered.append("executioner")
	var dmg_taken_mult := maxf(0.0, float(ctx.get("dmg_taken_mult", 1.0)))
	var attack_tag := str(ctx.get("attack_tag", ""))
	if "bulwark_resolve" in def_sigs and attack_tag == "hellfire_wave":
		dmg_taken_mult *= SIG_BULWARK_RESOLVE_MULT
		sigs_triggered.append("bulwark_resolve")
	var shield_absorbed := 0
	var remaining_shield := shield
	var final_damage := 0

	if not immune and raw_post_crit > 0.0 and damage_dealt_mult > 0.0 and dmg_taken_mult > 0.0:
		var mitigated := raw_post_crit * mit_mult * damage_dealt_mult * dmg_taken_mult
		var pre_shield := maxi(1, int(roundf(mitigated)))
		shield_absorbed = mini(shield, pre_shield)
		remaining_shield = shield - shield_absorbed
		final_damage = pre_shield - shield_absorbed

	return {
		"raw_pre_crit": float(roll.get("raw_pre_crit", raw_post_crit)),
		"effective_crit_chance": float(roll.get("effective_crit_chance", 0.0)),
		"crit": is_crit,
		"crit_multiplier": float(roll.get("crit_multiplier", 1.0)),
		"raw_post_crit": raw_post_crit,
		"damage_type": damage_type,
		"flat_shred_used": flat_shred,
		"penetration_used": pen_used,
		"effective_defense": eff_def,
		"mitigation_pct": 1.0 - mit_mult,
		"reduced": mit_mult < 0.55 or damage_dealt_mult < 1.0,
		"shield_absorbed": shield_absorbed,
		"remaining_shield": remaining_shield,
		"immune": immune,
		"signatures_triggered": sigs_triggered,
		"final_damage": final_damage
	}
