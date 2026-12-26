extends "res://verification/CombatBaseline.gd"
## Equal level and enhancement controls. Live wallets are tested by EconomyRoute.
# Matched control for class follow-ups. Preserve the same AI, loadout and seed.
class TrialArena extends Arena:
	var guard_ticks := 0
	func start_dungeon_raid(force_outbreak := false) -> bool:
		if "--missing" in OS.get_cmdline_user_args():
			# Inject the absence after farming so recovery cannot erase this fixture.
			var absent: Dictionary = state.character("founder_mage")
			absent.hp = 0
			absent.status.incapacitated = true
		return super.start_dungeon_raid(force_outbreak)

	func advance() -> void:
		for u in party_members():
			if u.holds_line and u.alive and not u.incapacitated:
				guard_ticks += 1
				break
		super.advance()

class ControlArena extends TrialArena:
	func _charge_followup(_unit: Hero) -> void:
		pass

func _fixture(s: Meter, lead: String, hard: bool) -> bool:
	if lead == "bows":
		var extra := Format.make_character("test_bow", "FAY", "ranger", "normal", ["agile"], "recruit", "reserve", -1, 1, 0, 0)
		extra.equipment.armor = _item(s, "starter_leather_jerkin", "test_bow")
		s.data.characters["test_bow"] = extra
		if not s.swap_party_member("test_bow", 3):
			return false
	if lead != "paladin":
		var cls := "ranger" if lead in ["ranged", "bows"] else lead
		var cid := "test_lead"
		var c := Format.make_character(cid, "REY", cls, "normal", ["agile"], "recruit", "reserve", -1, 1, 0, 0)
		c.equipment.armor = _item(s, Equipment.starter_armor_template_for(cls), cid)
		s.data.characters[cid] = c
		if not s.swap_party_member(cid, 0):
			return false
	if lead == "ranged":
		founders_only = true
	else:
		founders_only = false
	if not _prepare(s, 26, "t3", 5, false):
		return false
	for cid in s.active_party_ids():
		for slot in ["weapon", "armor", "head", "gloves", "boots", "cape"]:
			var rec := s.equipped_item_instance(cid, slot)
			rec.enhance_level = 3 if "--lower" in OS.get_cmdline_user_args() else (4 if "--middle" in OS.get_cmdline_user_args() else 5)
		s.character(cid).hp = s.character(cid).max_hp
	s.region_data(region).highest_stage_cleared = 5
	s.region_data(region).boss_defeated = true
	for key in ["wood", "stone", "gold"]:
		s.add_resource(key, 10000)
	for i in 4:
		if not s.advance_cottage():
			return false
	if not s.advance_smithy() or not s.advance_town_hall() or not s.advance_medical_camp():
		return false
	s.data.potions = {"hp_potion": 0, "mp_potion": 0}
	var preferred := ""
	if "--mage-guard" in OS.get_cmdline_user_args():
		preferred = "founder_mage"
	elif "--assassin-guard" in OS.get_cmdline_user_args():
		preferred = "temp_bal_asn"
	if not s.set_formation(preferred, "--cast-first" in OS.get_cmdline_user_args()):
		return false
	if "--builds" in OS.get_cmdline_user_args():
		for cid in s.active_party_ids():
			var path_guard := s.guard_for("") if "--lock-paths" in OS.get_cmdline_user_args() else s.substitute_guard()
			var path := "guard" if cid == path_guard else "strike"
			if "--alternate" in OS.get_cmdline_user_args():
				path = "strike" if path == "guard" else "guard"
			if not s.confirm_build(s.build_quote(cid, "path", path)):
				return false
	if not _pair_for_trial(s):
		return false
	s.apply_offline(300)
	return s.select_expedition_region(region, 5) and (not hard or s.set_hard_rematch(true))

func _run() -> void:
	var path := preload("res://verification/TestFixture.gd").isolated_root()
	if path.is_empty() or DirAccess.make_dir_recursive_absolute(path) != OK:
		quit(1)
		return
	var file := FileAccess.open(path.path_join("route.jsonl"), FileAccess.WRITE)
	var catalog := preload("res://core/ContentCatalog.gd").new()
	campaign_index = 4
	region = "demon_wastes"
	var paired := "--paired" in OS.get_cmdline_user_args()
	var control := "--control" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--seed="):
			continue
		var n := int(arg.trim_prefix("--seed="))
		var leads := ["paladin", "ranger", "assassin", "ranged", "bows"]
		if "--lancer" in OS.get_cmdline_user_args():
			leads = ["dragoon"]
		elif "--dragoon" in OS.get_cmdline_user_args():
			leads = ["dragoon", "paladin", "assassin"]
		elif "--trio" in OS.get_cmdline_user_args():
			leads = ["ranged"]
		elif paired:
			leads = ["ranger", "assassin", "bows"]
		elif "--bows" in OS.get_cmdline_user_args():
			leads = ["bows"]
		for lead in leads:
			for hard in ([true] if paired else [false, true]):
				seed(n)
				var s := Meter.new()
				s._rng.seed = n
				if not _fixture(s, lead, hard):
					push_error("frontline fixture " + lead)
					quit(1)
					return
				if "--ward" in OS.get_cmdline_user_args() and not s.set_rematch_ward(true):
					push_error("ward unavailable")
					quit(1)
					return
				var world: TrialArena = ControlArena.new() if control else TrialArena.new()
				world.state = s
				world.catalog = catalog
				world.process_mode = Node.PROCESS_MODE_DISABLED
				root.add_child(world)
				world.ambient._rng.seed = n
				var guard := s.substitute_guard()
				var result := _fight(s, world, 5, false, true)
				var guard_ticks := world.guard_ticks
				world.free()
				if result.has("error") or result.outcome == "deadline":
					push_error(str(result))
					quit(1)
					return
				file.store_line(JSON.stringify({"audit":s.audit(),"guard":guard,"cast_first":s.data.cast_first,"supports":s.supports,"pair":s.data.get("support_pair", []),"lead":lead,"hard":hard,"seed":n,"outcome":result.outcome,"heroes":s.heroes,"tactics":s.tactics,"ticks":result.ticks,"guard_ticks":guard_ticks,"burst":s.max_burst}))
				file.flush()
				await process_frame
	file.close()
	catalog.release_all()
	print("FRONTLINE_COMPLETE")
	quit(0)
