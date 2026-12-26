extends "res://verification/CombatBaseline.gd"
## One profile per seed. No granted resources, XP, gear or unlocks.
const BUILD := ["cottage", "smithy", "town_hall", "tavern", "medical_camp", "barracks"]
var basic_only := "--basic-only" in OS.get_cmdline_user_args()
var shop_only := "--shop-only" in OS.get_cmdline_user_args()
var actions := []
var varied := "--randomized" in OS.get_cmdline_user_args()
var reserve_class := "assassin" if "--double" in OS.get_cmdline_user_args() else "ranger"
var fourth := "dragoon" if "--dragoon" in OS.get_cmdline_user_args() else ("mage" if "--ranged" in OS.get_cmdline_user_args() else "assassin")
var policy := RandomNumberGenerator.new()
var invest_after := 10
var shop_chance := 0.0

# Separate policy randomness so menu decisions cannot advance combat or loot RNG.
func _order(slots: Array) -> Array:
	if varied:
		for i in range(slots.size() - 1, 0, -1):
			var j := policy.randi_range(0, i)
			var tmp: String = slots[i]
			slots[i] = slots[j]
			slots[j] = tmp
	return slots
var invest := "--invest" in OS.get_cmdline_user_args()
var rotate := "--rotate" in OS.get_cmdline_user_args()
var marathon := "--marathon" in OS.get_cmdline_user_args()
var goal := 70 if "--fifty" in OS.get_cmdline_user_args() else 60 if "--longer" in OS.get_cmdline_user_args() else (44 if marathon else (26 if "--extended" in OS.get_cmdline_user_args() else 20))

func _invest(s: Meter, step: int) -> void:
	if step < invest_after:
		return
	for key in ["tavern", "cottage"]:
		var plot := s.building_plot(key)
		if not plot.is_empty():
			if s.can_approve_build(plot, key):
				s.approve_build(plot, key)
			if s.can_break_ground(plot) and s.break_ground(plot):
				actions.append("upgrade " + key)
	if s.data.characters.size() == 4 and s.active_party_ids().size() == 4:
		for v in s.tavern_visitors():
			if s.can_recruit_visitor(v.id) and s.recruit_visitor(v.id).ok:
				actions.append("reserve " + v.class_id)
				break
	for cid in s.reserve_character_ids():
		if cid == "founder_paladin":
			continue
		if s.start_training(cid, reserve_class):
			actions.append("train " + reserve_class)
		var lesson := s.workshop_quote("mentor", cid)
		if lesson.ok and s.workshop_confirm(lesson).ok:
			actions.append("mentor %d" % lesson.target)
	for slot in _order(["cape", "armor", "weapon", "boots", "head", "gloves"]):
		for cid in s.active_party_ids():
			var uid := s.equipped_item_uid(cid, slot)
			var q := s.workshop_quote("enhance", uid)
			if q.ok and q.level < (3 if basic_only else 5) and s.workshop_confirm(q).ok:
				actions.append("enhance " + slot)

func _town(s: Meter) -> void:
	for i in BUILD.size():
		var key: String = BUILD[i]
		var plot := "plot_" + str(i)
		if s.building_stage(key) > 0:
			continue
		if s.can_approve_build(plot, key):
			s.approve_build(plot, key)
		if s.can_break_ground(plot) and s.break_ground(plot):
			actions.append("build " + key)
	if s.active_party_ids().size() == 3:
		for cid in s.data.characters:
			var c := s.character(cid)
			if c.assignment == "reserve" and c.class_id != "civilian" and s.swap_party_member(cid, 3):
				actions.append("deploy " + c.class_id)
				break
		if s.active_party_ids().size() == 3 and s.training_character_ids().is_empty() and s.data.barracks_stage > 0:
			for v in s.tavern_visitors():
				if s.can_recruit_visitor(v.id) and s.recruit_visitor(v.id).ok:
					actions.append("recruit " + v.class_id)
					break
			for cid in s.data.characters:
				if s.start_training(cid, fourth):
					actions.append("train " + fourth)
					break
	if s.data.smithy_stage < 1:
		return
	for slot in _order(["armor", "weapon", "head", "gloves", "boots", "cape"]):
		for cid in s.active_party_ids():
			var owned := Equipment.template(s.equipped_item_template_id(cid, slot))
			var tier := 0 if owned.get("starter", true) else int(owned.tier)
			for target in [2, 1]:
				if basic_only and target > 1:
					continue
				if tier >= target:
					break
				for key in Equipment.all_craft_templates():
					var tpl := Equipment.template(key)
					if tpl.slot != slot or tpl.tier != target or not Equipment.can_class_equip(key, s.character(cid).class_id):
						continue
					var q := s.workshop_quote("craft", key)
					if not shop_only and q.ok and (not varied or not s.can_buy_equipment(key).ok or policy.randf() >= shop_chance):
						var rec := s.workshop_confirm(q)
						if rec.ok and s.equip_item(cid, rec.uid).ok:
							actions.append("craft " + key)
							tier = target
					elif s.buy_equipment(key, cid).ok:
						actions.append("buy " + key)
						tier = target
					break

func _run() -> void:
	var path := preload("res://verification/TestFixture.gd").isolated_root()
	if path.is_empty() or DirAccess.make_dir_recursive_absolute(path) != OK:
		quit(1)
		return
	var file := FileAccess.open(path.path_join("route.jsonl"), FileAccess.WRITE)
	var catalog := preload("res://core/ContentCatalog.gd").new()
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--seed="):
			continue
		var n := int(arg.trim_prefix("--seed="))
		seed(n)
		if varied:
			policy.seed = n
			invest_after = policy.randi_range(9, 12)
			shop_chance = policy.randf_range(0.05, 0.45)
		var disk := "--disk" in OS.get_cmdline_user_args()
		var repo := preload("res://core/SaveRepository.gd").new(path.path_join("save_" + str(n)))
		var checkpoint := {}
		var step := 0
		var retries := 0
		for attempt in (100 if marathon else 40):
			var s := Meter.new(checkpoint)
			s._rng.seed = n * 100 + attempt
			actions = []
			var opening: Dictionary = s.data.resources.duplicate()
			var switch_now := step >= 20
			if rotate and not switch_now and "--early" in OS.get_cmdline_user_args():
				var reserves := s.reserve_character_ids()
				if reserves.size() == 1:
					var recruit := s.character(reserves[0])
					switch_now = recruit.assignment == "reserve" and recruit.class_id == reserve_class and int(recruit.level) >= int(s.character("founder_paladin").level) - 5
			if rotate and switch_now and "founder_paladin" in s.active_party_ids():
				var bench := s.reserve_character_ids()
				if bench.size() != 1 or s.character(bench[0]).class_id != reserve_class or not s.swap_party_member(bench[0], s.active_party_ids().find("founder_paladin")):
					push_error("rotation failed")
					quit(1)
					return
				actions.append("rotate " + reserve_class)
			var grant := {}
			if "--contracts" in OS.get_cmdline_user_args() and s.contract_status().available > 0:
				var claim := s.contract_quote("supplies")
				if not claim.ok:
					claim = s.contract_quote("wood" if s.contract_status().claimed % 2 else "stone")
				if not s.claim_contract(claim):
					push_error("contract claim failed")
					quit(1)
					return
				grant = claim.reward
				actions.append("claim " + claim.choice)
			if step >= 20 and "--prepare" in OS.get_cmdline_user_args():
				var supply := s.expedition_quote("pack" if "--pack" in OS.get_cmdline_user_args() else "refill")
				if supply.ok:
					if not s.buy_expedition_order(supply):
						push_error("refill failed")
						quit(1)
						return
					actions.append(supply.action)
			_town(s)
			if "--restock" in OS.get_cmdline_user_args() and step >= 20 and s.data.medical_camp_stage >= 1:
				for kind in ["hp_potion", "mp_potion"]:
					for _i in (policy.randi_range(3, 9) if varied else s.Balance.POTION_MAX_STACK):
						if not s.buy_potion(kind).ok:
							break
						actions.append(kind)
			if invest:
				_invest(s, step)
			if step >= 20 and not _pair_for_trial(s):
				push_error("invalid support pair")
				quit(1)
				return
			var save_slot := "--save-slot" in OS.get_cmdline_user_args() and int(s.data.campaign.get("trophies", 0)) >= 25
			for hero_id in s.active_party_ids():
				if s.character(hero_id).get("extra_build", false):
					save_slot = false
			if step >= 20 and "--builds" in OS.get_cmdline_user_args():
				for cid in s.active_party_ids():
					var build_path := "guard" if cid == s.substitute_guard() else "strike"
					if "--alternate" in OS.get_cmdline_user_args():
						build_path = "strike" if build_path == "guard" else "guard"
					if s.character(cid).get("specialization", "") != build_path and int(s.character(cid).level) >= 5:
						if not s.confirm_build(s.build_quote(cid, "save", "A")) or not s.confirm_build(s.build_quote(cid, "path", build_path)) or not s.confirm_build(s.build_quote(cid, "save", "B")):
							push_error("build setup failed")
							quit(1)
							return
						actions.append("build " + build_path)
					if (save_slot or "--extra-slot" in OS.get_cmdline_user_args()) and int(s.data.campaign.get("trophies", 0)) >= 25:
						var unlock := s.build_quote(cid, "unlock", "C")
						if unlock.ok and unlock.gold >= unlock.cost + 1500 and s.confirm_build(unlock):
							actions.append("slot C")
							save_slot = false
			if "--trophies" in OS.get_cmdline_user_args() and not save_slot and ("--stop25" not in OS.get_cmdline_user_args() or int(s.data.campaign.get("trophies", 0)) < 25):
				var order := s.expedition_quote("trophy")
				if order.ok and order.gold >= order.cost + 1500:
					if not s.buy_expedition_order(order):
						push_error("trophy failed")
						quit(1)
						return
					actions.append("trophy")
			if "--festival" in OS.get_cmdline_user_args() and not save_slot and int(s.data.campaign.get("trophies",0)) >= 25:
				var order := s.expedition_quote("festival")
				if order.ok and order.gold >= order.cost + 1500:
					if not s.buy_expedition_order(order):
						push_error("festival failed")
						quit(1)
						return
					actions.append("festival")
				var trim := s.expedition_quote("trim")
				if trim.ok:
					if not s.buy_expedition_order(trim):
						push_error("trim failed")
						quit(1)
						return
					actions.append("trim")
			region = Regions.REGION_ORDER[int(mini(step, 19) / 5)]
			var stage := mini(step, 19) % 5 + 1
			var ob := s.is_outbreak_ready()
			var hard := step >= 20 and not ob and "--hard" in OS.get_cmdline_user_args()
			if hard and (not s.select_expedition_region(region, stage) or not s.set_hard_rematch(true)):
				push_error("hard rematch unavailable")
				quit(1)
				return
			var greater := "--greater" in OS.get_cmdline_user_args() and s._can_afford(s.GREATER_COST)
			var ward := step >= 20 and not ob and "--ward" in OS.get_cmdline_user_args() and s.can_pay_ward()
			if ward and (not s.select_expedition_region(region, stage) or not s.set_rematch_ward(true, greater)):
				push_error("ward unavailable")
				quit(1)
				return
			var world := Arena.new()
			world.state = s
			world.catalog = catalog
			world.process_mode = Node.PROCESS_MODE_DISABLED
			root.add_child(world)
			world.ambient._rng.seed = n
			var row := {"seed": n, "attempt": attempt + 1, "region": region, "stage": stage, "ob": ob,
				"opening": opening, "actions": actions, "pre": s.data.resources.duplicate(),
				"level": s.character(s.active_party_ids()[0]).level, "party": s.active_party_ids().size(), "gear": []}
			for cid in s.active_party_ids():
				for slot in ["weapon", "armor", "head", "gloves", "boots", "cape"]:
					row.gear.append(s.equipped_item_template_id(cid, slot))
			row.paths = []
			for cid in s.active_party_ids():
				row.paths.append(s.character(cid).get("specialization", ""))
			row.classes = []
			for cid in s.active_party_ids():
				row.classes.append(s.character(cid).class_id)
			row.gold_percent = s.campaign_gold_percent()
			row.wares_seed = s.data.wares.seed
			row.invest_after = invest_after
			row.shop_chance = shop_chance
			row.pair = s.data.get("support_pair", [])
			row.grant = grant
			row.guard = s.substitute_guard()
			row.contract = s.contract_status()
			var result := _fight(s, world, stage, ob, true)
			world.free()
			if result.has("error") or result.outcome == "deadline":
				push_error(str(result))
				quit(1)
				return
			if result.outcome == "victory":
				if not s.return_to_town().ok:
					push_error("return failed")
					quit(1)
					return
				if not ob:
					step += 1
				retries = 0
			else:
				retries += 1
			if not Format.valid_rpg(s.data) or not s.is_in_town():
				push_error("invalid checkpoint")
				quit(1)
				return
			row.audit = s.audit()
			row.outcome = result.outcome
			row.seconds = result.ticks / 30.0
			row.closing = s.data.resources.duplicate()
			row.tactics = s.tactics.duplicate()
			row.followups = {}
			for id in s.heroes:
				var h: Dictionary = s.heroes[id]
				row.followups[id] = [h["class"], h.casts, h.get("followups", 0)]
			row.deaths = 0
			for h in s.heroes.values():
				row.deaths += int(h.deaths)
			row.projects = s.data.projects.duplicate(true)
			row.buildings = []
			for key in BUILD:
				if s.building_stage(key) > 0:
					row.buildings.append(key)
			row.potions = [result.hp_potions, result.mp_potions]
			row.ward = ward
			row.fee = result.fee
			if row.fee != (({"gold": 2700, "stone": 30} if greater else {"gold": 1500, "stone": 20}) if ward else {"gold": 0, "stone": 0}):
				push_error("ward charge mismatch")
				quit(1)
				return
			row.hard = hard
			row.party_ids = s.active_party_ids()
			row.incoming = 0
			row.survivors = []
			row.ready = s.ready_ids
			for cid in s.heroes:
				var h: Dictionary = s.heroes[cid]
				row.incoming += int(h.taken)
				if cid in row.ready and not h.deaths:
					row.survivors.append(h["class"])
			row.supports = s.supports
			row.points = s.contract_status().points
			row.trophies = s.data.campaign.get("trophies", 0)
			row.festivals = s.data.campaign.get("festivals", 0)
			row.trim = s.data.campaign.get("festival_trim", 0)
			row.hard_wins = s.data.campaign.get("hard_wins", 0)
			row.progress = step
			row.tavern = s.data.tavern_stage
			row.cottage = s.data.cottage_stage
			row.reserve = []
			for cid in s.reserve_character_ids():
				row.reserve.append(s.character(cid).level)
			file.store_line(JSON.stringify(row))
			file.flush()
			checkpoint = s.data.duplicate(true)
			if disk:
				var profile := Format.fresh(1000)
				profile.rpg = checkpoint
				if repo.save_state(profile) != OK:
					push_error("route save failed")
					quit(1)
					return
				var loaded := repo.load_state(1000)
				if not loaded.ok or loaded.source != "primary" or not Format.valid_rpg(loaded.state.rpg):
					push_error("route reload failed")
					quit(1)
					return
				checkpoint = loaded.state.rpg
			if step == goal or retries == 3:
				break
			await process_frame
		if step != goal and "--allow-stall" not in OS.get_cmdline_user_args():
			push_error("campaign stopped at " + str(step))
			quit(1)
			return
		print("ECONOMY_ROUTE ", n, " ", step, "/", goal)
	file.close()
	quit(0)
