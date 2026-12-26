extends SceneTree

const State = preload("res://rpg/RpgState.gd")
const World = preload("res://rpg/WorldStrip.gd")
const Catalog = preload("res://rpg/ExpeditionCatalog.gd")
const Format = preload("res://core/StateFormat.gd")
const FOREST := "goblin_forest"
const ORCS := "orc_highlands"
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
	_access()
	_progress()
	_compatibility()
	_settlement()
	_portal()
	print("RPG_CAMPAIGN_TESTS ", total - failures, "/", total)
	quit(1 if failures else 0)

func _access() -> void:
	var s := State.new()
	check("locked region has no stages", s.highest_unlocked_stage_in_region(ORCS) == 0)
	check("locked stage selection", not s.select_expedition_region(FOREST, 5))
	s = State.new()
	check("direct boss departure", not s.enter_expedition(FOREST, 5).ok)
	s = State.new()
	var world := World.new()
	world.state = s
	check("no transition for locked stage", not world.request_depart_expedition(FOREST, 5) and not world.is_transitioning())
	world.free()
	s.data.highest_dungeon_unlocked = 4
	s.add_resource("gold", 1)
	check("legacy unlock does not open regions", not s.is_region_unlocked(ORCS))
	s = State.new()
	s.enter_expedition(FOREST, 1)
	s.data.world.stage_index = 5
	check("locked raid start", not s.start_dungeon().ok)
	s = State.new()
	s.region_data(FOREST).highest_stage_cleared = 4
	s.data.outbreak.gauge = 100
	s.enter_expedition(FOREST, 5)
	var raid := s.start_dungeon(true)
	var result := s.complete_dungeon(raid.clear_id)
	check("outbreak rewards", result.ok and result.was_outbreak and s.data.outbreak.clears == 1 and s.pending_return_clears() == 1)
	check("outbreak cannot clear boss", not s.region_data(FOREST).boss_defeated and not s.is_region_unlocked(ORCS) and s.region_data(FOREST).highest_stage_cleared == 4)

func _progress() -> void:
	var s := State.new()
	for rid: String in Catalog.REGION_ORDER:
		check(rid + " departure", s.enter_expedition(rid, 1).ok)
		for stage in range(1, 6):
			var tag := "%s %d" % [rid, stage]
			check(tag + " select", s.select_expedition_stage(stage))
			check(tag + " skip blocked", not s.select_expedition_stage(stage + 1))
			var start := s.start_dungeon()
			if not start.ok:
				check(tag + " raid", false)
				return
			var result := s.complete_dungeon(start.clear_id)
			check(tag + " clear", result.ok)
			var expected := "R%d-%d" % [int(Catalog.region_spec(rid).index), stage + 1]
			if stage == 5:
				var next_id := Catalog.next_region_id(rid)
				expected = "" if next_id.is_empty() else str(Catalog.region_spec(next_id).short)
			check(tag + " unlock notice", result.campaign_unlock == expected and result.unlocked_stage == 0)
			check(tag + " duplicate rejected", not s.complete_dungeon(start.clear_id).ok)
			var rec := s.region_data(rid)
			check(tag + " progress", rec.highest_stage_cleared == stage and rec.stage_clears.get(str(stage)) == 1)
			check(tag + " unlock mirror", rec.highest_stage_unlocked == mini(5, stage + 1))
			check(tag + " boss", rec.boss_defeated == (stage == 5))
			var following := Catalog.next_region_id(rid)
			if following != "":
				check(tag + " next region", s.is_region_unlocked(following) == (stage == 5))
		check(rid + " return", s.return_to_town().ok and Format.valid_rpg(s.data))
		s = State.new(JSON.parse_string(JSON.stringify(s.data)))


func _compatibility() -> void:
	var s := State.new()
	var initial := s.data.duplicate(true)
	for stage in [-2, 0, 2, 5, 6, 100]:
		check("reject invalid stage %d" % stage, not s.select_expedition_region(FOREST, stage) and not s.enter_expedition(FOREST, stage).ok and s.data == initial)
	check("unknown region", not s.enter_expedition("unknown", 1).ok and s.data == initial)
	var old := initial.duplicate(true)
	old.campaign = Format.fresh_campaign(2)
	old.highest_dungeon_unlocked = 2
	old.campaign.regions[FOREST].highest_stage_cleared = 3
	old.world.stage_index = 5
	s = State.new(old)
	check("stale selection repaired", s.selected_stage_index() == 4 and s.region_data(FOREST).highest_stage_unlocked == 4)
	check("legacy region survives", s.is_region_unlocked(ORCS) and not s.region_data(FOREST).boss_defeated)
	check("cross-region default is first stage", s.enter_expedition(ORCS).ok and s.selected_stage_index() == 1 and s.data.selected_dungeon == 2)
	check("no region switch away from town", not s.select_expedition_region(FOREST) and not s.select_dungeon(1))
	check("return from old save", s.return_to_town().ok and Format.valid_rpg(s.data))
	old.world.region_id = "demon_wastes"
	s = State.new(old)
	check("stale locked region repaired", s.selected_region_id() == FOREST and s.selected_stage_index() == 1 and not s.is_region_unlocked("demon_wastes"))
	s = State.new()
	s.data.highest_dungeon_unlocked = 2
	check("legacy selector cannot switch portal to Orcs", s.select_dungeon(2) and s.selected_region_id() == FOREST and not s.can_enter_expedition(ORCS))
	s = State.new()
	s.character("founder_paladin").level = 3
	s.enter_expedition(FOREST)
	var raid := s.start_dungeon()
	check("level three clear", s.complete_dungeon(raid.clear_id).ok and not s.is_region_unlocked(ORCS))
	raid = s.start_dungeon()
	var repeat_clear := s.complete_dungeon(raid.clear_id)
	check("repeat clear only counts once per raid", repeat_clear.ok and repeat_clear.campaign_unlock == "" and s.region_data(FOREST).stage_clears["1"] == 2 and s.highest_unlocked_stage_in_region(FOREST) == 2)

func _settlement() -> void:
	var s := State.new()
	s.region_data(FOREST).highest_stage_cleared = 4
	s.enter_expedition(FOREST, 5)
	var raid := s.start_dungeon()
	check("no changes mid-raid", not s.select_expedition_stage(1) and not s.select_expedition_region(FOREST, 1))
	var before := s.data.duplicate(true)
	s.writer = func(_candidate: Dictionary) -> bool: return false
	var result := s.complete_dungeon(raid.clear_id)
	check("failed save keeps boss locked", not result.ok and s.data == before and not s.is_region_unlocked(ORCS))
	s.writer = Callable()
	result = s.complete_dungeon(raid.clear_id)
	check("retry grants one unlock", result.ok and result.campaign_unlock == "R2 HIGHLAND" and s.is_region_unlocked(ORCS) and s.pending_return_clears() == 1)
	check("retry cannot pay twice", not s.complete_dungeon(raid.clear_id).ok and s.region_data(FOREST).stage_clears["5"] == 1)
	s.return_to_town()
	s = State.new(JSON.parse_string(JSON.stringify(s.data)))
	check("boss unlock survives reload", s.is_region_unlocked(ORCS) and s.enter_expedition(ORCS, 1).ok and s.data.selected_dungeon == 2)
	s.data.outbreak.gauge = 100
	raid = s.start_dungeon(true)
	var old_region := s.region_data(ORCS).duplicate(true)
	result = s.complete_dungeon(raid.clear_id)
	check("outbreak skips legacy stage count", s.stage_clear_count(2) == 0 and s.data.highest_dungeon_cleared == 1)
	check("outbreak keeps normal progress", result.was_outbreak and result.campaign_unlock == "" and s.region_data(ORCS) == old_region and s.highest_unlocked_stage_in_region(ORCS) == 1)
	raid = s.start_dungeon()
	s.data.world.stage_index = 5
	before = s.data.duplicate(true)
	check("invalid destination at settlement", not s.complete_dungeon(raid.clear_id).ok and s.data == before)


func _portal() -> void:
	var s := State.new()
	var panel := preload("res://rpg/ManagementPanel.gd").new()
	panel.state = s
	var clicks := []
	panel.select_stage_requested.connect(func(stage: int) -> void: clicks.append(stage))
	panel._click_expedition(panel._exp_stage_rect(4, true).get_center())
	check("locked stage click suppressed", clicks.is_empty())
	clicks.clear()
	panel._click_expedition(panel._exp_stage_rect(0, true).get_center())
	check("open stage click", clicks == [1])
	panel.free()
