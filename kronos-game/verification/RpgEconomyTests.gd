extends SceneTree

const State = preload("res://rpg/RpgState.gd")
const Gear = preload("res://rpg/EquipmentCatalog.gd")
const Balance = preload("res://rpg/RpgBalance.gd")
const Format = preload("res://core/StateFormat.gd")
var total := 0
var failed := 0

func check(label: String, ok: bool) -> void:
	total += 1
	if not ok:
		failed += 1
		push_error("FAIL " + label)

func _initialize() -> void:
	if preload("res://verification/TestFixture.gd").isolated_root().is_empty():
		quit(1)
		return
	_expedition_orders()
	_contracts()
	var s := State.new()
	s.add_resource("wood", 100)
	s.add_resource("stone", 100)
	s.add_resource("gold", 5000)
	var before := s.data.duplicate(true)
	check("closed shop", not s.buy_equipment("vanguard_warblade").ok and before == s.data)
	check("approve cottage", s.approve_build("plot_0", "cottage"))
	check("approval alone insufficient", not s.approve_build("plot_1", "smithy"))
	check("fund foundation", s.break_ground("plot_0") and not s.cancel_project("plot_0"))
	check("queue smithy", s.approve_build("plot_1", "smithy") and s.break_ground("plot_1"))
	check("pay once", s.data.resources.wood == 87 and s.data.resources.stone == 93 and not s.break_ground("plot_1"))
	check("no instant completion", not s.advance_smithy() and not s.can_buy_equipment("vanguard_warblade").ok)
	check("parallel checkpoint", Format.valid_rpg(s.data))
	s = State.new(s.data)
	s.enter_expedition()
	var raid := s.start_dungeon()
	check("abort", s.abort_dungeon(raid.clear_id) and s.return_to_town().ok and s.data.smithy_stage == 0)
	s.enter_expedition()
	raid = s.start_dungeon()
	check("banked", s.complete_dungeon(raid.clear_id).ok and s.data.smithy_stage == 0)
	check("two completions", s.return_to_town().ok and s.data.cottage_stage == 1 and s.data.smithy_stage == 1)
	check("ordinary offer", s.can_buy_equipment("vanguard_warblade").ok)
	check("hall required", s.can_buy_equipment("sunforged_mace").reason == "need_town_hall")
	check("hall", s.advance_town_hall())
	s.data.wares.stock = [{"template_id": "sunforged_mace", "sold": false, "price": 150, "rarity": "rare", "gen_seed": 123}]
	before = s.data.duplicate(true)
	check("saved stock respects locks", not s.buy_wares(0).ok and before == s.data)
	for tid in Gear.all_craft_templates():
		var tpl := Gear.template(tid)
		var high: bool = tpl.tier == 2 and tpl.slot != "accessory"
		var cost := Gear.recipe_cost(tid)
		check(tid + " affordable alternative", cost.gold > 0 and cost.gold < tpl.price)
		check(tid + " store and workshop agree", s.can_buy_equipment(tid).ok == (not high) and s.workshop_quote("craft", tid).ok == (not high))
		if high:
			check(tid + " gated", not s.buy_equipment(tid).ok and s.monster_craft_quote(tid).reason in ["need_r2", "need_r3"] and s.data == before)
	s.region_data("orc_highlands").unlocked = true
	check("preserve stock price", s.can_buy_wares(0).ok and s.can_buy_wares(0).price == 150)
	check("weapon and body", s.can_buy_equipment("sunforged_mace").ok and s.can_buy_equipment("radiant_bastion_plate").ok)
	check("modular lock", not s.can_buy_equipment("bastion_crown").ok and not s.workshop_quote("craft", "bastion_crown").ok)
	s.region_data("blood_caverns").unlocked = true
	var q := s.workshop_quote("craft", "bastion_crown")
	check("craft quote", q.ok and q.cost == {"gold": 390, "wood": 7, "stone": 12})
	var rec := s.workshop_confirm(q)
	check("crafted", rec.ok and s.item_instance(rec.uid).paid == q.cost)
	var upgrade := s.workshop_quote("enhance", rec.uid)
	check("advanced enhancement", upgrade.ok and upgrade.cost == {"gold": 96, "wood": 0, "stone": 1})
	before = s.data.duplicate(true)
	s.writer = func(_value: Dictionary) -> bool: return false
	check("rollback", not s.workshop_confirm(upgrade).ok and s.data == before)
	s.writer = Callable()
	check("retry", s.workshop_confirm(upgrade).ok and s.workshop_confirm(upgrade).ok and s.data.resources.gold == before.resources.gold - 96 and s.data.resources.stone == before.resources.stone - 1)
	check("opening XP", Balance.xp_for_level(1) == 55 and Balance.xp_for_level(6) == 280)
	check("advanced XP", Balance.xp_for_level(7) == 425 and Balance.xp_for_level(24) == 2890)
	var town := State.new()
	for res in ["wood", "stone", "gold"]:
		town.add_resource(res, 10000)
	check("services", town.advance_cottage() and town.advance_smithy() and town.advance_town_hall())
	var mage := "founder_mage"
	var lead := "founder_paladin"
	check("reject active", not town.workshop_quote("mentor", mage).ok)
	check("reserve", town.remove_from_party(mage))
	check("services required", not town.workshop_quote("mentor", mage).ok and town.advance_barracks() and not town.workshop_quote("mentor", mage).ok and town.advance_tavern())
	check("no leapfrog", not town.workshop_quote("mentor", mage).ok)
	town.character(lead).level = 12
	town.character(mage).xp = 34
	var lesson := town.workshop_quote("mentor", mage)
	check("lesson price", lesson.ok and lesson.target == 6 and lesson.limit == 8 and lesson.cost == {"gold": 540, "wood": 5, "stone": 10})
	before = town.data.duplicate(true)
	var fake := lesson.duplicate(true)
	fake.target = 12
	check("tamper", not town.workshop_confirm(fake).ok and town.data == before)
	town.writer = func(_d: Dictionary) -> bool: return false
	check("lesson rollback", not town.workshop_confirm(lesson).ok and town.data == before)
	town.writer = Callable()
	check("lesson saved", town.workshop_confirm(lesson).ok and town.character(mage).level == 6 and town.character(mage).xp == 34 and Format.valid_rpg(town.data))
	town = State.new(town.data)
	check("retry persisted", town.workshop_confirm(lesson).ok and town.data.resources.gold == before.resources.gold - 540 and town.data.resources.wood == before.resources.wood - 5 and town.data.resources.stone == before.resources.stone - 10)
	lesson = town.workshop_quote("mentor", mage)
	check("partial lesson", lesson.target == 8 and lesson.cost.gold == 300)
	check("expire on upgrade", town.advance_tavern() and not town.workshop_confirm(lesson).ok)
	check("highest tavern", town.advance_tavern() and town.advance_tavern() and town.workshop_quote("mentor", mage).limit == 11)
	town.data.resources.stone = 0
	check("stone required", not town.workshop_quote("mentor", mage).ok)
	town.data.resources.stone = 100
	town.character(mage).status.incapacitated = true
	check("no recovery exploit", not town.workshop_quote("mentor", mage).ok)
	var hero := town.character(lead)
	hero.hp = 1
	hero.status.incapacitated = true
	before = town.data.duplicate(true)
	for seconds in [NAN, INF, -1.0, 29.99]:
		town.apply_offline(seconds)
	check("invalid time", before == town.data)
	town.read_only = true
	town.apply_offline(3600)
	check("read only", before == town.data)
	town.read_only = false
	town.data.phase = "dungeon"
	check("combat protected", town.apply_offline(3600).gold == 0 and town.is_dungeon_phase() and hero.hp == 1)
	town.data.phase = "safe"
	check("regen", town.apply_offline(30).gold == 0 and hero.hp == 121 and hero.hp < hero.max_hp and hero.status.incapacitated == (hero.hp < ceili(hero.max_hp * 0.5)))
	check("bounded tax", town.apply_offline(86400) == {"gold": 240, "wood": 0, "stone": 0} and hero.hp == hero.max_hp and not hero.status.incapacitated)
	var daily := Format.fresh(1000)
	daily.rpg = town.data.duplicate(true)
	var opening: Dictionary = daily.rpg.resources.duplicate()
	for day in range(1, 31):
		var now := 1000 + day * 86400
		var session := preload("res://core/WorldSession.gd").new(daily, now, 0)
		var rested := State.new(session.state.rpg)
		rested.apply_offline(session.state.elapsed_world_seconds - daily.elapsed_world_seconds)
		session.state.rpg = rested.data
		daily = session.checkpoint(now, 0)
	var expected := opening.duplicate()
	expected.gold += 7200
	check("30 daily returns", daily.rpg.resources == expected and daily.rpg.campaign == town.data.campaign and daily.rpg.characters == town.data.characters and Format.valid(daily))
	check("medical camp", town.advance_medical_camp())
	town.character(lead).level = 100
	town = State.new(town.data)
	town.character(lead).hp = 1
	check("assign bed", town.assign_med_bed(lead))
	town.apply_offline(30)
	check("retain unfinished bed", town.character(lead).hp == 481 and town.character(lead).status.in_med_bed)
	town.apply_offline(3600)
	check("release bed", not town.character(lead).status.in_med_bed and town.character(lead).hp == town.character(lead).max_hp)
	town.data.resources.gold = 99999998
	check("actual payout", town.apply_offline(3600).gold == 2 and town.apply_offline(3600).gold == 0 and town.data.resources.gold == 100000000)
	var rid := "demon_wastes"
	var boss := town.campaign_spec(rid, 5, 4, false)
	var ob := town.campaign_spec(rid, 5, 4, true)
	check("locked rematch", not town.set_hard_rematch(true))
	town.region_data(rid).boss_defeated = true
	town.region_data(rid).unlocked = true
	town.region_data(rid).highest_stage_cleared = 5
	check("default normal", town.select_expedition_region(rid, 5) and town.campaign_spec(rid, 5, 4, false) == boss)
	check("choose hard", town.set_hard_rematch(true))
	var rematch := town.campaign_spec(rid, 5, 4, false)
	check("boss only", not boss.has("rematch") and town.campaign_spec(rid, 5, 4, true) == ob and not town.campaign_spec(rid, 4, 4, false).has("rematch"))
	check("repeat difficulty", rematch.rematch and rematch.hp_mult == boss.hp_mult * 1.4 and rematch.atk_mult == boss.atk_mult * 1.4 and rematch.elite_times == [25.0, 50.0, 75.0] and rematch.clear_gold == boss.clear_gold and rematch.clear_xp == roundi(boss.clear_xp * 1.25))
	check("no compounding", town.campaign_spec(rid, 5, 4, false) == rematch)
	check("persist choice", State.new(town.data).campaign_spec(rid, 5, 4, false) == rematch)
	check("clear choice", town.select_expedition_stage(4) and not town.data.world.has("hard_rematch"))
	check("enter hard", town.select_expedition_stage(5) and town.set_hard_rematch(true) and town.enter_expedition().ok and not town.set_hard_rematch(false))
	var hard_raid := town.start_dungeon()
	check("hard fight", hard_raid.get("rematch", false) and town.complete_dungeon(hard_raid.clear_id).ok)
	check("reset on return", town.return_to_town().ok and not town.data.world.has("hard_rematch"))
	var capes := 0
	for key in Gear.all_craft_templates():
		if Gear.template(key).slot == "cape" and Gear.enhancement_track(key) == {"armor": 2, "mres": 2}:
			capes += 1
	check("hybrid capes", capes >= 8)
	var squad := State.new()
	check("paladin default", squad.substitute_guard() == "")
	check("ranged defender", squad.remove_from_party(lead) and squad.substitute_guard() == "founder_ranger")
	squad.character(mage).status.incapacitated = true
	check("solo cannot stack", squad.substitute_guard().is_empty())
	squad.character(mage).status.incapacitated = false
	squad.character(mage).class_id = "dragoon"
	squad.character(mage).mp = 0
	check("lancer first", squad.substitute_guard() == mage)
	squad.damage_character_detailed(mage, 20, "physical", {"defender_shield":500})
	check("no idle guard mana", squad.character(mage).mp == 0)
	squad.damage_character_detailed(mage, 20, "physical", {"holds_line":true, "defender_shield":500})
	check("lancer block mana", squad.character(mage).mp == 4)
	squad.damage_character_detailed(mage, 20, "physical", {"holds_line":true, "periodic":true})
	check("no lancer tick mana", squad.character(mage).mp == 4)
	squad.character(mage).class_id = "mage"
	var guard_hit := {"holds_line": true, "defender_shield": 500}
	squad.character(mage).mp = 0
	squad.damage_character_detailed(mage, 20, "physical", guard_hit)
	check("absorbed guard mana", squad.character(mage).mp == 8)
	guard_hit.periodic = true
	squad.damage_character_detailed(mage, 20, "physical", guard_hit)
	check("no tick mana", squad.character(mage).mp == 8)
	guard_hit.periodic = false
	squad.character(mage).mp = squad.character(mage).max_mp - 1
	squad.damage_character_detailed(mage, 20, "physical", guard_hit)
	check("guard mana cap", squad.character(mage).mp == squad.character(mage).max_mp)
	squad.character(mage).class_id = "assassin"
	check("melee first", squad.substitute_guard() == mage)
	squad.character(mage).hp = 0
	check("no downed defender", squad.substitute_guard().is_empty())
	var w := State.new()
	check("no ward before victory", not w.set_rematch_ward(true))
	w.region_data(rid).unlocked = true
	w.region_data(rid).highest_stage_cleared = 5
	w.region_data(rid).boss_defeated = true
	check("select boss", w.select_expedition_region(rid, 5) and not w.ward_selected())
	var rich := State.new(w.data.duplicate(true))
	rich.data.resources = {"gold": 2700, "stone": 29, "wood": 0}
	check("greater short", not rich.set_rematch_ward(true, true))
	rich.data.resources.stone = 30
	check("greater preview", rich.set_rematch_ward(true, true) and rich.greater_ward() and rich.data.resources.gold == 2700)
	check("downgrade", rich.set_rematch_ward(true) and not rich.greater_ward() and rich.ward_selected())
	check("greater checkpoint", rich.set_rematch_ward(true, true) and rich.enter_expedition().ok)
	rich = State.new(JSON.parse_string(JSON.stringify(rich.data)))
	var snapshot := rich.data.duplicate(true)
	var unprotected := rich.campaign_spec(rid, 5, rich.data.selected_dungeon, false)
	rich.writer = func(_d: Dictionary) -> bool: return false
	check("greater rollback", not rich.start_dungeon().ok and rich.data == snapshot and rich.greater_ward())
	rich.writer = Callable()
	var protected := rich.start_dungeon()
	check("greater paid", protected.get("ward", false) and rich.data.resources.gold == 0 and rich.data.resources.stone == 0 and is_equal_approx(protected.atk_mult, unprotected.atk_mult * 0.75))
	check("greater consumed", not rich.greater_ward() and not rich.start_dungeon().ok and rich.abort_dungeon(protected.clear_id) and not rich.start_dungeon().get("ward", false))
	snapshot.world.greater_ward = 1
	check("bad greater", not Format.valid_rpg(snapshot))
	snapshot.world.greater_ward = true
	snapshot.world.erase("ward_requested")
	check("orphan greater", not Format.valid_rpg(snapshot))
	w.data.resources = {"gold": 1499, "stone": 20, "wood": 4}
	check("short gold", not w.set_rematch_ward(true))
	w.data.resources = {"gold": 1500, "stone": 19, "wood": 4}
	check("short stone", not w.set_rematch_ward(true))
	w.data.resources.stone = 20
	var wallet: Dictionary = w.data.resources.duplicate()
	check("preview free", w.set_rematch_ward(true) and w.data.resources == wallet and w.ward_selected())
	w.data.resources.gold -= 1
	check("unfunded ward stays selected", not w.can_enter_expedition() and not w.enter_expedition().ok and w.ward_selected())
	w.data.resources.gold += 1
	check("cancel", w.set_rematch_ward(false) and not w.ward_selected() and w.data.resources == wallet)
	check("change stage", w.set_rematch_ward(true) and w.select_expedition_stage(4) and not w.ward_selected())
	check("departure", w.select_expedition_stage(5) and w.set_rematch_ward(true) and w.enter_expedition().ok and w.data.resources == wallet)
	check("return before battle", w.return_to_town().ok and not w.ward_selected() and w.data.resources == wallet)
	check("ready", w.set_hard_rematch(true) and w.set_rematch_ward(true) and w.enter_expedition().ok)
	w = State.new(w.data)
	check("checkpoint", w.ward_selected() and not w.set_rematch_ward(false))
	var bare := w.campaign_spec(rid, 5, w.data.selected_dungeon, false)
	before = w.data.duplicate(true)
	w.writer = func(_d: Dictionary) -> bool: return false
	check("atomic entry", not w.start_dungeon().ok and w.data == before)
	w.writer = Callable()
	var paid := w.start_dungeon()
	check("ward strength", paid.get("ward", false) and is_equal_approx(paid.atk_mult, bare.atk_mult * 0.8) and paid.hp_mult == bare.hp_mult)
	check("no bonus payout", paid.clear_gold == bare.clear_gold and paid.clear_xp == bare.clear_xp)
	check("charged once", not w.start_dungeon().ok and not w.ward_selected() and w.data.resources == {"gold": 0, "stone": 0, "wood": 4})
	check("abort consumes", w.abort_dungeon(paid.clear_id) and not w.ward_selected() and w.data.resources.gold == 0)
	var retry := w.start_dungeon()
	check("no free replay", retry.atk_mult == bare.atk_mult and not retry.get("ward", false))
	check("settle", w.complete_dungeon(retry.clear_id).ok and w.return_to_town().ok)
	w.data.outbreak.gauge = 100
	check("outbreak excluded", not w.set_rematch_ward(true))
	var bad := w.data.duplicate(true)
	bad.world.ward_requested = 1
	check("invalid ward flag", not Format.valid_rpg(bad))
	check("one postgame victory", w.data.campaign.postgame_wins == 1)
	bad = w.data.duplicate(true)
	bad.campaign.postgame_wins = 16
	check("invalid win counter", not Format.valid_rpg(bad))
	w.data.outbreak.gauge = 0
	var full := w.campaign_spec(rid, 5, 4, false)
	for n in [0, 5, 6, 10, 15]:
		w.data.campaign.postgame_wins = n
		var rate := int({0:100, 5:100, 6:95, 10:75, 15:50}[n])
		var scaled := w.campaign_spec(rid, 5, 4, false)
		check("repeat rate " + str(n), w.campaign_gold_percent() == rate and scaled.clear_gold == floori(full.clear_gold * rate / 100.0) and is_equal_approx(scaled.gold_mult, full.gold_mult * rate / 100.0) and full.clear_xp == scaled.clear_xp and full.hp_mult == scaled.hp_mult)
	check("other regions also scaled", w.campaign_spec("goblin_forest", 1, 1, false).clear_gold == floori(State.new().campaign_spec("goblin_forest", 1, 1, false).clear_gold * 0.5))
	check("outbreak rate", w.campaign_spec(rid, 5, 4, true).clear_gold == floori(ob.clear_gold * 0.5))
	w.data.campaign.postgame_wins = 6
	var quoted := w.campaign_spec(rid, 5, w.data.selected_dungeon, false)
	check("repeat enter", w.enter_expedition().ok)
	var fight := w.start_dungeon()
	check("repeat abort", w.abort_dungeon(fight.clear_id) and w.data.campaign.postgame_wins == 6)
	fight = w.start_dungeon()
	check("preview matches entry", fight.clear_gold == quoted.clear_gold)
	w.writer = func(_d: Dictionary) -> bool: return false
	check("no failed advance", not w.complete_dungeon(fight.clear_id).ok and w.data.campaign.postgame_wins == 6)
	w.writer = Callable()
	var receipt := w.complete_dungeon(fight.clear_id)
	check("commit once", receipt.ok and receipt.gold == w.clear_gold_for(quoted) and w.data.campaign.postgame_wins == 7 and not w.complete_dungeon(fight.clear_id).ok)
	w = State.new(w.data)
	check("reload rate", w.campaign_gold_percent() == 90)
	w.data.campaign.postgame_wins = 15
	w.data.resources.gold = 99999999
	fight = w.start_dungeon()
	check("actual kill credit", w.award_kill("demon").gold == 1 and w.data.resources.gold == 100000000)
	check("actual clear credit", w.complete_dungeon(fight.clear_id).gold == 0 and w.data.campaign.postgame_wins == 15)
	print("RPG_ECONOMY_TESTS ", total - failed, "/", total)
	quit(1 if failed else 0)

func _expedition_orders() -> void:
	var s := State.new()
	check("med camp required", s.expedition_quote("refill").reason == "NEED MED CAMP")
	check("legacy profile", Format.valid_rpg(s.data) and s.trophy_title() == "UNRANKED")
	check("no hard wins", not s.expedition_quote("trophy").ok)
	check("unknown order", not s.buy_expedition_order({"action": "free"}))
	s._apply_completed_building(s.data, "medical_camp", "plot_1")
	s.data.resources = {"gold": 300, "stone": 30, "wood": 0}
	s.data.potions = {"hp_potion": 3, "mp_potion": 3}
	var order := s.expedition_quote("refill")
	check("cost by deficit", order.ok and order.cost == 300)
	s.data.resources.gold -= 1
	check("stale quote", not s.buy_expedition_order(order) and not s.expedition_quote("refill").ok)
	s.data.resources.gold += 1
	var fake := order.duplicate()
	fake.cost = 0
	check("forged price", not s.buy_expedition_order(fake))
	var before := s.data.duplicate(true)
	s.writer = func(_d: Dictionary) -> bool: return false
	check("refill rollback", not s.buy_expedition_order(order) and s.data == before)
	s.writer = Callable()
	check("exact funds", s.buy_expedition_order(order) and s.data.resources.gold == 0 and s.data.potions == {"hp_potion": 9, "mp_potion": 9})
	check("no duplicate", not s.buy_expedition_order(order) and not s.expedition_quote("refill").ok)
	s.data.resources.gold = 2700
	s.data.potions.hp_potion = 8
	var rid := "demon_wastes"
	s.region_data(rid).unlocked = true
	s.region_data(rid).highest_stage_cleared = 5
	s.region_data(rid).boss_defeated = true
	check("ward reservation", s.select_expedition_region(rid, 5) and s.set_rematch_ward(true, true) and s.expedition_quote("refill").reason == "WARD RESERVED")
	check("cancel ward", s.set_rematch_ward(false) and s.expedition_quote("refill").cost == 25)
	check("hard entry", s.set_hard_rematch(true) and s.enter_expedition().ok and not s.expedition_quote("refill").ok)
	_contract_entry(s.data)
	var raid := s.start_dungeon()
	check("abort no credit", s.abort_dungeon(raid.clear_id) and not s.data.campaign.has("hard_wins"))
	raid = s.start_dungeon()
	s.writer = func(_d: Dictionary) -> bool: return false
	check("settlement rollback", not s.complete_dungeon(raid.clear_id).ok and not s.data.campaign.has("hard_wins") and s.contract_status().points == 0)
	s.writer = Callable()
	check("exact credit", s.complete_dungeon(raid.clear_id).ok and not s.complete_dungeon(raid.clear_id).ok and int(s.data.campaign.get("hard_wins", 0)) == 1)
	check("settlement adds contract once", s.contract_status().points == 2)
	check("return", s.return_to_town().ok)
	s.data.resources.gold = 2200
	order = s.expedition_quote("trophy")
	check("trophy eligible", order.ok and order.cost == 2200)
	before = s.data.duplicate(true)
	s.writer = func(_d: Dictionary) -> bool: return false
	check("trophy rollback", not s.buy_expedition_order(order) and s.data == before)
	s.writer = Callable()
	check("engrave", s.buy_expedition_order(order) and s.data.resources.gold == 0)
	s = State.new(JSON.parse_string(JSON.stringify(s.data)))
	_festivals(State.new(s.data.duplicate(true)))
	check("persist title", s.trophy_title() == "CHALLENGER" and not s.buy_expedition_order(order))
	s.data.resources.gold = 9999
	check("no double spend", not s.expedition_quote("trophy").ok)
	for n in [3, 10, 25]:
		s.data.campaign.hard_wins = n
		s.data.campaign.trophies = n
		check("rank " + str(n), s.trophy_title() == {3:"VETERAN",10:"CHAMPION",25:"WASTES LEGEND"}[n])
	for pair in [[0,1], [1,-1], [100001,0], [1.5,1], ["2",0], [1,true]]:
		var invalid := s.data.duplicate(true)
		invalid.campaign.hard_wins = pair[0]
		invalid.campaign.trophies = pair[1]
		check("invalid trophies " + str(pair), not Format.valid_rpg(invalid))

func _contract_entry(initial: Dictionary) -> void:
	var s := State.new(initial)
	var cid := "founder_ranger"
	var member := s.character(cid)
	member.hp = 0
	member.status.incapacitated = true
	check("down before entry", s.contract_status().gain == 1)
	var raid := s.start_dungeon()
	check("down entry clear", raid.ok and s.complete_dungeon(raid.clear_id).ok and s.contract_status().points == 1)
	s = State.new(initial)
	member = s.character(cid)
	member.status.incapacitated = true
	check("positive HP but not ready", s.contract_status().gain == 1)
	member.status.incapacitated = false
	check("recovery before fight", s.contract_status().gain == 2)
	raid = s.start_dungeon()
	s.damage_character_detailed(cid,99999,"true")
	check("casualty keeps entry credit", s.character(cid).hp == 0 and s.contract_status().gain == 2)
	s.writer = func(_d: Dictionary) -> bool: return false
	check("casualty rollback", not s.complete_dungeon(raid.clear_id).ok and s.contract_status().points == 0)
	s.writer = Callable()
	check("casualty retry", s.complete_dungeon(raid.clear_id).ok and s.contract_status().points == 2 and not s.complete_dungeon(raid.clear_id).ok)
	s = State.new(initial)
	raid = s.start_dungeon()
	s.damage_character_detailed(cid,99999,"true")
	check("abort resets team", s.abort_dungeon(raid.clear_id) and s.contract_status().points == 0 and s.contract_status().gain == 1)
	s = State.new(initial)
	raid = s.start_dungeon()
	for id in s.active_party_ids():
		s.damage_character_detailed(id,99999,"true")
	check("wipe no points", not s.complete_dungeon(raid.clear_id).ok and s.respawn_party_after_wipe() and s.contract_status().points == 0)

func _contracts() -> void:
	var s := State.new()
	check("old profile starts empty", s.contract_status().points == 0 and s.contract_status().available == 0)
	check("cannot claim early", not s.contract_quote("stone").ok)
	s._apply_completed_building(s.data, "medical_camp", "plot_1")
	s.data.potions = {"hp_potion": 0, "mp_potion": 8}
	s.data.resources.gold = 100
	var pack := s.expedition_quote("pack")
	check("partial pack quote", pack.ok and pack.cost == 100 and pack.additions.hp_potion == 3 and pack.additions.mp_potion == 1)
	check("pack caps", s.buy_expedition_order(pack) and s.data.resources.gold == 0 and s.potion_count("hp_potion") == 3 and s.potion_count("mp_potion") == 9)
	check("no replay pack", not s.buy_expedition_order(pack))
	s.data.campaign.hard_wins = 10
	check("existing hard wins no retroactive claim", s.contract_status().available == 0)
	check("diverse", s.contract_status().gain == 2)
	s.data.campaign.contract_points = 4
	check("two ranged", s.contract_status().gain == 1)
	var c := s.character("founder_paladin")
	c.class_id = "mage"
	check("three ranged", s.contract_status().gain == 2)
	c.status.incapacitated = true
	check("missing third ranged", s.contract_status().gain == 1)
	c.status.incapacitated = false
	c.class_id = "paladin"
	s.data.campaign.contract_points = 8
	check("no armor sets", s.contract_status().gain == 1)
	var builds := State.new(s.data.duplicate(true))
	for cid in ["founder_paladin", "founder_ranger"]:
		var hero := builds.character(cid)
		for key: String in Gear.TEMPLATES:
			var spec: Dictionary = Gear.TEMPLATES[key]
			if spec.get("set_id", "") == hero.class_id + "_t2" and spec.slot in ["armor","head","boots"]:
				hero.equipment[spec.slot] = key
	check("two partial suits", builds.contract_status().gain == 2)
	builds.character("founder_paladin").hp = 0
	check("missing second suit", builds.contract_status().gain == 1)
	s.data.campaign.contract_points = 12
	check("paladin excluded", s.contract_status().gain == 1)
	c.class_id = "assassin"
	check("substitute build", s.contract_status().gain == 2)
	c.class_id = "paladin"
	s.data.campaign.contract_points = 17
	check("rotation and overflow", s.contract_status().available == 4 and s.contract_status().progress == 1 and s.contract_status().gain == 2)
	check("invalid choice", not s.contract_quote("gold").ok)
	s.data.resources.wood = 99999976
	check("storage overflow", not s.contract_quote("wood").ok)
	s.data.resources.wood = 99999975
	var quote := s.contract_quote("wood")
	var forged := quote.duplicate(true)
	forged.reward.wood = 2500
	check("forged grant", not s.claim_contract(forged))
	var before := s.data.duplicate(true)
	s.writer = func(_d: Dictionary) -> bool: return false
	check("contract rollback", not s.claim_contract(quote) and s.data == before)
	s.writer = Callable()
	var alternative := s.contract_quote("stone")
	check("exact storage", s.claim_contract(quote) and s.data.resources.wood == 100000000)
	check("old alternatives stale", not s.claim_contract(alternative))
	s = State.new(JSON.parse_string(JSON.stringify(s.data)))
	check("bank persists", s.contract_status().available == 3 and s.contract_status().progress == 1)
	quote = s.contract_quote("stone")
	var stone := int(s.data.resources.stone)
	check("materials", s.claim_contract(quote) and s.data.resources.stone == stone + 25 and not s.claim_contract(quote))
	quote = s.contract_quote("supplies")
	check("precise supply grant", quote.reward.hp_potion == 5 and quote.reward.mp_potion == 0)
	s.data.potions.hp_potion = 8
	check("capacity changed", not s.claim_contract(quote))
	check("no overflow", s.claim_contract(s.contract_quote("supplies")) and s.data.potions.hp_potion == 9)
	check("full keeps reward", not s.contract_quote("supplies").ok and s.contract_status().available == 1)
	check("final claim", s.claim_contract(s.contract_quote("stone")) and s.contract_status().available == 0)
	s.data.campaign.hard_wins = 35
	for n in [29,30,34,35]:
		s.data.campaign.trophies = n
		check("title " + str(n), s.trophy_title() == {29:"WASTES LEGEND",30:"LEGEND +1",34:"LEGEND +1",35:"LEGEND +2"}[n])
	for values in [[-1,0],[71,0],[3,1],[4,-1],[4,2],[4,true],["4",0],[4.5,0]]:
		var invalid := s.data.duplicate(true)
		invalid.campaign.contract_points = values[0]
		invalid.campaign.contract_claims = values[1]
		check("invalid bank " + str(values), not Format.valid_rpg(invalid))

func _festivals(s: RefCounted) -> void:
	var camp: Dictionary = s.data.campaign
	check("old town undecorated", not camp.has("festival_theme") and Format.valid_rpg(s.data))
	for pair in [["festivals",2],["festivals",-1],["festivals",0.5],["festival_theme",1],["festival_trim",1],["festival_theme","ember"]]:
		var invalid: Dictionary = s.data.duplicate(true)
		invalid.campaign[pair[0]] = pair[1]
		check("invalid decoration " + str(pair), not Format.valid_rpg(invalid))
	check("nothing owned", not s.expedition_quote("theme").ok and not s.expedition_quote("trim").ok)
	s.data.resources = {"gold": 4000, "wood": 300, "stone": 100}
	check("ward protection", s.set_rematch_ward(true,true) and s.expedition_quote("festival").reason == "WARD RESERVED")
	s.data.resources.gold = 4700
	var quote: Dictionary = s.expedition_quote("festival")
	var before: Dictionary = s.data.duplicate(true)
	s.writer = func(_d: Dictionary) -> bool: return false
	check("rollback sponsorship", not s.buy_expedition_order(quote) and before == s.data)
	s.writer = Callable()
	var fake: Dictionary = quote.duplicate()
	fake.cost = 0
	check("no forged price", not s.buy_expedition_order(fake))
	check("first sponsorship", s.buy_expedition_order(quote) and s.data.resources.gold == 2700 and s.data.campaign.festival_theme == 1)
	check("hard win cap", not s.buy_expedition_order(quote) and not s.expedition_quote("festival").ok and s.data.campaign.trophies == 1)
	check("ward stone held", s.expedition_quote("trim").reason == "WARD RESERVED")
	s.data.resources.stone = 110
	quote = s.expedition_quote("trim")
	check("trim cost", s.buy_expedition_order(quote) and s.data.resources.stone == 30 and s.data.resources.wood == 200)
	check("trim cap", not s.expedition_quote("trim").ok and not s.buy_expedition_order(quote))
	check("toggle off", s.buy_expedition_order(s.expedition_quote("theme")) and s.data.campaign.festival_theme == 0 and s.data.resources.gold == 2700)
	check("toggle on", s.buy_expedition_order(s.expedition_quote("theme")) and s.data.campaign.festival_theme == 1)
	s.data.campaign.hard_wins = 10
	s.data.resources.gold = 25000
	s.data.resources.stone = 190
	for i in range(2,11):
		check("sponsor " + str(i), s.buy_expedition_order(s.expedition_quote("festival")))
		check("palette unlock " + str(i), s.expedition_quote("theme").themes == (3 if i == 10 else (2 if i >= 5 else 1)))
	for i in 2:
		check("trim upgrade " + str(i), s.buy_expedition_order(s.expedition_quote("trim")))
	check("trim max", s.expedition_quote("trim").reason == "MAX TRIM")
	for theme in [2,3,0,1]:
		check("free palette " + str(theme), s.buy_expedition_order(s.expedition_quote("theme")) and s.data.campaign.festival_theme == theme and s.data.resources.gold == 7000)
	s = State.new(JSON.parse_string(JSON.stringify(s.data)))
	check("reload festival", Format.valid_rpg(s.data) and s.data.campaign.festival_trim == 3 and s.data.campaign.festivals == 10)
	s.data.campaign.hard_wins = 50
	s.data.resources.gold = 90000
	for n in range(11,51):
		var prior_offer: Dictionary = s.expedition_quote("festival")
		check("late sponsor " + str(n), prior_offer.ok and s.buy_expedition_order(prior_offer))
		if n in [15,20,30,50]:
			var new_offer: Dictionary = s.expedition_quote("theme")
			check("unlock goal " + str(n), prior_offer.next_theme == n and new_offer.themes == prior_offer.themes + 1)
			s.data.campaign.festival_theme = new_offer.themes
			check("valid earned palette", Format.valid_rpg(s.data))
			s.data.campaign.festivals -= 1
			check("reject early palette", not Format.valid_rpg(s.data))
			s.data.campaign.festivals += 1
	check("last goal", s.expedition_quote("festival").next_theme == 0 and s.data.resources.gold == 10000)
	s = State.new(JSON.parse_string(JSON.stringify(s.data)))
	check("royal reload", s.data.campaign.festival_theme == 7 and s.buy_expedition_order(s.expedition_quote("theme")) and s.data.campaign.festival_theme == 0)
	check("field locked", s.enter_expedition().ok and not s.expedition_quote("theme").ok)
