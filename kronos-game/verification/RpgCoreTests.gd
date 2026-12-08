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
	check("replace existing save", repo.save_state(state) == OK)
	var loaded := repo.load_state(1000)
	check("roundtrip preserves rpg v3 state", loaded.ok and loaded.state.rpg.resources.wood == 7 and loaded.state.rpg.cottage_stage == 2 and loaded.state.rpg.town_hall_stage == 1 and loaded.state.rpg.dungeon_clears == 3 and loaded.state.rpg.phase == "safe")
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

	# v1 -> v3 migration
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
	check("v1 save migrates cleanly to v3", mig1.ok and int(mig1.state.rpg.version) == 3 and mig1.state.rpg.phase == "safe" and int(mig1.state.rpg.kills.orc) == 5 and int(mig1.state.rpg.kills.goblin) == 0 and int(mig1.state.rpg.town_hall_stage) == 0)
	check("migrated v1->v3 save persists cleanly", mig_v1_repo.save_state(mig1.state) == OK)

	# v2 -> v3 migration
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
	check("v2 save migrates cleanly to v3 preserving smithy & gear", mig2.ok and int(mig2.state.rpg.version) == 3 and int(mig2.state.rpg.smithy_stage) == 1 and int(mig2.state.rpg.gear_level) == 3 and mig2.state.rpg.phase == "safe" and mig2.state.preferences.reduced_motion == true)
	check("migrated v2->v3 save persists cleanly", mig_v2_repo.save_state(mig2.state) == OK)

	# RpgState M2 unit logic: Safe/Dungeon loop, 4 Camp Buildings, Forge Cap 5->20, Offline Tax
	var rpg := RpgState.new()
	check("starts in safe phase with 0 clears", rpg.is_safe_phase() and int(rpg.data.dungeon_clears) == 0)
	check("safe offline pre-Town Hall yields wood/stone but 0 gold", int(rpg.apply_offline(3600.0).gold) == 0 and int(rpg.data.resources.wood) == 6 and int(rpg.data.resources.stone) == 5)
	rpg.reset_run()

	# Build order: Cottage 1 -> 1. Blacksmith -> 2. Town Hall -> 3. Barracks -> 4. Medical Camp
	check("initial goal needs wood for cottage", rpg.needed_resource() == "wood" and not rpg.smithy_unlocked())
	rpg.add_resource("wood", 3)
	rpg.add_resource("stone", 2)
	check("cottage stage 1 unlocks smithy", rpg.advance_cottage() and int(rpg.data.cottage_stage) == 1 and rpg.smithy_unlocked() and not rpg.town_hall_unlocked())
	rpg.add_resource("wood", 4)
	rpg.add_resource("stone", 3)
	check("1. blacksmith unlocks town hall", rpg.advance_smithy() and int(rpg.data.smithy_stage) == 1 and rpg.town_hall_unlocked() and not rpg.barracks_unlocked())
	check("forge cap is 5 pre-Town Hall", rpg.max_gear_level() == 5)

	# Upgrade forge to tier 5 (hits cap before Town Hall)
	rpg.add_resource("gold", 500)
	for _g: int in 5:
		check("forge tier under cap succeeds", rpg.forge_upgrade())
	check("forge blocked at cap 5 before Town Hall", int(rpg.data.gear_level) == 5 and not rpg.can_forge_upgrade())

	# Build 2. Town Hall -> raises cap to 20, unlocks Barracks & Medical Camp, enables +25% gold & offline tax
	rpg.add_resource("wood", 10)
	rpg.add_resource("stone", 8)
	check("2. town hall builds and unlocks barracks & med camp", rpg.advance_town_hall() and int(rpg.data.town_hall_stage) == 1 and rpg.max_gear_level() == 20 and rpg.barracks_unlocked() and rpg.medical_camp_unlocked())
	var fcost5 := rpg.forge_cost_spec()
	check("tier 5+ forge requires Wood+Stone sink", int(fcost5.wood) >= 1 and int(fcost5.stone) >= 1)
	rpg.add_resource("wood", int(fcost5.wood))
	rpg.add_resource("stone", int(fcost5.stone))
	check("tier 5->6 forge succeeds after Town Hall", rpg.forge_upgrade() and int(rpg.data.gear_level) == 6)

	# Build 3. Barracks (+4 ATK, 15% Crit 1.6x) & 4. Medical Camp (+30 Max HP, 2.5x regen)
	var atk_pre_barracks: int = rpg.effective_atk()
	rpg.add_resource("wood", 8)
	rpg.add_resource("stone", 10)
	check("3. barracks builds and adds +4 effective ATK & 15% crit", rpg.advance_barracks() and rpg.effective_atk() == atk_pre_barracks + 4 and is_equal_approx(rpg.crit_chance(), 0.15))
	var norm_roll: Dictionary = rpg.roll_hero_damage(false, 0)
	var crit_roll: Dictionary = rpg.roll_hero_damage(false, 1)
	check("barracks crit deals 1.6x damage", crit_roll.crit and int(crit_roll.damage) > int(norm_roll.damage))

	var hp_pre_med := int(rpg.data.hero.max_hp)
	var regen_pre_med: float = rpg.camp_regen_per_sec()
	rpg.add_resource("wood", 10)
	rpg.add_resource("stone", 6)
	check("4. medical camp builds, adds +30 Max HP and 2.5x regen", rpg.advance_medical_camp() and int(rpg.data.hero.max_hp) == hp_pre_med + 30 and is_equal_approx(rpg.camp_regen_per_sec(), regen_pre_med * 2.5))

	# Offline tax after Town Hall
	var off_tax := rpg.apply_offline(3600.0)
	check("offline tax grants gold once Town Hall is built", int(off_tax.gold) == 75)

	# Escalating Dungeon Ladder + Idempotent Clear Guard + Safe Return
	check("clears 0..2 spawn normal Goblins", Balance.dungeon_wave(0).roster[0] == "goblin" and Balance.dungeon_wave(2).roster[0] == "goblin")
	check("clears 3..5 escalate to Orc Raiders", Balance.dungeon_wave(3).roster.has("orc"))
	check("clears 6..8 escalate to Blood Monsters", Balance.dungeon_wave(6).roster.has("blood_monster"))
	check("clears 9+ escalate to Demons with scaling", Balance.dungeon_wave(9).roster.has("demon") and float(Balance.dungeon_wave(11).hp_mult) > 1.0)

	var raid := rpg.start_dungeon()
	check("start_dungeon enters dungeon phase", raid.ok and rpg.is_dungeon_phase())
	var cid := int(raid.clear_id)
	var g_before_clear := int(rpg.data.resources.gold)
	var clear_ok := rpg.complete_dungeon(cid)
	check("complete_dungeon grants Town Hall boosted bonus & returns to SAFE", clear_ok.ok and rpg.is_safe_phase() and int(rpg.data.dungeon_clears) == 1 and int(rpg.data.resources.gold) == g_before_clear + 25)
	var dup_clear := rpg.complete_dungeon(cid)
	check("duplicate clear reward rejected idempotently", not dup_clear.ok and int(rpg.data.dungeon_clears) == 1)

	# Defeat aborts dungeon back to safe without dropping dungeon_clears
	var raid2 := rpg.start_dungeon()
	check("second raid starts cleanly", raid2.ok and rpg.is_dungeon_phase())
	var kill_gob := rpg.award_kill("goblin")
	check("goblin kill tracked & gold awarded", kill_gob.ok and int(rpg.data.kills.goblin) == 1)
	check("abort_dungeon returns to safe keeping dungeon_clears", rpg.abort_dungeon() and rpg.is_safe_phase() and int(rpg.data.dungeon_clears) == 1)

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
