extends SceneTree

const Balance = preload("res://rpg/RpgBalance.gd")
const Combat = preload("res://rpg/CombatResolver.gd")
const Hero = preload("res://rpg/HeroUnit.gd")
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
	var tex := app.catalog.acquire("rpg_heroes") as Texture2D
	for cls in ["paladin", "mage", "assassin", "ranger"]:
		for speed: float in [0.5, 1.0, 1.44, 1.8, 2.5]:
			for hz: int in [30, 60, 120]:
				_cadence(world.manifest.actors[cls], tex, cls, speed, hz)
	app.catalog.release("rpg_heroes")
	_rates()
	_interactions(world)
	app.lease.release()
	print("RPG_TRIGGER_TESTS ", total - failed, "/", total)
	quit(1 if failed else 0)

func _cadence(spec: Dictionary, tex: Texture2D, cls: String, speed: float, hz: int) -> void:
	var u := Hero.new()
	u.setup(spec, tex, 100, 100, cls, Balance.CLASS_SPECS[cls].combat_role)
	u.set_attack_speed_mult(speed)
	var hits := [0]
	u.strike_triggered.connect(func(_clip: String, _dir: float): hits[0] += 1)
	var dt := 1.0 / hz
	var count := 0
	var longest := 0.0
	var base := Balance.basic_attack_cd(cls)
	for frame in 30 * hz:
		var fired := u.trigger_ranged() if u.is_ranged_role() else u.trigger_melee()
		if fired:
			count += 1
			longest = maxf(longest, u.actor.clip_base_duration(u.actor.clip) / u.actor.playback_speed)
		u.actor._process(dt)
		u.tick_timers(dt)
	u.tick_timers(3.0)
	var label := "%s %.2fx %dHz" % [cls, speed, hz]
	var expected := ceili(30.0 * speed / base - 0.0000001)
	print("CADENCE ", label, " ", count, "/", expected, " clip/cd ", longest * speed / base)
	check(label + " count %d expected %d" % [count, expected], count == expected)
	check(label + " exactly one hit per swing", hits[0] == count)
	check(label + " clips fit", longest <= base / speed + 1.0e-8)
	u.tick_timers(dt)
	check(label + " no idle credit", u._cooldown_credit == 0.0 and u.trigger_signature_skill() and not u.trigger_signature_skill())
	var skill_cd := (1.25 if u.is_ranged_role() else 0.85) / speed
	check(label + " skill cooldown", is_equal_approx(u._bow_cd if u.is_ranged_role() else u._attack_cd, skill_cd))
	u.free()

func _rates() -> void:
	for target: float in [0.0, 0.08, 0.20, 0.22, 0.45, 0.65]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261219
		var streak := 0
		var crits := 0
		for i in 100000:
			var chance := Combat.effective_crit_chance(target, streak)
			if rng.randf() < chance:
				crits += 1
				streak = 0
			else:
				streak += 1
		print("CRIT ", target, " ", crits)
		check("crit target %.2f got %d/100000" % [target, crits], absf(crits / 100000.0 - target) < 0.005)

func _interactions(world: Node) -> void:
	var state: RefCounted = world.state
	var cid := "test_trigger_assassin"
	var c := preload("res://core/StateFormat.gd").make_character(cid, "HALEN", "assassin", "normal", ["agile"], "recruit", "reserve", -1, 1, 0, 0)
	var inv: Dictionary = state.data.inventory
	var uid := "itm_" + str(int(inv.next_uid))
	inv.next_uid += 1
	inv.items[uid] = preload("res://rpg/EquipmentCatalog.gd").make_instance(uid, "starter_nightweave_tunic", cid, "starter", cid)
	c.equipment.armor = uid
	state.data.characters[cid] = c
	check("fourth party member", state.swap_party_member(cid, 3))
	world.rebuild_party()
	check("depart", world.request_depart_expedition("goblin_forest", 1, "balanced", true))
	state._crit_streaks[cid] = 5
	check("raid clears streak", world.start_dungeon_raid() and state.crit_miss_streak(cid) == 0)
	var u: Node = world._find_unit_by_id(cid)
	state._crit_streaks[cid] = 2
	state.resolve_character_hit(cid, {}, 1.0, -1, "true")
	state.roll_character_attack(cid, -1, 1.0, "true")
	state.resolve_character_hit(cid, {}, 1.0, 1)
	state.roll_character_attack(cid, 0)
	check("forced and ineligible rolls preserve streak", state.crit_miss_streak(cid) == 2)
	state.resolve_character_hit(cid, {"crit_resist": 1.0})
	check("resisted roll cannot farm protection", state.crit_miss_streak(cid) == 2)
	var shot: Dictionary = state.roll_character_attack(cid)
	check("one launch update", state.crit_miss_streak(cid) == (0 if shot.crit else 3))
	check("independent hero streak", state.crit_miss_streak("founder_mage") == 0)
	check("bonus and resist cancel", is_equal_approx(Combat.effective_crit_chance(0.22, 1, 0.1, 0.1), Combat.effective_crit_chance(0.22, 1)))
	check("bounded protection", Combat.effective_crit_chance(0.22, 4) == Combat.effective_crit_chance(0.22, 99))
	var enemy_roll := Combat.resolve_hit({"attacker_stats": {"crit_chance": 0.08}, "raw_override": 10, "force_crit": 0})
	check("enemy independent probability", is_equal_approx(enemy_roll.effective_crit_chance, 0.08))
	state.character(cid).mp = 0
	var enemy: Node = world.enemies[0]
	enemy.apply_resolved_damage(99999, 1.0)
	state.writer = func(_candidate: Dictionary) -> bool: return false
	world._on_enemy_died(enemy)
	check("failed kill gives no mana", state.pending_outcome() == "kill" and state.character(cid).mp == 0 and u.kill_mana_cd == 0)
	state.writer = func(_candidate: Dictionary) -> bool: return true
	world.retry_settlement()
	check("committed retry pays once", state.character(cid).mp == 7 and u.mp == 7 and u.kill_mana_cd == 2.0)
	world._on_enemy_died(enemy)
	check("stale callback ignored", state.character(cid).mp == 7 and world.combat_kills == 1)
	_grant(world)
	check("same tick blocked", state.character(cid).mp == 7)
	for i in 59:
		u.tick_timers(1.0 / 30)
	_grant(world)
	check("just before cooldown", state.character(cid).mp == 7)
	u.tick_timers(1.0 / 30)
	_grant(world)
	check("exactly at cooldown", state.character(cid).mp == 14)
	check("basic crit finisher independent", state.grant_combat_hit_mana(cid, true, true) == 25)
	u.tick_timers(2.0)
	state.gain_mana(cid, 1000)
	_grant(world)
	check("full pool no stored proc", u.kill_mana_cd == 0)
	state.consume_mana(cid, 2)
	_grant(world)
	check("partial gain respects cap", state.character(cid).mp == state.character(cid).max_mp and u.kill_mana_cd == 2.0)
	u.begin_raid()
	state.character(cid).mp = 0
	u.incapacitated = true
	_grant(world)
	check("incapacitated hero ineligible", state.character(cid).mp == 0 and u.kill_mana_cd == 0)
	u.incapacitated = false
	# A second living Assassin splits one party kill pool.
	var other: Node = world._find_unit_by_id("founder_ranger")
	other.class_id = "assassin"
	state.character(other.char_id).mp = 0
	world._share_kill_mana()
	check("stale unit cannot subscribe to kills", state.character(other.char_id).mp == 0 and other.kill_mana_cd == 0)
	state.character(other.char_id).class_id = "assassin"
	state.character(other.char_id).mp = 0
	state.character(cid).mp = 0
	other.kill_mana_cd = 0
	u.kill_mana_cd = 0
	_grant(world)
	check("one pool", state.character(cid).mp + state.character(other.char_id).mp == 7 and state.character(cid).mp in [3, 4])
	check("both cooldowns", u.kill_mana_cd == 2.0 and other.kill_mana_cd == 2.0)
	u.tick_timers(2.0)
	other.tick_timers(2.0)
	_grant(world)
	check("odd point rotates", state.character(cid).mp == 7 and state.character(other.char_id).mp == 7)
	other.incapacitated = true
	u.tick_timers(2.0)
	_grant(world)
	check("lone survivor pool", state.character(cid).mp == 14)
	other.incapacitated = false
	other.class_id = "ranger"
	state.character(other.char_id).class_id = "ranger"
	var effects := preload("res://rpg/StatusSystem.gd").new()
	effects.apply("bleed", 4.0, 5.0, cid)
	check("own bleed", not effects.has_other_bleed(cid))
	effects.apply("bleed", 1.0, 4.0, "other")
	check("overlap", effects.has_other_bleed(cid))
	effects.step(1.0)
	check("overlap expires", not effects.has_other_bleed(cid))
	u.trigger_melee("forge")
	check("work does not advance combat combo", u._combo == 0)

func _grant(world: Node) -> void:
	# Isolate the post-commit trigger from unrelated XP and level-up gains.
	world._spawn_enemy_unit("goblin", false, false)
	world._finish_kill(world.enemies.back(), {"gold": 0})
