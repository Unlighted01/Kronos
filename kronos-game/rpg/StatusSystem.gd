class_name StatusSystem
extends RefCounted

const DOT_TICK_INTERVAL := 1.0
const TIME_EPSILON := 1.0e-8
const BLEED_MAX_STACKS := 2
const MAX_LAYERS := 4
const MAX_DURATION := 30.0
const RATE_CAPS := {"marked": 0.50, "weaken": 0.60, "slow": 0.55,
	"shock": 0.25, "fire_ward": 0.60, "brace": 0.20}

# Derived from the enemy template when spawned or restored. Never double-apply
# resistance to stored layers. Heroes use the same tick path with zero base resist.
var fire_resist := 0.0
var control_resist := 0.0

func configure_enemy(kind: String, elite: bool, boss: bool) -> void:
	fire_resist = 0.20 if kind in ["demon", "demon_boss"] else 0.0
	control_resist = 0.30 if boss or kind == "demon_boss" else (0.15 if elite else 0.0)


const BADGE_COLORS := {
	"armor_shred": Color("e89c52"),
	"mres_shred": Color("8ce8ff"),
	"marked": Color("ffd866"),
	"slow": Color("6ab4ff"),
	"bleed": Color("d94f4f"),
	"weaken": Color("b88cff"),
	"burn": Color("ff7a3c"),
	"shock": Color("ffe382"),
	"fire_ward": Color("70efd4"),
	"brace": Color("a9bdff"),
}

const BADGE_ORDER := [
	"armor_shred",
	"mres_shred",
	"marked",
	"slow",
	"bleed",
	"weaken",
	"burn", "shock", "fire_ward", "brace",
]

# Each application owns its potency, lifetime and source. Entries cache the
# visible effect for combat queries. Only the two retained bleeds add together.
var effects: Dictionary = {}


func apply(id: String, duration: float, potency: float, source_id: String = "") -> bool:
	if not BADGE_COLORS.has(id) or not is_finite(duration) or not is_finite(potency) or duration <= TIME_EPSILON or potency <= 0.0:
		return false
	duration = minf(duration, MAX_DURATION)
	if RATE_CAPS.has(id):
		potency = minf(potency, float(RATE_CAPS[id]))
	if id in ["slow", "weaken"]:
		potency *= 1.0 - control_resist
	var entry: Dictionary = effects.get(id, {"layers": [], "tick_cd": DOT_TICK_INTERVAL})
	var layers: Array = entry.layers
	var incoming := {"duration": duration, "potency": potency, "source_id": source_id}
	if id == "bleed":
		# Keep the strongest two, breaking ties by remaining duration.
		layers.append(incoming)
		layers.sort_custom(_stronger)
		if layers.size() > BLEED_MAX_STACKS:
			if layers.pop_back() == incoming:
				return false
	else:
		# A shorter, weaker application can never take over. Retain a
		# weaker, longer one only for the interval after a stronger expires.
		for layer: Dictionary in layers:
			if layer.potency >= potency and layer.duration >= duration:
				return false
		for i in range(layers.size() - 1, -1, -1):
			if potency >= layers[i].potency and duration >= layers[i].duration:
				layers.remove_at(i)
		layers.append(incoming)
		layers.sort_custom(_stronger)
		# Dominance pruning sorts remaining lifetimes shortest to longest.
		# Keep the strongest front and the longest fallback under spam.
		if layers.size() > MAX_LAYERS:
			var dropped: Dictionary = layers[MAX_LAYERS - 1]
			layers.remove_at(MAX_LAYERS - 1)
			if dropped == incoming:
				return false
	_refresh(entry, id)
	effects[id] = entry
	return true


func _stronger(a: Dictionary, b: Dictionary) -> bool:
	return a.potency > b.potency if a.potency != b.potency else a.duration > b.duration


func _refresh(entry: Dictionary, id: String) -> void:
	var first: Dictionary = entry.layers[0]
	entry.duration = first.duration
	entry.potency = first.potency
	entry.source_id = first.source_id
	entry.stacks = entry.layers.size() if id == "bleed" else 1


func shred_for(dtype: String) -> float:
	match dtype:
		"physical": return armor_shred()
		"magic": return mres_shred()
	return 0.0


func _rate(id: String) -> float:
	return float(effects[id].potency) if effects.has(id) else 0.0


func fire_multiplier(burn := false) -> float:
	var resistance := maxf(fire_resist, _rate("fire_ward"))
	return (1.0 - resistance) * (1.0 + _rate("shock") if burn else 1.0)


func direct_multiplier() -> float:
	return dmg_taken_mult() * (1.0 - _rate("brace"))


func _tick(id: String, entry: Dictionary, at: float) -> Dictionary:
	var dtype := "true" if id == "bleed" else "magic"
	var amount := float(entry.potency)
	if id == "bleed" and entry.stacks == 2:
		amount += float(entry.layers[1].potency)
	return {
		"id": id, "at": at, "damage": maxi(1, roundi(amount)),
		"damage_type": dtype, "source_id": entry.source_id,
		"flat_shred": shred_for(dtype), "dmg_taken_mult": dmg_taken_mult() * (fire_multiplier(true) if id == "burn" else 1.0)
	}


func step(delta: float) -> Array[Dictionary]:
	var ticks: Array[Dictionary] = []
	if delta <= 0.0 or not is_finite(delta) or effects.is_empty():
		return ticks
	# Stop at each expiry or tick. Resolve simultaneous ticks in a stable
	# order with their original modifiers, then remove expiring layers.
	var left := delta
	while left > 0.0 and not effects.is_empty():
		var span := left
		for id: String in effects:
			var entry: Dictionary = effects[id]
			for layer: Dictionary in entry.layers:
				span = minf(span, layer.duration)
			if id == "burn" or id == "bleed":
				span = minf(span, entry.tick_cd)
		left -= span
		for id in ["bleed", "burn"]:
			if not effects.has(id):
				continue
			var dot: Dictionary = effects[id]
			dot.tick_cd -= span
			if dot.tick_cd <= TIME_EPSILON:
				ticks.append(_tick(id, dot, delta - left))
				dot.tick_cd = DOT_TICK_INTERVAL
		for id: String in effects.keys():
			var entry: Dictionary = effects[id]
			var layers: Array = entry.layers
			for i in range(layers.size() - 1, -1, -1):
				layers[i].duration -= span
				if layers[i].duration <= TIME_EPSILON:
					layers.remove_at(i)
			if layers.is_empty():
				effects.erase(id)
			else:
				_refresh(entry, id)
	return ticks


func remove_effect(id: String) -> bool:
	return effects.erase(id)


func only_bleed_from(source_id: String) -> bool:
	if source_id.is_empty() or not has("bleed"):
		return false
	for layer: Dictionary in effects.bleed.layers:
		if layer.source_id != source_id:
			return false
	return true


func clear_all() -> void:
	effects.clear()


func has_other_bleed(source_id: String) -> bool:
	for layer in effects.get("bleed", {}).get("layers", []):
		if layer.source_id != "" and layer.source_id != source_id:
			return true
	return false

func has(id: String) -> bool:
	return effects.has(id)


func count() -> int:
	return effects.size()


func active_ids() -> Array[String]:
	var out: Array[String] = []
	for id in BADGE_ORDER:
		if effects.has(id):
			out.append(id)
	return out


func armor_shred() -> float:
	if not effects.has("armor_shred"):
		return 0.0
	var entry: Dictionary = effects["armor_shred"]
	return maxf(0.0, float(entry.get("potency", 0.0)))


func mres_shred() -> float:
	if not effects.has("mres_shred"):
		return 0.0
	var entry: Dictionary = effects["mres_shred"]
	return maxf(0.0, float(entry.get("potency", 0.0)))


func damage_dealt_mult() -> float:
	if not effects.has("weaken"):
		return 1.0
	var entry: Dictionary = effects["weaken"]
	return clampf(1.0 - maxf(0.0, float(entry.get("potency", 0.0))), 0.4, 1.0)


func dmg_taken_mult() -> float:
	if not effects.has("marked"):
		return 1.0
	var entry: Dictionary = effects["marked"]
	return maxf(1.0, 1.0 + maxf(0.0, float(entry.get("potency", 0.0))))


func attack_speed_mult() -> float:
	if not effects.has("slow"):
		return 1.0
	var entry: Dictionary = effects["slow"]
	return clampf(1.0 - maxf(0.0, float(entry.get("potency", 0.0))), 0.45, 1.0)


func badge_colors() -> Array[Color]:
	var out: Array[Color] = []
	for id in BADGE_ORDER:
		if effects.has(id):
			out.append(BADGE_COLORS.get(id, Color.WHITE))
	return out
