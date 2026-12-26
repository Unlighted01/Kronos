extends SceneTree

const Rules = preload("res://rpg/CombatAbilities.gd")
const Balance = preload("res://rpg/RpgBalance.gd")
const Stats = preload("res://rpg/CharacterStats.gd")
var total := 0
var failed := 0

func check(label: String, ok: bool) -> void:
	total += 1
	if not ok:
		failed += 1
		push_error("FAIL " + label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var path := preload("res://verification/TestFixture.gd").isolated_root()
	if path.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(path)
	var app := preload("res://Main.gd").new()
	root.add_child(app)
	app.presentation.process_mode = Node.PROCESS_MODE_DISABLED
	var world := app.presentation.world
	var state: RefCounted = world.state
	var expected := {
		"paladin": ["aegis_radiance", 80, 8, 0, 10, 10, 1.0, 0.0, 0.0, 0.0],
		"ranger": ["piercing_rain", 90, 10, 8, 0, 6, 1.0, 0.32, 0.45, 0.0],
		"mage": ["astral_tempest", 120, 12, 0, 0, 8, 4.5, 0.32, 0.45, 0.0],
		"dragoon": ["sky_piercer", 85, 8, 0, 0, 4, 1.0, 0.12, 0.28, 0.0],
		"assassin": ["crimson_execution", 70, 7, 12, 0, 0, 1.0, 0.35, 0.35, 0.50]
	}
	for cls: String in expected:
		var row: Array = expected[cls]
		var skill := Rules.active(cls)
		var stats := Stats.compute({"class_id": cls})
		check(cls + " dispatch", world.has_method(skill.handler) and world.get_method_argument_count(skill.handler) == 3)
		check(cls + " identity", stats.skill_id == row[0] and stats.skill_name == skill.name)
		check(cls + " cost", Balance.skill_cost(cls) == row[1] and skill.cost == row[1])
		check(cls + " regen", stats.mp_regen_combat == row[6])
		for crit in [true, false]:
			for finisher in [true, false]:
				check(cls + " hit", Rules.hit_mana(cls, crit, finisher) == row[2] + (row[3] if crit else 0) + (6 if finisher else 0))
		check(cls + " direct", Rules.defend_mana(cls, false) == row[4])
		check(cls + " guard direct", Rules.defend_mana(cls, true) == row[5])
		check(cls + " base shield", Rules.shield_fraction(cls, false) == row[7])
		check(cls + " guard shield", Rules.shield_fraction(cls, true) == row[8])
		check(cls + " opener", Rules.shield_fraction(cls, false, true) == row[9])
		check(cls + " guard opener", Rules.shield_fraction(cls, true, true) == (0.0 if cls == "paladin" else 0.5))
		check(cls + " harvest", Rules.passive(cls, "kill").is_empty() == (cls != "assassin"))
		for event: String in Rules.LOADOUTS[cls]:
			if event != "active":
				check(cls + " references " + event, not Rules.passive(cls, event).is_empty())
	for cls in ["civilian", "", "unknown"]:
		check(cls + " no active", Rules.active(cls).is_empty() and Balance.skill_cost(cls) == 0)
		check(cls + " no hit", Rules.hit_mana(cls, true, true) == 0)
		check(cls + " no guard", Rules.defend_mana(cls, true) == 0 and Rules.shield_fraction(cls, true, true) == 0)
	check("unknown event", Rules.passive("assassin", "unknown").is_empty())
	_pair_state()
	_formation()
	check("pair selected", state.set_support_pair(["founder_ranger", "founder_mage"]))
	check("depart", world.request_depart_expedition("goblin_forest", 1, "balanced", true))
	check("raid", world.start_dungeon_raid())
	var cid := "founder_ranger"
	var unit: Node = world._find_unit_by_id(cid)
	var c: Dictionary = state.character(cid)
	var partner: Node = world._find_unit_by_id("founder_mage")
	check("raid cannot edit formation", not state.set_formation("founder_mage", true))
	check("raid cannot edit pair", not state.set_support_pair([]))
	partner.statuses.apply("slow", 4.0, 0.12, "enemy")
	partner.statuses.apply("marked", 3.0, 0.08, "enemy")
	c.mp = 90
	unit.class_id = "mage"
	world._execute_signature_skill(unit, 1.0)
	check("wrong class no charge or shield", c.mp == 90 and unit.shield_hp == 0)
	unit.class_id = "ranger"
	unit.incapacitated = true
	world._execute_signature_skill(unit, 1.0)
	check("downed unit rejected", c.mp == 90 and unit.shield_hp == 0)
	check("invalid strikes cannot cleanse", partner.statuses.has("slow") and partner.statuses.has("marked"))
	unit.incapacitated = false
	unit.holds_line = true
	world._execute_signature_skill(unit, 1.0)
	check("paid guard", c.mp == 0 and unit.mp == 0 and unit.shield_hp == roundi(unit.max_hp * 0.45))
	check("one paid cleanse, slow first", not partner.statuses.has("slow") and partner.statuses.has("marked"))
	unit.advance_shield(5.0)
	world._execute_signature_skill(unit, 1.0)
	check("unpaid replay", c.mp == 0 and unit.shield_hp == 0)
	check("no unpaid cleanse", partner.statuses.has("marked"))
	partner.statuses.apply("armor_shred", 4.0, 12.0, "enemy")
	partner.statuses.apply("mres_shred", 4.0, 12.0, "enemy")
	check("second cleanse", world._apply_partner_support(unit) and not partner.statuses.has("marked"))
	check("shred priority", partner.statuses.has("armor_shred") and world._apply_partner_support(unit) and not partner.statuses.has("armor_shred") and partner.statuses.has("mres_shred"))
	check("magic shred last", world._apply_partner_support(unit) and not partner.statuses.has("mres_shred"))
	check("no empty cleanse", not world._apply_partner_support(unit))
	var mana := int(c.mp)
	var charges := int(unit.followup_charge)
	check("fire ward", world._apply_partner_support(partner) and is_equal_approx(unit.statuses.fire_multiplier(), 0.75))
	check("equal ward capped", not world._apply_partner_support(partner))
	check("no charge feedback", unit.followup_charge == charges and int(c.mp) == mana)
	unit.statuses.step(4.0)
	check("ward expired", unit.statuses.fire_multiplier() == 1.0)
	unit.incapacitated = true
	check("no support to downed", not world._apply_partner_support(partner))
	unit.incapacitated = false
	partner.class_id = "assassin"
	check("direct brace", world._apply_partner_support(partner) and is_equal_approx(unit.statuses.direct_multiplier(), 0.94))
	unit.statuses.apply("bleed", 1.0, 5.0, "enemy")
	check("brace excludes ticks", unit.statuses.step(1.0)[0].dmg_taken_mult == 1.0)
	unit.statuses.step(2.0)
	check("brace expired", unit.statuses.direct_multiplier() == 1.0)
	partner.class_id = "paladin"
	unit.apply_shield(1000, 12.0)
	check("preserve stronger shield", not world._apply_partner_support(partner) and unit.shield_hp == 1000 and unit.shield_timer == 12.0)
	unit.advance_shield(12.0)
	check("small shield", world._apply_partner_support(partner) and unit.shield_hp == roundi(unit.max_hp * 0.07))
	unit.advance_shield(4.0)
	check("shield expires", unit.shield_hp == 0)
	partner.class_id = "mage"
	check("unlinked hero ignored", not world._apply_partner_support(world._find_unit_by_id("founder_paladin")))
	_followups(world, unit, c)
	_dragoon(world, unit, c)
	app.lease.release()
	print("RPG_ABILITY_TESTS ", total - failed, "/", total)
	quit(1 if failed else 0)

func _followups(world: Node, ranger: Node, c: Dictionary) -> void:
	var foe: Node = world.enemies[0]
	var pal: Node = world._find_unit_by_id("founder_paladin")
	var mage: Node = world._find_unit_by_id("founder_mage")
	foe.position.x = ranger.position.x + 50
	check("failed casts do not charge", ranger.followup_charge == 1)
	for i in 2:
		c.mp = 90
		world._execute_signature_skill(ranger, 1.0)
		check("paid strike %d" % i, c.mp == 0 and ranger.followup_charge == (2 if i == 0 else 0))
	check("one expose per three casts", foe.statuses.armor_shred() == 8.0)
	foe.statuses.apply("armor_shred", 6, 18, "paladin")
	ranger.followup_charge = 2
	world._charge_followup(ranger)
	check("blocked expose saves charge", ranger.followup_charge == 3 and foe.statuses.armor_shred() == 18)
	foe.statuses.remove_effect("armor_shred")
	foe.statuses.apply("marked", 5.0, 0.15, ranger.char_id)
	ranger.followup_charge = 2
	world._charge_followup(ranger)
	check("marked bonus replaces weaker", foe.statuses.armor_shred() == 14.0)
	foe.statuses.step(4.0)
	check("expose expires", foe.statuses.armor_shred() == 0.0)
	foe.position.x = ranger.position.x + 151
	ranger.followup_charge = 2
	world._charge_followup(ranger)
	world._charge_followup(ranger)
	check("out of reach holds one", ranger.followup_charge == 3 and foe.statuses.armor_shred() == 0.0)
	foe.position.x = ranger.position.x + 150
	world._charge_followup(ranger)
	check("at boundary", ranger.followup_charge == 0 and foe.statuses.armor_shred() == 14.0)
	foe.statuses.clear_all()
	foe.position.x = mage.position.x + 10
	mage.followup_charge = 2
	world._charge_followup(mage)
	check("requires burn", mage.followup_charge == 3 and foe.statuses.mres_shred() == 0.0)
	foe.statuses.apply("burn", 5.0, 3.0, mage.char_id)
	world._charge_followup(mage)
	check("fracture consumes held charge", mage.followup_charge == 0 and foe.statuses.mres_shred() == 16.0)
	check("fracture shocks burn", is_equal_approx(foe.statuses.fire_multiplier(true), 1.2))
	check("burn uses fracture", foe.statuses.step(1.0)[0].flat_shred == 16.0)
	foe.statuses.step(3.0)
	check("fracture expiry", foe.statuses.mres_shred() == 0.0)
	foe.statuses.clear_all()
	var diver := preload("res://rpg/HeroUnit.gd").new()
	diver.class_id = "assassin"
	diver.char_id = "test_diver"
	diver.alive = true
	diver.position = foe.position
	diver.followup_charge = 2
	foe.statuses.apply("bleed", 5.0, 4.0, diver.char_id)
	foe.statuses.apply("bleed", 1.0, 3.0, "second")
	world._charge_followup(diver)
	check("no shared bleed amplification", diver.followup_charge == 3 and not foe.statuses.has("weaken"))
	foe.statuses.step(1.0)
	world._charge_followup(diver)
	check("isolated bleed weakens", diver.followup_charge == 0 and is_equal_approx(foe.statuses.damage_dealt_mult(), 0.9))
	foe.statuses.step(3.0)
	check("brace from isolated bleed", is_equal_approx(diver.statuses.direct_multiplier(), 0.92))
	diver.statuses.step(3.0)
	check("brace expires", diver.statuses.direct_multiplier() == 1.0)
	check("weaken expiry", foe.statuses.damage_dealt_mult() == 1.0)
	diver.free()
	pal.followup_charge = 2
	world._charge_followup(pal)
	check("cleanse held", pal.followup_charge == 3)
	mage.hp = 1
	mage.statuses.apply("burn", 2.0, 3.0, "enemy")
	mage.statuses.apply("weaken", 3.0, 0.15, "enemy")
	pal.statuses.apply("burn", 2.0, 3.0, "enemy")
	world._charge_followup(pal)
	check("ward on recipient only", is_equal_approx(mage.statuses.fire_multiplier(), 0.6) and pal.statuses.fire_multiplier() == 1.0)
	check("lowest ratio first", pal.statuses.has("burn") and not mage.statuses.has("burn"))
	check("one effect only", mage.statuses.has("weaken") and pal.followup_charge == 0)
	pal.followup_charge = 2
	world._charge_followup(pal)
	check("weaken fallback", not mage.statuses.has("weaken"))
	pal.followup_charge = 2
	pal.begin_raid()
	check("new raid resets", pal.followup_charge == 0)
	mage.followup_charge = 2
	mage.take_hit(0, 0)
	check("death resets", mage.followup_charge == 0)
	foe.position = pal.position
	foe.alive = false
	var before := int(pal.hp)
	world._on_enemy_strike(foe, pal, 500, 1.0)
	check("dead enemy strike ignored", pal.hp == before)

func _pair_state() -> void:
	var state := preload("res://rpg/RpgState.gd").new()
	var format := preload("res://core/StateFormat.gd")
	var ranger := "founder_ranger"
	var mage := "founder_mage"
	var pal := "founder_paladin"
	var town := state.data.duplicate(true)
	town.characters[mage].status.incapacitated = true
	town.characters[pal].status.incapacitated = true
	town.characters[pal].hp = 1
	var healed := preload("res://rpg/RpgState.gd").new(town)
	check("town load recovers only healed", not healed.character(mage).status.incapacitated and healed.character(pal).status.incapacitated)
	check("leave town", healed.enter_expedition().ok)
	healed.data.characters[mage].status.incapacitated = true
	healed = preload("res://rpg/RpgState.gd").new(healed.data)
	check("no field revival", healed.character(mage).status.incapacitated)
	check("return checks healed", healed.return_to_town().ok and not healed.character(mage).status.incapacitated and healed.character(pal).status.incapacitated)
	check("old profiles unpaired", state.support_partner(ranger) == "" and format.valid_rpg(state.data))
	for pair in [[ranger],[ranger,ranger],[mage,"absent"],[ranger,mage,pal],["",mage],[123,mage]]:
		var bad := state.data.duplicate(true)
		bad.support_pair = pair
		check("blocked invalid pair " + str(pair), not state.set_support_pair(pair) and not format.valid_rpg(bad))
	var before := state.data.duplicate(true)
	state.writer = func(_d: Dictionary) -> bool: return false
	check("failed link rollback", not state.set_support_pair([mage,ranger]) and state.data == before)
	state.writer = Callable()
	var proposal := [ranger,mage]
	check("pair saved", state.set_support_pair(proposal))
	proposal.clear()
	check("no alias", state.support_partner(mage) == ranger and state.support_partner(ranger) == mage)
	state = preload("res://rpg/RpgState.gd").new(JSON.parse_string(JSON.stringify(state.data)))
	check("load and no third", state.support_partner(mage) == ranger and state.support_partner(pal) == "")
	check("unrelated bench preserves pair", state.remove_from_party(pal) and state.support_partner(mage) == ranger)
	check("replacing partner clears", state.swap_party_member(pal, 0) and state.support_partner(mage) == "")
	check("bench clears", state.set_support_pair([pal,mage]) and state.remove_from_party(mage) and state.support_partner(pal) == "")
	check("no reserve partner", not state.set_support_pair([pal,mage]))
	check("clear is valid", state.set_support_pair([]))

func _dragoon(world: Node, lancer: Node, c: Dictionary) -> void:
	var equipment := preload("res://rpg/EquipmentCatalog.gd")
	var loot := preload("res://rpg/LootCatalog.gd")
	var sprite := preload("res://rpg/SpriteActor.gd")
	var spec: Dictionary = world.manifest.actors.dragoon
	var recipes := loot.class_recipe_ids("dragoon")
	check("twelve recipes", recipes.size() == 12)
	for tid in recipes + ["starter_lancer_mail"]:
		var tpl := equipment.template(tid)
		check("exclusive " + tid, tpl.allowed_classes == ["dragoon"] and equipment.can_class_equip(tid,"dragoon"))
		for slot in tpl.paperdoll:
			var key := str(tpl.paperdoll[slot])
			check("mapped " + tid + slot, key.is_empty() or spec.rows.has(slot + ":" + key))
	var packed: Dictionary = spec.hero_cells
	var tex: Texture2D = world.catalog.acquire("rpg_heroes")
	check("bounded sheet", tex.get_width() <= 8192 and tex.get_height() <= 8192)
	for y in packed.rows.size():
		var valid := true
		for x in packed.rows[y].size():
			var rect := sprite.frame_region(spec,x,y,64,56)
			valid = valid and rect.position.x >= 0 and rect.position.y >= 0 and rect.end.x <= tex.get_width() and rect.end.y <= tex.get_height()
		check("packed row " + str(y), valid)
	for enemy in world.enemies:
		enemy.position.x = lancer.position.x + 200
	lancer.class_id = "dragoon"
	c.class_id = "dragoon"
	lancer.followup_charge = 2
	c.mp = 85
	world._execute_signature_skill(lancer, 1.0)
	check("empty lane keeps payment and charge", c.mp == 85 and lancer.followup_charge == 2)
	var targets := []
	for offset in [65, -10, 45, 79, 20, 30]:
		world._spawn_enemy_unit("demon_boss", false, true, lancer.position.x + offset)
		var target: Node = world.enemies.back()
		target.position.x = lancer.position.x + offset
		targets.append([target, target.hp])
	var line: Array = world._pierce_targets(lancer, 1.0, Rules.active("dragoon"))
	targets[0][0].hp = 1
	check("flank keeps weak target without guard", world.brain._flank_enemy(lancer.position.x,[targets[0][0],targets[4][0]]) == targets[0][0])
	check("guarded flank stays in reach", world.brain._flank_enemy(lancer.position.x,[targets[0][0],targets[4][0]],25.0) == targets[4][0])
	check("guarded flank can close", world.brain._flank_enemy(lancer.position.x,[targets[0][0],targets[2][0]],25.0) == targets[0][0])
	targets[0][0].hp = targets[0][1]
	check("ordered thrust", line == [targets[4][0],targets[5][0],targets[2][0],targets[0][0]])
	c.mp = 84
	world._execute_signature_skill(lancer, 1.0)
	check("unpaid thrust", c.mp == 84 and lancer.followup_charge == 2 and targets[4][0].hp == targets[4][1])
	c.mp = 85
	world._execute_signature_skill(lancer, 1.0)
	check("pin and brace", c.mp == 0 and lancer.followup_charge == 0 and targets[1][0].statuses.has("slow") and lancer.statuses.has("brace"))
	for i in targets.size():
		check("forward cap " + str(i), (targets[i][0].hp < targets[i][1]) == (i in [2,4,5]))
	c.mp = 85
	world._execute_signature_skill(lancer, -1.0)
	check("reverse thrust", targets[1][0].hp < targets[1][1] and c.mp == 0)
	lancer.holds_line = false
	lancer.class_id = "ranger"
	c.class_id = "ranger"
	c.mp = 90
	lancer.position.x = 900
	var foe: Node = targets[0][0]
	foe.position.x = 912
	world.brain._do_role_combat(0.1, lancer, foe, world.state)
	check("default kite", lancer.position.x < 900 and not lancer._pending_strike)
	world.state.data.cast_first = true
	lancer.position.x = 900
	c.mp = 89
	world.brain._do_role_combat(0.1, lancer, foe, world.state)
	check("unpaid kite", lancer.position.x < 900 and not lancer._pending_strike)
	lancer.position.x = 900
	c.mp = 90
	world.brain._do_role_combat(0.1, lancer, foe, world.state)
	check("cast before retreat", lancer.position.x == 900 and lancer._pending_strike and lancer._action_context == "skill")
	lancer.max_hp = 100
	lancer.hp = 51
	check("guard mitigation ranger", is_equal_approx(world._guard_multiplier(lancer), 0.48))
	lancer.class_id = "mage"
	check("guard mitigation mage", is_equal_approx(world._guard_multiplier(lancer), 0.32))
	lancer.hp = 50
	check("brace threshold", is_equal_approx(world._guard_multiplier(lancer), 0.32 * 0.85))
	lancer.class_id = "dragoon"
	lancer.combat_role = "melee"
	check("brace melee", is_equal_approx(world._guard_multiplier(lancer), 0.50 * 0.85))
	lancer.hp = 51
	check("brace ends after healing", is_equal_approx(world._guard_multiplier(lancer), 0.50))

func _formation() -> void:
	var state := preload("res://rpg/RpgState.gd").new()
	var format := preload("res://core/StateFormat.gd")
	var mage := "founder_mage"
	var pal := "founder_paladin"
	var ranger := "founder_ranger"
	check("legacy auto", not state.data.has("preferred_guard") and not state.data.has("cast_first") and state.substitute_guard() == "")
	for cid in [pal, "unknown", 1, false, null]:
		var bad := state.data.duplicate(true)
		bad.preferred_guard = cid
		check("bad guard " + str(cid), not format.valid_rpg(bad))
	var invalid := state.data.duplicate(true)
	invalid.cast_first = "false"
	check("bad stance", not format.valid_rpg(invalid))
	var before := state.data.duplicate(true)
	state.writer = func(_data: Dictionary) -> bool: return false
	check("failed formation save", not state.set_formation(mage, true) and state.data == before)
	state.writer = Callable()
	check("no paladin bonus", not state.set_formation(pal, true) and state.set_formation(mage,true) and state.substitute_guard() == "")
	check("manual choice", state.remove_from_party(pal) and state.substitute_guard() == mage)
	state = preload("res://rpg/RpgState.gd").new(JSON.parse_string(JSON.stringify(state.data)))
	check("restore tactics", state.substitute_guard() == mage and state.data.cast_first)
	state.character(mage).status.incapacitated = true
	check("no solo bonus", state.substitute_guard().is_empty())
	state.character(mage).status.incapacitated = false
	check("swap clears preference", state.swap_party_member(pal, 1) and not state.data.has("preferred_guard") and state.data.cast_first)
	check("reserve invalid", not state.set_formation(mage, false))
	check("bench clears", state.set_formation(ranger, true) and state.remove_from_party(ranger) and not state.data.has("preferred_guard"))
	check("reset stance", state.set_formation("", false) and not state.data.cast_first)
	check("no field changes", state.enter_expedition().ok and not state.set_formation("",true))
