extends RefCounted
## M3-F Phase F3 deterministic, bounded item generator.
## Same (template_id, rarity, gen_seed) always yields the identical item. Never produces Unique items,
## starter armor, illegal/duplicate affixes, or dead class rolls. Pure: touches no game state.
const Equip = preload("res://rpg/EquipmentCatalog.gd")

static func generate(uid: String, template_id: String, rarity: String, gen_seed: int, source := "generated", equipped_by := "") -> Dictionary:
	var tpl: Dictionary = Equip.template(template_id)
	if tpl.is_empty() or bool(tpl.get("starter", false)) or rarity not in Equip.GENERATABLE_RARITIES:
		return {}
	var rules: Dictionary = Equip.RARITY_RULES[rarity]
	var rng := RandomNumberGenerator.new()
	rng.seed = gen_seed

	# 1. Bounded flat-stat quality roll
	var band: Array = rules.band
	var roll_mult := clampf(snappedf(rng.randf_range(float(band[0]), float(band[1])), 0.001), float(band[0]), float(band[1]))

	# 2. Affixes: legal pool, partial Fisher-Yates, per-tier bounded values
	var pool: Array[String] = Equip.legal_affixes(template_id)
	for i: int in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var count := mini(int(rules.affixes), pool.size())
	var affixes: Array = []
	for n: int in count:
		var aid := pool[n]
		var spec: Dictionary = Equip.AFFIXES[aid]
		var rr: Array = Equip.affix_roll_range(aid, template_id)
		var whole := rng.randi_range(int(rr[0]), int(rr[1]))
		affixes.append({"id": aid, "value": float(whole) / 100.0 if bool(spec.pct) else float(whole)})

	# 3. Legendary signature (curated pool, slot-legal)
	var signature := ""
	if bool(rules.signature):
		var sigs: Array[String] = Equip.legal_signatures(template_id)
		if not sigs.is_empty():
			signature = sigs[rng.randi_range(0, sigs.size() - 1)]

	var rec: Dictionary = Equip.make_instance(uid, template_id, equipped_by, source, "")
	rec.rarity = rarity
	rec.roll_mult = roll_mult
	rec.affixes = affixes
	rec.signature_effect = signature
	rec.origin = "generated"
	rec.gen = {"seed": gen_seed, "v": Equip.GEN_VERSION}
	return rec
