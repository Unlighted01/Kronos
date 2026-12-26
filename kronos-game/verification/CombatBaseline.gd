extends SceneTree
## Test-only observers. Use the production party AI, actors, hits and transactions.
const Format = preload("res://core/StateFormat.gd")
const Equipment = preload("res://rpg/EquipmentCatalog.gd")
const Enemy = preload("res://rpg/EnemyUnit.gd")
const DT := 1.0 / 30.0
const Regions = preload("res://rpg/ExpeditionCatalog.gd")
var region := "goblin_forest"
var campaign_index := 0
var founders_only := "--founders-only" in OS.get_cmdline_user_args()

class Meter extends "res://rpg/RpgState.gd":
	var xp_total := 0
	var heroes := {}
	var tactics := {}
	var source := ""
	var in_flight := false
	var pending_damage := 0
	var dot_damage := 0
	var total_damage := 0
	var kills := 0
	var tick := 0
	var enemies := []
	var invalid := false
	var action := ""
	var recent_hits := {}
	var supports := {}
	var ready_ids := []
	var entry := {}
	var events := []
	var losses := []
	var step_us: Array[int] = []

	func capture_entry(world: Node, fee: Dictionary) -> void:
		var held := ""
		for unit in world.party_members():
			if unit.holds_line:
				held = unit.char_id
		entry = {"party":active_party_ids(), "ready":ready_ids.duplicate(), "guard":held,
			"pair":data.get("support_pair", []).duplicate(), "cast_first":data.get("cast_first",false),
			"ward_fee":fee, "loadouts":{}, "contract_gain":contract_status().gain,
			"potions":data.potions.duplicate(), "region":selected_region_id(), "stage":selected_stage_index()}
		for cid in entry.party:
			var c := character(cid)
			var items := {}
			for slot in Equipment.SLOTS:
				var rec := equipped_item_instance(cid,slot)
				if rec.is_empty():
					continue
				items[slot] = [rec.template_id,rec.rarity,rec.get("enhance_level",0),rec.get("roll_mult",1.0),
					rec.get("affixes",[]).duplicate(true),rec.get("signature_effect","")]
			entry.loadouts[cid] = {"class":c.class_id,"level":c.level,"path":c.get("specialization",""),
				"hp":c.hp,"mp":c.mp,"items":items,"traits":c.get("traits",[]).duplicate(true)}

	func audit() -> Dictionary:
		step_us.sort()
		return {"entry":entry,"losses":losses,"events":events,
			"simulation_p95_us":step_us[ceili(step_us.size()*0.95)-1]}
	var max_burst := 0
	var max_hit := 0
	var peak_mobs := 0

	func begin() -> void:
		for cid in active_party_ids():
			var c := character(cid)
			heroes[cid] = {"class": c.class_id, "max_hp": c.max_hp, "max_mp": c.max_mp,
				"armor": character_stats(cid).armor, "mres": character_stats(cid).mres,
				"patk": character_stats(cid).patk, "mpow": character_stats(cid).mpow,
				"attack_speed": character_stats(cid).attack_speed, "basic_actions": 0,
				"basic_rolls": 0, "basic_crits": 0, "finisher_rolls": 0, "finisher_crits": 0,
				"skill_rolls": 0, "skill_crits": 0, "kill_grants": 0, "last_grant_tick": -1,
				"base_crit": character_stats(cid).crit_chance, "damage": 0, "taken": 0,
				"deaths": 0, "rolls": 0, "crits": 0, "casts": 0, "first_cast_tick": -1,
				"regen_mana": 0, "potion_mana": 0, "potions": 0, "party_kill_mana": 0, "tank_mana": 0,
				"mana_gained": 0, "mana_spent": 0, "hit_mana": 0, "gain_overflow": 0, "level_mana": 0}

	func _update_crit_streak(cid: String, critical: bool) -> void:
		super._update_crit_streak(cid, critical)
		heroes[cid].rolls += 1
		heroes[cid].crits += int(critical)
		heroes[cid][action + "_rolls"] += 1
		heroes[cid][action + "_crits"] += int(critical)

	func consume_mana(cid: String, amount: int) -> bool:
		var paid := super.consume_mana(cid, amount)
		if paid:
			var h: Dictionary = heroes[cid]
			h.mana_spent += amount
			h.casts += 1
			if h.first_cast_tick < 0:
				h.first_cast_tick = tick
		return paid

	func gain_mana(cid: String, amount: int) -> int:
		var gained := super.gain_mana(cid, amount)
		heroes[cid].mana_gained += gained
		heroes[cid].gain_overflow += amount - gained
		return gained

	func _apply_party_xp(next: Dictionary, base_xp: int) -> Array[String]:
		xp_total += base_xp
		var leveled := super._apply_party_xp(next, base_xp)
		for cid in leveled:
			heroes[cid].level_mana += int(next.characters[cid].mp) - int(data.characters[cid].mp)
		return leveled

	func damage_character_detailed(cid: String, raw: int, damage_type := "physical", extra_ctx: Dictionary = {}) -> Dictionary:
		var before := int(character(cid).mp)
		var result := super.damage_character_detailed(cid, raw, damage_type, extra_ctx)
		# Mana from taking damage is credited directly, outside gain_mana.
		heroes[cid].tank_mana += int(character(cid).mp) - before
		heroes[cid].mana_gained += int(character(cid).mp) - before
		return result

	func grant_combat_hit_mana(cid: String, critical := false, finisher := false, is_skill := false) -> int:
		# Projectile HP loss is signalled immediately before the shooter's hit reward.
		if in_flight:
			heroes[cid].damage += pending_damage
			pending_damage = 0
		var gained := super.grant_combat_hit_mana(cid, critical, finisher, is_skill)
		heroes[cid].hit_mana += gained
		return gained

	func hero_hit(before: int, after: int, _maximum: int, cid: String) -> void:
		heroes[cid].taken += before - after
		max_hit = maxi(max_hit, before - after)
		var window: Array = recent_hits.get(cid, [])
		window.append([tick, before - after])
		while window[0][0] <= tick - 30:
			window.pop_front()
		recent_hits[cid] = window
		var burst := 0
		for hit in window:
			burst += int(hit[1])
		max_burst = maxi(max_burst, burst)
		if before > 0 and after == 0:
			heroes[cid].deaths += 1
			losses.append([tick,cid])

	func observe(node: Node) -> void:
		if node is Enemy:
			var record := {"kind": node.kind, "boss": node.is_boss, "elite": node.is_elite,
				"first_hit": -1, "hits": 0, "spawn": tick, "hp": node.hp, "lost": 0, "ttk_ticks": null}
			enemies.append(record)
			node.damage_resolved.connect(enemy_hit.bind(record))
			if node.is_boss:
				node.damage_resolved.connect(track_phase.bind(node))

	func track_phase(before: int, after: int, maximum: int, boss: Enemy) -> void:
		for i in 2:
			var limit := 70 if i == 0 else 35
			if before * 100 > maximum * limit and after * 100 <= maximum * limit:
				events.append([tick,"threshold",Enemy.BOSS_TACTICS[boss.kind][i]])
		if before > 0 and after == 0:
			events.append([tick,"caster_down",boss.next_tactic(),boss.tactic_target])

	func enemy_hit(before: int, after: int, _maximum: int, record: Dictionary) -> void:
		var amount := before - after
		total_damage += amount
		if amount > 0:
			if record.first_hit < 0:
				record.first_hit = tick
			record.hits += 1
		record.lost += amount
		if in_flight:
			if pending_damage != 0:
				invalid = true
			pending_damage = amount
		elif source != "":
			heroes[source].damage += amount
		else:
			dot_damage += amount
		if before > 0 and after == 0:
			kills += 1
			record.ttk_ticks = tick - int(record.spawn)

class Arena extends "res://rpg/WorldStrip.gd":
	func _apply_partner_support(unit: Hero) -> bool:
		var applied := super._apply_partner_support(unit)
		if applied:
			state.supports[unit.char_id] = int(state.supports.get(unit.char_id, 0)) + 1
		return applied

	func _step_tactic(enemy: Enemy, party: Array, delta: float) -> void:
		if not enemy.is_boss:
			super._step_tactic(enemy,party,delta)
			return
		var previous := enemy.tactic_target
		var move := enemy.next_tactic()
		var count := int(state.tactics.get(move,0))
		super._step_tactic(enemy,party,delta)
		if previous.is_empty() and not enemy.tactic_target.is_empty():
			state.events.append([state.tick,"warning",move,enemy.tactic_target])
		elif not previous.is_empty() and enemy.tactic_target.is_empty():
			var result := "resolved" if int(state.tactics.get(move,0)) > count else "target_lost"
			state.events.append([state.tick,result,move,previous])

	func _resolve_tactic(enemy: Enemy, target: Hero, move: String) -> void:
		state.tactics[move] = int(state.tactics.get(move, 0)) + 1
		super._resolve_tactic(enemy, target, move)

	func _charge_followup(unit: Hero) -> void:
		super._charge_followup(unit)
		if unit.followup_charge == 0 and unit.alive and not unit.incapacitated:
			var h: Dictionary = state.heroes[unit.char_id]
			h.followups = int(h.get("followups", 0)) + 1


	func _on_unit_strike(clip_name: String, facing_dir: float, unit: Hero) -> void:
		state.source = unit.char_id
		state.action = "skill" if unit.action_context() == "skill" else ("finisher" if clip_name == "attack04" else "basic")
		if state.action != "skill" and state.is_dungeon_phase():
			state.heroes[unit.char_id].basic_actions += 1
		super._on_unit_strike(clip_name, facing_dir, unit)
		state.source = ""

	func _step_projectiles(delta: float) -> void:
		state.in_flight = true
		super._step_projectiles(delta)
		state.in_flight = false
		if state.pending_damage != 0:
			state.invalid = true

	func _step_mana_regen(delta: float, party: Array[Hero]) -> void:
		var before := {}
		for u in party:
			before[u.char_id] = state.character(u.char_id).mp
		super._step_mana_regen(delta, party)
		for cid in before:
			state.heroes[cid].regen_mana += state.character(cid).mp - before[cid]

	func _step_auto_potions(party: Array[Hero]) -> void:
		var before := {}
		for u in party:
			before[u.char_id] = state.character(u.char_id).mp
		super._step_auto_potions(party)
		for cid in before:
			var gained := int(state.character(cid).mp) - int(before[cid])
			state.heroes[cid].potion_mana += gained
			state.heroes[cid].mana_gained += gained
			state.heroes[cid].potions += int(gained > 0)

	func _finish_kill(enemy: Node2D, result: Dictionary) -> void:
		var before := {}
		for cid in state.heroes:
			before[cid] = state.character(cid).mp
		super._finish_kill(enemy, result)
		for cid in before:
			var gained := int(state.character(cid).mp) - int(before[cid])
			if gained <= 0:
				continue
			var h: Dictionary = state.heroes[cid]
			if h["class"] != "assassin" or gained > 7 or (h.last_grant_tick >= 0 and state.tick - h.last_grant_tick < 60):
				state.invalid = true
			h.last_grant_tick = state.tick
			h.kill_grants += 1
			h.party_kill_mana += gained

	func advance() -> void:
		for u in party_members():
			u.actor._process(DT)
		for enemy in enemies:
			enemy.actor._process(DT)
		for key in props:
			props[key]._process(DT)
		step_simulation(DT)

func _initialize() -> void:
	_run.call_deferred()

func _item(s: Meter, template: String, owner := "") -> String:
	var inv: Dictionary = s.data.inventory
	var uid := "itm_" + str(int(inv.next_uid))
	inv.next_uid += 1
	inv.items[uid] = Equipment.make_instance(uid, template, owner, "starter" if owner != "" else "shop", owner)
	return uid

func _prepare(s: Meter, level: int, gear: String, stage: int, outbreak: bool) -> bool:
	if not founders_only and s.active_party_ids().size() == 3:
		var cid := "temp_bal_asn"
		var hero := Format.make_character(cid, "HALEN", "assassin", "normal", ["agile"], "recruit", "reserve", -1, 1, 0, 0)
		hero.equipment.armor = _item(s, "starter_nightweave_tunic", cid)
		s.data.characters[cid] = hero
		if not s.swap_party_member(cid, 3):
			return false
	for id in s.active_party_ids():
		var c := s.character(id)
		c.level = level
		var pieces := int({"starter": 0, "body": 1, "three": 3, "four": 4, "t2": 5, "mixed": 5, "t3": 5}.get(gear, -1))
		if pieces < 0:
			return false
		for idx in pieces:
			var slot: String = Equipment.ARMOR_SLOTS[idx]
			var suffix := "_t3" if gear == "t3" or (gear == "mixed" and idx == 0) else "_t2"
			var found := false
			for key in Equipment.TEMPLATES:
				var tpl: Dictionary = Equipment.TEMPLATES[key]
				if tpl.get("set_id", "") == str(c.class_id) + suffix and tpl.slot == slot:
					if not s.equip_item(id, _item(s, key)).ok:
						return false
					found = true
					break
			if not found:
				return false
		if campaign_index > 0:
			var weapon_tier := 2 if gear == "t3" else 1
			for key in Equipment.all_craft_templates():
				var tpl := Equipment.template(key)
				if tpl.slot == "weapon" and tpl.tier == weapon_tier and c.class_id in tpl.allowed_classes:
					if not s.equip_item(id, _item(s, key)).ok:
						return false
					break
			if s.equipped_item_template_id(id, "weapon").is_empty():
				return false
		var bonus := Equipment.active_set_bonus(s.character(id), s.data)
		if bonus.active != (gear in ["t2", "t3"]) or bonus.count != (4 if gear == "mixed" else pieces):
			return false
	if region != "goblin_forest":
		s.data.highest_dungeon_unlocked = int(Regions.region_spec(region).index)
		s.region_data(region).unlocked = true
	s.region_data(region).highest_stage_cleared = stage - 1
	if outbreak:
		s.data.outbreak.gauge = s.Balance.OUTBREAK_GAUGE_MAX
	return s._commit(s.data.duplicate(true)) and s.active_party_ids().size() == (3 if founders_only else 4)

func _pair_for_trial(s: Meter) -> bool:
	if "--support" not in OS.get_cmdline_user_args():
		return true
	var by_class := {}
	for cid in s.active_party_ids():
		var cls: String = s.character(cid).class_id
		if not by_class.has(cls):
			by_class[cls] = cid
	var first: String = by_class.get("paladin", by_class.get("dragoon", by_class.get("assassin", by_class.get("ranger", ""))))
	var second: String = by_class.get("mage", "")
	if "--flank" in OS.get_cmdline_user_args():
		second = by_class.get("ranger", "")
	var pair := [first, second]
	return s.data.get("support_pair", []) == pair or s.set_support_pair(pair)

func _fight(s: Meter, world: Arena, stage: int, outbreak: bool, farm := false) -> Dictionary:
	if not world.request_depart_expedition(region, stage, "balanced" if farm else "hunt", true):
		return {"error": "departure"}
	s.begin()
	if farm:
		var limit := 2100
		while world.farm_active and world.farm_timer > 0.1 and limit > 0:
			world.advance()
			limit -= 1
		if limit == 0:
			return {"error": "farming timeout"}
	for u in world.party_members():
		u.damage_resolved.connect(s.hero_hit.bind(u.char_id))
	world._world_layer.child_entered_tree.connect(s.observe)
	var initial_gold := int(s.data.resources.gold)
	var initial_stone := int(s.data.resources.stone)
	var clear := int(s.data.last_clear_reward_id)
	var initial := s.total_kills()
	var hp_stock := s.potion_count("hp_potion")
	var mp_stock := s.potion_count("mp_potion")
	if not world.start_dungeon_raid(outbreak) or s.is_outbreak_active() != outbreak or s.selected_stage_index() != stage:
		return {"error": "raid setup"}
	var fee := {"gold": initial_gold - int(s.data.resources.gold), "stone": initial_stone - int(s.data.resources.stone)}
	for cid in s.heroes:
		if s.character(cid).hp > 0 and not s.character(cid).status.incapacitated:
			s.ready_ids.append(cid)
		s.heroes[cid].skill_cost = s.skill_cost(cid)
		s.heroes[cid].opening_mp = s.character(cid).mp
	s.capture_entry(world,fee)
	var snapshots := []
	var cancelled_at_wipe := 0
	var edge_ticks := 0
	var last_damage_tick := 0
	var longest_gap := 0
	while s.is_dungeon_phase() and s.tick < 600 * 30:
		s.tick += 1
		var previous := s.total_damage
		var started := Time.get_ticks_usec()
		world.advance()
		s.step_us.append(Time.get_ticks_usec()-started)
		var alive_mobs := 0
		for mob in world.enemies:
			if mob.alive:
				alive_mobs += 1
		s.peak_mobs = maxi(s.peak_mobs, alive_mobs)
		# A wipe returns to town on the next advance, cancelling death animations.
		# Count only dead actors still awaiting their reward callback.
		if s.wipe_due():
			cancelled_at_wipe = 0
			for mob in world.enemies:
				if not mob.alive and mob.hp == 0 and mob._death_timer > 0.0:
					cancelled_at_wipe += 1
		longest_gap = maxi(longest_gap, s.tick - last_damage_tick)
		if previous != s.total_damage:
			last_damage_tick = s.tick
		var living := 0
		var ranged_at_edge := false
		for u in world.party_members():
			if u.alive:
				living += 1
				ranged_at_edge = u.is_ranged_role() and u.position.x < 650.0
		if living == 1 and ranged_at_edge:
			for mob in world.enemies:
				if mob.alive and mob.position.x <= 691.0:
					edge_ticks += 1
					break
		if s.tick % 900 == 0:
			var actors := []
			for u in world.party_members() + world.enemies:
				actors.append([u.kind if u is Enemy else u.char_id, roundi(u.position.x), u.hp, u.alive])
			snapshots.append([s.tick, s.total_damage, actors])
		if s.invalid or s.pending_outcome() != "":
			return {"error": "attribution or settlement", "tick": s.tick}
	var victory := int(s.data.last_clear_reward_id) == clear + 1
	var deadline := s.is_dungeon_phase()
	if deadline:
		print("DEADLINE ", stage, " ", outbreak, " ", snapshots.slice(-2))
	if (not deadline and (not s.is_safe_phase() or victory == s.is_in_town())) or s.kills != s.total_kills() - initial + cancelled_at_wipe or (victory and cancelled_at_wipe != 0):
		return {"error": "outcome", "tick": s.tick, "kills": s.kills, "committed": s.total_kills() - initial, "victory": victory, "phase": s.data.phase}
	var credited := s.dot_damage
	for cid in s.heroes:
		var h: Dictionary = s.heroes[cid]
		h.closing_mp = s.character(cid).mp
		h.closing_max_mp = s.character(cid).max_mp
		credited += int(h.damage)
	if credited != s.total_damage or s.enemies.is_empty() or not Format.valid_rpg(s.data):
		return {"error": "conservation"}
	return {"fee": fee, "outcome": "deadline" if deadline else ("victory" if victory else "wipe"), "snapshots": snapshots if deadline else [], "ticks": s.tick, "edge_ticks": edge_ticks, "longest_damage_gap": longest_gap,
		"max_hit": s.max_hit, "max_burst": s.max_burst, "peak_mobs": s.peak_mobs, "gold": int(s.data.resources.gold) - initial_gold,
		"hp_potions": hp_stock - s.potion_count("hp_potion"), "mp_potions": mp_stock - s.potion_count("mp_potion"),
		"damage": s.total_damage, "dot_damage": s.dot_damage, "kills": s.kills,
		"committed_kills": s.total_kills() - initial, "cancelled_at_wipe": cancelled_at_wipe,
		"heroes": s.heroes, "enemies": s.enemies}

func _run() -> void:
	var path := preload("res://verification/TestFixture.gd").isolated_root()
	if path.is_empty() or DirAccess.make_dir_recursive_absolute(path) != OK:
		quit(1)
		return
	var file := FileAccess.open(path.path_join("fights.jsonl"), FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	var catalog := preload("res://core/ContentCatalog.gd").new()
	var cases := 0
	var loadouts := PackedStringArray(["starter", "t2"])
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--campaign-region="):
			campaign_index = int(option.trim_prefix("--campaign-region="))
			if campaign_index < 1 or campaign_index > Regions.REGION_ORDER.size():
				quit(1)
				return
		if option.begins_with("--gear="):
			loadouts = option.trim_prefix("--gear=").split(",")
	var route := "--founder-route" in OS.get_cmdline_user_args()
	if route:
		founders_only = true
		loadouts = PackedStringArray(["direct", "plate"])
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--seed="):
			continue
		var scenario_seed := int(arg.trim_prefix("--seed="))
		var levels := [1] if founders_only else [1, 6]
		if campaign_index > 0:
			levels = [campaign_index * 6]
		for level in levels:
			for gear in loadouts:
				var progression := "--progression" in OS.get_cmdline_user_args()
				var encounters := [1, 2, 3, 4, 5, -1, 6, 7] if progression else [1, 5, -1]
				var checkpoint := {}
				if campaign_index > 0:
					encounters = [1, 2, 3, 4, 5, -1]
				if founders_only:
					encounters = [1, 1, 2] if route and gear == "plate" else [1, 2]
				for encounter in encounters:
					region = "orc_highlands" if encounter > 5 else "goblin_forest"
					if campaign_index > 0:
						region = Regions.REGION_ORDER[campaign_index - 1]
					var stage := int(encounter) - 5 if encounter > 5 else maxi(1, int(encounter))
					var outbreak := int(encounter) < 0
					seed(scenario_seed)
					var s := Meter.new()
					s._rng.seed = scenario_seed
					var row := {"region": region, "seed": scenario_seed, "level": level, "gear": gear, "stage": stage, "outbreak": outbreak}
					if route:
						# Carry the actual party, inventory, gold and stage unlocks through town.
						s = Meter.new(checkpoint)
						s._rng.seed = scenario_seed
						# This isolated gear comparison requires a shop. EconomyRoute
						# builds its own Smithy through the normal construction queue.
						if stage == 2 and gear == "plate":
							s._apply_completed_building(s.data, "smithy", "plot_1")
						if stage == 2 and gear == "plate" and not s.buy_equipment("knights_plate_mail", "founder_paladin").ok:
							push_error("purchase failed")
							quit(1)
							return
						row.level = s.character("founder_paladin").level
						row.opening_gold = s.data.resources.gold
					elif not _prepare(s, level, gear, stage, outbreak):
						push_error("fixture " + str(row))
						quit(1)
						return
					var world := Arena.new()
					world.state = s
					world.catalog = catalog
					world.process_mode = Node.PROCESS_MODE_DISABLED
					root.add_child(world)
					world.ambient._rng.seed = scenario_seed
					row.merge(_fight(s, world, stage, outbreak))
					if campaign_index > 0:
						row.xp = s.xp_total
						row.materials = (s.data.expedition_satchel if s.is_in_expedition() else s.data.materials).duplicate(true)
					world.free()
					if route and stage == 1:
						if row.get("outcome") != "victory" or not s.return_to_town().ok or s.highest_unlocked_stage_in_region(region) < 2:
							push_error("first stage return failed")
							quit(1)
							return
						checkpoint = s.data.duplicate(true)
					file.store_line(JSON.stringify(row))
					file.flush()
					if row.has("error"):
						push_error(str(row))
						quit(1)
						return
					cases += 1
					await process_frame
	file.close()
	catalog.release_all()
	print("COMBAT_BASELINE ", cases)
	quit(0 if cases > 0 else 1)
