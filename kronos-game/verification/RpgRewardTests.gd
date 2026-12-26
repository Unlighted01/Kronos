extends SceneTree

const State = preload("res://rpg/RpgState.gd")
const Catalog = preload("res://rpg/ExpeditionCatalog.gd")
const Loot = preload("res://rpg/LootCatalog.gd")
const Format = preload("res://core/StateFormat.gd")
var total := 0
var failures := 0

func check(label: String, ok: bool) -> void:
	total += 1
	if not ok:
		failures += 1
		push_error("FAIL " + label)

func _initialize() -> void:
	if preload("res://verification/TestFixture.gd").isolated_root().is_empty():
		quit(1)
		return
	for rid: String in Catalog.REGION_ORDER:
		_curve(rid)
		_income(rid)
		_hall(rid)
		_failed_run(rid, false)
		_failed_run(rid, true)
		for ob in [false, true]:
			_boss(rid, ob)
	print("RPG_REWARD_TESTS ", total - failures, "/", total)
	quit(1 if failures else 0)

func _boss(rid: String, ob: bool) -> void:
	var s := State.new()
	s._rng.seed = 17
	s.region_data(rid).unlocked = true
	s.region_data(rid).highest_stage_cleared = 4
	s.data.outbreak.gauge = 100 if ob else 0
	var label := rid + (" outbreak" if ob else " boss")
	var trophy: String = Loot.REGION_BOSS_TROPHY[rid]
	check(label + " depart", s.enter_expedition(rid, 5).ok)
	var raid := s.start_dungeon(ob)
	check(label + " start", raid.ok and raid.is_outbreak == ob)
	var elite := s.award_kill(raid.core_kind, raid.gold_mult, true, false)
	check(label + " elite no trophy", not elite.drops.has(trophy))
	var boss := s.award_kill(raid.boss_kind, raid.gold_mult, false, true)
	check(label + " no premature trophy", not boss.drops.has(trophy))
	var before := s.data.duplicate(true)
	s.writer = func(_d: Dictionary) -> bool: return false
	check(label + " failed write", not s.complete_dungeon(raid.clear_id).ok and s.data == before)
	s.writer = Callable()
	var clear := s.complete_dungeon(raid.clear_id)
	check(label + " single trophy", clear.ok and clear.drops.get(trophy) == 1 and s.data.expedition_satchel.get(trophy) == 1)
	check(label + " payout", s.data.resources.gold == before.resources.gold + raid.clear_gold and clear.xp == raid.clear_xp)
	check(label + " replay", not s.complete_dungeon(raid.clear_id).ok)
	check(label + " bank", s.return_to_town().ok and s.material_count(trophy) == 1 and Format.valid_rpg(s.data))


func _curve(rid: String) -> void:
	var previous_gold := 0
	var previous_xp := 0
	var biome: String = Loot.REGION_BIOME_MAT[rid]
	var trophy: String = Loot.REGION_BOSS_TROPHY[rid]
	for n in range(1, 7):
		var ob := n == 6
		var stage := 1 if ob else n
		var label := "%s %d" % [rid, n]
		var spec := Catalog.stage_spec(rid, stage, 0, ob)
		check(label + " gold progression", spec.clear_gold > previous_gold)
		check(label + " xp progression", spec.clear_xp > previous_xp)
		var index := Catalog.REGION_ORDER.find(rid)
		if index > 0:
			var earlier := Catalog.stage_spec(Catalog.REGION_ORDER[index - 1], stage, 0, ob)
			check(label + " regional gold", spec.clear_gold > earlier.clear_gold)
			check(label + " regional XP", spec.clear_xp > earlier.clear_xp)
		previous_gold = spec.clear_gold
		previous_xp = spec.clear_xp
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		var valid := true
		for attempt in 64:
			var drops := Loot.roll_clear_bonus_drops(rid, stage, ob, rng)
			var regular := Loot.roll_mob_drops(spec.core_kind, rid, stage, false, ob, rng)
			var elite := Loot.roll_mob_drops(spec.core_kind, rid, stage, true, ob, rng)
			valid = valid and drops.get(biome, 0) == [0, 0, 1, 1, 2, 3][n - 1]
			valid = valid and drops.get(trophy, 0) == int(n >= 5)
			valid = valid and drops.get("outbreak_essence", 0) == (2 if ob else 0)
			valid = valid and not regular.has("outbreak_essence") and elite.get("outbreak_essence", 0) == int(ob)
			valid = valid and not regular.has(trophy) and not elite.has(trophy)
			for bag in [regular, elite, drops]:
				for mat in bag:
					valid = valid and Loot.MATERIALS.has(mat) and bag[mat] > 0
		check(label + " material rolls", valid)
		var s := State.new()
		s.region_data(rid).unlocked = true
		s.region_data(rid).highest_stage_cleared = stage - 1
		s.data.outbreak.gauge = 100 if ob else 0
		s.enter_expedition(rid, stage)
		var raid := s.start_dungeon(ob)
		var kill := s.award_kill(spec.core_kind, raid.gold_mult)
		var enemy: Dictionary = s.Balance.ENEMY_TABLE[spec.core_kind]
		check(label + " single kill scaling", kill.gold == floori(enemy.gold * spec.gold_mult) and kill.xp == enemy.xp)
		var clear := s.complete_dungeon(raid.clear_id)
		check(label + " victory totals", clear.ok and s.data.resources.gold == kill.gold + spec.clear_gold and clear.xp == spec.clear_xp)

func _failed_run(rid: String, wipe: bool) -> void:
	var s := State.new()
	s.region_data(rid).unlocked = true
	s.region_data(rid).highest_stage_cleared = 4
	s.enter_expedition(rid, 5)
	var raid := s.start_dungeon()
	var kill := s.award_kill(raid.boss_kind, raid.gold_mult, false, true)
	if wipe:
		for cid in s.active_party_ids():
			s.character(cid).hp = 0
	check(rid + " abort or defeat", s.abort_dungeon(raid.clear_id))
	check(rid + " no bonus after failed raid", s.data.resources.gold == kill.gold and s.data.dungeon_clears == 0 and s.pending_return_clears() == 0)
	check(rid + " no trophy after failed raid", not s.data.expedition_satchel.has(Loot.REGION_BOSS_TROPHY[rid]) and not s.data.materials.has(Loot.REGION_BOSS_TROPHY[rid]))


func _hall(rid: String) -> void:
	var s := State.new()
	s.add_resource("gold", 1000)
	s.add_resource("wood", 100)
	s.add_resource("stone", 100)
	s.advance_cottage()
	s.advance_smithy()
	check(rid + " hall built", s.advance_town_hall())
	s.region_data(rid).unlocked = true
	s.region_data(rid).highest_stage_cleared = 4
	s.enter_expedition(rid, 5)
	var spec := Catalog.stage_spec(rid, 5)
	var expected := floori(spec.clear_gold * 1.25)
	check(rid + " portal gold", s.clear_gold_for(spec) == expected)
	var raid := s.start_dungeon()
	var gold := int(s.data.resources.gold)
	var clear := s.complete_dungeon(raid.clear_id)
	check(rid + " hall applied once", clear.gold == expected and s.data.resources.gold == gold + expected)


# A stage bonus needs a victory. A single kill pays the regional rate
# even on an Outbreak, except for the original Forest progression.
func _income(rid: String) -> void:
	var index := Catalog.REGION_ORDER.find(rid)
	var expected := [
		[18, 23, 27, 32, 36, 42],
		[38, 73, 122, 457, 616, 880],
		[75, 126, 278, 479, 835, 1600],
		[135, 218, 385, 788, 1830, 2774]
	]
	for column in 6:
		var ob := column == 5
		var stage := 1 if ob else column + 1
		var label := "%s payout %d" % [rid, column]
		var s := State.new()
		s.region_data(rid).unlocked = true
		s.region_data(rid).highest_stage_cleared = 4
		s.data.outbreak.gauge = 100 if ob else 0
		s.enter_expedition(rid, stage)
		var raid := s.start_dungeon(ob)
		var rate := float([1.0, 1.0, 0.80, 0.75][index])
		if index == 0:
			rate = 1.65 if ob else (1.0 + column * 0.18)
		check(label + " fixed clear", raid.ok and raid.clear_gold == expected[index][column])
		check(label + " kill rate", is_equal_approx(raid.gold_mult, rate))
		var kill := s.award_kill(raid.core_kind, raid.gold_mult, true)
		var gold := floori(float(s.Balance.ENEMY_TABLE[raid.core_kind].gold) * rate * 1.5)
		check(label + " elite once", kill.ok and kill.gold == gold)
		check(label + " retreat keeps kill only", s.abort_dungeon(raid.clear_id) and s.data.resources.gold == gold)
