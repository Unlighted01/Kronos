extends SceneTree
const Format = preload("res://core/StateFormat.gd")
const Repo = preload("res://core/SaveRepository.gd")
const World = preload("res://core/WorldSession.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
const Lease = preload("res://core/ProfileLease.gd")
const Shell = preload("res://desktop/DesktopShell.gd")
const RpgState = preload("res://rpg/RpgState.gd")
const Balance = preload("res://rpg/RpgBalance.gd")
const Stats = preload("res://rpg/CharacterStats.gd")
const Combat = preload("res://rpg/CombatResolver.gd")
const Statuses = preload("res://rpg/StatusSystem.gd")
const Equip = preload("res://rpg/EquipmentCatalog.gd")
const ItemGen = preload("res://rpg/ItemGenerator.gd")
const Loot = preload("res://rpg/LootCatalog.gd")
const Gen = preload("res://rpg/CharacterGenerator.gd")
const Enemy = preload("res://rpg/EnemyUnit.gd")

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
	test_root = preload("res://verification/TestFixture.gd").isolated_root()
	if test_root.is_empty():
		push_error("Use a fresh TEMP/kronos-test-* fixture and its profile child")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(test_root)

	# Persistence & recovery (Schema v6)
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
	check("roundtrip preserves rpg v10 state", loaded.ok and int(loaded.state.rpg.version) == 10 and loaded.state.rpg.resources.wood == 7 and loaded.state.rpg.highest_dungeon_unlocked == 2 and loaded.state.rpg.selected_dungeon == 2 and loaded.state.rpg.phase == "safe")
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

	# Schema v6 validation guards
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
	bad.rpg.characters.founder_paladin.hp = 999999
	check("character hp above max_hp rejected", not Format.valid(bad))
	bad = state.duplicate(true)
	bad.preferences.view_mode = "invalid"
	check("invalid view_mode rejected", not Format.valid(bad))
	bad = state.duplicate(true)
	bad.preferences.ui_scale = 1.5
	check("non-integer ui_scale rejected in v6", not Format.valid(bad))
	bad = state.duplicate(true)
	bad.preferences.camera_mode = "orbit"
	check("invalid camera_mode rejected", not Format.valid(bad))
	bad = state.duplicate(true)
	bad.rpg.plots.plot_0 = "smithy"
	check("non-cottage on plot_0 rejected", not Format.valid(bad))
	bad = state.duplicate(true)
	bad.rpg.active_party = ["nonexistent_hero"]
	check("unknown active_party id rejected", not Format.valid(bad))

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

	# Chained v1 -> v6, v2 -> v6, v3 -> v6, v4 -> v6, and direct v5 -> v6 save migrations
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
	check("v1 save migrates cleanly to v10 preserving level/xp across all 3 founders", mig1.ok and int(mig1.state.rpg.version) == 10 and mig1.state.rpg.phase == "safe" and int(mig1.state.rpg.kills.orc) == 5 and int(mig1.state.rpg.characters.founder_paladin.level) == 2 and int(mig1.state.rpg.characters.founder_ranger.level) == 2 and int(mig1.state.rpg.characters.founder_mage.xp) == 30)
	check("migrated v1->v7 save persists cleanly", mig_v1_repo.save_state(mig1.state) == OK)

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
	check("v2 save migrates cleanly to v10 inheriting full gear_level=3 & snapping ui_scale 1.5->2.0", mig2.ok and int(mig2.state.rpg.version) == 10 and int(mig2.state.rpg.characters.founder_paladin.veteran.rank) == 3 and int(mig2.state.rpg.characters.founder_ranger.veteran.rank) == 3 and int(mig2.state.rpg.characters.founder_mage.veteran.rank) == 3 and is_equal_approx(float(mig2.state.preferences.ui_scale), 2.0))
	check("migrated v2->v7 save persists cleanly", mig_v2_repo.save_state(mig2.state) == OK)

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
	check("v3 save migrates cleanly to v10 preserving progress & 9 plots", mig3.ok and int(mig3.state.rpg.version) == 10 and mig3.state.rpg.phase == "safe" and int(mig3.state.rpg.dungeon_clears) == 4 and int(mig3.state.rpg.highest_dungeon_unlocked) == 3 and str(mig3.state.rpg.plots.plot_2) == "town_hall" and mig3.state.rpg.plots.has("plot_8"))
	check("migrated v3->v7 save persists cleanly", mig_v3_repo.save_state(mig3.state) == OK)

	var mig_v4_repo := Repo.new(test_root.path_join("migrate_v4"))
	DirAccess.make_dir_recursive_absolute(mig_v4_repo.directory)
	var v4_payload := {
		"schema_version": 4,
		"state": {
			"last_seen_unix": 3500, "elapsed_world_seconds": 400.0,
			"preferences": {"ui_scale": 1.25, "pinned": false, "last_visible_mode": 0, "view_mode": "ground", "reduced_motion": false},
			"rpg": {"version": 4, "phase": "safe", "dungeon_clears": 2, "last_clear_reward_id": 2, "selected_dungeon": 1, "highest_dungeon_unlocked": 2, "highest_dungeon_cleared": 1, "stage_clears": {"1": 2}, "current_progression_objective": "build:town_hall", "hero": {"x": 210.0, "hp": 110, "max_hp": 120, "level": 3, "xp": 15, "atk": 20, "def": 4}, "resources": {"wood": 5, "stone": 4, "gold": 90}, "cottage_stage": 1, "smithy_stage": 1, "town_hall_stage": 0, "barracks_stage": 0, "medical_camp_stage": 0, "gear_level": 1, "kills": {"goblin": 10, "orc": 0, "blood_monster": 0, "demon": 0}, "wave": 1}
		}
	}
	write(mig_v4_repo.directory.path_join("state.json"), JSON.stringify(v4_payload))
	var mig4 := mig_v4_repo.load_state(3500)
	check("v4 save migrates cleanly to v10 with 9 plots, 10 nodes & 3 founding heroes", mig4.ok and int(mig4.state.rpg.version) == 10 and mig4.state.rpg.nodes.size() == 10 and mig4.state.rpg.plots.size() == 9 and str(mig4.state.rpg.plots.plot_1) == "smithy" and str(mig4.state.preferences.camera_target) == "founder_paladin")
	check("migrated v4->v7 save persists cleanly", mig_v4_repo.save_state(mig4.state) == OK)

	# Direct v5 -> v6 migration test (full M3-C save with equipped weapons, level 5, gear 4, ranger camera)
	var mig_v5_repo := Repo.new(test_root.path_join("migrate_v5"))
	DirAccess.make_dir_recursive_absolute(mig_v5_repo.directory)
	var v5_payload := {
		"schema_version": 5,
		"state": {
			"last_seen_unix": 4000, "elapsed_world_seconds": 600.0,
			"preferences": {"ui_scale": 2.0, "pinned": true, "last_visible_mode": 0, "view_mode": "ground", "reduced_motion": false, "camera_mode": "follow", "camera_target": "ranger"},
			"rpg": {
				"version": 5, "phase": "safe", "dungeon_clears": 6, "last_clear_reward_id": 6,
				"selected_dungeon": 3, "highest_dungeon_unlocked": 3, "highest_dungeon_cleared": 2,
				"stage_clears": {"1": 3, "2": 3}, "current_progression_objective": "ready_dungeon",
				"hero": {"x": 240.0, "hp": 140, "max_hp": 175, "level": 5, "xp": 42, "atk": 28, "def": 7},
				"resources": {"wood": 11, "stone": 9, "gold": 220},
				"cottage_stage": 2, "smithy_stage": 1, "town_hall_stage": 1, "barracks_stage": 1, "medical_camp_stage": 0, "gear_level": 4,
				"nodes": Format.fresh_nodes(),
				"plots": {"plot_0": "cottage", "plot_1": "smithy", "plot_2": "town_hall", "plot_3": "barracks", "plot_4": ""},
				"projects": {},
				"owned_items": ["sunforged_mace", "whisperwood_bow", "azure_focus_staff"],
				"equipped_items": {"paladin": "sunforged_mace", "ranger": "whisperwood_bow", "mage": "azure_focus_staff"},
				"kills": {"goblin": 15, "orc": 12, "blood_monster": 4, "demon": 0}, "wave": 3
			}
		}
	}
	write(mig_v5_repo.directory.path_join("state.json"), JSON.stringify(v5_payload))
	var mig5 := mig_v5_repo.load_state(4000)
	var m5_chars: Dictionary = mig5.state.rpg.characters
	var m5_inv: Dictionary = mig5.state.rpg.inventory.items
	var m5_ok: bool = (
		mig5.ok and int(mig5.state.rpg.version) == 10
		and str(mig5.state.preferences.camera_target) == "founder_ranger"
		and mig5.state.rpg.plots.size() == 9 and str(mig5.state.rpg.plots.plot_5) == ""
		and mig5.state.rpg.buildings.size() == 4
		and int(m5_chars.founder_paladin.level) == 5 and int(m5_chars.founder_paladin.xp) == 42 and int(m5_chars.founder_paladin.veteran.rank) == 4
		and int(m5_chars.founder_ranger.level) == 5 and int(m5_chars.founder_ranger.xp) == 42 and int(m5_chars.founder_ranger.veteran.rank) == 4
		and int(m5_chars.founder_mage.level) == 5 and int(m5_chars.founder_mage.xp) == 42 and int(m5_chars.founder_mage.veteran.rank) == 4
		and str(m5_inv.get(str(m5_chars.founder_paladin.equipment.weapon), {}).get("template_id", "")) == "sunforged_mace"
		and str(m5_inv.get(str(m5_chars.founder_ranger.equipment.weapon), {}).get("template_id", "")) == "whisperwood_bow"
		and str(m5_inv.get(str(m5_chars.founder_mage.equipment.weapon), {}).get("template_id", "")) == "azure_focus_staff"
		and str(m5_inv.get(str(m5_chars.founder_paladin.equipment.armor), {}).get("template_id", "")) == "starter_iron_hauberk"
		and "hardy" in m5_chars.founder_paladin.traits
		and "precise" in m5_chars.founder_ranger.traits
		and "arcane_gifted" in m5_chars.founder_mage.traits
	)
	check("M3-D/F2 v5->v10 migration inherits 100% level/xp/forge_tier, weapons as item_uids, starter armor & camera target", m5_ok)
	check("migrated v5->v7 save persists cleanly", mig_v5_repo.save_state(mig5.state) == OK)

	# =========================================================================
	# M3-D PHASE D1: INDIVIDUAL CHARACTERS, TRAITS, STATS, BARRACKS CATCH-UP XP
	# =========================================================================
	var d1 := RpgState.new()
	var alden := d1.character("founder_paladin")
	var lyra := d1.character("founder_ranger")
	var soren := d1.character("founder_mage")
	var st_alden := d1.character_stats("founder_paladin")
	var st_lyra := d1.character_stats("founder_ranger")
	var st_soren := d1.character_stats("founder_mage")
	check("M3-D founding heroes have fixed names & thematic traits (Alden:hardy, Lyra:precise, Soren:arcane_gifted)",
		str(alden.name) == "ALDEN" and "hardy" in alden.traits
		and str(lyra.name) == "LYRA" and "precise" in lyra.traits
		and str(soren.name) == "SOREN" and "arcane_gifted" in soren.traits)
	check("M3-D CharacterStats reflects Hardy (+10% HP), Precise (+6% crit -> 20%), Arcane Gifted (+10% MPOW -> 11) & K=100 MRes",
		int(st_alden.max_hp) == 110 and int(st_alden.patk) == 12
		and is_equal_approx(float(st_lyra.crit_chance), 0.20) and int(st_lyra.max_hp) == 68
		and int(st_soren.mpow) == 11 and int(st_soren.mres) == (14 + int(Balance.F1_TEMP_ARMOR_BRIDGE.mage.mres)))

	# Equal active-party XP, 0 XP to reserve character, Barracks +15% catch-up (additive +30% with quick_learner), ends at parity!
	var xp_test := RpgState.new()
	xp_test.data.barracks_stage = 1
	xp_test.data.characters["founder_paladin"].level = 4
	xp_test.data.characters["founder_ranger"].level = 2 # below highest (4) -> +15% catch-up (1.15x)
	xp_test.data.characters["founder_mage"].level = 2
	xp_test.data.characters["founder_mage"].traits = ["arcane_gifted", "quick_learner"] # +15% catchup + 15% quick = 1.30x ADDITIVE!
	xp_test.data.characters["reserve_test"] = Format.make_character("reserve_test", "TEST", "paladin", "normal", [], "recruit", "reserve", -1, 1, 0, 0)
	xp_test._stats_cache.clear()
	check("M3-D Barracks +15% catch-up combines ADDITIVELY with Quick Learner (+30%, NOT 1.3225x)",
		is_equal_approx(float(xp_test.character_stats("founder_paladin").xp_mult), 1.0)
		and is_equal_approx(float(xp_test.character_stats("founder_ranger").xp_mult), 1.15)
		and is_equal_approx(float(xp_test.character_stats("founder_mage").xp_mult), 1.30))
	# Award a goblin kill (base 12 XP): Paladin +12, Ranger +14 (round 13.8), Mage +16 (round 15.6), Reserve +0!
	xp_test.award_kill("goblin")
	check("M3-D active party receives equal base XP scaled by individual xp_mult while reserve gets 0 XP",
		int(xp_test.character("founder_paladin").xp) == 12
		and int(xp_test.character("founder_ranger").xp) == 14
		and int(xp_test.character("founder_mage").xp) == 16
		and int(xp_test.character("reserve_test").xp) == 0)
	# Once Ranger catches up to Level 4, catch-up bonus ends immediately!
	xp_test.data.characters["founder_ranger"].level = 4
	xp_test._stats_cache.clear()
	check("M3-D Barracks catch-up XP bonus ends immediately when hero reaches highest trained level",
		is_equal_approx(float(xp_test.character_stats("founder_ranger").xp_mult), 1.0)
		and not bool(xp_test.character_stats("founder_ranger").has_catchup_xp))

	# Individual damage (armor vs mres), incapacitation, Medical Camp 2 beds (4x heal, cap 2, auto-release at 100%)
	var med_test := RpgState.new()
	med_test._apply_completed_building(med_test.data, "medical_camp", "plot_4")
	med_test._stats_cache.clear()
	var soren_phys := med_test.damage_character("founder_mage", 20, "physical") # K=100: arm=14 -> round(20*100/114)=18
	var soren_mag := med_test.damage_character("founder_mage", 20, "magic") # K=100: mres=30 -> round(20*100/130)=15
	check("M3-D/F1 individual hero defense separates Physical Armor from Magic Resistance under K=100",
		soren_phys == 18 and soren_mag == 15 and soren_phys > soren_mag)
	med_test.damage_character("founder_paladin", 500, "physical")
	med_test.damage_character("founder_ranger", 30, "physical")
	check("M3-D downing Paladin marks only Paladin incapacitated while party remains alive",
		bool(med_test.character("founder_paladin").status.incapacitated)
		and not bool(med_test.character("founder_ranger").status.incapacitated)
		and med_test.any_active_alive())
	check("M3-D Medical Camp allows admitting up to 2 injured heroes (4.0x rapid heal) and enforces cap=2",
		med_test.assign_med_bed("founder_paladin")
		and med_test.assign_med_bed("founder_ranger")
		and not med_test.assign_med_bed("founder_mage")
		and is_equal_approx(med_test.camp_regen_per_sec("founder_paladin"), Balance.REGEN_BASE * 4.0)
		and is_equal_approx(med_test.camp_regen_per_sec("founder_mage"), Balance.REGEN_BASE * 2.0))
	# Healing incapacitated Paladin to >= 50% revives him; healing to 100% auto-releases his bed!
	var pal_max := int(med_test.character("founder_paladin").max_hp)
	med_test.heal_character("founder_paladin", int(ceil(float(pal_max) * 0.50)))
	check("M3-D healing downed hero to 50% revives from incapacitation", not bool(med_test.character("founder_paladin").status.incapacitated))
	med_test.heal_character("founder_paladin", pal_max)
	check("M3-D reaching 100% HP auto-releases Medical Camp bed", not bool(med_test.character("founder_paladin").status.in_med_bed) and med_test.med_bed_ids().size() == 1)

	# M3-A Dungeon Farming vs Unlocking Separation
	var farm_rpg := RpgState.new()
	check("starts in safe phase at stage 1", farm_rpg.is_safe_phase() and int(farm_rpg.data.selected_dungeon) == 1 and int(farm_rpg.data.highest_dungeon_unlocked) == 1)
	var r1 := farm_rpg.start_dungeon()
	var c1 := farm_rpg.complete_dungeon(int(r1.clear_id))
	var r2 := farm_rpg.start_dungeon()
	var c2 := farm_rpg.complete_dungeon(int(r2.clear_id))
	check("repeated Stage 1 clears without prereq do NOT auto-unlock Stage 2", c1.ok and c2.ok and int(farm_rpg.data.dungeon_clears) == 2 and farm_rpg.stage_clear_count(1) == 2 and int(farm_rpg.data.highest_dungeon_unlocked) == 1 and int(farm_rpg.data.selected_dungeon) == 1)
	check("cannot select locked Stage 2", not farm_rpg.select_dungeon(2))
	check("duplicate clear_id rejected idempotently", not farm_rpg.complete_dungeon(int(r2.clear_id)).ok)

	# Offline progression policy: NO offline Wood/Stone generation; restores all heroes' HP; 0 stage unlocks
	farm_rpg.damage_character("founder_paladin", 30)
	farm_rpg.damage_character("founder_ranger", 25)
	var off_pre := farm_rpg.apply_offline(3600.0)
	check("M3-C/D offline pre-Town Hall grants 0W/0S/0G, restores all heroes' HP, 0 stage unlocks",
		int(off_pre.gold) == 0 and int(off_pre.wood) == 0 and int(off_pre.stone) == 0
		and int(farm_rpg.character("founder_paladin").hp) == int(farm_rpg.character("founder_paladin").max_hp)
		and int(farm_rpg.character("founder_ranger").hp) == int(farm_rpg.character("founder_ranger").max_hp)
		and int(farm_rpg.data.highest_dungeon_unlocked) == 1 and int(farm_rpg.data.dungeon_clears) == 2)

	# Building progression, unique limits, resource reservation anti-steal & flexible OR unlocks
	var rpg := RpgState.new()
	check("building classifications defined (upgradeable vs unique)", str(rpg.building_meta("cottage").kind) == "upgradeable" and str(rpg.building_meta("smithy").kind) == "unique")
	rpg.add_resource("wood", 5)
	rpg.add_resource("stone", 3)
	check("cottage stage 1 builds and raises roster cap 3->5", rpg.advance_cottage() and int(rpg.data.cottage_stage) == 1 and rpg.roster_capacity() == 5 and rpg.smithy_unlocked())
	rpg.add_resource("wood", 10)
	rpg.add_resource("stone", 7)
	check("1. blacksmith builds (unique cap = 1)", rpg.advance_smithy() and int(rpg.data.smithy_stage) == 1 and not rpg.advance_smithy())
	check("equipment enhancement caps follow rarity", Equip.ENHANCE_CAP == {"normal": 3, "rare": 5, "epic": 7, "legendary": 9})

	# Player-approved reservation test
	rpg.add_resource("wood", 10)
	rpg.add_resource("stone", 7)
	check("M3-C approve Town Hall on plot_2 sets project objective & reserved resources", rpg.approve_build("plot_2", "town_hall") and str(rpg.data.current_progression_objective) == "project:town_hall" and int(rpg.reserved_resources().wood) == 12)
	check("M3-C unapproved Cottage is NOT auto-built while Town Hall project is active", rpg.can_build_cottage() and not rpg.can_auto_build("cottage"))
	check("M3-C unpaid project can be cancelled cleanly", rpg.cancel_project("plot_2") and not rpg.data.projects.has("plot_2"))

	# Clear Stage 1 + Per-Hero Forge +1 -> unlocks Stage 2 flexibly & increments ONLY forged hero!
	var s1_raid := rpg.start_dungeon()
	var s1_clear := rpg.complete_dungeon(int(s1_raid.clear_id))
	check("Stage 1 cleared (still unlocked=1 before gear/lv3)", s1_clear.ok and int(rpg.data.highest_dungeon_cleared) == 1 and int(rpg.data.highest_dungeon_unlocked) == 1)
	rpg.add_resource("gold", 30)
	rpg.add_resource("gold", 80)
	var weapon_uid := str(rpg.buy_equipment("vanguard_warblade", "founder_paladin").uid)
	var pal_patk_pre := int(rpg.character_stats("founder_paladin").patk)
	check("F4 weapon enhancement grants +2 PATK and unlocks Stage 2",
		rpg.workshop_confirm(rpg.workshop_quote("enhance", weapon_uid)).ok
		and int(rpg.item_instance(weapon_uid).enhance_level) == 1
		and int(rpg.character_stats("founder_paladin").patk) == pal_patk_pre + 2
		and int(rpg.data.highest_dungeon_unlocked) == 2 and int(rpg.data.selected_dungeon) == 1)
	check("player can switch selected_dungeon to Stage 2 and back to Stage 1", rpg.select_dungeon(2) and int(rpg.data.selected_dungeon) == 2 and rpg.cycle_selected_dungeon(-1) and int(rpg.data.selected_dungeon) == 1)

	# Town Hall (unique) + Stage 2 clear -> unlocks Stage 3
	rpg.add_resource("wood", 6)
	rpg.add_resource("stone", 5)
	rpg.add_resource("gold", 65)
	check("2. town hall builds (unique cap = 1)", rpg.advance_town_hall() and int(rpg.data.town_hall_stage) == 1 and not rpg.advance_town_hall())
	check("select Stage 2 & clear -> unlocks Stage 3 via Town Hall OR path", rpg.select_dungeon(2) and rpg.complete_dungeon(int(rpg.start_dungeon().clear_id)).ok and int(rpg.data.highest_dungeon_unlocked) == 3)

	# Barracks (unique, NO generic party ATK/Crit buff!) + Stage 3 clear -> unlocks Stage 4
	var atk_pre := int(rpg.character_stats("founder_paladin").patk)
	var crit_pre := float(rpg.character_stats("founder_paladin").crit_chance)
	rpg.add_resource("wood", 16)
	rpg.add_resource("stone", 12)
	rpg.add_resource("gold", 115)
	check("3. barracks builds (unique cap = 1) WITHOUT generic ATK/Crit buff (replaced by +15% catch-up XP)",
		rpg.advance_barracks() and not rpg.advance_barracks()
		and int(rpg.character_stats("founder_paladin").patk) == atk_pre
		and is_equal_approx(float(rpg.character_stats("founder_paladin").crit_chance), crit_pre))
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

	# Medical Camp (+30 Max HP to all heroes, 2.0x safe regen) & Town Hall offline Gold tax
	var hp_pre_pal := int(rpg.character("founder_paladin").max_hp)
	var hp_pre_mag := int(rpg.character("founder_mage").max_hp)
	var reg_pre: float = rpg.camp_regen_per_sec()
	rpg.add_resource("wood", 16)
	rpg.add_resource("stone", 10)
	rpg.add_resource("gold", 100)
	check("4. medical camp builds (unique cap = 1), +30 HP to all heroes & 2.0x regen",
		rpg.advance_medical_camp("plot_5") and not rpg.advance_medical_camp()
		and str(rpg.data.plots.plot_5) == "medical_camp"
		and int(rpg.character("founder_paladin").max_hp) == hp_pre_pal + 30
		and int(rpg.character("founder_mage").max_hp) == hp_pre_mag + 30
		and is_equal_approx(rpg.camp_regen_per_sec(), reg_pre * 2.0))
	var off_tax := rpg.apply_offline(3600.0)
	check("M3-C/D offline post-Town Hall grants Gold tax & 0W/0S without changing unlocks", int(off_tax.gold) == 75 and int(off_tax.wood) == 0 and int(off_tax.stone) == 0 and int(rpg.data.highest_dungeon_unlocked) == 5)

	# =========================================================================
	# M3-C DUNGEON-CYCLE NODES, STRICT CONSTRUCTION TIMING & ITEM SHOP CHECKS
	# =========================================================================
	var m3c := RpgState.new()
	for _h: int in 4:
		m3c.harvest_node("oak_1")
	for _h: int in 3:
		m3c.harvest_node("stone_deposit_1")
	m3c.harvest_node("oak_2")
	check("M3-C oak_1 (4W) and stone_deposit_1 (3S) deplete to 0 and refuse extra harvest", int(m3c.node_data("oak_1").remaining) == 0 and int(m3c.node_data("stone_deposit_1").remaining) == 0 and not m3c.harvest_node("oak_1").ok and not m3c.harvest_node("stone_deposit_1").ok)

	# Aborted & failed raids must NOT replenish nodes
	m3c.start_dungeon()
	m3c.abort_dungeon()
	m3c.start_dungeon()
	m3c.respawn_party_after_wipe()
	check("M3-C aborted and wiped raids do NOT replenish depleted nodes", int(m3c.node_data("oak_1").remaining) == 0 and int(m3c.node_data("stone_deposit_1").remaining) == 0 and int(m3c.node_data("stone_deposit_1").clears_since_depleted) == 0)

	# Clear 1 & 2 replenish Oak (1 clear) and Stone (2 clears)
	var mr1 := m3c.start_dungeon()
	var mc1 := m3c.complete_dungeon(int(mr1.clear_id))
	check("M3-C Clear 1 refills Oaks (1 clear) and advances Stone to 1/2", mc1.ok and int(m3c.node_data("oak_1").remaining) == 4 and int(m3c.node_data("oak_2").remaining) == 4 and int(m3c.node_data("stone_deposit_1").remaining) == 0 and int(m3c.node_data("stone_deposit_1").clears_since_depleted) == 1)
	var mr2 := m3c.start_dungeon()
	var mc2 := m3c.complete_dungeon(int(mr2.clear_id))
	check("M3-C Clear 2 refills depleted Stone Deposit to full 3/3", mc2.ok and int(m3c.node_data("stone_deposit_1").remaining) == 3 and int(m3c.node_data("stone_deposit_1").clears_since_depleted) == 0)

	# Strict raid_eligible construction timing + 6-plot placement validation
	var btest := RpgState.new()
	btest.add_resource("wood", 20)
	btest.add_resource("stone", 15)
	btest.add_resource("gold", 200)
	check("M3-C/D plot_0 rejects non-cottage and plot_5 rejects cottage", not btest.approve_build("plot_0", "smithy") and not btest.approve_build("plot_5", "cottage"))
	check("M3-C Cottage approves & breaks ground on plot_0 (1 clear req)", btest.approve_build("plot_0", "cottage") and btest.break_ground("plot_0") and not btest.cancel_project("plot_0"))
	var br1 := btest.start_dungeon()
	check("M3-C under_construction project snapshotted raid_eligible=true at raid start", bool(btest.data.projects["plot_0"].raid_eligible))
	var bc1 := btest.complete_dungeon(int(br1.clear_id))
	check("M3-C Cottage completes immediately on final qualifying clear", bc1.ok and "cottage" in bc1.completed_buildings and int(btest.data.cottage_stage) == 1 and not btest.data.projects.has("plot_0"))

	# Approve Smithy on custom plot_5 (new 5th guild plot!), start raid BEFORE break_ground -> MUST NOT count!
	check("M3-D Smithy approves on custom plot_5", btest.approve_build("plot_5", "smithy") and not btest.approve_build("plot_5", "smithy"))
	var br2 := btest.start_dungeon()
	check("M3-C unpaid approved project has raid_eligible=false at raid start", not bool(btest.data.projects["plot_5"].raid_eligible))
	btest.break_ground("plot_5")
	var bc2 := btest.complete_dungeon(int(br2.clear_id))
	check("M3-C raid started before groundbreak does NOT advance Smithy clears_done", bc2.ok and int(btest.data.smithy_stage) == 0 and int(btest.data.projects["plot_5"].clears_done) == 0)
	var br3 := btest.start_dungeon()
	var bc3 := btest.complete_dungeon(int(br3.clear_id))
	check("M3-D qualifying raid completes Smithy on plot_5", bc3.ok and "smithy" in bc3.completed_buildings and int(btest.data.smithy_stage) == 1 and str(btest.data.plots.plot_5) == "smithy")

	# Item Shop Prototype & Physical Armor (def) vs Magic Resistance (mres) separation
	var shop := RpgState.new()
	shop.add_resource("gold", 1560)
	shop.add_resource("wood", 30)
	shop.add_resource("stone", 30)
	shop.advance_cottage()
	shop.advance_smithy()
	shop.advance_town_hall()
	shop.region_data("orc_highlands").unlocked = true
	var pal_atk0 := int(shop.character_stats("founder_paladin").patk)
	var pal_arm0 := int(shop.character_stats("founder_paladin").armor)
	var rng_atk0 := int(shop.character_stats("founder_ranger").patk)
	var mag_mp0 := int(shop.character_stats("founder_mage").mpow)
	check("M3-D/F2 Sunforged Mace purchase spends 450G, auto-equips Alden (+8 PATK / +18 K=100 ARM) & mints unique item_uid",
		shop.buy_item("sunforged_mace")
		and int(shop.data.resources.gold) == 1050
		and not shop.equipped_item_uid("founder_paladin", "weapon").is_empty()
		and int(shop.character_stats("founder_paladin").patk) == pal_atk0 + 8
		and int(shop.character_stats("founder_paladin").armor) == pal_arm0 + 18)
	check("M3-D toggle_equip unequips and re-equips cleanly",
		shop.toggle_equip("sunforged_mace") and int(shop.character_stats("founder_paladin").patk) == pal_atk0
		and shop.toggle_equip("sunforged_mace") and int(shop.character_stats("founder_paladin").patk) == pal_atk0 + 8)
	check("M3-D/F1 Whisperwood Bow equips Lyra (+6 PATK, +15% ASPD, +8% APEN)",
		shop.buy_item("whisperwood_bow")
		and int(shop.character_stats("founder_ranger").patk) == rng_atk0 + 6
		and is_equal_approx(float(shop.character_stats("founder_ranger").attack_speed), 1.15)
		and is_equal_approx(float(shop.character_stats("founder_ranger").armor_pen), 0.08))
	check("M3-D/F1 Azure Focus Staff equips Soren (+10 MPOW, 10% MPEN)",
		shop.buy_item("azure_focus_staff")
		and int(shop.character_stats("founder_mage").mpow) == mag_mp0 + 10
		and is_equal_approx(float(shop.character_stats("founder_mage").magic_pen), 0.10))

	# Verify K=100 physical Armor vs magic MRes separation & isolated penetration directly on EnemyUnit
	var dummy_boss := Enemy.new()
	dummy_boss.stats = Balance.ENEMY_TABLE["demon_boss"].duplicate(true) # K=100: def=55, mres=70
	dummy_boss.hp = 500
	dummy_boss.max_hp = 500
	dummy_boss.alive = true
	var phys_dealt := dummy_boss.take_damage(100, 1.0, "physical", 0.0) # round(100*100/155)=65
	var magic_no_pen := dummy_boss.take_damage(100, 1.0, "magic", 0.0) # round(100*100/170)=59
	var magic_with_pen := dummy_boss.take_damage(100, 1.0, "magic", 0.25) # eff=52.5 -> round(100*100/152.5)=66
	var phys_with_pen := dummy_boss.take_damage(100, 1.0, "physical", 0.25) # eff=41.25 -> round(100*100/141.25)=71
	dummy_boss.free()
	check("M3-F F1 EnemyUnit routes K=100 Armor/MRes & penetration cleanly through CombatResolver",
		phys_dealt == 65 and magic_no_pen == 59 and magic_with_pen == 66 and phys_with_pen == 71)

	# Abort dungeon returns to safe keeping dungeon_clears & unlocks
	var r_abort := rpg.start_dungeon()
	check("abort_dungeon returns to safe keeping clears", r_abort.ok and rpg.abort_dungeon() and rpg.is_safe_phase())

	# =========================================================================
	# M3-D PHASE D2: DETERMINISTIC GENERATOR, TRAIT COMPATIBILITY, GROWTH & SAFEGUARDS
	# =========================================================================
	# 1. Deterministic seeded generation (identical seed -> identical output)
	var g_a := Gen.generate_civilian("rec_det_1", 1337, ["ALDEN", "LYRA", "SOREN"])
	var g_b := Gen.generate_civilian("rec_det_1", 1337, ["ALDEN", "LYRA", "SOREN"])
	check("M3-D D2 deterministic generator produces identical record for identical seed",
		not g_a.is_empty() and g_a == g_b and str(g_a.class_id) == "civilian" and str(g_a.origin) == "recruit" and Gen.valid_potential(g_a.potential) and Stats.are_traits_compatible(g_a.traits))

	# 2. Founding hero immutability safeguard (never overwrite/regenerate founders)
	check("M3-D D2 generator refuses founder IDs & preserves founder fixed traits + neutral potential",
		Gen.generate_for_class("founder_paladin", "paladin", 42).is_empty()
		and Gen.create_unique_character("founder_mage", "BAD", "mage", ["hardy", "precise"]).is_empty()
		and Gen.is_founder(d1.character("founder_paladin"))
		and Stats.potential_grade(d1.character("founder_paladin").potential) == "B"
		and is_equal_approx(Stats.potential_score(d1.character("founder_paladin").potential), 0.0))

	# 3. 1,000-roll distribution, trait-compatibility, potential-bounds & 0% Unique check
	var rar_counts := {"normal": 0, "rare": 0, "epic": 0, "legendary": 0, "unique": 0}
	var grade_counts := {"S": 0, "A": 0, "B": 0, "C": 0, "D": 0}
	var all_traits_valid := true
	var all_counts_valid := true
	var all_pot_valid := true
	var any_dead_roll := false
	for i: int in 1000:
		var rec := Gen.generate_civilian("sim_%d" % i, 50000 + i)
		var rar := str(rec.get("rarity", ""))
		rar_counts[rar] = int(rar_counts.get(rar, 0)) + 1
		var rspec: Dictionary = Balance.RARITY_SPECS.get(rar, {})
		var tr: Array = rec.get("traits", [])
		if tr.size() < int(rspec.get("min_traits", 1)) or tr.size() > int(rspec.get("max_traits", 1)):
			all_counts_valid = false
		if not Stats.are_traits_compatible(tr):
			all_traits_valid = false
		if "strong" in tr and "arcane_gifted" in tr:
			any_dead_roll = true
		if not Gen.valid_potential(rec.get("potential", {})):
			all_pot_valid = false
		var gr := Stats.potential_grade(rec.potential)
		grade_counts[gr] = int(grade_counts.get(gr, 0)) + 1
	check("M3-D D2 1000-roll RNG has 0% Unique & matches 65/25/8/2 weights cleanly",
		int(rar_counts.unique) == 0
		and int(rar_counts.normal) >= 580 and int(rar_counts.normal) <= 720
		and int(rar_counts.rare) >= 190 and int(rar_counts.rare) <= 310
		and int(rar_counts.epic) >= 45 and int(rar_counts.epic) <= 120
		and int(rar_counts.legendary) >= 5 and int(rar_counts.legendary) <= 45)
	check("M3-D D2 1000-roll RNG has 0 trait conflicts, 0 dead-rolls, exact trait counts & bounded +-3%/+-2% potential",
		all_traits_valid and all_counts_valid and all_pot_valid and not any_dead_roll
		and int(grade_counts.S) > 0 and int(grade_counts.A) > 0 and int(grade_counts.B) > 0 and int(grade_counts.C) > 0 and int(grade_counts.D) > 0)

	# 4. Trait compatibility rules & StateFormat strict save rejection
	check("M3-D D2 trait compatibility allows hardy+resilient & arcane_gifted+precise, rejects strong+agile, resilient+arcane_gifted & strong+arcane_gifted",
		Stats.are_traits_compatible(["hardy", "resilient"])
		and Stats.are_traits_compatible(["arcane_gifted", "precise"])
		and Stats.are_traits_compatible(["strong", "precise", "quick_learner"])
		and not Stats.are_traits_compatible(["strong", "agile"])
		and not Stats.are_traits_compatible(["resilient", "arcane_gifted"])
		and not Stats.are_traits_compatible(["strong", "arcane_gifted"])
		and not Stats.are_traits_compatible(["hardy", "hardy"]))
	var bad_t := state.duplicate(true)
	bad_t.rpg.characters.founder_paladin.traits = ["strong", "arcane_gifted"]
	var bad_p := state.duplicate(true)
	bad_p.rpg.characters.founder_paladin.potential.start_hp = 0.05
	var bad_g := state.duplicate(true)
	bad_g.rpg.characters.founder_paladin.potential.growth_patk = -0.04
	check("M3-D D2 StateFormat rejects incompatible traits & out-of-bounds potential (+-3%/+-2%)",
		not Format.valid(bad_t) and not Format.valid(bad_p) and not Format.valid(bad_g))

	# 5. Handcrafted Unique schema & Lv 1 / 10 / 25 / 50 deterministic stat scaling across rarities
	var unq := Gen.create_unique_character("unq_hero", "VALERIUS", "paladin", ["hardy", "resilient", "quick_learner"], {"start_hp": 0.09, "growth_hp": 0.02})
	check("M3-D D2 handcrafted Unique validates cleanly and clamps out-of-bounds potential override",
		not unq.is_empty() and str(unq.rarity) == "unique" and is_equal_approx(float(unq.potential.start_hp), 0.03) and is_equal_approx(float(unq.potential.growth_hp), 0.02))

	var lv50_pal := {}
	var lv50_rng := {}
	var lv50_mag := {}
	for rar: String in ["normal", "rare", "epic", "legendary", "unique"]:
		var cp := Format.make_character("t_p_" + rar, "P", "paladin", rar, [], "recruit", "reserve", -1, 50, 0, 0)
		var cr := Format.make_character("t_r_" + rar, "R", "ranger", rar, [], "recruit", "reserve", -1, 50, 0, 0)
		var cm := Format.make_character("t_m_" + rar, "M", "mage", rar, [], "recruit", "reserve", -1, 50, 0, 0)
		lv50_pal[rar] = Stats.compute(cp, {})
		lv50_rng[rar] = Stats.compute(cr, {})
		lv50_mag[rar] = Stats.compute(cm, {})
	var mag_br := int(Balance.F1_TEMP_ARMOR_BRIDGE.mage.mres) if Balance.F1_TEMP_ARMOR_BRIDGE_ENABLED else 0
	check("M3-D/F1 Lv50 rarity signature growth matches approved v2/K=100 table (Pal HP 762..828, Rng PATK 86..94, Mag MPOW 103..112)",
		int(lv50_pal.normal.max_hp) == 762 and int(lv50_pal.rare.max_hp) == 781 and int(lv50_pal.epic.max_hp) == 795 and int(lv50_pal.legendary.max_hp) == 814 and int(lv50_pal.unique.max_hp) == 828
		and int(lv50_pal.normal.patk) == 120 and int(lv50_pal.legendary.patk) == 120
		and int(lv50_rng.normal.patk) == 86 and int(lv50_rng.rare.patk) == 89 and int(lv50_rng.epic.patk) == 90 and int(lv50_rng.legendary.patk) == 93 and int(lv50_rng.unique.patk) == 94
		and int(lv50_rng.normal.max_hp) == 489 and int(lv50_rng.legendary.max_hp) == 489
		and int(lv50_mag.normal.mpow) == 103 and int(lv50_mag.rare.mpow) == 106 and int(lv50_mag.epic.mpow) == 108 and int(lv50_mag.legendary.mpow) == 111 and int(lv50_mag.unique.mpow) == 112
		and int(lv50_mag.normal.mres) == (122 + mag_br) and int(lv50_mag.legendary.mres) == (130 + mag_br))

	# 6. Economy-safe Industrious & rate-clamp anti-exploit verification
	var ind_rpg := RpgState.new()
	var ind_char := Format.make_character("rec_ind", "BRAM", "ranger", "rare", ["industrious", "precise"], "recruit", "reserve", -1, 1, 0, 0)
	ind_rpg.data.characters["rec_ind"] = ind_char
	var ind_st := ind_rpg.character_stats("rec_ind")
	var wood_before := int(ind_rpg.data.resources.wood)
	for _k: int in 6:
		ind_rpg.harvest_node("oak_1")
	var off_ind := ind_rpg.apply_offline(3600.0)
	check("M3-D D2 Industrious speeds labor (2 hits / 2 swings / +15% SAFE move) with ZERO extra resource yield or offline wood",
		int(ind_st.gather_hits) == 2 and int(ind_st.build_swings) == 2
		and float(ind_st.safe_walk_speed) > float(ind_st.walk_speed) * 1.14
		and int(ind_rpg.data.resources.wood) == wood_before + 4
		and int(ind_rpg.node_data("oak_1").remaining) == 0
		and int(off_ind.wood) == 0 and int(off_ind.stone) == 0)

	# =========================================================================
	# M3-D PHASE D3: TAVERN RECRUITMENT, BARRACKS TRAINING & ROSTER SWAPPING
	# =========================================================================
	var d3 := RpgState.new()
	check("M3-D D3 Tavern locked before Town Hall", not d3.tavern_unlocked() and not d3.can_approve_build("plot_4", "tavern"))
	d3.add_resource("wood", 200)
	d3.add_resource("stone", 150)
	d3.add_resource("gold", 3000)
	d3.advance_cottage() # cap -> 5
	d3.advance_smithy("plot_1")
	d3.advance_town_hall("plot_2")
	d3.advance_barracks("plot_3")
	d3.advance_medical_camp("plot_5")
	check("M3-D D3 Tavern unlocks after Town Hall, approves on plot_4 & builds Lv1",
		d3.tavern_unlocked() and d3.can_approve_build("plot_4", "tavern")
		and d3.advance_tavern("plot_4") and int(d3.data.tavern_stage) == 1 and str(d3.data.plots.plot_4) == "tavern")
	check("M3-D D3 Tavern Lv2 upgrade reuses plot_4 and cannot place a 2nd Tavern on another plot",
		d3.can_approve_build("plot_4", "tavern") and not d3.can_approve_build("plot_1", "tavern"))

	# Aborts & wipes NEVER increment tavern_clear_counter
	d3.start_dungeon()
	d3.abort_dungeon()
	d3.start_dungeon()
	d3.respawn_party_after_wipe()
	check("M3-D D3 aborted and wiped raids grant 0 Tavern arrival progress", int(d3.data.tavern_clear_counter) == 0 and d3.tavern_visitors().is_empty())

	# 3 qualifying clears spawn 1 valid Civilian visitor at Tavern Lv 1
	d3.complete_dungeon(int(d3.start_dungeon().clear_id))
	d3.complete_dungeon(int(d3.start_dungeon().clear_id))
	check("M3-D D3 Tavern Lv1 waits until 3rd qualifying clear (2/3)", int(d3.data.tavern_clear_counter) == 2 and d3.tavern_visitors().is_empty())
	var vis_clear := d3.complete_dungeon(int(d3.start_dungeon().clear_id))
	check("M3-D D3 3rd clear spawns 1 Civilian visitor (never Unique), resets counter, and Tavern Lv1 is FULL",
		vis_clear.ok and not vis_clear.arrived_visitor.is_empty()
		and d3.tavern_visitors().size() == 1 and d3.is_tavern_full()
		and int(d3.data.tavern_clear_counter) == 0
		and str(vis_clear.arrived_visitor.class_id) == "civilian"
		and str(vis_clear.arrived_visitor.rarity) != "unique")

	# Full-Tavern blocking safeguard: additional clears clamp counter at 3 without rotating; Dismiss in SAFE does NOT spawn!
	var first_vid := str(d3.tavern_visitors()[0].id)
	for _fc: int in 4:
		d3.complete_dungeon(int(d3.start_dungeon().clear_id))
	check("M3-D D3 full Tavern preserves visitor (no auto-rotation) and clamps clear counter at 3",
		d3.tavern_visitors().size() == 1 and str(d3.tavern_visitors()[0].id) == first_vid and int(d3.data.tavern_clear_counter) == 3)
	check("M3-D D3 dismissing visitor in SAFE removes it with 0 instant respawn exploit",
		d3.dismiss_visitor(first_vid) and d3.tavern_visitors().is_empty() and int(d3.data.tavern_clear_counter) == 3)
	var after_dismiss := d3.complete_dungeon(int(d3.start_dungeon().clear_id))
	check("M3-D D3 very next qualifying clear triggers waiting visitor immediately",
		after_dismiss.ok and d3.tavern_visitors().size() == 1 and str(d3.tavern_visitors()[0].id) != first_vid)

	# Upgrade Tavern to Lv 3 -> 3 slots & 2 clears/visitor cadence!
	d3.advance_tavern("plot_4") # Lv 2
	d3.advance_tavern("plot_4") # Lv 3
	check("M3-D D3 Tavern Lv3 expands capacity to 3 slots & speeds cadence to 2 clears/visitor",
		int(d3.data.tavern_stage) == 3 and d3.tavern_visitor_cap() == 3 and d3.tavern_clears_required() == 2)
	d3.complete_dungeon(int(d3.start_dungeon().clear_id))
	d3.complete_dungeon(int(d3.start_dungeon().clear_id))
	check("M3-D D3 Tavern Lv3 spawns 2nd visitor in 2 clears", d3.tavern_visitors().size() == 2)

	# Cottage housing cap enforcement & Recruitment cost
	var vis_hire: Dictionary = d3.tavern_visitors()[0]
	var hire_id := str(vis_hire.id)
	var hire_cost := Balance.recruit_cost(str(vis_hire.rarity))
	var gold_pre_hire := int(d3.data.resources.gold)
	var rec_res := d3.recruit_visitor(hire_id)
	check("M3-D D3 recruiting visitor spends rarity Gold cost and adds Reserve Civilian",
		rec_res.ok and int(d3.data.resources.gold) == gold_pre_hire - hire_cost
		and d3.data.characters.has(hire_id) and str(d3.character(hire_id).class_id) == "civilian"
		and str(d3.character(hire_id).assignment) == "reserve" and d3.roster_count() == 4)

	# Fill Cottage 1 cap (5/5) -> blocks hiring a 6th character!
	var vis2_id := str(d3.tavern_visitors()[0].id)
	d3.recruit_visitor(vis2_id)
	d3.complete_dungeon(int(d3.start_dungeon().clear_id))
	d3.complete_dungeon(int(d3.start_dungeon().clear_id))
	check("M3-D D3 Cottage Stage 1 cap (5/5) blocks hiring 6th hero cleanly",
		d3.roster_count() == 5 and d3.tavern_visitors().size() >= 1 and not d3.can_recruit_visitor(str(d3.tavern_visitors()[0].id)))

	# Barracks Civilian Training (40G, 1 slot, strict training_raid_eligible, aborts/wipes = 0 progress!)
	var gold_pre_train := int(d3.data.resources.gold)
	check("M3-D D3 Barracks starts Civilian -> Ranger training for 40G & enforces 1-slot cap",
		d3.start_training(hire_id, "ranger")
		and int(d3.data.resources.gold) == gold_pre_train - 40
		and str(d3.character(hire_id).assignment) == "training"
		and not d3.can_start_training(vis2_id, "mage"))
	# Abort and wipe must NOT graduate trainee
	d3.start_dungeon()
	d3.abort_dungeon()
	d3.start_dungeon()
	d3.respawn_party_after_wipe()
	check("M3-D D3 aborted and wiped raids do NOT graduate Barracks trainee",
		str(d3.character(hire_id).assignment) == "training" and str(d3.character(hire_id).class_id) == "civilian")
	# Qualifying clear graduates Civilian -> Ranger preserving traits & potential!
	var saved_traits: Array = d3.character(hire_id).traits.duplicate()
	var saved_pot: Dictionary = d3.character(hire_id).potential.duplicate(true)
	var grad_clear := d3.complete_dungeon(int(d3.start_dungeon().clear_id))
	check("M3-D D3 qualifying raid clear graduates Civilian to Ranger preserving traits & potential",
		grad_clear.ok and hire_id in grad_clear.graduated_ids
		and str(d3.character(hire_id).class_id) == "ranger"
		and str(d3.character(hire_id).assignment) == "reserve"
		and d3.character(hire_id).traits == saved_traits and d3.character(hire_id).potential == saved_pot)

	# Roster Swapping: put injured Lyra in Medical Camp bed, swap graduated Ranger in -> Lyra keeps bed & level/gear, Reserve gets 0 XP, New Ranger gets +15% catch-up XP!
	d3.damage_character("founder_ranger", 35, "physical")
	d3.assign_med_bed("founder_ranger")
	var lyra_lv := int(d3.character("founder_ranger").level)
	var lyra_xp_before := int(d3.character("founder_ranger").xp)
	check("M3-D D3 swap_party_member swaps graduated Ranger into slot 1 while injured Lyra stays in Med Camp bed as Reserve",
		d3.swap_party_member(hire_id, 1)
		and d3.active_party_ids()[1] == hire_id
		and str(d3.character("founder_ranger").assignment) == "reserve"
		and bool(d3.character("founder_ranger").status.in_med_bed)
		and int(d3.character("founder_ranger").level) == lyra_lv)
	check("M3-D D3 remove_from_party allows 1..3 active heroes and prevents removing last active hero",
		d3.remove_from_party("founder_mage") and d3.active_party_ids().size() == 2
		and d3.remove_from_party(hire_id) and d3.active_party_ids().size() == 1
		and not d3.remove_from_party("founder_paladin")
		and d3.swap_party_member(hire_id, 1) and d3.swap_party_member("founder_mage", 2) and d3.active_party_ids().size() == 3)
	# New Lv1 Ranger is below Alden's level -> gets Barracks +15% catch-up XP while benched Lyra gets 0 XP!
	var new_xp_pre := int(d3.character(hire_id).xp)
	var new_lv_pre := int(d3.character(hire_id).level)
	d3.award_kill("goblin")
	check("M3-D D3 swapped-in recruit gains Barracks catch-up combat XP while benched Reserve gets 0 XP",
		(int(d3.character(hire_id).xp) > new_xp_pre or int(d3.character(hire_id).level) > new_lv_pre)
		and int(d3.character("founder_ranger").xp) == lyra_xp_before
		and bool(d3.character_stats(hire_id).has_catchup_xp))
	# Persist full D3 state (with Tavern, visitors, reserve heroes, swapped party) cleanly!
	var d3_repo := Repo.new(test_root.path_join("d3_roundtrip"))
	var d3_save := Format.fresh(5000)
	d3_save.rpg = d3.data.duplicate(true)
	check("M3-D D3 full state (Tavern, visitors, recruits, swapped party) passes schema validation & disk roundtrip",
		d3_repo.save_state(d3_save) == OK and d3_repo.load_state(5000).ok and d3_repo.load_state(5000).state.rpg.characters.size() == 5)

	# =========================================================================
	# M3-E PHASE E1: SCHEMA V7 MIGRATION, TOWN/EXPEDITION WORLD, CARGO & BANKED CLEARS
	# =========================================================================
	# 1. Conservative v6 -> v7 migration (preserves earned region access, NEVER fabricates boss_defeated!)
	var mig_v6_repo := Repo.new(test_root.path_join("migrate_v6"))
	DirAccess.make_dir_recursive_absolute(mig_v6_repo.directory)
	var v6_state := Format.fresh(6000)
	v6_state.rpg.version = 6
	v6_state.rpg.erase("world")
	v6_state.rpg.erase("expedition_cargo")
	v6_state.rpg.erase("campaign")
	v6_state.rpg.highest_dungeon_unlocked = 3
	v6_state.rpg.highest_dungeon_cleared = 2
	v6_state.rpg.selected_dungeon = 2
	v6_state.rpg.dungeon_clears = 50
	v6_state.rpg.cottage_stage = 2
	v6_state.rpg.tavern_stage = 1
	v6_state.rpg.plots.plot_4 = "tavern"
	write(mig_v6_repo.directory.path_join("state.json"), JSON.stringify({"schema_version": 6, "state": v6_state}))
	var mig6 := mig_v6_repo.load_state(6000)
	var m6_regs: Dictionary = mig6.state.rpg.campaign.regions if mig6.ok else {}
	check("M3-E v6->v10 conservative migration unlocks R1-R3 (keeps R4 locked) and NEVER fabricates boss_defeated",
		mig6.ok and int(mig6.state.rpg.version) == 10
		and str(mig6.state.rpg.world.active_world) == "town"
		and str(mig6.state.rpg.world.region_id) == "orc_highlands"
		and bool(m6_regs.goblin_forest.unlocked) and bool(m6_regs.orc_highlands.unlocked)
		and bool(m6_regs.blood_caverns.unlocked) and not bool(m6_regs.demon_wastes.unlocked)
		and not bool(m6_regs.goblin_forest.boss_defeated)
		and not bool(m6_regs.orc_highlands.boss_defeated)
		and not bool(m6_regs.blood_caverns.boss_defeated)
		and int(mig6.state.rpg.tavern_stage) == 1 and int(mig6.state.rpg.cottage_stage) == 2
		and mig6.state.rpg.plots.size() == 9 and mig6.state.rpg.buildings.size() >= 2)
	check("M3-E migrated v6->v8 save persists cleanly", mig_v6_repo.save_state(mig6.state) == OK)

	# =========================================================================
	# PHASE 1: MULTI-INSTANCE BUILDINGS (3 COTTAGES, 2 BARRACKS) & SCHEMA v8
	# =========================================================================
	var mi := RpgState.new()
	mi.add_resource("wood", 500)
	mi.add_resource("stone", 500)
	mi.add_resource("gold", 5000)
	check("Additional Cottages stay locked before Town Hall is constructed",
		not mi.can_approve_build("plot_1", "cottage") and not mi.can_place_new_instance("cottage"))
	mi.advance_cottage("plot_0")
	mi.advance_smithy("plot_1")
	mi.advance_town_hall("plot_2")
	check("Additional Cottages unlock after Town Hall is built & unique buildings enforce cap=1",
		mi.can_approve_build("plot_6", "cottage")
		and not mi.can_approve_build("plot_7", "smithy")
		and not mi.can_approve_build("plot_7", "town_hall"))
	for _cs: int in 3:
		mi.advance_cottage("plot_0")
	var hp_1_cot := int(mi.character_stats("founder_paladin").max_hp)
	var reg_1_cot := mi.camp_regen_per_sec("founder_paladin")
	check("Single maxed Cottage #1 gives 12 roster cap (3 + 9)", mi.roster_capacity() == 12)
	check("Cottage #2 & #3 build independently and 4th Cottage is rejected (cap=3)",
		mi.advance_cottage("plot_6") and mi.advance_cottage("plot_6")
		and mi.advance_cottage("plot_7")
		and not mi.can_approve_build("plot_8", "cottage")
		and mi.building_count("cottage") == 3)
	check("Multiple Cottages scale housing capacity (3+9+4+2=18) WITHOUT stacking global HP or SAFE regen",
		mi.roster_capacity() == 18
		and int(mi.character_stats("founder_paladin").max_hp) == hp_1_cot
		and is_equal_approx(mi.camp_regen_per_sec("founder_paladin"), reg_1_cot))
	check("Independent Cottage #3 upgrade approves & uses its own Stage 1->2 cost (8W 3S)",
		mi.approve_build("plot_7", "cottage")
		and int(mi.cost_for_plot_build("plot_7", "cottage").wood) == 8
		and int(mi.cost_for_plot_build("plot_7", "cottage").stone) == 3
		and mi.cancel_project("plot_7"))

	check("Two Barracks build independently on plot_3 & plot_8 and 3rd Barracks is rejected (cap=2)",
		mi.advance_barracks("plot_3") and mi.advance_barracks("plot_8")
		and not mi.can_approve_build("plot_4", "barracks")
		and mi.built_building_count("barracks") == 2
		and mi.total_training_capacity() == 2)
	mi.data.characters["founder_paladin"].level = 5
	mi._stats_cache.clear()
	check("Two Barracks do NOT stack +15% catch-up XP bonus",
		is_equal_approx(float(mi.character_stats("founder_ranger").xp_mult), 1.15))
	mi.advance_tavern("plot_4")
	var civ_a := Gen.generate_civilian("civ_a", 101, [], mi.data)
	var civ_b := Gen.generate_civilian("civ_b", 202, ["BRAM"], mi.data)
	var civ_c := Gen.generate_civilian("civ_c", 303, ["BRAM", "CORIN"], mi.data)
	civ_a.assignment = "reserve"; civ_b.assignment = "reserve"; civ_c.assignment = "reserve"
	mi.data.characters["civ_a"] = civ_a
	mi.data.characters["civ_b"] = civ_b
	mi.data.characters["civ_c"] = civ_c
	var brks_list := mi.buildings_of_type("barracks")
	var brk1_id := str(brks_list[0].id)
	var brk2_id := str(brks_list[1].id)
	check("Two Barracks train 2 civilians concurrently with independent slots & reject 3rd (no queue)",
		mi.start_training("civ_a", "paladin", brk1_id)
		and mi.start_training("civ_b", "mage", brk2_id)
		and not mi.can_start_training("civ_c", "ranger", brk1_id)
		and not mi.can_start_training("civ_c", "ranger", brk2_id)
		and not mi.can_start_training("civ_c", "ranger")
		and str(mi.barracks_slot_info(brk1_id).trainee_id) == "civ_a"
		and str(mi.barracks_slot_info(brk2_id).trainee_id) == "civ_b")
	var sd_mi := mi.start_dungeon()
	var cd_mi := mi.complete_dungeon(int(sd_mi.clear_id))
	check("Qualifying clear graduates BOTH Barracks trainees independently & frees both slots",
		cd_mi.ok and ("civ_a" in cd_mi.graduated_ids) and ("civ_b" in cd_mi.graduated_ids)
		and str(mi.character("civ_a").class_id) == "paladin"
		and str(mi.character("civ_b").class_id) == "mage"
		and str(mi.barracks_slot_info(brk1_id).trainee_id).is_empty()
		and str(mi.barracks_slot_info(brk2_id).trainee_id).is_empty())

	# Direct Schema v7 -> v8 save migration test (preserves buildings, plots & active trainee!)
	var mig_v7_repo := Repo.new(test_root.path_join("migrate_v7"))
	DirAccess.make_dir_recursive_absolute(mig_v7_repo.directory)
	var v7_rpg := Format.fresh_rpg()
	v7_rpg.version = 7
	v7_rpg.erase("buildings")
	v7_rpg.erase("next_building_seq")
	v7_rpg.plots = {"plot_0": "cottage", "plot_1": "smithy", "plot_2": "town_hall", "plot_3": "barracks", "plot_4": "tavern", "plot_5": ""}
	v7_rpg.cottage_stage = 3
	v7_rpg.smithy_stage = 1
	v7_rpg.town_hall_stage = 1
	v7_rpg.barracks_stage = 1
	v7_rpg.tavern_stage = 2
	var v7_civ := Gen.generate_civilian("rec_v7", 777, [], v7_rpg)
	v7_civ.assignment = "training"
	v7_civ.status.training_target_class = "ranger"
	v7_civ.status.training_clears_done = 0
	v7_civ.status.training_clears_required = 1
	v7_rpg.characters["rec_v7"] = v7_civ
	var v7_payload := {"schema_version": 7, "state": {"last_seen_unix": 5000, "elapsed_world_seconds": 600.0, "preferences": Format.fresh(5000).preferences, "rpg": v7_rpg}}
	write(mig_v7_repo.directory.path_join("state.json"), JSON.stringify(v7_payload))
	var mig7 := mig_v7_repo.load_state(5000)
	var m7_brks_ok := false
	if mig7.ok:
		for bid_v: Variant in mig7.state.rpg.buildings:
			var b: Dictionary = mig7.state.rpg.buildings[bid_v]
			if str(b.type) == "barracks" and str(b.service.trainee_id) == "rec_v7" and str(b.service.target_class) == "ranger":
				m7_brks_ok = true
	check("Schema v7->v10 migration preserves all 5 buildings, expands to 9 plots & binds active trainee into Barracks #1",
		mig7.ok and int(mig7.state.rpg.version) == 10
		and mig7.state.rpg.plots.size() == 9 and mig7.state.rpg.buildings.size() == 5
		and int(mig7.state.rpg.buildings.bldg_cottage_0.stage) == 3
		and m7_brks_ok and mig_v7_repo.save_state(mig7.state) == OK)

	# 2. Expedition Cargo (45 base cap + Town Hall bonus, 100% manual transfer, 0 duplication, 50% wipe floor salvage, 100% kill Gold)
	var e1 := RpgState.new()
	check("M3-E fresh game starts in Town with 0 cargo & Goblin Forest selected",
		e1.is_in_town() and e1.cargo_total() == 0 and e1.cargo_capacity() == 45 and e1.selected_region_id() == "goblin_forest")
	check("M3-E cannot enter locked region (Orc Highlands) before unlock",
		not e1.select_expedition_region("orc_highlands") and not e1.can_enter_expedition("orc_highlands"))
	check("M3-E enter_expedition transitions cleanly to Goblin Forest explore state",
		e1.enter_expedition("goblin_forest", 1) and e1.is_in_expedition() and e1.world_substate() == "expedition_explore")
	check("M3-E Town-only management actions are strictly blocked while away in Expedition",
		not e1.can_approve_build("plot_0", "cottage") and not e1.workshop_quote("craft", "vanguard_warblade").ok
		and not e1.can_swap_into_party("founder_paladin", 0) and not e1.can_assign_med_bed("founder_paladin"))
	var h1 := e1.harvest_node("oak_1")
	var h2 := e1.harvest_node("stone_deposit_1")
	check("M3-E Expedition harvesting stores into expedition_cargo without altering Town Storage",
		h1.get("ok", false) and str(h1.get("dest", "")) == "cargo"
		and h2.get("ok", false) and str(h2.get("dest", "")) == "cargo"
		and e1.cargo_wood() == 1 and e1.cargo_stone() == 1
		and int(e1.data.resources.wood) == 0 and int(e1.data.resources.stone) == 0)
	# Enforce exact 45-unit base cargo cap
	e1.data.expedition_cargo = {"wood": 25, "stone": 20}
	var h_full := e1.harvest_node("oak_1")
	check("M3-E Expedition cargo enforces strict 45-unit shared cap (rejects harvest when full)",
		not h_full.get("ok", false) and str(h_full.get("reason", "")) == "cargo_full" and e1.cargo_total() == 45)
	# Mid-expedition save/reload preserves Expedition + Cargo with zero duplication!
	var e1_repo := Repo.new(test_root.path_join("e1_mid_exp"))
	var e1_save := Format.fresh(6100)
	e1_save.rpg = e1.data.duplicate(true)
	e1_save.rpg.phase = "dungeon"
	e1_save.rpg.world.substate = "expedition_combat"
	check("M3-E mid-expedition combat save persists cleanly", e1_repo.save_state(e1_save) == OK)
	var e1_reloaded := e1_repo.load_state(6100)
	check("M3-E mid-expedition reload restores expedition_explore with exact Cargo (45) & 0 Town duplication",
		e1_reloaded.ok and str(e1_reloaded.state.rpg.world.active_world) == "expedition"
		and str(e1_reloaded.state.rpg.world.substate) == "expedition_explore"
		and str(e1_reloaded.state.rpg.phase) == "safe"
		and int(e1_reloaded.state.rpg.expedition_cargo.wood) == 25
		and int(e1_reloaded.state.rpg.expedition_cargo.stone) == 20
		and int(e1_reloaded.state.rpg.resources.wood) == 0 and int(e1_reloaded.state.rpg.resources.stone) == 0)
	# Manual return transfers 100% Cargo & zeroes atomically (re-calling cannot duplicate!)
	var ret_ok := e1.return_to_town(false)
	var ret_dup := e1.return_to_town(false)
	check("M3-E manual return transfers 100% Cargo (25W, 20S), zeroes cargo atomically, and blocks duplicate transfer",
		ret_ok.get("ok", false) and not ret_dup.get("ok", false) and e1.is_in_town()
		and int(e1.data.resources.wood) == 25 and int(e1.data.resources.stone) == 20
		and e1.cargo_total() == 0)
	# Party wipe salvages 50% rounded down per resource (5W, 3S -> +2W, +1S) and preserves 100% kill Gold!
	e1.enter_expedition("goblin_forest", 1)
	e1.data.expedition_cargo = {"wood": 5, "stone": 3}
	var gold_pre_wipe := int(e1.data.resources.gold)
	e1.award_kill("goblin")
	var gold_after_kill := int(e1.data.resources.gold)
	var ret_wipe := e1.return_to_town(true)
	check("M3-E party wipe salvages 50% rounded down per resource (+2W, +1S), keeps 100% kill Gold & returns to Town",
		ret_wipe.get("ok", false) and e1.is_in_town()
		and int(ret_wipe.transferred.wood) == 2 and int(ret_wipe.transferred.stone) == 1
		and int(e1.data.resources.wood) == 27 and int(e1.data.resources.stone) == 21
		and e1.cargo_total() == 0 and int(e1.data.resources.gold) == gold_after_kill and gold_after_kill > gold_pre_wipe)

	# 3. Banked Clears Rule: Construction, Barracks Training & Tavern Visitors bank while away and apply ONLY on return!
	var bk := RpgState.new()
	bk.add_resource("wood", 120)
	bk.add_resource("stone", 100)
	bk.add_resource("gold", 2000)
	bk.advance_cottage()
	bk.advance_smithy("plot_1")
	bk.advance_town_hall("plot_2")
	bk.advance_barracks("plot_3")
	bk.advance_tavern("plot_4")
	# Start a Cottage 1->2 project (requires 1 clear), a Barracks civilian trainee (requires 1 clear), and set Tavern counter to 2/3
	bk.approve_build("plot_0", "cottage")
	bk.break_ground("plot_0")
	bk.data.tavern_clear_counter = 2
	var civ_bk := Gen.generate_civilian("civ_bk_1", 7777)
	civ_bk.assignment = "reserve"
	civ_bk.party_slot = -1
	bk.data.characters["civ_bk_1"] = civ_bk
	check("M3-E setup trainee & under_construction project before departing Expedition",
		bk.start_training("civ_bk_1", "mage") and str(bk.data.projects.plot_0.status) == "under_construction")
	bk.enter_expedition("goblin_forest", 1)
	# Aborted stage grants 0 banked clears!
	var st_ab := bk.start_dungeon()
	bk.abort_dungeon()
	check("M3-E aborted Expedition stage grants 0 banked clears",
		bk.is_in_expedition() and bk.pending_return_clears() == 0
		and int(bk.data.projects.plot_0.banked_clears) == 0
		and int(bk.character("civ_bk_1").status.training_banked_clears) == 0)
	# Qualifying Expedition stage clears BANK credits without modifying Town buildings/training/Tavern while away!
	var st_go := bk.start_dungeon()
	var clr_exp := bk.complete_dungeon(int(st_go.clear_id))
	var st_go2 := bk.start_dungeon()
	var clr_exp2 := bk.complete_dungeon(int(st_go2.clear_id))
	check("M3-E qualifying Expedition clears stay in Expedition and BANK credits without advancing Town while away",
		clr_exp.get("ok", false) and bool(clr_exp.get("banked", false))
		and clr_exp2.get("ok", false) and bool(clr_exp2.get("banked", false))
		and bk.is_in_expedition() and bk.pending_return_clears() == 2
		and int(bk.data.cottage_stage) == 1 and int(bk.data.projects.plot_0.banked_clears) == 2
		and str(bk.character("civ_bk_1").class_id) == "civilian" and int(bk.character("civ_bk_1").status.training_banked_clears) == 2
		and bk.tavern_visitors().size() == 0)
	# Returning to Town applies ALL banked credits cleanly in one atomic arrival!
	var ret_bk := bk.return_to_town(false)
	check("M3-E return_to_town applies all banked credits (Cottage 2 built, civ_bk_1 graduated Mage, Tavern visitor arrived!)",
		ret_bk.get("ok", false) and bk.is_in_town() and bk.pending_return_clears() == 0
		and int(bk.data.cottage_stage) == 2 and not bk.data.projects.has("plot_0")
		and str(bk.character("civ_bk_1").class_id) == "mage" and str(bk.character("civ_bk_1").assignment) == "reserve"
		and bk.tavern_visitors().size() == 1)

	# 4. Schema v7 validator rejects invalid active_world & cargo overflow (> 20)
	var bad_w := Format.fresh(6200)
	bad_w.rpg.world.active_world = "moon"
	check("M3-E v7 validator rejects invalid active_world", not Format.valid(bad_w))
	var bad_c := Format.fresh(6200)
	bad_c.rpg.expedition_cargo = {"wood": 50, "stone": 40}
	check("M3-E v7 validator rejects expedition_cargo exceeding max cargo cap", not Format.valid(bad_c))

	# =========================================================================
	# M3-F PHASE F1: AUTHORITATIVE COMBAT MATHEMATICS (K=100, PEN, CRIT, TRUE, ASPD)
	# =========================================================================
	# 1. K=100 Hyperbolic Armor & Magic Resistance mitigation curve + negative defense floor
	var r_d0 := Combat.resolve_hit({"raw_override": 100.0, "defender_stats": {"armor": 0}, "damage_type": "physical", "can_crit": false})
	var r_d25 := Combat.resolve_hit({"raw_override": 100.0, "defender_stats": {"armor": 25}, "damage_type": "physical", "can_crit": false})
	var r_d100 := Combat.resolve_hit({"raw_override": 100.0, "defender_stats": {"armor": 100}, "damage_type": "physical", "can_crit": false})
	var r_d200 := Combat.resolve_hit({"raw_override": 100.0, "defender_stats": {"mres": 200}, "damage_type": "magic", "can_crit": false})
	var r_dneg := Combat.resolve_hit({"raw_override": 100.0, "defender_stats": {"armor": -50}, "damage_type": "physical", "can_crit": false})
	check("M3-F F1 K=100 hyperbolic Armor/MRes curve (0->100, 25->80, 100->50, 200->33) & negative def floored at 0",
		int(r_d0.final_damage) == 100 and int(r_d25.final_damage) == 80 and int(r_d100.final_damage) == 50
		and int(r_d200.final_damage) == 33 and int(r_dneg.final_damage) == 100 and is_equal_approx(float(r_dneg.effective_defense), 0.0))

	# 2. Physical & Magic Penetration strict isolation & 50% hard cap
	var r_phys_iso := Combat.resolve_hit({
		"attacker_stats": {"patk": 100, "armor_pen": 0.0, "magic_pen": 0.50},
		"defender_stats": {"armor": 100, "mres": 100},
		"damage_type": "physical", "can_crit": false
	})
	var r_mag_iso := Combat.resolve_hit({
		"attacker_stats": {"mpow": 100, "armor_pen": 0.50, "magic_pen": 0.0},
		"defender_stats": {"armor": 100, "mres": 100},
		"damage_type": "magic", "can_crit": false
	})
	var r_pen_cap := Combat.resolve_hit({
		"attacker_stats": {"patk": 100, "armor_pen": 0.90},
		"defender_stats": {"armor": 100},
		"damage_type": "physical", "can_crit": false
	})
	check("M3-F F1 Physical/Magic Penetration strictly isolated & capped at 50% (100 def w/ 90% pen -> eff 50 -> 67 dmg)",
		int(r_phys_iso.final_damage) == 50 and is_equal_approx(float(r_phys_iso.effective_defense), 100.0)
		and int(r_mag_iso.final_damage) == 50 and is_equal_approx(float(r_mag_iso.effective_defense), 100.0)
		and int(r_pen_cap.final_damage) == 67 and is_equal_approx(float(r_pen_cap.penetration_used), 0.50))

	# 3. True Damage ignores Armor/MRes, respects Shields & Immunity, blocks Crits unless allow_true_crit=true
	var r_true_plain := Combat.resolve_hit({
		"attacker_stats": {"patk": 100, "crit_chance": 0.65, "crit_dmg": 2.0},
		"defender_stats": {"armor": 300, "mres": 300},
		"damage_type": "true", "force_crit": 1
	})
	var r_true_shield := Combat.resolve_hit({
		"raw_override": 80.0, "defender_stats": {"armor": 200, "mres": 200},
		"damage_type": "true", "defender_shield": 50
	})
	var r_true_immune := Combat.resolve_hit({
		"raw_override": 80.0, "defender_stats": {"armor": 0, "mres": 0},
		"damage_type": "true", "defender_immune": true, "defender_shield": 50
	})
	var r_true_auth_crit := Combat.resolve_hit({
		"attacker_stats": {"patk": 100, "crit_chance": 0.65, "crit_dmg": 1.50},
		"defender_stats": {"armor": 200},
		"damage_type": "true", "allow_true_crit": true, "force_crit": 1
	})
	check("M3-F F1 True Damage ignores def, blocks unauthorized crits, respects shields/immunity & permits authorized true crits",
		int(r_true_plain.final_damage) == 100 and not bool(r_true_plain.crit)
		and int(r_true_shield.final_damage) == 30 and int(r_true_shield.shield_absorbed) == 50 and int(r_true_shield.remaining_shield) == 0
		and int(r_true_immune.final_damage) == 0 and int(r_true_immune.remaining_shield) == 50
		and int(r_true_auth_crit.final_damage) == 150 and bool(r_true_auth_crit.crit))

	# 4. Crit Chance (65% cap) & Crit Damage (150% base, 250% max) boundaries + seeded RNG determinism + Expected Hit
	var rng_a := RandomNumberGenerator.new()
	rng_a.seed = 9001
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = 9001
	var crits_a := 0
	var crits_b := 0
	for _ci: int in 1000:
		var ra := Combat.resolve_hit({"attacker_stats": {"patk": 100, "crit_chance": 0.99, "crit_dmg": 3.50}, "defender_stats": {"armor": 0}, "damage_type": "physical"}, rng_a)
		var rb := Combat.resolve_hit({"attacker_stats": {"patk": 100, "crit_chance": 0.99, "crit_dmg": 3.50}, "defender_stats": {"armor": 0}, "damage_type": "physical"}, rng_b)
		if bool(ra.crit):
			crits_a += 1
		if bool(rb.crit):
			crits_b += 1
	var r_crit_max := Combat.resolve_hit({"attacker_stats": {"mpow": 100, "crit_chance": 0.99, "crit_dmg": 4.0}, "defender_stats": {"mres": 0}, "damage_type": "magic", "force_crit": 1})
	var r_crit_base := Combat.resolve_hit({"attacker_stats": {"mpow": 100}, "defender_stats": {"mres": 0}, "damage_type": "magic", "force_crit": 1})
	var exp_hit := Combat.expected_hit_damage(100.0, 0.50, 1.50) # 100 * (1 + 0.5*0.5) = 125.0
	check("M3-F F1 Crit Chance capped at 65%, Crit Dmg base 150%/max 250%, magic can crit, seeded RNG deterministic & expected_hit exact",
		crits_a == crits_b and crits_a >= 600 and crits_a <= 700
		and int(r_crit_max.final_damage) == 250 and int(r_crit_base.final_damage) == 150
		and is_equal_approx(exp_hit, 125.0))

	# 5. Attack Speed cooldown clamp (0.5x..2.5x) & Paladin combo coefficients (attack01=1.00x, attack02=1.08x)
	var pal_c1 := Combat.resolve_hit({"attacker_stats": {"patk": 100}, "defender_stats": {"armor": 0}, "damage_type": "physical", "skill_coeff": Combat.paladin_melee_coeff("attack01"), "force_crit": 0})
	var pal_c2 := Combat.resolve_hit({"attacker_stats": {"patk": 100}, "defender_stats": {"armor": 0}, "damage_type": "physical", "skill_coeff": Combat.paladin_melee_coeff("attack02"), "force_crit": 0})
	check("M3-F F1 ASPD cooldown clamps 0.5x..2.5x accurately & Paladin combo uses 1.00x / 1.08x (no hidden +2)",
		is_equal_approx(Combat.attack_cooldown(0.72, 0.10), 1.44)
		and is_equal_approx(Combat.attack_cooldown(0.72, 1.00), 0.72)
		and is_equal_approx(Combat.attack_cooldown(0.72, 2.50), 0.288)
		and is_equal_approx(Combat.attack_cooldown(0.72, 5.00), 0.288)
		and int(pal_c1.final_damage) == 100 and int(pal_c2.final_damage) == 108)

	# 6. F1 temporary armor bridge is RETIRED in F2 and replaced 1:1 by real T0 Starter Armor (zero invisible defense!)
	var br_char := Format.make_character("f1_br", "TEST", "paladin", "normal", [], "recruit", "reserve", -1, 1, 0, 0)
	var st_empty_arm := Stats.compute(br_char, {})
	var f2_fresh := RpgState.new()
	var st_alden_f2 := f2_fresh.character_stats("founder_paladin")
	var st_lyra_f2 := f2_fresh.character_stats("founder_ranger")
	var st_soren_f2 := f2_fresh.character_stats("founder_mage")
	check("M3-F F2 retires F1 bridge (0 invisible defense on unequipped hero) & matches F1 stats 1:1 via T0 Starter Armor",
		not Balance.F1_TEMP_ARMOR_BRIDGE_ENABLED
		and not bool(st_empty_arm.f1_armor_bridge_active) and int(st_empty_arm.armor) == 12
		and int(st_alden_f2.armor) == (12 + 28) and int(st_alden_f2.mres) == (8 + 16)
		and int(st_lyra_f2.armor) == (5 + 12) and int(st_lyra_f2.mres) == (8 + 10)
		and int(st_soren_f2.armor) == (4 + 10) and int(st_soren_f2.mres) == (14 + 16))

	# =========================================================================
	# M3-F PHASE F2: EQUIPMENT FOUNDATION, STARTER RECOVERY, TRANSFERS, STASH & v8->v10
	# =========================================================================
	# 1. Fresh heroes wear protected T0 Starter Armor (0 stash used); unequipping drops defense cleanly; protected from discard
	var f2 := RpgState.new()
	var alden_start_uid := f2.equipped_item_uid("founder_paladin", "armor")
	check("M3-F F2 fresh founders equip protected T0 Starter Armor consuming 0 stash slots",
		f2.stash_used() == 0 and f2.stash_capacity() == 36
		and f2.equipped_item_template_id("founder_paladin", "armor") == "starter_iron_hauberk"
		and f2.equipped_item_template_id("founder_ranger", "armor") == "starter_leather_jerkin"
		and f2.equipped_item_template_id("founder_mage", "armor") == "starter_cloth_robe"
		and not f2.can_discard_item(alden_start_uid))
	var un_start := f2.unequip_slot("founder_paladin", "armor")
	check("M3-F F2 Starter Armor is unequippable (removes defense honestly, moves to stash, stays protected from discard)",
		un_start.get("ok", false) and f2.stash_used() == 1
		and int(f2.character_stats("founder_paladin").armor) == 12
		and not f2.can_discard_item(alden_start_uid)
		and not f2.can_recover_starter_armor("founder_paladin"))
	# Simulate missing starter armor -> safe recovery restores it once without infinite duplication!
	f2.data.inventory.items.erase(alden_start_uid)
	check("M3-F F2 safe starter armor recovery restores missing starter once and refuses duplicate recovery",
		f2.can_recover_starter_armor("founder_paladin")
		and bool(f2.recover_starter_armor("founder_paladin").get("ok", false))
		and f2.equipped_item_template_id("founder_paladin", "armor") == "starter_iron_hauberk"
		and int(f2.character_stats("founder_paladin").armor) == 40
		and not f2.can_recover_starter_armor("founder_paladin"))

	# 2. Newly graduated Barracks recruits automatically receive free T0 Starter Armor (no survivability drop!)
	f2.add_resource("wood", 200); f2.add_resource("stone", 200); f2.add_resource("gold", 3000)
	f2.advance_cottage("plot_0")
	f2.advance_smithy("plot_1")
	f2.advance_town_hall("plot_2")
	f2.advance_barracks("plot_3")
	var grad_civ := Gen.generate_civilian("civ_f2_grad", 404, [], f2.data)
	grad_civ.assignment = "reserve"
	f2.data.characters["civ_f2_grad"] = grad_civ
	f2.start_training("civ_f2_grad", "paladin")
	var g_sd := f2.start_dungeon()
	f2.complete_dungeon(int(g_sd.clear_id))
	check("M3-F F2 newly graduated Barracks Paladin automatically receives equipped T0 Starter Armor",
		str(f2.character("civ_f2_grad").class_id) == "paladin"
		and f2.equipped_item_template_id("civ_f2_grad", "armor") == "starter_iron_hauberk"
		and int(f2.character_stats("civ_f2_grad").armor) >= 38)

	# 3. Multi-copy purchases, Town Hall gate, 0-Gold charge on failure, Bulwark Crest usable by all trained classes
	var no_th := RpgState.new()
	no_th.add_resource("gold", 500)
	no_th.add_resource("wood", 30)
	no_th.add_resource("stone", 30)
	no_th.advance_cottage()
	no_th.advance_smithy()
	var fail_th := no_th.buy_equipment("bulwark_crest", "founder_mage")
	var fail_gold := no_th.buy_equipment("vanguard_warblade", "founder_paladin")
	no_th.data.resources.gold = 10
	var fail_broke := no_th.buy_equipment("vanguard_warblade", "founder_paladin")
	check("M3-F F2 failed purchases (missing Town Hall / insufficient Gold) charge 0 Gold cleanly",
		not fail_th.get("ok", false) and str(fail_th.get("reason", "")) == "need_town_hall"
		and fail_gold.get("ok", false)
		and not fail_broke.get("ok", false) and str(fail_broke.get("reason", "")) == "need_gold"
		and int(no_th.data.resources.gold) == 10)

	var buy_b1 := f2.buy_equipment("bulwark_crest", "founder_mage")
	var buy_b2 := f2.buy_equipment("bulwark_crest", "founder_ranger")
	var b1_uid := str(buy_b1.get("uid", ""))
	var b2_uid := str(buy_b2.get("uid", ""))
	check("M3-F F2 multi-copy Bulwark Crest mints distinct UIDs and equips cleanly on Mage & Ranger",
		buy_b1.get("ok", false) and buy_b2.get("ok", false) and b1_uid != b2_uid
		and f2.equipped_item_uid("founder_mage", "accessory") == b1_uid
		and f2.equipped_item_uid("founder_ranger", "accessory") == b2_uid
		and f2.owned_count_for_template("bulwark_crest") == 2)

	# 4. Atomic direct cross-hero transfer (no duplicate ownership, no item loss!)
	f2.region_data("orc_highlands").unlocked = true
	var buy_plt := f2.buy_equipment("radiant_bastion_plate", "founder_paladin")
	var plt_uid := str(buy_plt.get("uid", ""))
	var xfer := f2.equip_item("civ_f2_grad", plt_uid)
	check("M3-F F2 direct transfer moves Radiant Bastion Plate from Alden to graduated Paladin atomically",
		buy_plt.get("ok", false) and xfer.get("ok", false)
		and str(xfer.get("transferred_from", "")) == "founder_paladin"
		and f2.equipped_item_uid("civ_f2_grad", "armor") == plt_uid
		and f2.equipped_item_uid("founder_paladin", "armor").is_empty()
		and str(f2.item_instance(plt_uid).get("equipped_by", "")) == "civ_f2_grad")
	# Re-equip Alden's starter hauberk & verify preview_equip_delta
	var delta_plt := f2.preview_equip_delta("founder_paladin", "armor", plt_uid)
	check("M3-F F2 preview_equip_delta reports exact +55 HP / +62 ARM / +36 MRES non-mutating preview",
		int(delta_plt.max_hp) == 55 and int(delta_plt.armor) == 62 and int(delta_plt.mres) == 36)

	# 5. Full-stash (36/36) edge cases: blocks unequip & non-direct buy (0 Gold lost!), allows 0-delta stash swap & atomic hero swap!
	var fs := RpgState.new()
	fs.add_resource("wood", 100); fs.add_resource("stone", 100); fs.add_resource("gold", 20000)
	fs.advance_cottage("plot_0")
	fs.advance_smithy("plot_1")
	fs.advance_town_hall("plot_2")
	for _si: int in 36:
		fs.buy_equipment("iron_signet_ring", "")
	var gold_at_full := int(fs.data.resources.gold)
	var buy_full_stash := fs.buy_equipment("iron_signet_ring", "")
	var un_full := fs.unequip_slot("founder_paladin", "armor")
	# Direct buy into EMPTY weapon slot succeeds even at 36/36 stash!
	var buy_direct_full := fs.buy_equipment("vanguard_warblade", "founder_paladin")
	# Stash-to-equipped swap at 36/36 succeeds (0 net stash change)!
	var ring_in_stash := ""
	for u_v: Variant in fs.inventory_items():
		if str(fs.inventory_items()[u_v].get("equipped_by", "")).is_empty():
			ring_in_stash = str(u_v)
			break
	var eq_empty_acc := fs.equip_item("founder_paladin", ring_in_stash) # stash 36 -> 35
	fs.buy_equipment("hawkeye_charm", "") # stash back to 36/36!
	var charm_uid := ""
	for u_v: Variant in fs.inventory_items():
		if str(fs.inventory_items()[u_v].get("template_id", "")) == "hawkeye_charm":
			charm_uid = str(u_v)
			break
	var swap_at_full := fs.equip_item("founder_paladin", charm_uid) # 0-delta swap at 36/36!
	# Atomic cross-hero swap at 36/36 (Paladin wears charm, Mage wears bulwark -> direct transfer swaps cleanly!)
	var buy_mage_b := fs.buy_equipment("bulwark_crest", "founder_mage") # direct into empty acc slot at 36/36!
	var mb_uid := str(buy_mage_b.get("uid", ""))
	var xfer_swap_full := fs.equip_item("founder_paladin", mb_uid)
	check("M3-F F2 full-stash (36/36) blocks unequip & stash-buy (0 Gold lost), allows direct-equip, stash-swap & atomic hero-swap",
		fs.stash_used() == 36
		and not buy_full_stash.get("ok", false) and str(buy_full_stash.get("reason", "")) == "stash_full"
		and not un_full.get("ok", false) and str(un_full.get("reason", "")) == "stash_full"
		and buy_direct_full.get("ok", false) and int(fs.data.resources.gold) == gold_at_full - 80 - 100 - 200
		and eq_empty_acc.get("ok", false) and swap_at_full.get("ok", false)
		and xfer_swap_full.get("ok", false) and bool(xfer_swap_full.get("swapped", false))
		and fs.equipped_item_uid("founder_paladin", "accessory") == mb_uid
		and fs.equipped_item_uid("founder_mage", "accessory") == charm_uid)

	# 6. Direct Schema v8 -> v9 migration + strict idempotency + disk reload + validator rejects bad ownership
	var mig_v8_repo := Repo.new(test_root.path_join("migrate_v8"))
	DirAccess.make_dir_recursive_absolute(mig_v8_repo.directory)
	var v8_state := Format.fresh(7000)
	v8_state.rpg.version = 8
	v8_state.rpg.erase("inventory")
	v8_state.rpg.owned_items = ["sunforged_mace", "whisperwood_bow", "azure_focus_staff"]
	v8_state.rpg.characters.founder_paladin.equipment = {"weapon": "sunforged_mace", "armor": "", "accessory": ""}
	v8_state.rpg.characters.founder_paladin.forge_tier = 4
	v8_state.rpg.characters.founder_ranger.equipment = {"weapon": "whisperwood_bow", "armor": "", "accessory": ""}
	v8_state.rpg.characters.founder_mage.equipment = {"weapon": "azure_focus_staff", "armor": "", "accessory": ""}
	write(mig_v8_repo.directory.path_join("state.json"), JSON.stringify({"schema_version": 8, "state": v8_state}))
	var mig8 := mig_v8_repo.load_state(7000)
	var mig8_twice := Format.migrate_v8(mig8.state) if mig8.ok else {}
	var m8_items: Dictionary = mig8.state.rpg.inventory.items if mig8.ok else {}
	var m8_twice_items: Dictionary = mig8_twice.rpg.inventory.items if not mig8_twice.is_empty() else {}
	check("M3-F F2 Schema v8->v10 migration preserves legacy weapons, forge_tier=4, grants Starter Armor & is strictly idempotent",
		mig8.ok and int(mig8.state.rpg.version) == 10
		and m8_items.size() == 6 and m8_twice_items.size() == 6
		and int(mig8.state.rpg.characters.founder_paladin.veteran.rank) == 4
		and str(m8_items[str(mig8.state.rpg.characters.founder_paladin.equipment.weapon)].template_id) == "sunforged_mace"
		and str(m8_items[str(mig8.state.rpg.characters.founder_paladin.equipment.armor)].template_id) == "starter_iron_hauberk"
		and mig_v8_repo.save_state(mig8.state) == OK and mig_v8_repo.load_state(7000).ok)

	var bad_dup := Format.fresh(7100)
	var dup_uid := str(bad_dup.rpg.characters.founder_paladin.equipment.armor)
	bad_dup.rpg.characters.founder_ranger.equipment.armor = dup_uid
	var bad_dangling := Format.fresh(7100)
	bad_dangling.rpg.characters.founder_paladin.equipment.weapon = "itm_nonexistent"
	check("M3-F F2 StateFormat v9 validator rejects duplicate equipped UID & dangling equipment reference",
		not Format.valid(bad_dup) and not Format.valid(bad_dangling))

	# =========================================================================
	# M3-F PHASE F3: ITEM RARITY, BOUNDED AFFIXES, SIGNATURES & SMITHY WARES
	# =========================================================================
	# 1. Determinism (same seed -> byte-identical; different seeds -> diverge) & starter/Unique refusal
	var ig_a := ItemGen.generate("itm_det_1", "sunforged_mace", "epic", 98765, "wares")
	var ig_b := ItemGen.generate("itm_det_1", "sunforged_mace", "epic", 98765, "wares")
	var ig_c := ItemGen.generate("itm_det_2", "sunforged_mace", "epic", 12345, "wares")
	var g_uniq := ItemGen.generate("itm_u", "sunforged_mace", "unique", 777, "wares")
	var g_starter := ItemGen.generate("itm_s", "starter_iron_hauberk", "rare", 777, "wares")
	check("M3-F F3 ItemGenerator is strictly deterministic, diverges on distinct seeds, and refuses Unique & starter templates",
		not ig_a.is_empty() and JSON.stringify(ig_a) == JSON.stringify(ig_b)
		and JSON.stringify(ig_a.gen) != JSON.stringify(ig_c.gen)
		and g_uniq.is_empty() and g_starter.is_empty()
		and Equip.valid_instance(ig_a))

	# 2. 10,000-roll distribution across rarities x templates: 0 illegal affixes, 0 dead class rolls, 0 dupes, 0 Unique, all in bounds
	var illegal_count := 0
	var dupe_stat_count := 0
	var out_of_band_count := 0
	var bad_valid_count := 0
	var rate_scaled_count := 0
	var sig_mismatch_count := 0
	var rar_list := ["normal", "rare", "epic", "legendary"]
	var tpl_list: Array = Equip.SHOP_ORDER
	for roll_i: int in 10000:
		var rar: String = rar_list[roll_i % rar_list.size()]
		var tid: String = str(tpl_list[(roll_i * 7) % tpl_list.size()])
		var item_r := ItemGen.generate("itm_r_%d" % roll_i, tid, rar, roll_i * 31 + 17, "test")
		if item_r.is_empty() or not Equip.valid_instance(item_r):
			bad_valid_count += 1
			continue
		var rule: Dictionary = Equip.RARITY_RULES[rar]
		var band: Array = rule.band
		var rm := float(item_r.roll_mult)
		if rm < float(band[0]) - 0.0001 or rm > float(band[1]) + 0.0001:
			out_of_band_count += 1
		var affs: Array = item_r.affixes
		if affs.size() != int(rule.affixes):
			out_of_band_count += 1
		var seen_stats: Dictionary = {}
		for af: Dictionary in affs:
			var aid := str(af.id)
			if not Equip.affix_legal_for_template(aid, tid):
				illegal_count += 1
			var st_k := str(Equip.AFFIXES[aid].stat)
			if seen_stats.has(st_k):
				dupe_stat_count += 1
			seen_stats[st_k] = true
			var rng_bounds: Array = Equip.affix_roll_range(aid, tid)
			var is_pct := bool(Equip.AFFIXES[aid].pct)
			var lo := float(rng_bounds[0]) / 100.0 if is_pct else float(rng_bounds[0])
			var hi := float(rng_bounds[1]) / 100.0 if is_pct else float(rng_bounds[1])
			var v := float(af.value)
			if rng_bounds.size() < 2 or v < lo - 0.0001 or v > hi + 0.0001:
				out_of_band_count += 1
		# Verify rate stats on template are NEVER scaled by roll_mult
		if rar == "normal" and affs.is_empty():
			var base_st: Dictionary = Equip.template(tid).stats
			var inst_st: Dictionary = Equip.instance_stats(item_r)
			for rk: String in ["crit_add", "crit_dmg_add", "attack_speed_pct", "armor_pen_pct", "magic_pen_pct"]:
				if not is_equal_approx(float(base_st.get(rk, 0.0)), float(inst_st.get(rk, 0.0))):
					rate_scaled_count += 1
		var sig_id := str(item_r.get("signature_effect", ""))
		if bool(rule.signature):
			if sig_id.is_empty() or not (sig_id in Equip.legal_signatures(tid)):
				sig_mismatch_count += 1
		elif not sig_id.is_empty():
			sig_mismatch_count += 1
	check("M3-F F3 10,000-roll audit: 0 illegal/dead affixes, 0 dup stats, 0 out-of-band rolls, 0 rate-stat scaling, 100% valid",
		illegal_count == 0 and dupe_stat_count == 0 and out_of_band_count == 0
		and bad_valid_count == 0 and rate_scaled_count == 0 and sig_mismatch_count == 0)

	# 3. Worst-case stat cap proofs (max Legendary affixes stay safely below F1 hard ceilings)
	var cap_rpg := RpgState.new()
	var leg_bow := {
		"uid": "itm_cap_bow", "template_id": "gale_longbow", "rarity": "legendary",
		"origin": "generated", "item_level": 2, "enhance_level": 0, "roll_mult": 1.24,
		"affixes": [{"id": "of_haste", "value": 0.08}, {"id": "of_precision", "value": 0.05}],
		"signature_effect": "sunder_edge",
		"gen": {"seed": 1, "v": Equip.GEN_VERSION},
		"equipped_by": "founder_ranger", "source": "test", "starter_owner": "", "locked": false
	}
	var leg_acc := {
		"uid": "itm_cap_acc", "template_id": "hunters_charm", "rarity": "legendary",
		"origin": "generated", "item_level": 2, "enhance_level": 0, "roll_mult": 1.24,
		"affixes": [{"id": "of_haste", "value": 0.08}, {"id": "of_precision", "value": 0.05}],
		"signature_effect": "executioner",
		"gen": {"seed": 2, "v": Equip.GEN_VERSION},
		"equipped_by": "founder_ranger", "source": "test", "starter_owner": "", "locked": false
	}
	cap_rpg.data.inventory.items["itm_cap_bow"] = leg_bow
	cap_rpg.data.inventory.items["itm_cap_acc"] = leg_acc
	cap_rpg.data.characters.founder_ranger.equipment.weapon = "itm_cap_bow"
	cap_rpg.data.characters.founder_ranger.equipment.accessory = "itm_cap_acc"
	cap_rpg.data.characters.founder_ranger.traits = ["agile", "precise"]
	var cap_st := Stats.compute(cap_rpg.data.characters.founder_ranger, cap_rpg.data)
	check("M3-F F3 worst-case Legendary Ranger stays safely below F1 ceilings (ASPD < 2.50x, Crit < 65%, Pen <= 50%) & collects signatures",
		float(cap_st.attack_speed) <= 1.65 and float(cap_st.attack_speed) < Combat.ATTACK_SPEED_MAX
		and float(cap_st.crit_chance) <= 0.45 and float(cap_st.crit_chance) < Combat.CRIT_CHANCE_CAP
		and float(cap_st.armor_pen) <= Combat.PENETRATION_CAP
		and "sunder_edge" in cap_st.signatures and "executioner" in cap_st.signatures)

	# 4. Legendary Signatures in CombatResolver (sunder_edge, executioner, bulwark_resolve)
	var sig_sun_hi := Combat.resolve_hit({
		"attacker_stats": {"patk": 100, "armor_pen": 0.12, "signatures": ["sunder_edge"]},
		"defender_stats": {"armor": 80}, "damage_type": "physical", "can_crit": false
	})
	var sig_sun_lo := Combat.resolve_hit({
		"attacker_stats": {"patk": 100, "armor_pen": 0.12, "signatures": ["sunder_edge"]},
		"defender_stats": {"armor": 30}, "damage_type": "physical", "can_crit": false
	})
	var sig_sun_cap := Combat.resolve_hit({
		"attacker_stats": {"patk": 100, "armor_pen": 0.48, "signatures": ["sunder_edge"]},
		"defender_stats": {"armor": 100}, "damage_type": "physical", "can_crit": false
	})
	var sig_exec_lo := Combat.resolve_hit({
		"attacker_stats": {"patk": 100, "signatures": ["executioner"]},
		"defender_stats": {"armor": 0}, "damage_type": "physical", "can_crit": false, "defender_hp_ratio": 0.30
	})
	var sig_exec_hi := Combat.resolve_hit({
		"attacker_stats": {"patk": 100, "signatures": ["executioner"]},
		"defender_stats": {"armor": 0}, "damage_type": "physical", "can_crit": false, "defender_hp_ratio": 0.40
	})
	var sig_bulw_wave := Combat.resolve_hit({
		"raw_override": 100.0,
		"defender_stats": {"mres": 0, "signatures": ["bulwark_resolve"]},
		"damage_type": "magic", "can_crit": false, "attack_tag": "hellfire_wave"
	})
	var sig_bulw_melee := Combat.resolve_hit({
		"raw_override": 100.0,
		"defender_stats": {"armor": 0, "signatures": ["bulwark_resolve"]},
		"damage_type": "physical", "can_crit": false, "attack_tag": ""
	})
	check("M3-F F3 Legendary signatures resolve accurately (sunder_edge >40 def & 50% cap; executioner <35% HP; bulwark_resolve hellfire_wave only)",
		is_equal_approx(float(sig_sun_hi.penetration_used), 0.20) and "sunder_edge" in sig_sun_hi.signatures_triggered
		and is_equal_approx(float(sig_sun_lo.penetration_used), 0.12) and not ("sunder_edge" in sig_sun_lo.signatures_triggered)
		and is_equal_approx(float(sig_sun_cap.penetration_used), 0.50)
		and int(sig_exec_lo.final_damage) == 110 and "executioner" in sig_exec_lo.signatures_triggered
		and int(sig_exec_hi.final_damage) == 100 and not ("executioner" in sig_exec_hi.signatures_triggered)
		and int(sig_bulw_wave.final_damage) == 85 and "bulwark_resolve" in sig_bulw_wave.signatures_triggered
		and int(sig_bulw_melee.final_damage) == 100 and not ("bulwark_resolve" in sig_bulw_melee.signatures_triggered))

	# 5. F2 save backward compatibility + Validator rejections (Unique, illegal affix, dup stat, out-of-band roll_mult)
	var f2_compat := Format.fresh(7200)
	f2_compat.rpg.erase("wares")
	for uid_k: Variant in f2_compat.rpg.inventory.items:
		f2_compat.rpg.inventory.items[uid_k].erase("origin")
	var bad_uniq := Format.fresh(7200)
	bad_uniq.rpg.inventory.items["itm_bad_u"] = {
		"uid": "itm_bad_u", "template_id": "sunforged_mace", "rarity": "unique", "origin": "generated",
		"item_level": 2, "enhance_level": 0, "roll_mult": 1.0, "affixes": [],
		"gen": {"version": 1, "seed": 1, "roll_mult": 1.0, "affixes": [], "signature": ""},
		"equipped_by": "", "source": "test", "starter_owner": "", "locked": false
	}
	var bad_affix := Format.fresh(7200)
	bad_affix.rpg.inventory.items["itm_bad_a"] = {
		"uid": "itm_bad_a", "template_id": "oak_longbow", "rarity": "rare", "origin": "generated",
		"item_level": 1, "enhance_level": 0, "roll_mult": 1.05,
		"affixes": [{"id": "of_arcana", "value": 3}],
		"gen": {"version": 1, "seed": 1, "roll_mult": 1.05, "affixes": [{"id": "of_arcana", "value": 3}], "signature": ""},
		"equipped_by": "", "source": "test", "starter_owner": "", "locked": false
	}
	var bad_band := Format.fresh(7200)
	bad_band.rpg.inventory.items["itm_bad_b"] = {
		"uid": "itm_bad_b", "template_id": "oak_longbow", "rarity": "normal", "origin": "generated",
		"item_level": 1, "enhance_level": 0, "roll_mult": 1.50, "affixes": [],
		"gen": {"version": 1, "seed": 1, "roll_mult": 1.50, "affixes": [], "signature": ""},
		"equipped_by": "", "source": "test", "starter_owner": "", "locked": false
	}
	check("M3-F F3 F2 saves remain valid without wares/origin; validator rejects Unique, illegal class affix & out-of-band roll_mult",
		Format.valid(f2_compat) and not Format.valid(bad_uniq) and not Format.valid(bad_affix) and not Format.valid(bad_band))

	# 6. Smithy WARES: deterministic, no reroll on reload/abort, refreshes every 2 clears, 0 Gold lost on failed buy/sold/full stash
	var wr := RpgState.new()
	wr.add_resource("wood", 40)
	wr.add_resource("stone", 40)
	wr.add_resource("gold", 500)
	wr.advance_cottage()
	wr.advance_smithy()
	wr.data.wares = {"seed": 54321, "refresh_index": 0, "clears_since_refresh": 0, "stock": []}
	var w_info1 := wr.wares_info()
	var w_info2 := wr.wares_info()
	var no_leg_in_wares := true
	for s_e: Dictionary in w_info1.stock:
		if str(s_e.rarity) == "legendary" or str(s_e.rarity) == "unique":
			no_leg_in_wares = false
	# Aborted dungeon must NOT advance or reroll WARES
	wr.start_dungeon()
	wr.abort_dungeon()
	var w_after_abort := wr.wares_info()
	# Buy slot 0 with insufficient gold -> 0 Gold lost, slot stays unsold
	var slot0_price := int(w_info1.stock[0].price) if w_info1.stock.size() > 0 else 100
	wr.data.resources.gold = maxi(0, slot0_price - 1)
	var fail_buy_w := wr.buy_wares(0, "")
	var gold_after_fail := int(wr.data.resources.gold)
	# Give enough gold -> buy slot 0 succeeds, second buy on same slot fails with "sold" & 0 Gold lost
	wr.data.resources.gold = slot0_price + 200
	var ok_buy_w := wr.buy_wares(0, "")
	var gold_after_ok := int(wr.data.resources.gold)
	var dup_buy_w := wr.buy_wares(0, "")
	var gold_after_dup := int(wr.data.resources.gold)
	# 1 clear does NOT refresh; 2nd clear refreshes stock deterministically & resets sold=false
	var wr_r1 := wr.start_dungeon()
	var wr_c1 := wr.complete_dungeon(int(wr_r1.clear_id))
	var idx_after_1 := int(wr.wares_info().refresh_index)
	var wr_r2 := wr.start_dungeon()
	var wr_c2 := wr.complete_dungeon(int(wr_r2.clear_id))
	var idx_after_2 := int(wr.wares_info().refresh_index)
	var w_info_new := wr.wares_info()
	check("M3-F F3 Smithy WARES is deterministic, excludes Legendary/Unique, resists abort reroll, guards Gold & refreshes every 2 clears",
		w_info1.stock.size() == 3 and JSON.stringify(w_info1.stock) == JSON.stringify(w_info2.stock)
		and no_leg_in_wares
		and JSON.stringify(w_info1.stock) == JSON.stringify(w_after_abort.stock)
		and not fail_buy_w.get("ok", false) and gold_after_fail == maxi(0, slot0_price - 1)
		and ok_buy_w.get("ok", false) and gold_after_ok == 200
		and not dup_buy_w.get("ok", false) and str(dup_buy_w.get("reason", "")) == "sold" and gold_after_dup == 200
		and not bool(wr_c1.get("wares_refreshed", false)) and idx_after_1 == 0
		and bool(wr_c2.get("wares_refreshed", false)) and idx_after_2 == 1
		and not bool(w_info_new.stock[0].sold))

	_test_workshop()
	_test_assassin()
	_test_pack_3_1a()
	_test_phase_g1_g2()
	_test_phase_g3_g4()
	_test_phase_h()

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
	check("external menu chooses DROPUP near taskbar & DROPDOWN near top of screen",
		Shell.choose_dropup(880, 144, 96, Rect2i(0, 0, 1920, 1040))
		and Shell.choose_dropup(880, 144, 144, Rect2i(0, 0, 1920, 1040))
		and not Shell.choose_dropup(60, 144, 96, Rect2i(0, 0, 1920, 1040))
		and not Shell.choose_dropup(60, 144, 144, Rect2i(0, 0, 1920, 1040)))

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

func _test_workshop() -> void:
	var old := Format.fresh(10000)
	old.rpg.version = 9
	old.rpg.erase("workshop")
	for rank in [0, 5, 10, 20]:
		for c: Dictionary in old.rpg.characters.values():
			c.forge_tier = rank
		var migrated := Format.migrate_v9(old)
		var parity := not migrated.is_empty()
		if parity:
			for cid in old.rpg.characters:
				parity = parity and Stats.compute(old.rpg.characters[cid], old.rpg) == Stats.compute(migrated.rpg.characters[cid], migrated.rpg)
		check("F4 full-roster parity and idempotency at +%d" % rank, parity and Format.migrate_v9(migrated) == migrated)
	var repo := Repo.new(test_root.path_join("v9rollback"))
	DirAccess.make_dir_recursive_absolute(repo.directory)
	var original := JSON.stringify({"schema_version": 9, "state": old})
	write(repo.directory.path_join("state.json"), original)
	var loaded := repo.load_state(10000)
	check("F4 first save retains byte-exact v9 rollback", loaded.ok and repo.save_state(loaded.state) == OK and FileAccess.get_file_as_string(repo.directory.path_join("state.v9.rollback.json")) == original)
	var smith := RpgState.new(loaded.state.rpg)
	smith.add_resource("wood", 200)
	smith.add_resource("stone", 200)
	smith.add_resource("gold", 10000)
	check("F4 fixture builds Cottage then Smithy", smith.advance_cottage() and smith.advance_smithy())
	var craft := smith.workshop_quote("craft", "vanguard_warblade")
	var made := smith.workshop_confirm(craft)
	check("F4 craft retry returns same UID and one spend", made.ok and smith.workshop_confirm(craft) == made and int(smith.data.workshop.crafts) == 1)
	if not made.ok:
		return
	var uid := str(made.uid)
	var item := smith.item_instance(uid)
	check("F4 T1 selected template, legal F3 roll", item.template_id == "vanguard_warblade" and item.rarity in ["normal","rare"] and Equip.valid_instance(item))
	check("F4 T2 gated before Hall and clear", not smith.workshop_quote("craft", "azure_focus_staff").ok)
	smith.equip_item("founder_paladin", uid)
	var prev := int(smith.character_stats("founder_paladin").patk)
	for level in [1, 2, 3]:
		var q := smith.workshop_quote("enhance", uid)
		var result := smith.workshop_confirm(q)
		var patk := int(smith.character_stats("founder_paladin").patk)
		check("F4 veteran benefits from paid step %d exactly once" % level, result.ok and patk == prev + 1 and smith.workshop_confirm(q) == result and int(smith.item_instance(uid).enhance_level) == level)
		prev = patk
	check("F4 protects equipped salvage and blocks early graduation", not smith.workshop_quote("dismantle", uid).ok and not smith.workshop_quote("graduate", "founder_paladin").ok)
	smith.unequip_slot("founder_paladin", "weapon")
	var salvage := smith.workshop_quote("dismantle", uid)
	var wallet: Dictionary = smith.data.resources.duplicate()
	check("F4 actual-paid salvage 40G/2W/1S", salvage.salvage == {"gold": 40, "wood": 2, "stone": 1})
	var sold := smith.workshop_confirm(salvage, true)
	check("F4 salvage replay preserves currency and deletes UID once", sold.ok and smith.workshop_confirm(salvage, true) == sold and smith.item_instance(uid).is_empty() and int(smith.data.resources.gold) == int(wallet.gold) + 40)
	smith.advance_town_hall()
	smith.region_data("orc_highlands").unlocked = true
	var rare_buy := smith.buy_equipment("sunforged_mace")
	var rare_uid := str(rare_buy.uid)
	var rare_salvage := smith.workshop_quote("dismantle", rare_uid)
	check("F4 rare SHOP salvage requires explicit confirmation and returns 157G only", rare_salvage.salvage == {"gold": 157, "wood": 0, "stone": 0} and not smith.workshop_confirm(rare_salvage).ok)
	smith.data.inventory.items[rare_uid].locked = true
	check("F4 locked item must be unlocked separately", not smith.workshop_confirm(rare_salvage, true).ok and smith.workshop_confirm(smith.workshop_quote("unlock", rare_uid)).ok)
	var failed := RpgState.new(smith.data, func(_candidate: Dictionary): return false)
	var previous_state := failed.data.duplicate(true)
	check("F4 failed persist keeps UID, wallet and sequence", not failed.workshop_confirm(failed.workshop_quote("dismantle", rare_uid), true).ok and failed.data == previous_state)
	var sale := smith.workshop_quote("dismantle", rare_uid)
	var sale_result := smith.workshop_confirm(sale, true)
	loaded.state.rpg = smith.data
	check("F4 sale receipt survives disk reload", repo.save_state(loaded.state) == OK and RpgState.new(repo.load_state(10000).state.rpg).workshop_confirm(sale, true).ok and sale_result.ok)
	var starter := smith.equipped_item_uid("founder_paladin", "armor")
	check("F4 starter protected from enhancement and salvage", not smith.workshop_quote("enhance", starter).ok and not smith.workshop_quote("dismantle", starter).ok)
	var normal_uid := str(smith.buy_equipment("vanguard_warblade").uid)
	for n in 3:
		smith.workshop_confirm(smith.workshop_quote("enhance", normal_uid))
	check("F4 blocks Normal +4", not smith.workshop_quote("enhance", normal_uid).ok)
	# Rank 1 with empty weapon and starter armor. Both replacement tracks exceed twice its earned power.
	var cadet_save := old.duplicate(true)
	cadet_save.rpg.characters.founder_paladin.forge_tier = 1
	var cadet := RpgState.new(Format.migrate_v9(cadet_save).rpg)
	cadet.add_resource("wood", 30)
	cadet.add_resource("stone", 20)
	cadet.add_resource("gold", 500)
	cadet.advance_cottage()
	cadet.advance_smithy()
	cadet.buy_equipment("vanguard_warblade", "founder_paladin")
	var graduation := cadet.workshop_quote("graduate", "founder_paladin")
	var armed := cadet.character_stats("founder_paladin").duplicate()
	check("F4 displaced legacy can graduate with exact current combat parity", graduation.ok and cadet.workshop_confirm(graduation).ok and cadet.character_stats("founder_paladin") == armed and not cadet.character("founder_paladin").has("veteran"))
	check("F4 graduated benefit stays retired after replacement", cadet.unequip_slot("founder_paladin", "weapon").ok and int(cadet.character_stats("founder_paladin").legacy_off) == 0)
	var corrupt := old.duplicate(true)
	corrupt.rpg.characters.founder_paladin.equipment.weapon = "missing_uid"
	check("F4 unresolved v9 ownership rejected", Format.migrate_v9(corrupt).is_empty())
	smith.data.campaign.regions.goblin_forest.highest_stage_cleared = 5
	var catalog_ok := true
	for tid: String in Equip.SHOP_ORDER:
		var craft_result := smith.workshop_confirm(smith.workshop_quote("craft", tid))
		catalog_ok = catalog_ok and craft_result.ok
		if craft_result.ok:
			var produced := smith.item_instance(str(craft_result.uid))
			var floor_idx := Equip.GENERATABLE_RARITIES.find(Equip.template(tid).rarity)
			catalog_ok = catalog_ok and produced.template_id == tid and Equip.GENERATABLE_RARITIES.find(produced.rarity) == floor_idx + int(craft_result.masterwork)
	check("F4 all 18 exact recipes, rarity floors and one-step promotion", catalog_ok)
	for tier in range(1,5):
		var totals := Vector3i.ZERO
		for n in range(1, 2 * tier + 2):
			var cost := Equip.enhance_cost(tier, n)
			totals += Vector3i(cost.gold, cost.wood, cost.stone)
		check("F4 tier %d enhancement budget" % tier, totals == [Vector3i(72,1,0), Vector3i(1200,10,17), Vector3i(2436,21,34), Vector3i(4212,36,57)][tier - 1])

func _test_assassin() -> void:
	var asn_spec: Dictionary = Balance.CLASS_SPECS.get("assassin", {})
	check("Assassin CLASS_SPECS defined with melee_assassin & high crit/speed",
		str(asn_spec.get("combat_role", "")) == "melee_assassin"
		and is_equal_approx(float(asn_spec.get("base_crit", 0.0)), 0.22)
		and is_equal_approx(float(asn_spec.get("walk_speed", 0.0)), 66.0)
		and asn_spec.get("sig_stats", []) == ["patk"])
	check("CombatResolver assassin_melee_coeff supports 3-hit combo",
		is_equal_approx(Combat.assassin_melee_coeff("attack01"), 1.00)
		and is_equal_approx(Combat.assassin_melee_coeff("attack02"), 1.18)
		and is_equal_approx(Combat.assassin_melee_coeff("attack03"), 1.10))

	# Train a civilian to Assassin in Barracks & verify starter gear + T1/T2 paper-doll layers
	var st := RpgState.new(Format.fresh(2000).rpg)
	st.add_resource("wood", 100)
	st.add_resource("stone", 100)
	st.add_resource("gold", 2000)
	st.advance_cottage()
	st.advance_smithy()
	st.advance_town_hall()
	st.advance_barracks()
	var civ := Gen.generate_civilian("civ_asn_1", 901, [], st.data)
	civ.assignment = "reserve"
	st.data.characters["civ_asn_1"] = civ
	var bid := st.first_free_barracks_id()
	check("Barracks accepts civilian training for Assassin",
		not bid.is_empty() and st.can_start_training("civ_asn_1", "assassin", bid)
		and st.start_training("civ_asn_1", "assassin", bid))
	var r1 := st.start_dungeon()
	st.complete_dungeon(int(r1.clear_id))
	var grad := st.character("civ_asn_1")
	var pd_t0 := Equip.paperdoll_layers(grad, st.data)
	check("Assassin graduation grants starter_nightweave_tunic & T0 dual-wield paper-doll",
		str(grad.get("class_id", "")) == "assassin"
		and st.equipped_item_template_id("civ_asn_1", "armor") == "starter_nightweave_tunic"
		and pd_t0.armor == "assassin_t1" and pd_t0.head == "assassin_t1" and pd_t0.back == "assassin_scarf"
		and pd_t0.weapon == "iron_dirk" and pd_t0.offhand == "parry_dirk")

	var buy_w := st.buy_equipment("crimson_kris", "civ_asn_1")
	var buy_a := st.buy_equipment("duskstalker_vest", "civ_asn_1")
	var pd_t1 := Equip.paperdoll_layers(st.character("civ_asn_1"), st.data)
	check("Assassin T1 gear updates dual-wield & dusk shroud layers",
		buy_w.ok and buy_a.ok
		and pd_t1.armor == "assassin_t2" and pd_t1.head == "assassin_t2" and pd_t1.back == "dusk_shroud"
		and pd_t1.weapon == "crimson_kris" and pd_t1.offhand == "crimson_offhand")

	st.region_data("orc_highlands").unlocked = true
	var buy_w2 := st.buy_equipment("eclipse_fang", "civ_asn_1")
	var buy_a2 := st.buy_equipment("eclipse_phantom_shroud", "civ_asn_1")
	var pd_t2 := Equip.paperdoll_layers(st.character("civ_asn_1"), st.data)
	check("Assassin T2 gear updates eclipse veil & phantom fang layers",
		buy_w2.ok and buy_a2.ok
		and pd_t2.armor == "assassin_t3" and pd_t2.head == "assassin_t3" and pd_t2.back == "eclipse_veil"
		and pd_t2.weapon == "eclipse_fang" and pd_t2.offhand == "eclipse_offhand")
	var legal_w := Equip.legal_affixes("crimson_kris")
	check("Assassin weapon affixes exclude magic affixes (zero dead rolls)",
		("keen" in legal_w) and ("piercing" in legal_w) and not ("arcane" in legal_w) and not ("runebreaker" in legal_w))

func _test_pack_3_1a() -> void:
	check("CombatResolver hero & mob 4-hit combo coeffs scale highest on attack04 Finisher",
		Combat.hero_combo_coeff("paladin", "attack04") > Combat.hero_combo_coeff("paladin", "attack03")
		and Combat.hero_combo_coeff("ranger", "attack04") > Combat.hero_combo_coeff("ranger", "attack03")
		and Combat.hero_combo_coeff("mage", "attack04") > Combat.hero_combo_coeff("mage", "attack03")
		and Combat.hero_combo_coeff("assassin", "attack04") > Combat.hero_combo_coeff("assassin", "attack03")
		and Combat.mob_combo_coeff("attack04") > Combat.mob_combo_coeff("attack03"))

	var st := RpgState.new(Format.fresh(3000).rpg)
	st.add_resource("gold", 5000)
	st.add_resource("wood", 100)
	st.add_resource("stone", 100)
	st.advance_cottage()
	st.advance_smithy()
	st.advance_town_hall()
	var arm_before := int(st.character_stats("founder_paladin").armor)
	var b1 := st.buy_equipment("knights_plate_mail", "founder_paladin")
	var b2 := st.buy_equipment("knights_helm", "founder_paladin")
	var b3 := st.buy_equipment("knights_gauntlets", "founder_paladin")
	var b4 := st.buy_equipment("knights_greaves", "founder_paladin")
	var sb_4 := Equip.active_set_bonus(st.character("founder_paladin"), st.data)
	var b5 := st.buy_equipment("knights_banner_cape", "founder_paladin")
	var stats_5 := st.character_stats("founder_paladin")
	var sb_5: Dictionary = stats_5.get("set_bonus", {})
	var pd_5 := Equip.paperdoll_layers(st.character("founder_paladin"), st.data)
	check("Pack 3.1a supports 5 independent armor slots & triggers 5/5 Set Bonus stats + set_fx layer",
		b1.ok and b2.ok and b3.ok and b4.ok and b5.ok
		and int(sb_4.count) == 4 and not bool(sb_4.active)
		and int(sb_5.count) == 5 and bool(sb_5.active)
		and str(pd_5.head) == "paladin_t2" and str(pd_5.gloves) == "paladin_t2"
		and str(pd_5.boots) == "paladin_t2" and str(pd_5.back) == "knights_banner"
		and str(pd_5.set_fx) == "paladin"
		and int(stats_5.armor) == arm_before + (52 - 28) + 16 + 12 + 14 + 10 + 6)

func _test_phase_g1_g2() -> void:
	# 1. PRD Bad-Luck Protection, Finisher Bonus Crit & Crit Resist
	var c0 := Combat.effective_crit_chance(0.20, 0, 0.0, 0.0)
	var c4 := Combat.effective_crit_chance(0.20, 4, 0.0, 0.0)
	var cfin := Combat.effective_crit_chance(0.20, 0, Combat.FINISHER_CRIT_BONUS, 0.0)
	var ccap := Combat.effective_crit_chance(0.60, 5, 0.20, 0.0)
	check("G1 PRD crit scales with miss streak, honors finisher bonus & clamps at 65%",
		c0 > 0.0 and c0 < 0.20 and is_equal_approx(c4, 2.0 * c0) and c4 > 0.20
		and cfin > c0 and is_equal_approx(cfin, Combat.effective_crit_chance(0.30)) and is_equal_approx(ccap, Combat.CRIT_CHANCE_CAP))

	# 2. Flat Shred applies BEFORE % Penetration + Crit +10% Piercing + Enemy Crit Cap 1.35x
	var sh_def := Combat.effective_defense_with_shred(100.0, 20.0, 0.25) # (100-20)*0.75 = 60.0
	var crit_pen_hit := Combat.resolve_hit({
		"attacker_stats": {"patk": 100, "crit_dmg": 1.50, "armor_pen": 0.45},
		"defender_stats": {"armor": 100}, "damage_type": "physical", "flat_shred": 20.0, "force_crit": 1
	})
	var enemy_crit := Combat.resolve_hit({
		"attacker_stats": {"patk": 100, "crit_chance": 1.0, "crit_dmg": 2.20},
		"defender_stats": {"armor": 0}, "damage_type": "physical", "is_enemy_attack": true, "force_crit": 1
	})
	check("G1 Flat Shred applies pre-%Pen, Crit adds +10% Pen (capped at 50%) & Enemy Crit capped at 1.35x",
		is_equal_approx(sh_def, 60.0)
		and is_equal_approx(float(crit_pen_hit.flat_shred_used), 20.0)
		and is_equal_approx(float(crit_pen_hit.penetration_used), 0.50)
		and is_equal_approx(float(crit_pen_hit.effective_defense), 40.0)
		and int(enemy_crit.final_damage) == 135)

	# 3. Level-scaling Mana Pools, Level-up MP Burst, Paladin +10 MP on Hit & Skill Consumption
	var g2 := RpgState.new(Format.fresh(3100).rpg)
	var pal_lv1_mp := int(g2.character("founder_paladin").max_mp)
	var mag_lv1_mp := int(g2.character("founder_mage").max_mp)
	check("G2 all heroes initialize full max_mp with Mage higher pool than Paladin",
		pal_lv1_mp == 80 and int(g2.character("founder_paladin").mp) == 80 and mag_lv1_mp == 120)

	g2.consume_mana("founder_paladin", 80)
	var atk_res := g2.damage_character_detailed("founder_paladin", 15, "physical", {"attacker_stats": Balance.ENEMY_TABLE["goblin"], "can_crit": true, "is_enemy_attack": true})
	var mp_after_hit := int(g2.character("founder_paladin").mp)
	g2.grant_combat_hit_mana("founder_paladin", false, true) # +8 hit + 6 finisher = +14 MP
	var mp_after_fin := int(g2.character("founder_paladin").mp)
	g2.award_kill("orc")
	g2.award_kill("orc")
	g2.award_kill("orc") # enough XP to push founders past Lv1 -> Lv2+
	var pal_lv_now := int(g2.character("founder_paladin").level)
	var pal_lv_mp_now := int(g2.character("founder_paladin").max_mp)
	check("G2 Paladin gains +10 MP on hit, +14 MP on finisher & max_mp scales up with level",
		atk_res.has("reduced") and mp_after_hit == 10 and mp_after_fin == 24
		and pal_lv_now >= 2 and pal_lv_mp_now > pal_lv1_mp)

func _test_phase_g3_g4() -> void:
	# 1. StatusSystem bleed stacking cap (2), 1.0s DoT ticks, shred/slow/weaken multipliers & expiry
	var ss := Statuses.new()
	ss.apply("bleed", 2.5, 5.0, "asn_a")
	ss.apply("bleed", 2.5, 5.0, "asn_a")
	ss.apply("bleed", 2.5, 5.0, "asn_a")
	var stacks_ok := ss.has("bleed") and int(ss.effects["bleed"].stacks) == 2
	var ticks1: Array[Dictionary] = ss.step(1.0)
	var tick_ok := ticks1.size() == 1 and int(ticks1[0].damage) == 10 and str(ticks1[0].damage_type) == "true"
	ss.apply("armor_shred", 2.5, 15.0, "pal")
	ss.apply("mres_shred", 2.5, 10.0, "mag")
	ss.apply("marked", 2.5, 0.15, "rng")
	ss.apply("slow", 2.5, 0.25, "mag")
	ss.apply("weaken", 2.5, 0.15, "orc")
	var mult_ok := (
		is_equal_approx(ss.armor_shred(), 15.0)
		and is_equal_approx(ss.mres_shred(), 10.0)
		and is_equal_approx(ss.dmg_taken_mult(), 1.15)
		and is_equal_approx(ss.attack_speed_mult(), 0.75)
		and is_equal_approx(ss.damage_dealt_mult(), 0.85)
		and ss.badge_colors().size() == 6
	)
	ss.step(3.0)
	check("G3 StatusSystem enforces 2-stack bleed, 1.0s DoT ticks, shred/slow/weaken modifiers & expiry",
		stacks_ok and tick_ok and mult_ok and ss.count() == 0)

	# 2. Potion belt initialization, buy_potion gold/stack cap guards & consume_potion
	var g3 := RpgState.new(Format.fresh(3200).rpg)
	var hp_init: int = g3.potion_count("hp_potion")
	var mp_init: int = g3.potion_count("mp_potion")
	var cons_ok: bool = g3.consume_potion("hp_potion")
	var hp_after_cons: int = g3.potion_count("hp_potion")
	var fail_gold: Dictionary = g3.buy_potion("hp_potion")
	g3.add_resource("gold", 300)
	var bought_all := true
	for _i: int in 7:
		var r: Dictionary = g3.buy_potion("hp_potion")
		if not bool(r.get("ok", false)):
			bought_all = false
	var gold_before_cap := int(g3.data.resources.gold)
	var fail_cap: Dictionary = g3.buy_potion("hp_potion")
	check("G3 Potion Belt initializes (3/3), consumes cleanly & enforces gold + max stack cap (9)",
		hp_init == 3 and mp_init == 3 and cons_ok and hp_after_cons == 2
		and not bool(fail_gold.get("ok", false))
		and bought_all and g3.potion_count("hp_potion") == Balance.POTION_MAX_STACK
		and not bool(fail_cap.get("ok", false)) and int(g3.data.resources.gold) == gold_before_cap)

	# 3. Party-of-4 deployment capacity & schema validation
	var p4_civ := Format.make_character("p4_asn", "SABLE", "assassin", "normal", ["agile"], "recruit", "reserve", -1, 1, 0, 0)
	g3.data.characters["p4_asn"] = p4_civ
	var deploy_4: bool = g3.swap_party_member("p4_asn", 3)
	var reject_5: bool = not g3.can_swap_into_party("p4_asn", 4)
	var p4_save := Format.fresh(3300)
	p4_save.rpg = g3.data.duplicate(true)
	check("Party-of-4 supports deploying a 4th trained hero into slot 3 and validates cleanly",
		deploy_4 and g3.active_party_ids().size() == 4
		and g3.active_party_ids()[3] == "p4_asn"
		and reject_5 and Format.valid(p4_save))

func _test_phase_h() -> void:
	# 1. All Monster-Hunter recipes point to real EquipmentCatalog templates & LootCatalog materials
	var all_recipes_valid := Loot.MONSTER_RECIPES.size() >= 48
	for tid_v: Variant in Loot.MONSTER_RECIPES:
		var tid := str(tid_v)
		if not Equip.has_template(tid):
			all_recipes_valid = false
		var rec: Dictionary = Loot.recipe_for(tid)
		for mid_v: Variant in rec.get("mats", {}):
			if not Loot.MATERIALS.has(str(mid_v)):
				all_recipes_valid = false
	check("Phase H LootCatalog validates all 48 monster-part & 5-piece set recipes against EquipmentCatalog", all_recipes_valid)

	# 2. 5-Stage ladder, Outbreak gauge (0->100%), satchel extraction (100% normal / 50% wipe) & Monster Crafting
	var h := RpgState.new(Format.fresh(3400).rpg)
	h.add_resource("gold", 500)
	h.add_resource("wood", 50)
	h.add_resource("stone", 50)
	h.advance_cottage()
	h.advance_smithy()
	h.enter_expedition("goblin_forest", 1)
	var cant_s2: bool = not h.select_expedition_stage(2)
	for stg: int in [1, 2, 3, 4, 5]:
		h.select_expedition_stage(stg)
		var sd := h.start_dungeon()
		h.award_kill("goblin", 1.0, stg >= 3, stg == 5)
		h.complete_dungeon(int(sd.clear_id))
	var ob_ready_ok: bool = h.is_outbreak_ready() and h.outbreak_gauge() == 100
	var r2_unlocked_ok: bool = h.is_region_unlocked("orc_highlands") and h.highest_unlocked_stage_in_region("goblin_forest") == 5
	var sat_pre_ret: int = h.satchel_total()
	var ob_sd := h.start_dungeon(true)
	var ob_started_ok: bool = bool(ob_sd.get("ok", false)) and h.is_outbreak_active() and h.outbreak_gauge() == 0
	h.complete_dungeon(int(ob_sd.clear_id))
	var ob_ret: Dictionary = h.return_to_town(false)
	var ret_mats: Dictionary = ob_ret.get("transferred_materials", {})
	var satchel_xfer_ok: bool = sat_pre_ret > 0 and h.satchel_total() == 0 and not ret_mats.is_empty()

	# Wipe retains 50% of satchel cleanly
	h.enter_expedition("goblin_forest", 1)
	h.add_material("goblin_fang", 5, true)
	h.return_to_town(true)
	var wipe_kept_ok: bool = h.material_count("goblin_fang") >= 2

	# Monster crafting deducts mats + gold and creates real item
	h.add_material("goblin_fang", 4)
	h.add_material("scrap_hide", 3)
	h.add_material("cracked_hilt", 1)
	var q_before: Dictionary = h.monster_craft_quote("vanguard_warblade", "founder_paladin")
	var crafted: Dictionary = h.monster_craft_item("vanguard_warblade", "founder_paladin")
	var craft_ok: bool = bool(q_before.get("ok", false)) and bool(crafted.get("ok", false)) and h.equipped_item_template_id("founder_paladin", "weapon") == "vanguard_warblade"
	check("Phase H 5-stage progression, Outbreak surge, satchel extraction (100%/50% wipe) & Monster Crafting work end-to-end",
		cant_s2 and ob_ready_ok and r2_unlocked_ok and ob_started_ok and satchel_xfer_ok and wipe_kept_ok and craft_ok)

	# 3. Phase I: 10 Resource Nodes (Trees + Stone + Mine Shafts), Class Gathering Perks, Cargo Scaling, Legacy 4-node Backfill & Timed Stage Specs
	var pi := RpgState.new(Format.fresh(3500).rpg)
	var cap0: int = pi.cargo_capacity()
	pi.add_resource("wood", 60); pi.add_resource("stone", 60); pi.add_resource("gold", 500)
	pi.advance_cottage(); pi.advance_smithy(); pi.advance_town_hall("plot_2")
	var cap1: int = pi.cargo_capacity()
	pi.enter_expedition("goblin_forest", 1)
	var mine_hit: Dictionary = pi.harvest_node("mine_shaft_1", "founder_paladin")
	var mine_ok: bool = bool(mine_hit.get("ok", false)) and int(mine_hit.get("bonus_gold", 0)) >= 4 and not str(mine_hit.get("bonus_mat", "")).is_empty()
	var perks_ok: bool = (
		pi.gather_hits_for("founder_paladin", "mine_shaft_1") < pi.gather_hits_for("founder_ranger", "mine_shaft_1")
		and pi.gather_hits_for("founder_ranger", "oak_1") < pi.gather_hits_for("founder_paladin", "oak_1")
		and pi.gather_hits_for("founder_mage", "stone_deposit_1") < pi.gather_hits_for("founder_ranger", "stone_deposit_1")
	)
	pi.refill_node("mine_shaft_1")
	var refill_ok: bool = int(pi.node_data("mine_shaft_1").remaining) == 4
	var exp_cat := preload("res://rpg/ExpeditionCatalog.gd")
	var s1_sp: Dictionary = exp_cat.stage_spec("goblin_forest", 1)
	var s5_sp: Dictionary = exp_cat.stage_spec("goblin_forest", 5)
	var ob_sp: Dictionary = exp_cat.stage_spec("goblin_forest", 1, 0, true)
	var timed_specs_ok: bool = (
		bool(s1_sp.get("timed_mode", false)) and is_equal_approx(float(s1_sp.get("farm_duration", 0.0)), 60.0)
		and is_equal_approx(float(s1_sp.get("combat_duration", 0.0)), 45.0) and int(s1_sp.get("max_concurrent", 0)) == 3
		and bool(s5_sp.get("spawns_boss_at_end", false)) and is_equal_approx(float(s5_sp.get("combat_duration", 0.0)), 90.0)
		and is_equal_approx(float(ob_sp.get("farm_duration", 0.0)), 30.0) and is_equal_approx(float(ob_sp.get("combat_duration", 0.0)), 120.0)
	)
	var leg_save := Format.fresh(3501)
	leg_save.rpg.nodes = {
		"oak_1": {"remaining": 2, "max_yield": 4, "clears_since_depleted": 0, "replenish_clears": 1},
		"oak_2": {"remaining": 4, "max_yield": 4, "clears_since_depleted": 0, "replenish_clears": 1},
		"stone_deposit_1": {"remaining": 3, "max_yield": 3, "clears_since_depleted": 0, "replenish_clears": 2},
		"stone_deposit_2": {"remaining": 3, "max_yield": 3, "clears_since_depleted": 0, "replenish_clears": 2}
	}
	Format.backfill_nodes_inplace(leg_save)
	var backfill_ok: bool = Format.valid(leg_save) and leg_save.rpg.nodes.size() == 10 and int(leg_save.rpg.nodes.oak_1.remaining) == 2 and leg_save.rpg.nodes.has("mine_shaft_2")
	check("Phase I 10 resource nodes, mine shafts, class gathering perks, Town Hall cargo bonus, legacy backfill & timed stage specs",
		Format.NODE_KEYS.size() == 10 and cap0 == 45 and cap1 == 55 and mine_ok and perks_ok and refill_ok and timed_specs_ok and backfill_ok)
