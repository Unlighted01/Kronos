extends SceneTree

const Balance = preload("res://rpg/RpgBalance.gd")
var total := 0
var failed := 0

func check(label: String, passed: bool) -> void:
	total += 1
	if not passed:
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
	var cid := "founder_mage"
	state.character(cid).level = 6
	state._sync_all_max_hp(state.data, 0)
	state.gain_mana(cid, 999)
	check("departure", world.request_depart_expedition("goblin_forest", 1, "balanced", true))
	world._mp_regen_accum[cid] = 0.99
	check("raid", world.start_dungeon_raid())
	check("raid clears fractional town regen", float(world._mp_regen_accum.get(cid, 0)) == 0.0)
	var mage: Node = world._find_unit_by_id(cid)
	check("level 6 opener", state.character(cid).max_mp == 170 and state.character(cid).mp == 42)
	state.character(cid).mp = 119
	check("below cost", not state.can_cast_skill(cid))
	state.character(cid).mp = 120
	check("ready at fixed cost", state.can_cast_skill(cid))
	state.character(cid).mp = 150
	mage.position.x = 1150
	world._execute_signature_skill(mage, 1.0)
	check("preserve surplus", state.character(cid).mp == 30 and mage.mp == 30)
	world._execute_signature_skill(mage, 1.0)
	check("no double spend", state.character(cid).mp == 30)
	var party: Array = world.party_members()
	for u in party:
		state.character(u.char_id).mp = 0
		u.sync_mp(0, u.max_mp)
	world._mp_regen_accum.clear()
	for frame in 60:
		world._step_mana_regen(1.0 / 30.0, party)
	check("Mage regen after two seconds", state.character(cid).mp == 9)
	check("Paladin regen after two seconds", state.character("founder_paladin").mp == 2)
	for u in party:
		if u != mage:
			u.mp_pot_cd = 15
	var stock := int(state.potion_count("mp_potion"))
	state.character(cid).mp = 120
	mage.sync_mp(0, 170)
	world._step_auto_potions(party)
	check("stale display cannot consume potion", state.potion_count("mp_potion") == stock)
	mage.mp_pot_cd = 0
	state.character(cid).mp = 0
	mage.sync_mp(0, 170)
	stock = int(state.potion_count("mp_potion"))
	var saved := {}
	state.writer = func(candidate: Dictionary) -> bool:
		saved.merge(candidate.duplicate(true), true)
		return false
	world._step_auto_potions(party)
	check("failed write keeps mana and stock", state.character(cid).mp == 0 and state.potion_count("mp_potion") == stock and mage.mp_pot_cd == 0)
	check("one transaction for stock and mana", saved.characters[cid].mp == 54 and saved.potions.mp_potion == stock - 1)
	state.writer = func(_candidate: Dictionary) -> bool: return true
	world._step_auto_potions(party)
	check("potion sized to cost", state.character(cid).mp == 54 and mage.mp == 54 and state.potion_count("mp_potion") == stock - 1)
	state.character(cid).mp = 0
	mage.sync_mp(0, 170)
	world._step_auto_potions(party)
	check("potion cooldown", state.character(cid).mp == 0 and state.potion_count("mp_potion") == stock - 1)
	_more(state, world)
	app.lease.release()
	print("RPG_MANA_TESTS ", total - failed, "/", total)
	quit(1 if failed else 0)

func _more(state: RefCounted, world: Node) -> void:
	var cid := "founder_mage"
	var mage: Node = world._find_unit_by_id(cid)
	var party: Array = world.party_members()
	var c: Dictionary = state.character(cid)
	var levels: Dictionary = state.data.duplicate(true)
	levels.characters[cid].xp = Balance.xp_for_level(6) - 1
	state._apply_party_xp(levels, 1)
	check("fixed level burst", levels.characters[cid].mp == 36 and levels.characters[cid].level == 7)
	check("missing and civilian never cast", not state.can_cast_skill("missing") and Balance.skill_cost("civilian") == 0)
	var costs := {"paladin": 80, "ranger": 90, "mage": 120, "assassin": 70}
	for cls in costs:
		var hero := c.duplicate(true)
		hero.class_id = cls
		hero.max_mp = 500
		hero.mp = costs[cls] - 1
		state.data.characters[cid] = hero
		check(cls + " under cost", not state.can_cast_skill(cid))
		hero.mp += 1
		check(cls + " exact cost", state.can_cast_skill(cid) and state.skill_cost(cid) == costs[cls])
		hero.status.incapacitated = true
		check(cls + " downed", not state.can_cast_skill(cid) and state.grant_combat_hit_mana(cid, true, true) == 0)
	state.data.characters[cid] = c
	for fps: int in [30, 60, 120]:
		c.mp = 0
		world._mp_regen_accum.clear()
		for frame in fps * 10:
			world._step_mana_regen(1.0 / fps, party)
		check("Mage 10s at %d Hz" % fps, c.mp == 45 and mage.mp == 45)
	c.mp = c.max_mp - 1
	world._step_mana_regen(1.0, party)
	check("no stored overflow", c.mp == c.max_mp and world._mp_regen_accum[cid] == 0)
	c.mp = 37
	check("above potion threshold", state.use_combat_mp_potion(cid) == 0)
	c.mp = 36
	check("at potion threshold", state.use_combat_mp_potion(cid) == 54 and state.character(cid).mp == 90)
	state.data.potions.mp_potion = 0
	state.character(cid).mp = 0
	check("empty stock", state.use_combat_mp_potion(cid) == 0 and state.character(cid).mp == 0)
	var pal := "founder_paladin"
	var tank: Dictionary = state.character(pal)
	tank.mp = 0
	state.damage_character_detailed(pal, 10, "physical", {"defender_shield": 100})
	check("absorbed attack grants once", tank.mp == 10)
	state.damage_character_detailed(pal, 10, "physical", {"defender_immune": true})
	check("immune grants nothing", tank.mp == 10)
	state.damage_character_detailed(pal, 10, "physical", {"defender_shield": 2})
	check("split shield and HP grants once", tank.mp == 20)
	state.damage_character_detailed(pal, 99999, "true")
	check("lethal attack grants nothing", tank.hp == 0 and tank.mp == 20)
