extends SceneTree
## Windows only. Run externally against the extracted package with a fresh TEMP profile.
var app: Node
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func verify(label: String, passed: bool) -> void:
	print(label, " ", passed)
	if not passed:
		failures += 1

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var profile := ""
	for arg in args:
		if arg.begins_with("--profile-root="):
			if not profile.is_empty():
				quit(1)
				return
			profile = arg.trim_prefix("--profile-root=").replace("\\", "/").simplify_path()
	var temp := OS.get_environment("TEMP").replace("\\", "/").simplify_path()
	if OS.get_name() != "Windows" or DisplayServer.get_name() == "headless" or profile.get_base_dir() != temp or not profile.get_file().begins_with("kronos-test-") or DirAccess.dir_exists_absolute(profile):
		quit(1)
		return
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await create_timer(1.0).timeout
	verify("tray installed", app.shell.tray_supported and app.shell.tray.visible and app.shell.tray_menu.is_native_menu())
	if failures == 0:
		app.shell.tray_menu.id_pressed.emit(10)
		verify("tray small preset", app.shell.ui_scale == 1.0 and app.shell.companion.size == Vector2i(360, 162))
		app.shell.tray_menu.id_pressed.emit(12)
		verify("tray large preset", app.shell.ui_scale == 3.0 and app.shell.companion.size == Vector2i(440, 198))
		app.shell.tray_menu.id_pressed.emit(11)
		verify("tray medium preset", app.shell.ui_scale == 2.0 and app.shell.companion.size == Vector2i(400, 180))
		app._action("quick_menu")
		await create_timer(0.5).timeout
		verify("medium settings", app.shell.companion.size == Vector2i(400, 300))
		var frame: Image = app.shell.companion.get_texture().get_image()
		verify("settings capture", frame.save_png(profile.path_join("settings.png")) == OK)
		app._action("escape")
		app.presentation.open_management_screen("character")
		app.presentation.panel.open_screen("character", "founder_mage")
		await create_timer(0.5).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("mage shield preview", app.presentation.panel.selected_char_id == "founder_mage" and frame.save_png(profile.path_join("guard.png")) == OK)
		var hero_panel: Node = app.presentation.panel
		for cid in ["founder_paladin", "founder_ranger", "founder_mage"]:
			hero_panel.open_screen("character", cid)
			hero_panel.handle_click(hero_panel._char_tab_rect(3).get_center())
			await create_timer(0.3).timeout
			frame = app.shell.companion.get_texture().get_image()
			verify("skills tab " + cid, hero_panel.char_tab == 3 and hero_panel.selected_char_id == cid and frame.save_png(profile.path_join(cid + ".png")) == OK)
		hero_panel.handle_click(hero_panel._char_tab_rect(0).get_center())
		app._action("escape")
		app.presentation.open_management_screen("expedition")
		await create_timer(0.5).timeout
		var panel: Node = app.presentation.panel
		panel._click_expedition(panel._exp_region_rect(1).get_center())
		panel._click_expedition(panel._exp_stage_rect(4, true).get_center())
		verify("locked region and boss blocked", app.rpg.selected_region_id() == "goblin_forest" and app.rpg.selected_stage_index() == 1)
		frame = app.shell.companion.get_texture().get_image()
		verify("portal capture", frame.save_png(profile.path_join("portal.png")) == OK)
		app._action("escape")
		app.presentation.open_management_screen("plot_build", "", "", "plot_1")
		await create_timer(0.5).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("plot prerequisites", panel.active_screen == "plot_build" and frame.save_png(profile.path_join("plots.png")) == OK)
		app._action("escape")
		app.rpg.add_resource("wood", 25)
		app.rpg.add_resource("stone", 13)
		app.rpg.add_resource("gold", 60)
		verify("shop fixture", app.rpg.advance_cottage() and app.rpg.advance_smithy() and app.rpg.advance_town_hall())
		app.presentation.open_management_screen("smithy")
		panel.smithy_tab = 0
		panel.work_index = 0
		panel.queue_redraw()
		await create_timer(0.5).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("workshop shortage", panel.active_screen == "smithy" and frame.save_png(profile.path_join("workshop.png")) == OK)
		app.rpg.add_resource("gold", 5000)
		app.rpg.add_resource("wood", 100)
		app.rpg.add_resource("stone", 100)
		app.rpg.character("founder_paladin").level = 16
		verify("mentor fixture", app.rpg.advance_barracks() and app.rpg.advance_tavern() and app.rpg.remove_from_party("founder_mage"))
		panel._click_workshop(panel._work_tab(4).get_center())
		await create_timer(0.5).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("mentor quote", panel.work_action == "mentor" and panel._work_quote().get("ok", false) and frame.save_png(profile.path_join("mentor.png")) == OK)
		panel._click_workshop(panel.WORK_ACCEPT.get_center())
		panel._click_workshop(panel.WORK_ACCEPT.get_center())
		verify("mentor confirmation", app.rpg.character("founder_mage").level == 6 and app.rpg.swap_party_member("founder_mage", 2))
		panel.smithy_tab = 1
		panel.queue_redraw()
		await create_timer(0.5).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("shop lock", frame.save_png(profile.path_join("shop.png")) == OK)
		app._action("escape")
		app.presentation.open_management_screen("character")
		panel.open_screen("character", "founder_paladin")
		panel.handle_click(panel._char_tab_rect(4).get_center())
		panel.handle_click(panel.BUILD_SAVE.get_center())
		panel.handle_click(panel.BUILD_ACCEPT.get_center())
		verify("save starter A", panel.char_tab == 4 and app.rpg.character("founder_paladin").get("builds", {}).has("A"))
		panel.handle_click(panel._char_tab_rect(1).get_center())
		var old_party: Dictionary = app.rpg.data.duplicate(true)
		var equipment := preload("res://rpg/EquipmentCatalog.gd")
		var archer_id := "founder_ranger"
		var worn: Dictionary = app.rpg.character(archer_id).equipment
		var gear_bag: Dictionary = app.rpg.data.inventory
		for tid in ["shadowstalker_coat","shadowstalker_mask","shadowstalker_gloves","shadowstalker_boots","shadow_mantle_cape","sunder_seal"]:
			var slot: String = equipment.slot_of(tid)
			var prior: String = worn.get(slot,"")
			if not prior.is_empty():
				gear_bag.items[prior].equipped_by = ""
			var gear_id := "itm_" + str(int(gear_bag.next_uid))
			gear_bag.next_uid += 1
			gear_bag.items[gear_id] = equipment.make_instance(gear_id,tid,archer_id)
			worn[slot] = gear_id
		verify("shadowstalker equipped", app.rpg._commit(app.rpg.data.duplicate(true)))
		panel.open_screen("character",archer_id)
		panel.handle_click(panel._char_tab_rect(1).get_center())
		panel.handle_click(panel.SET_BOX.get_center())
		for scale in [1,2,3]:
			app.shell.tray_menu.id_pressed.emit(9+scale)
			await create_timer(0.4).timeout
			frame = app.shell.companion.get_texture().get_image()
			var lines: Array = panel._set_lines("NOW", app.rpg.character_stats(archer_id).set_bonus)
			verify("shadowstalker display " + str(scale), panel.show_set and lines[1].contains("+8%SPD") and lines.size() == 6 and frame.get_width() == 320 + 40 * scale and frame.save_png(profile.path_join("shadow%d.png" % scale)) == OK)
		app.shell.tray_menu.id_pressed.emit(11)
		verify("restore equipment", app.rpg._commit(old_party))
		panel.open_screen("character","founder_paladin")
		panel.handle_click(panel._char_tab_rect(1).get_center())
		var original: String = app.rpg.equipped_item_uid("founder_paladin", "armor")
		for tid in ["knights_plate_mail", "knights_helm", "knights_gauntlets", "knights_greaves", "knights_banner_cape"]:
			verify("equip " + tid, app.rpg.buy_equipment(tid, "founder_paladin").ok)
			panel.queue_redraw()
			await create_timer(0.2).timeout
			frame = app.shell.companion.get_texture().get_image()
			var count: int = app.rpg.character_stats("founder_paladin").set_bonus.count
			verify("set capture", frame.save_png(profile.path_join("set%d.png" % count)) == OK)
		panel.handle_click(panel.SET_BOX.get_center())
		await create_timer(0.25).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("set details", panel.show_set and frame.save_png(profile.path_join("details.png")) == OK)
		panel.handle_click(panel.SET_BOX.get_center())
		var delta: Dictionary = app.rpg.preview_equip_delta("founder_paladin", "armor", original)
		verify("comparison item", not original.is_empty() and delta.lost_set and delta.after.set_bonus.count == 4)
		if not original.is_empty():
			panel.equip_picker_slot = "armor"
			panel.equip_inspect_uid = original
			panel.inspect_page = 0
			for page in 3:
				panel.queue_redraw()
				await create_timer(0.25).timeout
				frame = app.shell.companion.get_texture().get_image()
				verify("page " + str(page), panel.inspect_page == page and frame.save_png(profile.path_join("compare%d.png" % page)) == OK)
				panel.handle_click(panel.BTN_MORE.get_center())
			panel.handle_click(panel.BTN_INSPECT_CANCEL.get_center())
		panel.handle_click(panel._char_tab_rect(4).get_center())
		panel.handle_click(panel.BUILD_PATHS.guard.get_center())
		panel.handle_click(panel.BUILD_ACCEPT.get_center())
		panel.handle_click(panel.BUILD_SLOTS.B.get_center())
		panel.handle_click(panel.BUILD_SAVE.get_center())
		panel.handle_click(panel.BUILD_ACCEPT.get_center())
		await create_timer(0.25).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("build capture", app.rpg.character("founder_paladin").get("specialization", "") == "guard" and frame.save_png(profile.path_join("build.png")) == OK)
		panel.handle_click(panel.BUILD_SLOTS.A.get_center())
		panel.handle_click(panel.BUILD_LOAD.get_center())
		for page in 4:
			await create_timer(0.25).timeout
			frame = app.shell.companion.get_texture().get_image()
			verify("load preview " + str(page), panel.build_page == page and frame.save_png(profile.path_join("load%d.png" % page)) == OK)
			panel.handle_click(panel.BUILD_PAGES.get_center())
		panel.handle_click(panel.BUILD_ACCEPT.get_center())
		verify("restore A", app.rpg.equipped_item_uid("founder_paladin", "armor") == original)
		panel.handle_click(panel.BUILD_SLOTS.B.get_center())
		panel.handle_click(panel.BUILD_LOAD.get_center())
		panel.handle_click(panel.BUILD_ACCEPT.get_center())
		verify("restore B", app.rpg.character_stats("founder_paladin").set_bonus.count == 5 and app.rpg.character("founder_paladin").get("specialization", "") == "guard")
		panel.char_tab = 0
		app._action("escape")
		var wastes: Dictionary = app.rpg.region_data("demon_wastes")
		wastes.unlocked = true
		wastes.highest_stage_cleared = 5
		wastes.boss_defeated = true
		app.rpg.data.campaign.postgame_wins = 15
		verify("rematch fixture", app.rpg.select_expedition_region("demon_wastes", 5))
		app.presentation.open_management_screen("expedition")
		panel._click_expedition(panel.BTN_REMATCH.get_center())
		verify("supply fixture", app.rpg.advance_medical_camp())
		app.rpg.data.campaign.hard_wins = 1
		app.rpg.add_resource("gold", 3000)
		var initial: int = app.rpg.data.resources.gold
		panel.handle_click(panel.BTN_PREP.get_center())
		panel.handle_click(panel.BTN_REFILL.get_center())
		var price: int = panel.prep_pending.get("cost", -1)
		verify("refill quote", panel.prep_open and price > 0 and app.rpg.data.resources.gold == initial)
		panel.handle_click(panel.BTN_REFILL.get_center())
		verify("refill charged", app.rpg.data.resources.gold == initial - price and app.rpg.potion_count("hp_potion") == 9 and app.rpg.potion_count("mp_potion") == 9)
		panel.handle_click(panel.BTN_TROPHY.get_center())
		await create_timer(0.3).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("trophy preview", app.rpg.data.resources.gold == initial - price and frame.save_png(profile.path_join("order.png")) == OK)
		panel.handle_click(panel.BTN_TROPHY.get_center())
		await create_timer(0.3).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("trophy saved", app.rpg.trophy_title() == "CHALLENGER" and app.rpg.data.resources.gold == initial - price - 2200 and frame.save_png(profile.path_join("trophy.png")) == OK)
		var town_before: Dictionary = app.rpg.data.duplicate(true)
		app.rpg.data.campaign.hard_wins = 10
		app.rpg.data.resources = {"gold":25000, "wood":500, "stone":500}
		panel.handle_click(panel.BTN_FESTIVAL.get_center())
		var sponsor: Vector2 = panel.FEST_ORDERS.festival.get_center()
		panel.handle_click(sponsor)
		verify("festival confirm", panel.festival_open and app.rpg.data.resources.gold == 25000)
		panel.handle_click(panel.BTN_FEST_DONE.get_center())
		panel.handle_click(panel.BTN_FESTIVAL.get_center())
		verify("cancelled festival", panel.prep_pending.is_empty())
		for i in 10:
			panel.handle_click(sponsor)
			panel.handle_click(sponsor)
		for i in 3:
			panel.handle_click(panel.FEST_ORDERS.trim.get_center())
			panel.handle_click(panel.FEST_ORDERS.trim.get_center())
		verify("festival progress", app.rpg.data.campaign.get("festivals",0) == 10 and app.rpg.data.campaign.get("festival_trim",0) == 3 and app.rpg.data.resources == {"gold":5000,"wood":200,"stone":260})
		app.presentation.set_view_mode("ground")
		app.rpg.data.campaign.hard_wins = 50
		app.rpg.data.campaign.festivals = 50
		for theme in [1,2,3,4,5,6,7,0]:
			if theme != 1:
				panel.handle_click(panel.FEST_ORDERS.theme.get_center())
			await create_timer(0.4).timeout
			frame = app.shell.companion.get_texture().get_image()
			verify("palette " + str(theme), app.rpg.data.campaign.get("festival_theme",-1) == theme and frame.save_png(profile.path_join("festival%d.png" % theme)) == OK)
		panel.handle_click(panel.BTN_FEST_DONE.get_center())
		verify("restore town", app.rpg._commit(town_before))
		panel.handle_click(panel.BTN_PREP.get_center())
		# Staged earned progress on the disposable profile. Settlement is tested separately.
		app.rpg.data.campaign.hard_wins = 5
		app.rpg.data.campaign.contract_points = 9
		panel.handle_click(panel.BTN_CONTRACTS.get_center())
		var old_stone: int = app.rpg.data.resources.stone
		panel.handle_click(panel.CLAIM_BUTTONS.stone.get_center())
		await create_timer(0.25).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("claim preview", panel.contracts_open and app.rpg.data.resources.stone == old_stone and frame.save_png(profile.path_join("contracts.png")) == OK)
		panel.handle_click(panel.CLAIM_BUTTONS.wood.get_center())
		verify("changed choice", app.rpg.data.resources.stone == old_stone and app.rpg.contract_status().available == 2)
		panel.handle_click(panel.CLAIM_BUTTONS.stone.get_center())
		panel.handle_click(panel.CLAIM_BUTTONS.stone.get_center())
		verify("one reward", app.rpg.data.resources.stone == old_stone + 25 and app.rpg.contract_status().available == 1)
		panel.handle_click(panel.BTN_PREP.get_center())
		app.rpg.data.potions.hp_potion = 6
		app.rpg.data.potions.mp_potion = 7
		panel.handle_click(panel.BTN_PACK.get_center())
		await create_timer(0.25).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("pack screen", panel.prep_pending.get("cost") == 125 and frame.save_png(profile.path_join("pack.png")) == OK)
		panel.handle_click(panel.BTN_PACK.get_center())
		verify("pack applied", app.rpg.potion_count("hp_potion") == 9 and app.rpg.potion_count("mp_potion") == 9)
		panel.handle_click(panel.BTN_PREP.get_center())
		var wallet: Dictionary = app.rpg.data.resources.duplicate()
		panel._click_expedition(panel.BTN_WARD.get_center())
		verify("ward preview free", app.rpg.ward_selected() and app.rpg.data.resources == wallet)
		await create_timer(0.5).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("hard preview", app.rpg.data.world.get("hard_rematch", false) and frame.save_png(profile.path_join("hard.png")) == OK)
		panel._click_expedition(panel.BTN_WARD.get_center())
		verify("ward cancel", not app.rpg.ward_selected() and app.rpg.data.resources == wallet)
		app.rpg.add_resource("gold", 3000)
		panel._click_expedition(panel.BTN_GREATER.get_center())
		await create_timer(0.25).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("greater preview", app.rpg.greater_ward() and frame.save_png(profile.path_join("greater.png")) == OK)
		panel._click_expedition(panel.BTN_GREATER.get_center())
		verify("greater cancel", not app.rpg.ward_selected())
		panel._click_expedition(panel.BTN_REMATCH.get_center())
		verify("normal restored", not app.rpg.data.world.get("hard_rematch", false) and app.rpg.select_expedition_region("goblin_forest", 1))
		verify("guard fixture", app.rpg.remove_from_party("founder_paladin") and app.rpg.substitute_guard() == "founder_ranger")
		# Fill all four slots in the disposable profile for a crowded HUD capture.
		for idx in [2, 3]:
			var cid := "trial_bow_" + str(idx)
			var archer: Dictionary = load("res://core/StateFormat.gd").make_character(cid, "FAY", "ranger", "normal", ["agile"], "recruit", "reserve", -1, 1, 0, 0)
			var inv: Dictionary = app.rpg.data.inventory
			var uid := "itm_" + str(int(inv.next_uid))
			inv.next_uid += 1
			inv.items[uid] = load("res://rpg/EquipmentCatalog.gd").make_instance(uid, "starter_leather_jerkin", cid, "starter", cid)
			archer.equipment.armor = uid
			app.rpg.data.characters[cid] = archer
			verify("crowded slot " + str(idx), app.rpg.swap_party_member(cid, idx))
		app.presentation.world.rebuild_party()
		panel.handle_click(panel.BTN_PREP.get_center())
		panel.handle_click(panel.BTN_FORM.get_center())
		panel.handle_click(panel._pair_rect(1).get_center())
		verify("draft mage", panel.draft_guard == "founder_mage" and app.rpg.substitute_guard() == "founder_ranger")
		panel.handle_click(panel.BTN_PAIR_CLEAR.get_center())
		verify("cancel formation", not panel.formation_open and app.rpg.substitute_guard() == "founder_ranger")
		panel.handle_click(panel.BTN_FORM.get_center())
		panel.handle_click(panel._pair_rect(2).get_center())
		panel.handle_click(panel.BTN_STANCE.get_center())
		await create_timer(0.4).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("formation screen", frame.save_png(profile.path_join("tactics.png")) == OK)
		panel.handle_click(panel.BTN_PAIR_SAVE.get_center())
		verify("same class unique guard", app.rpg.substitute_guard() == "trial_bow_2" and app.rpg.data.cast_first)
		app.rpg.character("trial_bow_2").status.incapacitated = true
		verify("fallback when down", app.rpg.substitute_guard() == "founder_ranger")
		app.rpg.character("trial_bow_2").status.incapacitated = false
		panel.handle_click(panel.BTN_PAIR.get_center())
		panel.handle_click(panel._pair_rect(0).get_center())
		panel.handle_click(panel._pair_rect(2).get_center())
		verify("same class blocked", panel.draft_pair.size() == 1 and app.rpg.support_partner("founder_ranger") == "")
		panel.handle_click(panel._pair_rect(1).get_center())
		verify("draft free", panel.draft_pair.size() == 2 and app.rpg.support_partner("founder_ranger") == "")
		panel.handle_click(panel.BTN_PAIR_SAVE.get_center())
		await create_timer(0.3).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("pair saved", app.rpg.support_partner("founder_ranger") == "founder_mage" and frame.save_png(profile.path_join("pair.png")) == OK)
		panel.handle_click(panel.BTN_PAIR.get_center())
		await create_timer(0.3).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("pair prep", frame.save_png(profile.path_join("prep.png")) == OK)
		panel.handle_click(panel.BTN_PREP.get_center())
		panel.queue_redraw()
		await create_timer(0.5).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("guard preview", frame.save_png(profile.path_join("formation.png")) == OK)
		app._action("escape")
		app.presentation.open_management_screen("character")
		panel.open_screen("character", "founder_ranger")
		await create_timer(0.5).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("ranged guard skill", panel.selected_char_id == "founder_ranger" and frame.save_png(profile.path_join("guard_skill.png")) == OK)
		app._action("escape")
		app.presentation.open_management_screen("expedition")
		panel.open_screen("smithy", "founder_ranger")
		panel.handle_click(panel.BTN_SMTH_TAB_CRAFT.get_center())
		panel.handle_click(panel.BTN_CRAFT_DRG.get_center())
		await create_timer(0.5).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("DRG craft", panel.craft_selected_tid == "gale_halberd" and frame.save_png(profile.path_join("craft.png")) == OK)
		var before_lancer: Dictionary = app.rpg.data.duplicate(true)
		var drg: Dictionary = app.rpg.character("trial_bow_3")
		drg.class_id = "dragoon"
		drg.name = "KAEL"
		app.rpg.data.inventory.items[drg.equipment.armor].template_id = "starter_lancer_mail"
		verify("DRG profile", app.rpg._commit(app.rpg.data.duplicate(true)))
		drg = app.rpg.character("trial_bow_3")
		drg.hp = drg.max_hp
		drg.mp = drg.max_mp
		app.presentation.world.rebuild_party()
		panel.open_screen("character", "trial_bow_3")
		await create_timer(0.5).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("DRG starter", app.presentation.world._find_unit_by_id("trial_bow_3").class_id == "dragoon" and frame.save_png(profile.path_join("dragoon.png")) == OK)
		panel.handle_click(panel._char_tab_rect(3).get_center())
		await create_timer(0.5).timeout
		frame = app.shell.companion.get_texture().get_image()
		verify("DRG skill", panel.char_tab == 3 and frame.save_png(profile.path_join("skill.png")) == OK)
		for tier in [1,2]:
			var eq := preload("res://rpg/EquipmentCatalog.gd")
			drg = app.rpg.character("trial_bow_3")
			var bag: Dictionary = app.rpg.data.inventory
			for tid in eq.all_craft_templates():
				var tpl := eq.template(tid)
				if tpl.allowed_classes != ["dragoon"] or tpl.tier != tier:
					continue
				var slot_id: String = tpl.slot
				var old: String = drg.equipment[slot_id]
				if not old.is_empty():
					bag.items[old].equipped_by = ""
				var item_id := "itm_" + str(int(bag.next_uid))
				bag.next_uid += 1
				bag.items[item_id] = eq.make_instance(item_id, tid, drg.id)
				drg.equipment[slot_id] = item_id
			verify("DRG gear commit " + str(tier), app.rpg._commit(app.rpg.data.duplicate(true)))
			drg = app.rpg.character("trial_bow_3")
			app.presentation.world.rebuild_party()
			panel.open_screen("character", drg.id)
			await create_timer(0.5).timeout
			frame = app.shell.companion.get_texture().get_image()
			verify("DRG full set " + str(tier), app.rpg.character_stats(drg.id).set_bonus.count == 5 and app.rpg.equipped_item_template_id(drg.id, "weapon") == ("gale_halberd" if tier == 1 else "solar_lance") and frame.save_png(profile.path_join("set%d.png" % tier)) == OK)
		verify("restore ranged roster", app.rpg._commit(before_lancer))
		app.presentation.world.rebuild_party()
		panel.open_screen("expedition")
		verify("select ward", app.rpg.select_expedition_region("demon_wastes", 5) and app.rpg.set_rematch_ward(true))
		app._action("escape")
		verify("depart", app.presentation.world.request_depart_expedition("demon_wastes", 5, "balanced", true))
		await create_timer(2.0).timeout
		await _cycle_presets(false)
		var opening: Dictionary = app.rpg.data.resources.duplicate()
		verify("start fight", app.presentation.world.start_dungeon_raid())
		verify("ward paid", app.rpg.data.resources.gold == opening.gold - 1500 and app.rpg.data.resources.stone == opening.stone - 20 and not app.rpg.ward_selected())
		await create_timer(2.0).timeout
		var party: Array = app.presentation.world.party_members()
		# Inject a half-health boss into the disposable profile to exercise the warning
		# and the actual actor reconstruction without waiting for the end of the stage.
		var arena: Node = app.presentation.world
		arena._spawn_enemy_unit("demon_boss", false, true, party[0].position.x + 76.0)
		var boss: Node = arena.enemies.back()
		boss.hp = floori(boss.max_hp * 0.50)
		arena._step_tactic(boss, party, 0.01)
		verify("boss warning locked", boss.tactic_target != "" and boss.tactic_delay == 1.2)
		for i in party.size():
			party[i].followup_charge = 3 - i
			party[i].queue_redraw()
		app.presentation._sync_hud()
		verify("guard marker", app.presentation.hud.guard_id == "trial_bow_2")
		var display: Node = app.presentation.hud
		verify("boss warning priority", display.threat_id == boss.tactic_target and display.threat_move == boss.next_tactic())
		display.sync_threat([])
		verify("expired warning clears", display.threat_id.is_empty() and display.threat_move.is_empty())
		app.presentation._sync_hud()
		verify("four distinct charges", app.presentation.hud.charges.size() == 4)
		for i in party.size():
			verify("fixed charge row " + str(i), app.presentation.hud.charges.get(party[i].char_id) == 3 - i)
		await RenderingServer.frame_post_draw
		frame = app.shell.companion.get_texture().get_image()
		verify("charge meter capture", frame.save_png(profile.path_join("charges.png")) == OK)
		var hud: Node = app.presentation.hud
		verify("ready and paired", hud.combat_readout(party[0].char_id)[1].contains("READY") and hud.combat_readout(party[0].char_id)[0].contains("PAIR 2"))
		verify("one cast away", hud.combat_readout(party[1].char_id)[1].contains("1 CAST"))
		verify("guard identity", hud.combat_readout(party[2].char_id)[0].contains("GUARD"))
		hud.set_hover(hud.BTN_CAM_M.get_center())
		await RenderingServer.frame_post_draw
		frame = app.shell.companion.get_texture().get_image()
		verify("hover capture", frame.save_png(profile.path_join("hover.png")) == OK)
		hud.set_hover(Vector2(-100,-100))
		await _cycle_presets(true, profile)
		await create_timer(1.0).timeout
	print("WINDOWS_TRAY_FAILURES ", failures)
	app.lease.release()
	quit(0 if failures == 0 else 1)

func _cycle_presets(combat: bool, profile := "") -> void:
	for index in [0, 2, 1]:
		app.shell.tray_menu.id_pressed.emit(10 + index)
		var size: Vector2i = [Vector2i(360, 162), Vector2i(400, 180), Vector2i(440, 198)][index]
		if combat:
			var team: Array = app.presentation.world.party_members()
			for i in team.size():
				team[i].followup_charge = 3 - i
				team[i].queue_redraw()
			app.presentation._sync_hud()
			await RenderingServer.frame_post_draw
			var image: Image = app.shell.companion.get_texture().get_image()
			verify("charge preset %d" % index, image.get_size() == size and image.save_png(profile.path_join("meter%d.png" % (index + 1))) == OK)
			var hud: Node = app.presentation.hud
			var button: Rect2 = [hud.BTN_CAM_P,hud.BTN_CAM_R,hud.BTN_CAM_M][index]
			hud.set_hover(button.get_center())
			await RenderingServer.frame_post_draw
			var detail: Image = app.shell.companion.get_texture().get_image()
			verify("hover size %d" % index, detail.get_size() == size and detail.save_png(profile.path_join("hover%d.png" % (index + 1))) == OK)
			hud.set_hover(Vector2(-100,-100))
		await _cycle(combat)
		verify(("combat" if combat else "farm") + " restored preset " + str(index + 1),
			app.shell.ui_scale == float(index + 1) and app.shell.companion.size == size)

func _cycle(combat: bool) -> void:
	var shell: Node = app.shell
	var strip: Node = app.presentation.world
	var remaining := float(strip.farm_timer)
	var count := int(strip.enemies.size())
	var attack := float(strip._dungeon_atk_mult)
	var ticks := int(strip.ticks)
	var data: Dictionary = app.rpg.data.duplicate(true)
	var pending := {}
	for mob in strip.enemies:
		if mob.tactic_target != "":
			pending[mob.get_meta("spawn_serial")] = [mob.tactic_target, mob.tactic_delay, mob.tactic_index]
	verify("visible before", shell.companion.visible and (count > 0 if combat else strip.farm_active and remaining > 0))
	shell.companion.close_requested.emit()
	await create_timer(2.0, true).timeout
	verify("hidden", paused and not shell.companion.visible and app.presentation == null and not RenderingServer.render_loop_enabled and app.catalog.cached_count() == 0 and Engine.max_fps == 4)
	if combat:
		shell.tray_menu.id_pressed.emit(0)
	else:
		shell.tray.pressed.emit(MOUSE_BUTTON_LEFT, Vector2i.ZERO)
	strip = app.presentation.world
	if combat:
		for mob in strip.enemies:
			var serial: int = mob.get_meta("spawn_serial")
			if pending.has(serial):
				verify("warning preserved", pending[serial] == [mob.tactic_target, mob.tactic_delay, mob.tactic_index])
				pending.erase(serial)
		verify("all warnings accounted for", pending.is_empty())
		verify("pair restored", app.rpg.support_partner("founder_ranger") == "founder_mage")
		verify("guard and ward restored", strip._find_unit_by_id("trial_bow_2").holds_line and not strip.hero.holds_line and app.rpg.data.cast_first and strip._dungeon_atk_mult == attack)
	verify("restored", not paused and shell.companion.visible and RenderingServer.render_loop_enabled and Engine.max_fps == 30 and strip.ticks == ticks and strip.enemies.size() == count and strip.farm_timer == remaining and app.rpg.data == data)
	await create_timer(1.0).timeout
	verify("resumed", strip.ticks > ticks and (strip.combat_elapsed > 0 if combat else strip.farm_timer < remaining))
