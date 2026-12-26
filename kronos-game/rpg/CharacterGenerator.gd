extends RefCounted
## Pure deterministic character generator & validator (M3-D Phase D2).
## Implements approved v2 rarity roll weights (65/25/8/2, Unique strictly 0% excluded from RNG),
## bounded potential (+-3% start, +-2% growth), contradiction-free trait selection with
## anti-dead-roll guard (never pairs strong + arcane_gifted), and founding-hero immutability protection.
const Balance = preload("res://rpg/RpgBalance.gd")
const Stats = preload("res://rpg/CharacterStats.gd")
const Format = preload("res://core/StateFormat.gd")

const FOUNDER_IDS := ["founder_paladin", "founder_ranger", "founder_mage"]

static func make_rng(seed_val: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	return rng

static func is_founder(char_dict: Dictionary) -> bool:
	var cid := str(char_dict.get("id", ""))
	return str(char_dict.get("origin", "")) == "founder" or cid in FOUNDER_IDS

static func roll_rarity(rng: RandomNumberGenerator) -> String:
	var total := 0
	for r: String in Balance.RARITY_ORDER:
		total += int(Balance.TAVERN_RARITY_WEIGHTS.get(r, 0))
	if total <= 0:
		return "normal"
	var pick := rng.randi_range(0, total - 1)
	var acc := 0
	for r: String in Balance.RARITY_ORDER:
		acc += int(Balance.TAVERN_RARITY_WEIGHTS.get(r, 0))
		if pick < acc:
			return r
	return "normal"

static func roll_trait_count(rarity: String, rng: RandomNumberGenerator) -> int:
	var spec: Dictionary = Balance.RARITY_SPECS.get(rarity, Balance.RARITY_SPECS["normal"])
	var lo := int(spec.get("min_traits", 1))
	var hi := int(spec.get("max_traits", 1))
	if lo >= hi:
		return lo
	return lo if rng.randi_range(0, 1) == 0 else hi

static func _can_add_trait(existing: Array[String], candidate: String) -> bool:
	if candidate in existing or not Balance.TRAIT_CATALOG.has(candidate):
		return false
	var test_list: Array = existing.duplicate()
	test_list.append(candidate)
	return Stats.are_traits_compatible(test_list)

static func roll_traits(count: int, rng: RandomNumberGenerator) -> Array[String]:
	var target := clampi(count, 0, 3)
	var picked: Array[String] = []
	for _slot: int in target:
		var pool: Array[String] = []
		for tid: String in Balance.TRAIT_ORDER:
			if _can_add_trait(picked, tid):
				pool.append(tid)
		if pool.is_empty():
			break
		var idx := rng.randi_range(0, pool.size() - 1)
		picked.append(pool[idx])
	return picked

static func _round4(v: float) -> float:
	return roundf(v * 10000.0) / 10000.0

static func roll_potential(rng: RandomNumberGenerator) -> Dictionary:
	var pot: Dictionary = {}
	for k: String in Balance.POTENTIAL_START_KEYS:
		var v := _round4(rng.randf_range(Balance.POTENTIAL_START_MIN, Balance.POTENTIAL_START_MAX))
		pot[k] = clampf(v, Balance.POTENTIAL_START_MIN, Balance.POTENTIAL_START_MAX)
	for k: String in Balance.POTENTIAL_GROWTH_KEYS:
		var v := _round4(rng.randf_range(Balance.POTENTIAL_GROWTH_MIN, Balance.POTENTIAL_GROWTH_MAX))
		pot[k] = clampf(v, Balance.POTENTIAL_GROWTH_MIN, Balance.POTENTIAL_GROWTH_MAX)
	return pot

static func valid_potential(pot: Variant) -> bool:
	if not pot is Dictionary:
		return false
	var d: Dictionary = pot
	for k: String in Balance.POTENTIAL_START_KEYS:
		if not d.has(k):
			return false
		var v: Variant = d[k]
		if not (v is int or v is float):
			return false
		var fv := float(v)
		if is_nan(fv) or is_inf(fv) or fv < Balance.POTENTIAL_START_MIN - 0.0001 or fv > Balance.POTENTIAL_START_MAX + 0.0001:
			return false
	for k: String in Balance.POTENTIAL_GROWTH_KEYS:
		if not d.has(k):
			return false
		var v: Variant = d[k]
		if not (v is int or v is float):
			return false
		var fv := float(v)
		if is_nan(fv) or is_inf(fv) or fv < Balance.POTENTIAL_GROWTH_MIN - 0.0001 or fv > Balance.POTENTIAL_GROWTH_MAX + 0.0001:
			return false
	return true

static func roll_name(rng: RandomNumberGenerator, used_names: Array = []) -> String:
	var used_set: Dictionary = {}
	for n: Variant in used_names:
		used_set[str(n).to_upper()] = true
	var fresh_pool: Array[String] = []
	for candidate: String in Balance.RECRUIT_NAME_POOL:
		if not used_set.has(candidate):
			fresh_pool.append(candidate)
	if not fresh_pool.is_empty():
		return fresh_pool[rng.randi_range(0, fresh_pool.size() - 1)]
	return Balance.RECRUIT_NAME_POOL[rng.randi_range(0, Balance.RECRUIT_NAME_POOL.size() - 1)]

static func generate_civilian(char_id: String, seed_val: int, used_names: Array = [], rpg_context: Dictionary = {}) -> Dictionary:
	return generate_for_class(char_id, "civilian", seed_val, "", used_names, rpg_context)

static func generate_for_class(
	char_id: String,
	cls_id: String,
	seed_val: int,
	forced_rarity := "",
	used_names: Array = [],
	rpg_context: Dictionary = {}
) -> Dictionary:
	# Safeguard: never overwrite or randomly regenerate founding hero IDs
	if char_id.is_empty() or char_id in FOUNDER_IDS:
		return {}
	if not Balance.CLASS_SPECS.has(cls_id):
		return {}
	var rng := make_rng(seed_val)
	var rarity := forced_rarity if (not forced_rarity.is_empty() and forced_rarity in Balance.RARITY_ORDER) else roll_rarity(rng)
	var tcount := roll_trait_count(rarity, rng)
	var traits := roll_traits(tcount, rng)
	var pot := roll_potential(rng)
	var cname := roll_name(rng, used_names)

	var c: Dictionary = Format.make_character(char_id, cname, cls_id, rarity, traits, "recruit", "reserve", -1, 1, 0, 0, "", rpg_context)
	c.potential = pot
	var computed: Dictionary = Stats.compute(c, rpg_context)
	c.max_hp = int(computed.max_hp)
	c.hp = c.max_hp
	return c

static func create_unique_character(
	char_id: String,
	char_name: String,
	cls_id: String,
	traits: Array,
	potential_override: Dictionary = {},
	rpg_context: Dictionary = {}
) -> Dictionary:
	# Handcrafted Unique constructor (never rolled by Tavern RNG; strictly validates traits & potential bounds)
	if char_id.is_empty() or char_id in FOUNDER_IDS or not Balance.CLASS_SPECS.has(cls_id):
		return {}
	if traits.size() < 2 or traits.size() > 3 or not Stats.are_traits_compatible(traits):
		return {}
	var pot: Dictionary = Format.neutral_potential()
	for k: String in Balance.POTENTIAL_START_KEYS:
		if potential_override.has(k):
			pot[k] = clampf(_round4(float(potential_override[k])), Balance.POTENTIAL_START_MIN, Balance.POTENTIAL_START_MAX)
	for k: String in Balance.POTENTIAL_GROWTH_KEYS:
		if potential_override.has(k):
			pot[k] = clampf(_round4(float(potential_override[k])), Balance.POTENTIAL_GROWTH_MIN, Balance.POTENTIAL_GROWTH_MAX)
	var c: Dictionary = Format.make_character(char_id, char_name.to_upper().left(12), cls_id, "unique", traits, "unique", "reserve", -1, 1, 0, 0, "", rpg_context)
	c.potential = pot
	var computed: Dictionary = Stats.compute(c, rpg_context)
	c.max_hp = int(computed.max_hp)
	c.hp = c.max_hp
	return c
