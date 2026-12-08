extends SceneTree
const Format = preload("res://core/StateFormat.gd")
const Repo = preload("res://core/SaveRepository.gd")
const World = preload("res://core/WorldSession.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
const Lease = preload("res://core/ProfileLease.gd")
const Shell = preload("res://desktop/DesktopShell.gd")
const RpgState = preload("res://rpg/RpgState.gd")
const Balance = preload("res://rpg/RpgBalance.gd")

var checks: Array[Dictionary] = []
var test_root := ""

class FailedReplace extends "res://core/SaveRepository.gd":
	func _replace(source: String, target: String) -> Error:
		if target.ends_with("/state.json"):
			return ERR_FILE_CANT_WRITE
		return super._replace(source, target)

func _initialize() -> void:
	_run.call_deferred()

func check(name: String, passed: bool) -> void:
	checks.append({"name": name, "passed": passed})
	if not passed:
		push_error("FAIL: " + name)

func write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert(file != null)
	file.store_string(text)
	file.close()

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--test-root="):
			test_root = arg.trim_prefix("--test-root=")
	if test_root.is_empty():
		push_error("An isolated --test-root is required")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(test_root)

	# Persistence & recovery
	var repo := Repo.new(test_root.path_join("roundtrip"))
	check("fresh profile", repo.load_state(1000).source == "fresh")
	var state := Format.fresh(1000)
	check("first save", repo.save_state(state) == OK)
	state.elapsed_world_seconds = 10.0
	state.rpg.resources.wood = 7
	state.rpg.cottage_stage = 2
	state.rpg.town_hall_stage = 1
	state.rpg.dungeon_clears = 3
	state.rpg.highest_dungeon_unlocked = 2
	state.rpg.selected_dungeon = 2
	state.rpg.highest_dungeon_cleared = 1
	check("replace existing save", repo.save_state(state) == OK)
	var loaded := repo.load_state(1000)
	check("roundtrip preserves rpg v4 state", loaded.ok and loaded.state.rpg.resources.wood == 7 and loaded.state.rpg.highest_dungeon_unlocked == 2 and loaded.state.rpg.selected_dungeon == 2 and loaded.state.rpg.phase == "safe")
	write(repo.directory.path_join("state.json"), "{broken")
	var recovered := repo.load_state(1000)
	check("corrupt primary recovers last valid backup", recovered.ok and recovered.source == "state.previous.json" and recovered.state.rpg.cottage_stage == 0)
	check("recovered state can be persisted", repo.save_state(recovered.state) == OK)
	write(repo.directory.path_join("state.json"), JSON.stringify({"schema_version": 99, "state": state}))
	var before := FileAccess.get_file_as_string(repo.directory.path_join("state.json"))
	check("newer schema refuses downgrade", repo.load_state(1000).get("error") == "newer_schema")
	check("newer schema is read-only", repo.save_state(state) == ERR_UNAUTHORIZED and FileAccess.get_file_as_string(repo.directory.path_join("state.json")) == before)

	# Corrupt without backup
	var corrupt := Repo.new(test_root.path_join("corrupt"))
	DirAccess.make_dir_recursive_absolute(corrupt.directory)
	write(corrupt.directory.path_join("state.json"), "bad")
	check("no backup requires recovery", corrupt.load_state(1000).get("error") == "recovery_required" and corrupt.read_only)

	# Atomic replace failure preserves primary
	var atomic := Repo.new(test_root.path_join("atomic"))
	check("atomic fixture", atomic.save_state(state) == OK)
	before = FileAccess.get_file_as_string(atomic.directory.path_join("state.json"))
	var failing := FailedReplace.new(atomic.directory)
	state.elapsed_world_seconds = 30.0
	check("failed final rename reports failure", failing.save_state(state) == ERR_FILE_CANT_WRITE)
	check("failed rename preserves primary", FileAccess.get_file_as_string(atomic.directory.path_join("state.json")) == before)

	# Schema validation guards
	var bad := state.duplicate(true)
	bad.elapsed_world_seconds = NAN
	check("nonfinite time rejected", atomic.save_state(bad) == ERR_INVALID_DATA)
	bad = state.duplicate(true)
	bad.rpg.cottage_stage = 99
	check("invalid cottage stage rejected", not Format.valid(bad))
	bad = state.duplicate(true)
	bad.rpg.phase = "ambush"
	check("invalid phase rejected", not Format.valid(bad))
	bad = state.duplicate(true)
	bad.rpg.selected_dungeon = 9
	check("selected_dungeon above highest_dungeon_unlocked rejected", not Format.valid(bad))
	bad = state.duplicate(true)
	bad.rpg.hero.hp = 999999
	check("hp above max_hp rejected", not Format.valid(bad))
	bad = state.duplicate(true)
	bad.preferences.view_mode = "invalid"
	check("invalid view_mode rejected", not Format.valid(bad))

	# WorldSession offline cap & monotonic clock
	var world := World.new(Format.fresh(1000), 1100, 0)
	check("offline interval applied once", world.state.elapsed_world_seconds == 100.0)
	var snapshot := world.checkpoint(1100, 0)
	var reload := World.new(snapshot, 1100, 0)
	check("reload does not double-count offline", reload.state.elapsed_world_seconds == 100.0)
	reload.checkpoint(999999, 2000)
	check("wall clock jump cannot multiply running time", reload.state.elapsed_world_seconds == 102.0)
	var capped := World.new(Format.fresh(1000), 1000000, 0)
	check("offline interval capped at 8h", capped.state.elapsed_world_seconds == 28800.0)
	var backward := World.new(Format.fresh(1000), 900, 0)
	check("backward clock keeps durable watermark", backward.state.elapsed_world_seconds == 0.0 and backward.state.last_seen_unix == 1000)

	# v1 -> v4, v2 -> v4, v3 -> v4 save migrations
	var mig_v1_repo := Repo.new(test_root.path_join("migrate_v1"))
	DirAccess.make_dir_recursive_absolute(mig_v1_repo.directory)
	var v1_payload := {
		"schema_version": 1,
		"state": {
			"last_seen_unix": 2000, "elapsed_world_seconds": 80.0,
			"preferences": {"ui_scale": 1.0, "pinned": true, "last_visible_mode": 0, "view_mode": "ground"},
			"rpg": {"version": 1, "hero": {"x": 320.0, "hp": 115, "max_hp": 115, "level": 2, "xp": 30, "atk": 17, "def": 3}, "resources": {"wood": 4, "stone": 3, "gold": 40}, "cottage_stage": 1, "kills": {"orc": 5, "blood_monster": 0, "demon": 0}, "wave": 2}
		}
	}
	write(mig_v1_repo.directory.path_join("state.json"), JSON.stringify(v1_payload))
	var mig1 := mig_v1_repo.load_state(2000)
	check("v1 save migrates cleanly to v4", mig1.ok and int(mig1.state.rpg.version) == 4 and mig1.state.rpg.phase == "safe" and int(mig1.state.rpg.kills.orc) == 5 and int(mig1.state.rpg.highest_dungeon_unlocked) == 1)
	check("migrated v1->v4 save persists cleanly", mig_v1_repo.save_state(mig1.state) == OK)

	var mig_v2_repo := Repo.new(test_root.path_join("migrate_v2"))
	DirAccess.make_dir_recursive_absolute(mig_v2_repo.directory)
	var v2_payload := {
		"schema_version": 2,
		"state": {
			"last_seen_unix": 2500, "elapsed_world_seconds": 120.0,
			"preferences": {"ui_scale": 1.5, "pinned": true, "last_visible_mode": 0, "view_mode": "scene", "reduced_motion": true},
			"rpg": {"version": 2, "hero": {"x": 180.0, "hp": 120, "max_hp": 120, "level": 3, "xp": 10, "atk": 22, "def": 4}, "resources": {"wood": 9, "stone": 7, "gold": 55}, "cottage_stage": 2, "smithy_stage": 1, "gear_level": 3, "kills": {"orc": 8, "blood_monster": 1, "demon": 0}, "wave": 3}
		}
	}
	write(mig_v2_repo.directory.path_join("state.json"), JSON.stringify(v2_payload))
	var mig2 := mig_v2_repo.load_state(2500)
	check("v2 save migrates cleanly to v4", mig2.ok and int(mig2.state.rpg.version) == 4 and int(mig2.state.rpg.smithy_stage) == 1 and int(mig2.state.rpg.gear_level) == 3 and mig2.state.preferences.reduced_motion == true)
	check("migrated v2->v4 save persists cleanly", mig_v2_repo.save_state(mig2.state) == OK)

	var mig_v3_repo := Repo.new(test_root.path_join("migrate_v3"))
	DirAccess.make_dir_recursive_absolute(mig_v3_repo.directory)
	var v3_payload := {
		"schema_version": 3,
		"state": {
			"last_seen_unix": 3000, "elapsed_world_seconds": 300.0,
			"preferences": {"ui_scale": 1.0, "pinned": true, "last_visible_mode": 0, "view_mode": "ground", "reduced_motion": false},
			"rpg": {"version": 3, "phase": "dungeon", "dungeon_clears": 4, "last_clear_reward_id": 4, "hero": {"x": 200.0, "hp": 130, "max_hp": 150, "level": 4, "xp": 20, "atk": 26, "def": 5}, "resources": {"wood": 10, "stone": 8, "gold": 80}, "cottage_stage": 2, "smithy_stage": 1, "town_hall_stage": 1, "barracks_stage": 0, "medical_camp_stage": 0, "gear_level": 2, "kills": {"goblin": 6, "orc": 5, "blood_monster": 0, "demon": 0}, "wave": 5}
		}
	}
	write(mig_v3_repo.directory.path_join("state.json"), JSON.stringify(v3_payload))
	var mig3 := mig_v3_repo.load_state(3000)
	check("v3 save migrates cleanly to v4 preserving progress & restoring safe phase", mig3.ok and int(mig3.state.rpg.version) == 4 and mig3.state.rpg.phase == "safe" and int(mig3.state.rpg.dungeon_clears) == 4 and int(mig3.state.rpg.highest_dungeon_unlocked) == 3 and int(mig3.state.rpg.town_hall_stage) == 1)
	check("migrated v3->v4 save persists cleanly", mig_v3_repo.save_state(mig3.state) == OK)

	# M3-A Dungeon Farming vs Unlocking Separation
	var farm_rpg := RpgState.new()
	check("starts in safe phase at stage 1", farm_rpg.is_safe_phase() and int(farm_rpg.data.selected_dungeon) == 1 and int(farm_rpg.data.highest_dungeon_unlocked) == 1)
	# Clear Stage 1 twice while Lv < 3 and Gear == 0 -> must NOT unlock Stage 2!
	var r1 := farm_rpg.start_dungeon()
	var c1 := farm_rpg.complete_dungeon(int(r1.clear_id))
	var r2 := farm_rpg.start_dungeon()
	var c2 := farm_rpg.complete_dungeon(int(r2.clear_id))
	check("repeated Stage 1 clears without prereq do NOT auto-unlock Stage 2", c1.ok and c2.ok and int(farm_rpg.data.dungeon_clears) == 2 and farm_rpg.stage_clear_count(1) == 2 and int(farm_rpg.data.highest_dungeon_unlocked) == 1 and int(farm_rpg.data.selected_dungeon) == 1)
	check("cannot select locked Stage 2", not farm_rpg.select_dungeon(2))
	check("duplicate clear_id rejected idempotently", not farm_rpg.complete_dungeon(int(r2.clear_id)).ok)

	# Offline progression must NOT auto-clear or auto-unlock stages
	var off_pre := farm_rpg.apply_offline(3600.0)
	check("offline pre-Town Hall grants wood/stone, 0 gold, 0 stage unlocks", int(off_pre.gold) == 0 and int(off_pre.wood) == 6 and int(farm_rpg.data.highest_dungeon_unlocked) == 1 and int(farm_rpg.data.dungeon_clears) == 2)

	# Building progression, unique limits, resource reservation anti-steal & flexible OR unlocks
	var rpg := RpgState.new()
	check("building classifications defined (upgradeable vs unique)", str(rpg.building_meta("cottage").kind) == "upgradeable" and str(rpg.building_meta("smithy").kind) == "unique")
	rpg.add_resource("wood", 5)
	rpg.add_resource("stone", 3)
	check("cottage stage 1 builds", rpg.advance_cottage() and int(rpg.data.cottage_stage) == 1 and rpg.smithy_unlocked())
	rpg.add_resource("wood", 10)
	rpg.add_resource("stone", 7)
	check("1. blacksmith builds (unique cap = 1)", rpg.advance_smithy() and int(rpg.data.smithy_stage) == 1 and not rpg.advance_smithy())
	check("forge cap is 5 pre-Town Hall", rpg.max_gear_level() == 5)

	# Resource reservation anti-steal test: Hero has 10W, 7S while objective is Town Hall (16W, 12S, 65G)
	# Cottage Stage 2 costs 8W, 5S (technically affordable!), so can_build_cottage() is true,
	# but can_auto_build("cottage") MUST be false so Cottage does NOT steal Town Hall's reserved wood/stone!
	rpg.add_resource("wood", 10)
	rpg.add_resource("stone", 7)
	check("objective is Town Hall with reserved resources", str(rpg.data.current_progression_objective) == "build:town_hall" and int(rpg.reserved_resources().wood) == 16)
	check("resource reservation blocks Cottage from stealing Town Hall mats", rpg.can_build_cottage() and not rpg.can_auto_build("cottage"))

	# Clear Stage 1 + Forge Gear +1 -> flexibly unlocks Stage 2 WITHOUT forcing selected_dungeon off Stage 1!
	var s1_raid := rpg.start_dungeon()
	var s1_clear := rpg.complete_dungeon(int(s1_raid.clear_id))
	check("Stage 1 cleared (still unlocked=1 before gear/lv3)", s1_clear.ok and int(rpg.data.highest_dungeon_cleared) == 1 and int(rpg.data.highest_dungeon_unlocked) == 1)
	rpg.add_resource("gold", 30)
	check("manual forge Gear +1 unlocks Stage 2 flexibly while keeping selected=1", rpg.forge_upgrade() and int(rpg.data.gear_level) == 1 and int(rpg.data.highest_dungeon_unlocked) == 2 and int(rpg.data.selected_dungeon) == 1)
	check("player can switch selected_dungeon to Stage 2 and back to Stage 1", rpg.select_dungeon(2) and int(rpg.data.selected_dungeon) == 2 and rpg.cycle_selected_dungeon(-1) and int(rpg.data.selected_dungeon) == 1)

	# Town Hall (unique) + Stage 2 clear -> unlocks Stage 3
	rpg.add_resource("wood", 6)
	rpg.add_resource("stone", 5)
	rpg.add_resource("gold", 65)
	check("2. town hall builds (unique cap = 1) & raises forge cap to 20", rpg.advance_town_hall() and int(rpg.data.town_hall_stage) == 1 and not rpg.advance_town_hall() and rpg.max_gear_level() == 20)
	check("select Stage 2 & clear -> unlocks Stage 3 via Town Hall OR path", rpg.select_dungeon(2) and rpg.complete_dungeon(int(rpg.start_dungeon().clear_id)).ok and int(rpg.data.highest_dungeon_unlocked) == 3)

	# Barracks (+4 ATK, 15% crit) + Stage 3 clear -> unlocks Stage 4 (even without Med Camp!)
	var atk_pre: int = rpg.effective_atk()
	rpg.add_resource("wood", 16)
	rpg.add_resource("stone", 12)
	rpg.add_resource("gold", 115)
	check("3. barracks builds (unique cap = 1), +4 ATK & 15% crit", rpg.advance_barracks() and not rpg.advance_barracks() and rpg.effective_atk() == atk_pre + 4 and is_equal_approx(rpg.crit_chance(), 0.15))
	check("select Stage 3 & clear -> unlocks Stage 4 via Barracks OR path", rpg.select_dungeon(3) and rpg.complete_dungeon(int(rpg.start_dungeon().clear_id)).ok and int(rpg.data.highest_dungeon_unlocked) == 4)

	# Stage 4 Boss clear -> unlocks optional Stage 5 (D4+1) while keeping selected=4!
	check("Stage 4 roster includes demon_boss", Balance.dungeon_stage(4).roster.has("demon_boss"))
	rpg.select_dungeon(4)
	var d4_raid := rpg.start_dungeon()
	var d4_res := rpg.complete_dungeon(int(d4_raid.clear_id))
	check("clearing Stage 4 unlocks optional Stage 5 (D4+1) without auto-selecting", d4_res.ok and int(rpg.data.highest_dungeon_unlocked) == 5 and int(rpg.data.selected_dungeon) == 4 and Balance.stage_tag(5) == "D4+1")
	check("player can opt into Stage 5 (D4+1)", rpg.select_dungeon(5) and float(Balance.dungeon_stage(5).hp_mult) > 1.0)
	var boss_kill := rpg.award_kill("demon_boss")
	check("demon_boss kill recorded under demon kills", boss_kill.ok and int(rpg.data.kills.demon) == 1)

	# Medical Camp (+30 Max HP, 2.0x regen) & Town Hall offline Gold tax
	var hp_pre := int(rpg.data.hero.max_hp)
	var reg_pre: float = rpg.camp_regen_per_sec()
	rpg.add_resource("wood", 16)
	rpg.add_resource("stone", 10)
	rpg.add_resource("gold", 100)
	check("4. medical camp builds (unique cap = 1), +30 HP & 2.0x regen", rpg.advance_medical_camp() and not rpg.advance_medical_camp() and int(rpg.data.hero.max_hp) == hp_pre + 30 and is_equal_approx(rpg.camp_regen_per_sec(), reg_pre * 2.0))
	var off_tax := rpg.apply_offline(3600.0)
	check("offline tax grants gold once Town Hall built without changing unlocks", int(off_tax.gold) == 75 and int(rpg.data.highest_dungeon_unlocked) == 5)

	# Defeat aborts dungeon back to safe keeping dungeon_clears & unlocks
	var r_abort := rpg.start_dungeon()
	check("abort_dungeon returns to safe keeping clears", r_abort.ok and rpg.abort_dungeon() and rpg.is_safe_phase())

	# Catalog, bounds & lease
	var catalog := Catalog.new()
	check("catalog rejects traversal", not catalog.register("bad", "res://content/../../legacy.gd"))
	check("catalog rejects foreign root", not catalog.register("bad", "user://resource.tres"))
	var held: Array[Resource] = []
	for index: int in 12:
		var resource := Resource.new()
		var path := "res://content/test_%d.tres" % index
		resource.take_over_path(path)
		held.append(resource)
		catalog.register(str(index), path)
		check("lazy resource %d" % index, catalog.acquire(str(index)) == resource)
	check("cache stays bounded", catalog.cached_count() == Catalog.CACHE_LIMIT)
	catalog.release_all()
	check("inactive cache release", catalog.cached_count() == 0)
	check("negative monitor clamping", Shell.bounded_position(Vector2i(-3000, 500), Vector2i(320, 144), Rect2i(-1920, 0, 1920, 1080)) == Vector2i(-1920, 500))

	var first := Lease.new()
	var second := Lease.new()
	check("first profile lease", first.acquire(test_root.path_join("lease")))
	check("second writer refused", not second.acquire(test_root.path_join("lease")))
	first.release()
	check("released lease reusable", second.acquire(test_root.path_join("lease")))
	second.release()

	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	write(test_root.path_join("results.json"), JSON.stringify({"checks": checks, "passed": checks.size() - failures.size(), "failed": failures.size()}, "\t"))
	print("RPG_CORE_TESTS ", checks.size() - failures.size(), "/", checks.size())
	quit(0 if failures.is_empty() else 1)
