extends SceneTree

const Statuses = preload("res://rpg/StatusSystem.gd")
const Combat = preload("res://rpg/CombatResolver.gd")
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
	check("depart", world.request_depart_expedition("goblin_forest", 1, "balanced", true))
	check("raid", world.start_dungeon_raid())
	_advanced(world)
	_layers()
	_refresh_and_rounding()
	_reductions()
	_runtime(world)
	_cleanup(world)
	_skill_guards(world)
	app.lease.release()
	print("RPG_STATUS_TESTS ", total - failed, "/", total)
	quit(1 if failed else 0)

func _layers() -> void:
	for id in ["burn", "marked", "slow", "armor_shred", "mres_shred", "weaken"]:
		for reverse in [true, false]:
			var s := Statuses.new()
			for strong in [reverse, not reverse]:
				s.apply(id, 1.0 if strong else 3.0, 0.3 if strong else 0.1, "a" if strong else "b")
			check(id + " strongest owns credit", s.effects[id].source_id == "a" and s.effects[id].stacks == 1)
			s.step(1.0)
			check(id + " reverts to weaker", s.effects[id].source_id == "b" and is_equal_approx(s.effects[id].potency, 0.1))
			s.step(2.0)
			check(id + " final expiry", s.count() == 0)
	var s := Statuses.new()
	s.apply("bleed", 1, 9, "strong")
	s.apply("bleed", 2, 3, "weak")
	s.apply("bleed", 4, 1, "extra")
	var ticks := s.step(4)
	check("bleed uses real stack strengths", ticks.size() == 2 and ticks[0].damage == 12 and ticks[1].damage == 3)
	s.apply("burn", 2, 10)
	s.step(0.5)
	s.apply("bleed", 2, 4)
	ticks = s.step(2)
	check("chronological ticks", ticks.size() == 4 and ticks[0].id == "burn" and ticks[1].id == "bleed" and ticks[2].id == "burn")
	s.apply("burn", 3, 0)
	s.apply("unknown", 2, 8)
	check("reject empty damage and invalid IDs", s.count() == 0)

func _runtime(world: Node) -> void:
	var mob: Node = world.enemies[0]
	mob.max_hp = 1000
	mob.stats.mres = 100
	for frames: int in [1, 3, 90, 180]:
		mob.hp = 1000
		mob.statuses.clear_all()
		mob.statuses.apply("burn", 3, 100)
		mob.statuses.apply("marked", 1, 0.5)
		mob.statuses.apply("mres_shred", 2, 100)
		for frame in frames:
			world._step_statuses(3.0 / frames, world.party_members())
		check("expiry order %d frames got %d expected 300" % [frames, 1000 - mob.hp], mob.hp == 700)
	var u: Node = world.hero
	var state: RefCounted = world.state
	var hp := int(u.hp)
	var mp := int(state.character(u.char_id).mp)
	var rng_before := int(state._rng.state)
	u.apply_shield(30, 1.0)
	u.statuses.apply("bleed", 2, 8)
	u.statuses.apply("marked", 2, 0.5)
	u.statuses.apply("armor_shred", 2, 500)
	world._step_statuses(2.5, world.party_members())
	check("shield active through first tick only", u.shield_hp == 0 and u.hp == hp - 12)
	check("periodic damage no mana or roll", state.character(u.char_id).mp == mp and state._rng.state == rng_before)
	u.statuses.apply("mres_shred", 1, 100)
	u.statuses.apply("burn", 1, 10)
	world._step_statuses(1, world.party_members())
	check("hero burn uses live resistance reduction", u.hp == hp - 22)
	u.statuses.apply("armor_shred", 1, 100)
	world._apply_damage_to_hero(u, 20, 0)
	check("incoming physical armor reduction", u.hp == hp - 42)
	mob.stats.armor = 100
	mob.statuses.apply("armor_shred", 2, 60)
	mob.statuses.apply("marked", 2, 0.2)
	check("enemy direct hit path", mob.take_damage(100, 0, "physical", 0.5) == 100)
	mob.statuses.apply("slow", 2, 0.25)
	mob._schedule_attack("attack01", 1.5)
	check("slow lengthens cooldown", mob._attack_cd == 2.0)
	mob.statuses.step(2)
	check("slow expiry preserves scheduled action", mob.statuses.attack_speed_mult() == 1 and mob._attack_cd == 2)
	mob.hp = 1
	mob.statuses.apply("burn", 4, 20)
	mob.statuses.apply("bleed", 4, 20)
	var hits := [0]
	mob.damage_resolved.connect(func(_before: int, _after: int, _max: int): hits[0] += 1)
	world._step_statuses(4, world.party_members())
	check("lethal DoT stops remaining hits", hits[0] == 1 and not mob.alive and mob.statuses.count() == 0)
	u.apply_shield(20, 1)
	u.apply_shield(5, 10)
	check("weak shield cannot prolong strong shield", u.shield_hp == 20 and u.shield_timer == 1.0)
	u.statuses.apply("burn", 3, 2)
	world.abort_dungeon_raid()
	check("abort clears buffs and debuffs", u.shield_hp == 0 and u.shield_timer == 0 and u.statuses.count() == 0)

func _refresh_and_rounding() -> void:
	var s := Statuses.new()
	s.apply("burn", 3, 6, "original")
	s.step(0.9)
	s.apply("burn", 4, 6, "refresh")
	var ticks := s.step(0.1)
	check("refresh preserves first tick", ticks.size() == 1 and ticks[0].damage == 6 and ticks[0].source_id == "refresh")
	s.apply("burn", 1, 12, "strong")
	ticks = s.step(6)
	check("strong partial override", ticks.size() == 3 and ticks[0].damage == 12 and ticks[1].damage == 6 and ticks[2].damage == 6)
	s.apply("bleed", 3, 5)
	s.apply("bleed", 2, 7)
	s.apply("bleed", 1, 8)
	ticks = s.step(5)
	check("third bleed replaces weakest", ticks.size() == 2 and ticks[0].damage == 15 and ticks[1].damage == 7)
	for frame in 100:
		s.apply("marked", 2, 0.2)
	check("repeated mark coalesces", s.effects.marked.layers.size() == 1 and is_equal_approx(s.dmg_taken_mult(), 1.2))
	s.apply("weaken", 1.0, 1.0)
	s.apply("slow", 1.0, 1.0)
	check("existing weaken and slow floors", is_equal_approx(s.damage_dealt_mult(), 0.4) and is_equal_approx(s.attack_speed_mult(), 0.45))
	s.clear_all()
	s.apply("burn", INF, 2.0)
	s.apply("burn", 2, NAN)
	check("nonfinite values rejected", s.count() == 0 and s.step(INF).is_empty())
	for hz: int in [1, 30, 60, 120]:
		s.apply("burn", 3, 4)
		s.apply("bleed", 2, 2)
		s.apply("marked", 2, 0.5)
		var damage := 0
		for frame in 3 * hz:
			for tick in s.step(1.0 / hz):
				damage += roundi(tick.damage * tick.dmg_taken_mult)
		check("combined ticks at %d Hz" % hz, damage == 22 and s.count() == 0)

func _reductions() -> void:
	var s := Statuses.new()
	s.apply("armor_shred", 4, 40)
	s.apply("mres_shred", 4, 10)
	for kind in ["physical", "magic", "true"]:
		for pen: float in [0, 0.25, 0.49]:
			for crit in [false, true]:
				var ctx := {"defender_stats": {"armor": 100, "mres": 80}, "armor_pen": pen, "magic_pen": pen,
					"flat_shred": s.shred_for(kind), "damage_dealt_mult": 0.8, "dmg_taken_mult": 1.25, "defender_shield": 5}
				var roll := {"raw_post_crit": 100, "damage_type": kind, "crit": crit}
				var result := Combat.resolve_impact(ctx, roll)
				var base := 60.0 if kind == "physical" else (70.0 if kind == "magic" else 0.0)
				var expected := base * (1.0 - minf(0.5, pen + (0.1 if crit else 0.0)))
				check(str([kind, pen, crit]), is_equal_approx(result.effective_defense, expected) and result.final_damage == roundi(10000 / (100 + expected)) - 5)
				ctx.flat_shred = 999
				check("cannot shred below zero", Combat.resolve_impact(ctx, roll).effective_defense == 0)

func _cleanup(world: Node) -> void:
	check("second raid", world.start_dungeon_raid())
	var u: Node = world.hero
	u.apply_shield(10, 10)
	u.apply_shield(20, 1)
	check("stronger shield owns duration", u.shield_hp == 20 and u.shield_timer == 1)
	u.apply_shield(20, 2)
	check("equal shield refresh", u.shield_hp == 20 and u.shield_timer == 2)
	u.statuses.apply("burn", 3, 20)
	world._finalize_dungeon_clear()
	check("clear removes residual damage and shield", world.state.is_safe_phase() and u.shield_hp == 0 and u.statuses.count() == 0)
	u.apply_shield(10)
	u.statuses.apply("slow", 5, 0.2)
	u.take_hit(0, 0)
	check("death clears effects", u.shield_hp == 0 and u.statuses.count() == 0)


func _skill_guards(world: Node) -> void:
	check("guard raid", world.start_dungeon_raid())
	var s: RefCounted = world.state
	for u in world.party_members():
		if u.class_id not in ["ranger", "mage"]:
			continue
		var c: Dictionary = s.character(u.char_id)
		c.mp = 0
		world._execute_signature_skill(u, 1.0)
		check(u.class_id + " unpaid", u.shield_hp == 0)
		c.mp = s.skill_cost(u.char_id)
		world._execute_signature_skill(u, 1.0)
		check(u.class_id + " paid", c.mp == 0 and u.shield_hp == roundi(u.max_hp * 0.32) and u.shield_timer == 5.0)
		var hp := int(c.hp)
		world._apply_damage_to_hero(u, 3, 0)
		check(u.class_id + " absorbed", c.hp == hp and u.shield_hp < roundi(u.max_hp * 0.32))
		u.advance_shield(5.0)
		check(u.class_id + " expired", u.shield_hp == 0)
	var diver := preload("res://rpg/HeroUnit.gd").new()
	diver.class_id = "assassin"
	diver.combat_role = "melee_assassin"
	diver.max_hp = 200
	diver.alive = true
	world._apply_skill_guard(diver, true)
	diver.advance_shield(18.0)
	check("opening survives approach", diver.shield_hp == 100 and diver.shield_timer == 7.0)
	world._apply_skill_guard(diver)
	check("execution cannot stack", diver.shield_hp == 100 and diver.shield_timer == 7.0)
	diver.advance_shield(7.0)
	world._apply_skill_guard(diver)
	check("execution after expiry", diver.shield_hp == 70 and diver.shield_timer == 5.0)
	diver.begin_raid()
	diver.incapacitated = true
	world._apply_skill_guard(diver, true)
	check("disabled assassin", diver.shield_hp == 0)
	diver.free()
	world._apply_skill_guard(world.hero)
	check("paladin keeps separate aegis", world.hero.shield_hp == 0)

func _advanced(world: Node) -> void:
	for hz in [1, 30, 60, 120]:
		var s := Statuses.new()
		s.configure_enemy("demon", false, true)
		s.apply("burn", 3, 20)
		s.apply("bleed", 3, 5)
		s.apply("shock", 2, 0.20)
		s.apply("fire_ward", 1, 0.40)
		s.apply("brace", 3, 0.08)
		var fire := []
		var blood := []
		for frame in 3 * hz:
			for tick in s.step(1.0 / hz):
				(fire if tick.id == "burn" else blood).append(roundi(tick.damage * tick.dmg_taken_mult))
		check("ward then shock then resistance %d" % hz, fire == [14, 19, 16])
		check("bleed independent %d" % hz, blood == [5, 5, 5])
		check("joint expiry %d" % hz, s.count() == 0)
	var s := Statuses.new()
	for tier in [[false, false, 1.0], [true, false, 0.85], [true, true, 0.70]]:
		s.clear_all()
		s.configure_enemy("orc", tier[0], tier[1])
		s.apply("slow", 4, 0.25)
		s.apply("weaken", 3, 0.10)
		check("resist slow", is_equal_approx(s.attack_speed_mult(), 1.0 - 0.25 * tier[2]))
		check("resist weaken", is_equal_approx(s.damage_dealt_mult(), 1.0 - 0.10 * tier[2]))
	s.clear_all()
	s.configure_enemy("demon_boss", false, false)
	check("boss template resistance", s.fire_resist == 0.2 and s.control_resist == 0.3)
	s.apply("shock", 5, 1)
	s.apply("fire_ward", 5, 1)
	s.apply("brace", 5, 1)
	s.apply("marked", 5, 3)
	check("defense and vulnerability caps", is_equal_approx(s.direct_multiplier(), 1.2))
	check("shock restricted to burn", is_equal_approx(s.fire_multiplier(), 0.4) and is_equal_approx(s.fire_multiplier(true), 0.5))
	s.clear_all()
	for i in range(1, 21):
		s.apply("armor_shred", i, 21 - i)
	check("bounded fallbacks", s.effects.armor_shred.layers.size() == 4 and s.armor_shred() == 20)
	check("masked application rejected", not s.apply("armor_shred", 1, 5))
	s.step(19)
	check("longest survives", s.armor_shred() == 1)
	s.apply("fire_ward", 9999, 0.2)
	s.step(30)
	check("duration bounded", s.count() == 0)
	var u: Node = world.hero
	var hp := int(u.hp)
	u.statuses.apply("brace", 3, 0.1)
	u.statuses.apply("fire_ward", 5, 0.4)
	world._apply_damage_to_hero(u, 20, 0, "true", false, "hellfire_wave")
	check("ward and brace on fire hit", u.hp == hp - 11)
	world._apply_damage_to_hero(u, 10, 0, "true")
	check("ordinary direct hit skips ward", u.hp == hp - 20)
	u.statuses.apply("bleed", 1, 10)
	world._step_statuses(1.0, world.party_members())
	check("bleed skips brace", u.hp == hp - 30)
	u.statuses.clear_all()
	var c: Dictionary = world.state.character(u.char_id)
	c.hp = hp
	u.hp = hp
