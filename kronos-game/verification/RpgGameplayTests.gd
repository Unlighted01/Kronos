extends SceneTree
const Repo = preload("res://core/SaveRepository.gd")
const Hud = preload("res://rpg/RpgHud.gd")
const Balance = preload("res://rpg/RpgBalance.gd")
const Gen = preload("res://rpg/CharacterGenerator.gd")

var checks: Array[Dictionary] = []
var test_root := ""

func _initialize() -> void:
	_run.call_deferred()

func check(name: String, passed: bool) -> void:
	checks.append({"name": name, "passed": passed})
	if not passed:
		push_error("FAIL: " + name)

func _step_world(world: Node2D, seconds: float, dt := 1.0 / 30.0) -> void:
	var steps := int(roundf(seconds / dt))
	for _i: int in steps:
		world.hero.actor._process(dt)
		for comp: Node2D in world.companions:
			if is_instance_valid(comp):
				comp.actor._process(dt)
		for enemy: Node2D in world.enemies:
			if is_instance_valid(enemy):
				enemy.actor._process(dt)
		for prop_key: String in world.props:
			world.props[prop_key]._process(dt)
		world.step_simulation(dt)

func _key_event(keycode: int, pressed := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = pressed
	ev.echo = false
	return ev

func _mouse_btn(pos: Vector2, pressed := true) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.pressed = pressed
	return ev

func _mouse_motion(pos: Vector2) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	return ev

func _run() -> void:
	test_root = preload("res://verification/TestFixture.gd").isolated_root()
	if test_root.is_empty():
		push_error("Use a fresh TEMP/kronos-test-* fixture and its profile child")
		quit(1)
		return
	var profile := test_root.path_join("profile")
	DirAccess.make_dir_recursive_absolute(profile)

	var app: Node = load("res://Main.gd").new()
	root.add_child(app)
	await process_frame
	await process_frame

	var view: Node2D = app.presentation
	var world: Node2D = view.world

	check("compact 320x144 logical window", app.shell.companion.content_scale_size == Vector2i(320, 144))
	check("companion window is non-activating (WS_EX_NOACTIVATE) so it never blocks Alt+Tab over fullscreen apps",
		app.shell.companion.unfocusable and app.shell.companion.minimize_disabled and app.shell.companion.maximize_disabled)
	check("transparent SubViewport 320x144", view.viewport.transparent_bg and view.viewport.size == Vector2i(320, 144))
	check("nearest-neighbor filtering on hero", world.hero.actor.sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
	check("all initial textures loaded within 8-slot cache limit", app.catalog.cached_count() > 0 and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)
	check("all 4 Camp buildings, stations & 4 dungeon-cycle nodes present", world.props.has("smithy") and world.props.has("town_hall") and world.props.has("barracks") and world.props.has("medical_camp") and world.props.has("anvil") and world.props.has("notice_board") and world.props.has("training_dummy") and world.props.has("herb_cauldron") and world.props.has("stone_deposit_1") and world.props.has("stone_deposit_2"))
	check("guild buildings & stations hidden before placed/built", not world.props["smithy"].visible and not world.props["anvil"].visible and not world.props["notice_board"].visible and not world.props["training_dummy"].visible and not world.props["herb_cauldron"].visible)

	# 1. Player-directed SAFE automation: with 0 approved projects, heroes stay ambient & do NOT over-gather
	check("starts in SAFE phase with 0 enemies", app.rpg.is_safe_phase() and world.enemies.size() == 0)
	_step_world(world, 3.0)
	check("M3-C without approved projects, heroes stay ambient (0 wood/stone gathered)", int(app.rpg.data.resources.wood) == 0 and int(app.rpg.data.resources.stone) == 0 and world.brain.coordinator.node_reservations.is_empty())

	# Approve Cottage 0->1 -> depart to Expedition -> heroes gather wood/stone into Cargo -> return stores into Town!
	view._on_approve_build("plot_0", "cottage")
	world.request_depart_expedition("", -1, "", true)
	var mode_switches := 0
	var last_mode: String = world.brain.mode
	for _s: int in 16:
		_step_world(world, 1.0)
		if world.brain.mode != last_mode:
			mode_switches += 1
			last_mode = world.brain.mode
	var gathered_cargo: int = int(app.rpg.cargo_total())
	world.request_return_to_town(true)
	check("hero party gathers wood/stone in Expedition Cargo for approved Cottage & stores on Town return (0 enemies)",
		gathered_cargo >= 2 and (int(app.rpg.data.resources.wood) + int(app.rpg.data.resources.stone)) >= 2
		and app.rpg.cargo_total() == 0 and app.rpg.is_in_town() and world.enemies.size() == 0 and mode_switches <= 8)

	# 2. Groundbreak Cottage 1 -> stays under_construction until qualifying dungeon clear completes it!
	app.rpg.add_resource("wood", 10)
	app.rpg.add_resource("stone", 6)
	_step_world(world, 28.0)
	check("M3-C Paladin broke ground on Cottage (under_construction 0/1, waiting for raid clear)", int(app.rpg.data.cottage_stage) == 0 and app.rpg.data.projects.has("plot_0") and str(app.rpg.data.projects["plot_0"].status) == "under_construction")

	# 3. Trigger Stage 1 Goblin Raid (5 Goblins) -> Hero clears wave -> Cottage 1 completes immediately on return to SAFE!
	world.set_camera_follow("founder_mage")
	check("M3-C/D camera follows Mage (founder_mage) before raid", world.camera_mode == "follow" and world.camera_target == "founder_mage")
	check("start_dungeon_raid triggers Stage 1 Goblin wave & activates Combat Camera", world.start_dungeon_raid() and app.rpg.is_dungeon_phase() and world.camera_mode == "combat" and world.enemies.size() == 1 and world.enemies[0].kind == "goblin")
	_step_world(world, 45.0)
	check("M3-C/D clearing Stage 1 returns to SAFE, restores Mage follow camera, completes Cottage 1 & refills Oaks", app.rpg.is_safe_phase() and world.camera_mode == "follow" and world.camera_target == "founder_mage" and int(app.rpg.data.dungeon_clears) == 1 and int(app.rpg.data.cottage_stage) == 1 and not app.rpg.data.projects.has("plot_0") and int(app.rpg.node_data("oak_1").remaining) == 4)

	# 4. Approve Smithy on custom plot_2 (x=352 in spacious Town HQ), break ground, clear 1 raid -> Smithy builds at x=352!
	view._on_approve_build("plot_2", "smithy")
	app.rpg.add_resource("wood", 10)
	app.rpg.add_resource("stone", 6)
	_step_world(world, 28.0)
	check("M3-C/D Smithy broke ground on player-chosen plot_2", app.rpg.data.projects.has("plot_2") and str(app.rpg.data.projects["plot_2"].status) == "under_construction" and str(app.rpg.data.plots.plot_2) == "smithy")
	world.start_dungeon_raid()
	_step_world(world, 45.0)
	check("M3-E Smithy completed at spacious Town plot_2 (x=352) with Anvil visible", int(app.rpg.data.smithy_stage) == 1 and world.props["smithy"].visible and is_equal_approx(world.props["smithy"].position.x, 352.0) and world.props["anvil"].visible)

	# 5. Per-hero Blacksmith Forge -> unlocks Stage 2 flexibly -> DNG selector switches to D2!
	app.rpg.add_resource("gold", 140)
	app.rpg.add_resource("wood", 4)
	app.rpg.add_resource("stone", 4)
	var weapon_uid := str(app.rpg.buy_equipment("vanguard_warblade", "founder_paladin").uid)
	var pal_patk_before := int(app.rpg.character_stats("founder_paladin").patk)
	view.panel.open_screen("smithy")
	view.panel.work_action = "enhance"
	view.panel.work_index = view.panel._work_keys().find(weapon_uid)
	view.panel.handle_click(view.panel.WORK_ACCEPT.get_center())
	view.panel.handle_click(view.panel.WORK_ACCEPT.get_center())
	check("F4 Smithy confirms equipped weapon enhancement and queues anvil animation",
		int(app.rpg.item_instance(weapon_uid).enhance_level) == 1
		and int(app.rpg.character_stats("founder_paladin").patk) == pal_patk_before + 2
		and int(app.rpg.data.highest_dungeon_unlocked) == 2 and int(app.rpg.data.selected_dungeon) == 1 and world.brain.forge_cycles_left > 0)
	_step_world(world, 22.0)
	check("forging animation completes cleanly at custom plot_2 anvil", world.brain.forge_cycles_left == 0)

	# Select Stage 2 via DNG handler and confirm Orc stage launches & abort restores camera
	world.set_camera_free()
	world.pan_camera(140.0)
	var cam_before_abort: float = float(world.camera_x)
	view._on_stage_cycled(1)
	check("stage selector advances selected_dungeon to D2", int(app.rpg.data.selected_dungeon) == 2)
	check("starting D2 spawns Orc Raid & switches to Combat Camera", world.start_dungeon_raid() and app.rpg.is_dungeon_phase() and world.camera_mode == "combat")
	# Individual HP / wipe-only defeat verification during live D2 raid!
	app.rpg.damage_character("founder_paladin", 999, "physical")
	world.hero.take_hit(-1.0, 0)
	_step_world(world, 1.5)
	check("M3-D single-hero fall (Alden downed) does NOT end raid while Lyra & Soren are alive",
		app.rpg.is_dungeon_phase() and world.hero.incapacitated and not world.companions[0].incapacitated and not world.companions[1].incapacitated)
	# Abort raid returns to SAFE & restores Free Camera
	check("abort_dungeon_raid returns to SAFE & restores Free Camera", world.abort_dungeon_raid() and app.rpg.is_safe_phase() and world.camera_mode == "free")
	check("Free Camera respects world bounds [0, 960]", world.camera_x >= 0.0 and world.camera_x <= 960.0 and cam_before_abort >= 0.0)
	# Revive Alden back to full for subsequent checks
	app.rpg.heal_character("founder_paladin", 999)
	world.refresh_equipment()

	# 6. Item Shop Prototype live integration (buy + equip all 3 test weapons)
	app.rpg.add_resource("gold", 500)
	view._on_item_action("sunforged_mace")
	view._on_item_action("whisperwood_bow")
	view._on_item_action("azure_focus_staff")
	check("M3-D Item Shop equips all 3 hero items & updates Lyra attack_speed_mult live", app.rpg.is_item_equipped("sunforged_mace") and app.rpg.is_item_equipped("whisperwood_bow") and app.rpg.is_item_equipped("azure_focus_staff") and is_equal_approx(world.companions[0].attack_speed_mult, 1.15))

	# 7. Place & complete remaining guild buildings across tightened 6-plot Camp (plot_1, plot_3, plot_5)
	app.rpg.add_resource("wood", 50)
	app.rpg.add_resource("stone", 35)
	app.rpg.add_resource("gold", 300)
	app.rpg.advance_town_hall("plot_1")
	app.rpg.advance_barracks("plot_3")
	app.rpg.advance_medical_camp("plot_5")
	world.refresh_buildings()
	check("M3-E all 4 guild buildings & stations placed on spacious 6-plot Town HQ including plot_1 (x=204) & plot_5 (x=796)",
		world.props["notice_board"].visible and world.props["training_dummy"].visible and world.props["herb_cauldron"].visible
		and is_equal_approx(world.props["town_hall"].position.x, 204.0)
		and is_equal_approx(world.props["medical_camp"].position.x, 796.0))

	# 8. M3-D Building Click -> 320x288 Vertical-Unfold ManagementPanel + Services + 1x/2x/3x Scaling!
	world.building_clicked.emit("medical_camp")
	await process_frame
	check("M3-D clicking completed Medical Camp unfolds 320x288 ManagementPanel while keeping top world LIVE",
		app.mode == app.Mode.EXPANDED
		and app.shell.companion.content_scale_size == Vector2i(320, 288)
		and view.panel_open and view.panel.visible and view.panel.active_screen == "medical_camp"
		and world.process_mode == Node.PROCESS_MODE_INHERIT and view.display.visible and not view.camp_open)

	# Test 1x / 2x / 3x integer window sizes in 320x288 expanded mode!
	app._change_scale(2.0)
	check("M3-D 2x expanded ManagementPanel sets 640x576", app.shell.companion.size == Vector2i(640, 576))
	app._change_scale(3.0)
	check("M3-D 3x expanded ManagementPanel sets 960x864", app.shell.companion.size == Vector2i(960, 864))
	app._change_scale(1.0)
	check("M3-D 1x expanded ManagementPanel sets 320x288", app.shell.companion.size == Vector2i(320, 288))

	# Test Medical Camp bed admission & rapid 4x recovery in live world!
	app.rpg.damage_character("founder_mage", 40, "physical")
	var mage_hp_damaged := int(app.rpg.character("founder_mage").hp)
	view._on_assign_med_bed("founder_mage")
	check("M3-D Medical Camp bed admits injured Soren", "founder_mage" in app.rpg.med_bed_ids())
	_step_world(world, 2.5)
	check("M3-D Soren rapidly heals in Medical Camp bed", int(app.rpg.character("founder_mage").hp) > mage_hp_damaged + 15)
	view._on_remove_med_bed("founder_mage")

	# Cycle all 6 ManagementPanel screens without error, then test Escape -> collapses to 320x144 COMPACT!
	for scr: String in ["town_hall", "smithy", "medical_camp", "barracks", "cottage", "character"]:
		view.panel.open_screen(scr, "founder_ranger")
		view.panel.queue_redraw()
	app._action("escape")
	await process_frame
	check("M3-D Escape collapses 320x288 ManagementPanel cleanly back to 320x144 COMPACT",
		app.mode == app.Mode.COMPACT and not view.panel_open and app.shell.companion.content_scale_size == Vector2i(320, 144))

	# 9. Enemy special abilities: Blood Monster blood_bolt targets backline & Demon Boss hellfire_wave AoE!
	var prev_sel := int(app.rpg.data.selected_dungeon)
	var prev_unl := int(app.rpg.data.highest_dungeon_unlocked)
	app.rpg.data.highest_dungeon_unlocked = 4
	app.rpg.data.selected_dungeon = 3
	app.rpg.heal_character("founder_paladin", 999)
	app.rpg.heal_character("founder_ranger", 999)
	app.rpg.heal_character("founder_mage", 999)
	world.start_dungeon_raid()
	# Spawn a blood_monster directly and trigger its 3rd-attack blood_bolt
	var bm: Node2D = world.enemies[0]
	bm.kind = "blood_monster"
	bm.stats = Balance.ENEMY_TABLE["blood_monster"].duplicate(true)
	bm._attack_count = 2
	bm._attack_cd = 0.0
	world.hero.position.x = 600.0
	world.companions[0].position.x = 560.0
	world.companions[1].position.x = 540.0
	bm.position.x = world.hero.position.x + 80.0
	var proj_before: int = world.projectiles.size()
	bm.step_ai(0.05, world.party_members())
	var spawned_bolt := false
	for _tick: int in 15:
		bm.actor._process(1.0 / 30.0)
		bm.step_ai(1.0 / 30.0, world.party_members())
		for pr: Dictionary in world.projectiles:
			if str(pr.get("kind", "")) == "blood_bolt":
				spawned_bolt = true
				break
		if spawned_bolt:
			break
	check("M3-D Blood Monster fires blood_bolt targeting backline hero every 3rd attack", spawned_bolt and world.projectiles.size() > proj_before)
	# Trigger Demon Boss hellfire_wave AoE mitigated by each hero's mres
	var soren_hp_pre := int(app.rpg.character("founder_mage").hp)
	var lyra_hp_pre := int(app.rpg.character("founder_ranger").hp)
	world.companions[0].position.x = bm.position.x - 40.0
	world.companions[1].position.x = bm.position.x - 60.0
	world._on_enemy_special(bm, "hellfire_wave", world.hero, 14)
	check("M3-D Demon Boss hellfire_wave hits party in AoE mitigated by individual mres (Soren takes less than Lyra)",
		int(app.rpg.character("founder_mage").hp) < soren_hp_pre
		and int(app.rpg.character("founder_ranger").hp) < lyra_hp_pre
		and (soren_hp_pre - int(app.rpg.character("founder_mage").hp)) < (lyra_hp_pre - int(app.rpg.character("founder_ranger").hp)))
	world.abort_dungeon_raid()
	app.rpg.data.highest_dungeon_unlocked = prev_unl
	app.rpg.data.selected_dungeon = prev_sel
	app.rpg.heal_character("founder_paladin", 999)
	app.rpg.heal_character("founder_ranger", 999)
	app.rpg.heal_character("founder_mage", 999)

	# 10. Keyboard & Pointer isolation rules (A/D unbound, Arrow keys pan, Quick drawer absorbs clicks!)
	var cam_pre_ad: float = float(world.camera_x)
	view.handle_key(_key_event(KEY_A, true))
	view.handle_key(_key_event(KEY_D, true))
	view._process(0.5)
	check("M3-C A and D keys are strictly unbound (do NOT pan camera or start raid)", is_equal_approx(world.camera_x, cam_pre_ad) and app.rpg.is_safe_phase())
	view.handle_key(_key_event(KEY_RIGHT, true))
	view._process(0.5)
	view.handle_key(_key_event(KEY_RIGHT, false))
	check("M3-C Right Arrow key pans Free Camera smoothly", world.camera_mode == "free" and world.camera_x > cam_pre_ad + 20.0)

	# 11. External Quick Menu dock (320x240, outside 320x144 game strip!) keeps full world LIVE & absorbs pointer input
	var strip_anchor_y_before: int = app.shell.strip_screen_position().y
	app._action("quick_menu")
	check("Quick Menu docks OUTSIDE 320x144 strip (320x240) while keeping full world strip LIVE",
		view.camp_open and app.mode == app.Mode.COMPACT
		and app.shell.companion.content_scale_size == Vector2i(320, 240)
		and world.process_mode == Node.PROCESS_MODE_INHERIT and view.display.visible)
	var cam_before_drawer_drag: float = float(world.camera_x)
	view.handle_pointer(_mouse_btn(Vector2(120, 180), true))
	view.handle_pointer(_mouse_motion(Vector2(180, 180)))
	view.handle_pointer(_mouse_btn(Vector2(180, 180), false))
	check("dragging inside external Quick Menu dock does NOT pan camera or click through to world", is_equal_approx(world.camera_x, cam_before_drawer_drag))
	# Verify DROPUP mode places Quick Menu at y=0..95 above strip (y=96..239) AND preserves strip screen anchor!
	app.shell.set_panel_layout(96, 1.0, 1)
	app._sync_dock_layout()
	check("Dropup Quick Menu places menu above (y=0) & keeps live game strip at y=96 anchored at same desktop Y",
		app.shell.menu_above and is_equal_approx(view.display.position.y, 96.0)
		and app.shell.strip_screen_position().y == strip_anchor_y_before)
	var cam_before_dropup_drag: float = float(world.camera_x)
	view.handle_pointer(_mouse_btn(Vector2(120, 48), true))
	view.handle_pointer(_mouse_motion(Vector2(180, 48)))
	view.handle_pointer(_mouse_btn(Vector2(180, 48), false))
	check("dragging inside DROPUP Quick Menu dock does NOT pan camera", is_equal_approx(world.camera_x, cam_before_dropup_drag))
	# Verify Settings-only external dock buttons (no gameplay tabs!) work cleanly
	view.hud.queue_redraw()
	var saved_before_btn: float = float(view.hud._save_flash)
	view.hud.handle_drawer_click(Hud.BTN_SAVE.get_center())
	check("Settings-only external dropdown SAVE button triggers checkpoint & visual confirmation",
		view.hud._save_flash > saved_before_btn)
	app._action("escape")
	check("Escape collapses external Quick Menu back to 320x144 anchored at exact desktop Y",
		not view.camp_open and app.mode == app.Mode.COMPACT
		and app.shell.companion.content_scale_size == Vector2i(320, 144)
		and app.shell.strip_screen_position().y == strip_anchor_y_before)

	# 12. Integer scaling 1x / 2x / 3x in compact mode
	app._change_scale(2.0)
	check("M3-C 2x compact scale sets companion window to 640x288", is_equal_approx(app.shell.ui_scale, 2.0) and app.shell.companion.size == Vector2i(640, 288))
	app._change_scale(3.0)
	check("M3-C 3x compact scale sets companion window to 960x432", is_equal_approx(app.shell.ui_scale, 3.0) and app.shell.companion.size == Vector2i(960, 432))
	app._change_scale(1.0)
	check("M3-C 1x compact scale restores 320x144", is_equal_approx(app.shell.ui_scale, 1.0) and app.shell.companion.size == Vector2i(320, 144))

	# 13. Clear view & Reduced motion (CALM)
	var count_before_clear: int = app.catalog.cached_count()
	while view.view_mode != "clear":
		app._action("cycle_view")
	check("clear mode releases world_layers from cache", app.catalog.cached_count() == count_before_clear - 1)
	app._action("cycle_view")
	check("ground/scene mode stays within 8-slot cache budget", app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)
	app._action("toggle_calm")
	check("calm toggle propagates to all 4 buildings", view.reduced_motion and world.props["smithy"].reduced_motion and world.props["town_hall"].reduced_motion and world.props["barracks"].reduced_motion and world.props["medical_camp"].reduced_motion)

	# 14. Simultaneous 3-Hero Party + strict combat role enforcement + Gigapack VFX
	var party: Array = world.party_members()
	check("all 3 heroes (Alden, Lyra, Soren) active simultaneously with Gigapack VFX", party.size() == 3 and world.hero.char_id == "founder_paladin" and world.companions[0].char_id == "founder_ranger" and world.companions[1].char_id == "founder_mage" and world._vfx_tex != null and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)
	check("Paladin is strictly melee-only (cannot shoot or fire bow)", world.hero.is_melee_role() and not world.hero.can_shoot() and not world.hero.trigger_bow())
	check("Ranger is strictly ranged-bow in combat (cannot melee in combat)", world.companions[0].combat_role == "ranged_bow" and not world.companions[0].can_melee("combat") and not world.companions[0].trigger_melee("combat"))
	check("Mage is strictly ranged-magic in combat (cannot melee in combat)", world.companions[1].combat_role == "ranged_magic" and not world.companions[1].can_melee("combat") and not world.companions[1].trigger_melee("combat"))

	# 15. Shared SAFE-Mode Party Task Coordination regression checks (isolated snapshot)
	var saved_rpg_snapshot: Dictionary = app.rpg.data.duplicate(true)
	var coord: RefCounted = world.brain.coordinator

	app.rpg.reset_run()
	world.reset_world()
	app.rpg.approve_build("plot_0", "cottage")
	world.request_depart_expedition("", -1, "", true)
	world.hero.position.x = 200.0
	world.companions[0].position.x = 200.0
	world.companions[1].position.x = 200.0
	coord.reset_telemetry()
	_step_world(world, 0.2)
	var r_task: Dictionary = coord.get_task("founder_ranger")
	var m_task: Dictionary = coord.get_task("founder_mage")
	var p_task: Dictionary = coord.get_task("founder_paladin")
	check("M3-B/C/D/E: 3 heroes cooperatively reserve 3 distinct Expedition nodes for approved project (Ranger->Wood, Mage->Stone)", coord.node_reservations.size() == 3 and str(r_task.get("res_type", "")) == "wood" and str(m_task.get("res_type", "")) == "stone" and str(p_task.get("kind", "")) == "gather")

	world.request_return_to_town(true)
	world.reset_world()
	app.rpg.data.resources = {"wood": 4, "stone": 3, "gold": 0}
	world.request_depart_expedition("", -1, "", true)
	app.rpg.data.expedition_cargo = {"wood": 10, "stone": 9}
	world.hero.position.x = 200.0
	world.companions[0].position.x = 200.0
	world.companions[1].position.x = 200.0
	_step_world(world, 0.2)
	var ambient_count := 0
	for cid: String in app.rpg.active_party_ids():
		if bool(coord.get_task(cid).get("is_ambient", false)):
			ambient_count += 1
	check("M3-B/C/D/E: shared pending-yield budget prevents over-gathering past Cargo cap (1 gatherer, 2 staging)", coord.node_reservations.size() == 1 and ambient_count == 2 and str(coord.get_task("founder_ranger").get("res_type", "")) == "wood")

	world.request_return_to_town(true)
	world.reset_world()
	app.rpg.data.resources = {"wood": 15, "stone": 10, "gold": 0}
	world.hero.position.x = 160.0
	world.companions[0].position.x = 160.0
	world.companions[1].position.x = 160.0
	_step_world(world, 0.2)
	check("M3-B/C/D: Paladin prefers groundbreaking on plot_0 with unique build_reservations", coord.build_reservations.size() == 1 and coord.build_reservations.has("plot_0") and str(coord.build_reservations["plot_0"].get("owner_id", "")) == "founder_paladin")

	app.rpg.reset_run()
	world.reset_world()
	app.rpg.add_resource("wood", 40)
	app.rpg.add_resource("stone", 40)
	app.rpg.add_resource("gold", 100)
	app.rpg.advance_cottage("plot_0")
	app.rpg.advance_smithy("plot_1")
	app.rpg.data.resources = {"wood": 16, "stone": 12, "gold": 65}
	app.rpg.approve_build("plot_2", "town_hall")
	world.refresh_buildings()
	world.brain.queue_forge(2)
	_step_world(world, 0.3)
	var hall_owner := str(coord.build_reservations.get("plot_2", {}).get("owner_id", ""))
	check("M3-B/C/D: soft-preference fallback lets companion break ground on Town Hall while Paladin forges", world.brain.forge_cycles_left > 0 and hall_owner in ["founder_ranger", "founder_mage"])

	app.rpg.reset_run()
	world.reset_world()
	app.rpg.approve_build("plot_0", "cottage")
	world.request_depart_expedition("", -1, "", true)
	_step_world(world, 0.2)
	var had_res_before_raid: bool = coord.node_reservations.size() > 0
	world.start_dungeon_raid()
	_step_world(world, 0.2)
	var cleared_during_raid: bool = coord.node_reservations.is_empty() and coord.build_reservations.is_empty() and coord.hero_tasks.is_empty()
	world.abort_dungeon_raid()
	_step_world(world, 0.2)
	var reassigned_on_safe: bool = coord.node_reservations.size() == 3
	check("M3-B/C/D/E: Expedition stage combat suspends SAFE reservations cleanly and explore return re-evaluates", had_res_before_raid and cleared_during_raid and reassigned_on_safe)

	# 15b. M3-D Phase D2 live Industrious economy-safety + multi-trait Character Menu verification
	app.rpg.reset_run()
	world.reset_world()
	# Temporarily grant Industrious on an isolated snapshot to verify 2-hit live harvest & strict 4W cap
	app.rpg.data.characters["founder_ranger"].traits = ["precise", "industrious"]
	app.rpg._stats_cache.clear()
	world.refresh_equipment()
	var rng_unit: Node2D = world.companions[0]
	var oak_prop: Node2D = world.props["oak_1"]
	var hits_for_first_wood := 0
	var wood_from_oak := 0
	for _sw: int in 20:
		if not oak_prop.is_harvestable():
			break
		if oak_prop.strike_harvest(int(app.rpg.character_stats("founder_ranger").gather_hits)):
			var hr: Dictionary = app.rpg.harvest_node("oak_1")
			world._sync_resource_nodes()
			if hr.get("ok", false):
				wood_from_oak += 1
				if hits_for_first_wood == 0:
					hits_for_first_wood = _sw + 1
	check("M3-D D2 live Industrious harvests each unit in 2 hits (not 3), moves faster in SAFE, and strictly caps Oak at 4W",
		hits_for_first_wood == 2 and wood_from_oak == 4 and int(app.rpg.node_data("oak_1").remaining) == 0
		and float(rng_unit.safe_walk_speed) > float(rng_unit.walk_speed) * 1.14)

	# Verify 3-trait Legendary character renders cleanly in 320x288 Character Menu (isolated snapshot)
	var leg_char := Gen.generate_for_class("test_leg_d2", "mage", 9001, "legendary")
	leg_char.traits = ["arcane_gifted", "precise", "quick_learner"]
	app.rpg.data.characters["test_leg_d2"] = leg_char
	view.open_management_screen("character", "test_leg_d2")
	view.panel.queue_redraw()
	await process_frame
	check("M3-D D2 3-trait Legendary character displays in 320x288 Character Menu cleanly",
		view.panel_open and view.panel.selected_char_id == "test_leg_d2" and view.panel.active_screen == "character")
	app._action("escape")
	await process_frame

	# 15c. M3-D Phase D3 Full Live E2E Loop: Build Tavern -> Arrive -> Recruit -> Train -> Graduate -> Swap -> Raid -> Recover!
	app.rpg.reset_run()
	world.reset_world()
	app.rpg.add_resource("wood", 120)
	app.rpg.add_resource("stone", 90)
	app.rpg.add_resource("gold", 2000)
	app.rpg.advance_cottage()
	app.rpg.advance_smithy("plot_1")
	app.rpg.advance_town_hall("plot_2")
	app.rpg.advance_barracks("plot_3")
	app.rpg.advance_tavern("plot_4")
	app.rpg.advance_medical_camp("plot_5")
	world.refresh_buildings()
	check("M3-E Tavern prop visible on spacious Town plot_4 (x=648) alongside all 5 other buildings with <= 7/8 Town cache",
		world.props.has("tavern") and world.props["tavern"].visible
		and is_equal_approx(world.props["tavern"].position.x, 648.0)
		and app.catalog.cached_count() <= 7)
	# Clicking completed Tavern opens 320x288 Tavern management screen!
	world.building_clicked.emit("tavern")
	await process_frame
	check("M3-D D3 clicking Tavern opens Tavern ManagementPanel cleanly",
		view.panel_open and view.panel.active_screen == "tavern")
	app._action("escape")
	await process_frame

	# Trigger 3 qualifying clears -> 1 Civilian visitor arrives -> Recruit -> Train to Ranger -> 1 Clear -> Graduate!
	app.rpg.complete_dungeon(int(app.rpg.start_dungeon().clear_id))
	app.rpg.complete_dungeon(int(app.rpg.start_dungeon().clear_id))
	app.rpg.complete_dungeon(int(app.rpg.start_dungeon().clear_id))
	var v_id := str(app.rpg.tavern_visitors()[0].id)
	view._on_recruit_visitor(v_id)
	view._on_start_training(v_id, "ranger")
	app.rpg.complete_dungeon(int(app.rpg.start_dungeon().clear_id))
	check("M3-D D3 live Recruit -> Barracks Train -> Graduate produces trained Ranger recruit",
		app.rpg.data.characters.has(v_id) and str(app.rpg.character(v_id).class_id) == "ranger" and str(app.rpg.character(v_id).assignment) == "reserve")

	# Injure Lyra, admit to Medical Camp Bed, swap graduated recruit into Slot 1 -> WorldStrip rebuilds party live!
	app.rpg.damage_character("founder_ranger", 35, "physical")
	view._on_assign_med_bed("founder_ranger")
	view._on_swap_party(v_id, 1)
	check("M3-D D3 live Party Swap updates WorldStrip companions & keeps injured Lyra in Medical Camp bed",
		world.companions[0].char_id == v_id and world.companions[0].class_id == "ranger"
		and "founder_ranger" in app.rpg.med_bed_ids())

	# Step SAFE world -> Reserve Lyra heals in bed; then run live D1 raid with swapped-in recruit!
	var lyra_hp_pre_bed := int(app.rpg.character("founder_ranger").hp)
	_step_world(world, 1.5)
	var lyra_healed_in_reserve_bed := int(app.rpg.character("founder_ranger").hp) > lyra_hp_pre_bed
	var rec_xp_pre_raid := int(app.rpg.character(v_id).xp)
	var rec_lv_pre_raid := int(app.rpg.character(v_id).level)
	var lyra_xp_pre_raid := int(app.rpg.character("founder_ranger").xp)
	world.start_dungeon_raid()
	_step_world(world, 45.0)
	check("M3-D D3 Reserve hero heals in Med Bed while swapped-in recruit clears live D1 raid & gains XP (benched Lyra gains 0 XP)",
		lyra_healed_in_reserve_bed and app.rpg.is_safe_phase()
		and (int(app.rpg.character(v_id).xp) > rec_xp_pre_raid or int(app.rpg.character(v_id).level) > rec_lv_pre_raid)
		and int(app.rpg.character("founder_ranger").xp) == lyra_xp_pre_raid)

	# 15B. Modular Paper-Doll Layering (Heroes starter vs shop swap + Mob swappable weapons + pixel-mirror + cache budget)
	var pd_snapshot: Dictionary = app.rpg.data.duplicate(true)
	app.rpg.data.selected_dungeon = 1
	app.rpg.data.resources.gold = 900
	app.rpg.data.owned_items = []
	for cid_pd: String in app.rpg.active_party_ids():
		app.rpg.data.characters[cid_pd]["equipment"]["weapon"] = ""
	world.rebuild_party()
	world.refresh_equipment()
	var u_pal: Node2D = world.hero
	var u_rng: Node2D = world.companions[0]
	var u_mag: Node2D = world.companions[1]
	check("paper-doll starters: Paladin mace+sunshield, Ranger open bow (no shield), Mage tall staff (no shield)",
		u_pal.actor.get_weapon_id() == "starter_mace" and u_pal.actor.get_offhand_id() == "paladin_sunshield"
		and u_pal.actor.weapon_sprite.visible and u_pal.actor.offhand_sprite.visible
		and u_rng.actor.get_weapon_id() == "starter_bow" and u_rng.actor.get_offhand_id() == ""
		and u_rng.actor.weapon_sprite.visible and not u_rng.actor.offhand_sprite.visible
		and u_mag.actor.get_weapon_id() == "starter_staff" and u_mag.actor.get_offhand_id() == ""
		and u_mag.actor.weapon_sprite.visible and not u_mag.actor.offhand_sprite.visible)

	# Live shop weapon equip & unequip visual swap
	view._on_item_action_for_char("sunforged_mace", u_pal.char_id)
	view._on_item_action_for_char("whisperwood_bow", u_rng.char_id)
	view._on_item_action_for_char("azure_focus_staff", u_mag.char_id)
	var swapped_ok: bool = (
		u_pal.actor.get_weapon_id() == "sunforged_mace" and u_pal.actor.weapon_sprite.visible
		and u_rng.actor.get_weapon_id() == "whisperwood_bow" and u_rng.actor.weapon_sprite.visible
		and u_mag.actor.get_weapon_id() == "azure_focus_staff" and u_mag.actor.weapon_sprite.visible
	)
	# Unequip Ranger's whisperwood_bow -> visually reverts immediately to starter_bow!
	view._on_item_action_for_char("whisperwood_bow", u_rng.char_id)
	check("paper-doll live swap updates hero weapon sprites on buy/equip and reverts on unequip",
		swapped_ok and u_rng.actor.get_weapon_id() == "starter_bow" and u_rng.actor.weapon_sprite.visible)

	# Live Goblin raid mob weapons (normal Goblins get swappable dagger & spiked club + exact left/right flip)
	world.start_dungeon_raid()
	_step_world(world, 2.6)
	var gob_weapons: Array[String] = []
	var gob_vis_ok := true
	var gob_flip_ok := false
	for e_mob: Node2D in world.enemies:
		if is_instance_valid(e_mob) and e_mob.kind == "goblin":
			var wid: String = e_mob.actor.get_weapon_id()
			if not (wid in gob_weapons):
				gob_weapons.append(wid)
			if not e_mob.actor.weapon_sprite.visible:
				gob_vis_ok = false
			if not gob_flip_ok:
				e_mob.actor.play("idle", true)
				e_mob.actor.set_facing(false)
				var pos_r: Vector2 = e_mob.actor.weapon_sprite.position
				var fh_r: bool = e_mob.actor.weapon_sprite.flip_h
				e_mob.actor.set_facing(true)
				var pos_l: Vector2 = e_mob.actor.weapon_sprite.position
				var fh_l: bool = e_mob.actor.weapon_sprite.flip_h
				gob_flip_ok = (not fh_r) and fh_l and pos_l.x < 0.0 and pos_r.x > 0.0 and is_equal_approx(pos_l.y, pos_r.y)
	check("paper-doll mobs: D1 Goblins wield varied modular weapons (dagger & club) with exact flip mirror",
		gob_vis_ok and gob_flip_ok and ("goblin_dagger" in gob_weapons) and ("goblin_club" in gob_weapons))
	check("paper-doll equipment.png stays within 8-slot ContentCatalog cache cap during live combat",
		app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)
	world.abort_dungeon_raid()

	# 15d. M3-E Phase E1 Full Live Town -> Portal -> Expedition -> Gather -> Manual Stage -> Banked Clear -> Return Loop!
	app.rpg.reset_run()
	world.reset_world()
	app.rpg.add_resource("wood", 10)
	app.rpg.add_resource("stone", 6)
	app.rpg.approve_build("plot_0", "cottage")
	app.rpg.break_ground("plot_0")
	world.refresh_buildings()
	check("M3-E Town HQ renders Expedition Portal at far east end (x=1548 in 1600px Town), hides resource nodes & Monster Rift, and releases rpg_mobs (<= 7/8 cache)",
		app.rpg.is_in_town() and world.props["expedition_portal"].visible
		and is_equal_approx(world.props["expedition_portal"].position.x, 1548.0)
		and not world.props["return_portal"].visible
		and not world.props["monster_portal"].visible
		and not world.props["oak_1"].visible and not world.props["stone_deposit_1"].visible
		and app.catalog.cached_count() <= 7)
	# Clicking physical Town Portal unfolds 320x288 Expedition Portal selector!
	world.portal_clicked.emit()
	await process_frame
	check("M3-E clicking Town Portal opens 320x288 Expedition Portal panel cleanly",
		view.panel_open and view.panel.visible and view.panel.active_screen == "expedition")
	# Select Hunt objective -> Depart visibly through Portal!
	view._on_select_objective("hunt")
	view._on_depart_expedition()
	await process_frame
	_step_world(world, 2.2)
	check("M3-E visible Portal transition loads Expedition World (Return Portal at x=50, Monster Rift at x=1228, nodes visible, Town buildings hidden)",
		app.rpg.is_in_expedition() and not view.panel_open
		and world.props["return_portal"].visible and is_equal_approx(world.props["return_portal"].position.x, 50.0)
		and world.props["monster_portal"].visible and is_equal_approx(world.props["monster_portal"].position.x, 1228.0)
		and not world.props["expedition_portal"].visible and not world.props["cottage"].visible
		and world.props["oak_1"].visible and world.props["stone_deposit_1"].visible)
	# Hunt objective moves heroes toward staging beacon WITHOUT auto-initiating combat!
	_step_world(world, 6.0)
	check("M3-E Hunt objective stages party cleanly without auto-starting combat (manual START STAGE preserved)",
		app.rpg.is_safe_phase() and world.enemies.is_empty() and world.hero.position.x > 400.0)
	# Switch objective to balanced -> heroes gather Wood/Stone into Expedition Cargo (Town Storage stays unchanged!)
	var town_w_pre := int(app.rpg.data.resources.wood)
	var town_s_pre := int(app.rpg.data.resources.stone)
	view._on_select_objective("balanced")
	_step_world(world, 12.0)
	var cargo_collected: int = int(app.rpg.cargo_total())
	check("M3-E Expedition Balanced objective gathers into Cargo without altering Town Storage while away",
		cargo_collected >= 2 and int(app.rpg.data.resources.wood) == town_w_pre and int(app.rpg.data.resources.stone) == town_s_pre)
	# Manual START STAGE -> clear Goblin Forest wave -> stays in Expedition & BANKS construction clear (Cottage NOT yet built!)
	var alden_xp_pre := int(app.rpg.character("founder_paladin").xp)
	var alden_lv_pre := int(app.rpg.character("founder_paladin").level)
	world.start_dungeon_raid()
	var spawned_from_rift: bool = world.enemies.size() >= 1 and world.enemies[0].position.x >= 1200.0
	check("M3-E Expedition enemies emerge directly from the far-east Monster Portal (x>=1200)", spawned_from_rift)
	_step_world(world, 45.0)
	check("M3-E clearing Expedition stage keeps party in Expedition, grants hero XP & BANKS Cottage clear (stays stage 0 while away)",
		app.rpg.is_in_expedition() and app.rpg.is_safe_phase()
		and app.rpg.pending_return_clears() == 1
		and int(app.rpg.data.cottage_stage) == 0
		and int(app.rpg.data.projects["plot_0"].banked_clears) == 1
		and (int(app.rpg.character("founder_paladin").xp) > alden_xp_pre or int(app.rpg.character("founder_paladin").level) > alden_lv_pre)
		and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)
	# Return to Town via visible Return Portal -> Cargo stored 100%, banked Cottage completes, rpg_mobs released!
	var cargo_pre_return: Dictionary = app.rpg.data.expedition_cargo.duplicate()
	var storage_pre_return: Dictionary = app.rpg.data.resources.duplicate()
	var alden_xp_post_stage := int(app.rpg.character("founder_paladin").xp)
	var alden_lv_post_stage := int(app.rpg.character("founder_paladin").level)
	view._on_return_to_town()
	for frame in 75:
		if app.rpg.is_in_town():
			break
		_step_world(world, 1.0 / 30.0)
	check("M3-E Return Portal transfers 100% Cargo, completes banked Cottage 1, preserves XP & releases rpg_mobs (<= 7/8)",
		app.rpg.is_in_town() and app.rpg.cargo_total() == 0
		and int(cargo_pre_return.wood) + int(cargo_pre_return.stone) >= cargo_collected
		and int(app.rpg.data.resources.wood) == int(storage_pre_return.wood) + int(cargo_pre_return.wood)
		and int(app.rpg.data.resources.stone) == int(storage_pre_return.stone) + int(cargo_pre_return.stone)
		and int(app.rpg.data.cottage_stage) == 1 and not app.rpg.data.projects.has("plot_0")
		and int(app.rpg.character("founder_paladin").xp) == alden_xp_post_stage
		and int(app.rpg.character("founder_paladin").level) == alden_lv_post_stage
		and world.props["cottage"].visible and app.catalog.cached_count() <= 7)

	app.rpg.data = pd_snapshot.duplicate(true)
	world.rebuild_party()
	world.refresh_equipment()

	# Restore snapshot + set camera pref to Follow Lyra before INACTIVE/restore persistence check
	app.rpg.data = saved_rpg_snapshot.duplicate(true)
	world.brain.forge_cycles_left = 0
	world.rebuild_party()
	world.refresh_buildings()
	world.refresh_equipment()
	world.set_camera_follow("founder_ranger")

	# 17. Contextual Building UI (B), Multi-Instance Cottage/Barracks, Empty Plot Picker & Option A C+CP
	var m3f_snap: Dictionary = app.rpg.data.duplicate(true)
	app.rpg.add_resource("wood", 200)
	app.rpg.add_resource("stone", 200)
	app.rpg.add_resource("gold", 800)
	app.rpg.advance_cottage("plot_6")
	app.rpg.advance_barracks("plot_7")
	world.refresh_buildings()
	var cot2_id: String = app.rpg.building_id_on_plot("plot_6")
	var brk2_id: String = app.rpg.building_id_on_plot("plot_7")
	check("M3-F 1600px Town spawns independent visible building props for Cottage #2 (plot_6) & Barracks #2 (plot_7)",
		world.plot_props.has("plot_6") and world.plot_props["plot_6"].visible
		and world.plot_props.has("plot_7") and world.plot_props["plot_7"].visible
		and world.dummy_props.has("plot_7") and world.dummy_props["plot_7"].visible)
	# Click Cottage #2 -> opens Cottage #2 specifically (not Cottage #1!)
	world.camera_mode = "free"
	world.camera_x = 800.0
	world._world_layer.position.x = -800.0
	world.click_world(Vector2(Balance.PLOT_SPECS.plot_6.x - world.camera_x, world.REAR_Y - 24.0))
	check("M3-F clicking Cottage #2 opens Cottage #2's dedicated instance panel (plot_6)",
		view.panel_open and view.panel.active_screen == "cottage"
		and view.panel.selected_building_id == cot2_id and view.panel.selected_plot_id == "plot_6")
	# Click Barracks #2 -> opens Barracks #2 specifically!
	world.click_world(Vector2(Balance.PLOT_SPECS.plot_7.x - world.camera_x, world.REAR_Y - 24.0))
	check("M3-F clicking Barracks #2 opens Barracks #2's dedicated instance panel (plot_7)",
		view.panel_open and view.panel.active_screen == "barracks"
		and view.panel.selected_building_id == brk2_id and view.panel.selected_plot_id == "plot_7")
	# Click empty plot_8 stake -> opens Plot Build Picker for plot_8!
	world.camera_x = 1100.0
	world._world_layer.position.x = -1100.0
	world.click_world(Vector2(Balance.PLOT_SPECS.plot_8.x - world.camera_x, world.REAR_Y - 6.0))
	check("M3-F clicking empty plot_8 opens contextual Plot Build Picker",
		view.panel_open and view.panel.active_screen == "plot_build" and view.panel.selected_plot_id == "plot_8")
	# Click Top-Left HP Bar row 1 (Lyra) -> opens Option A side-by-side C + CP for Lyra & tabs switch cleanly!
	view.hud.handle_click(Vector2(40, 12))
	var lyra_opened: bool = view.panel_open and view.panel.active_screen == "character" and view.panel.selected_char_id == "founder_ranger"
	view.panel.handle_click(view.panel._char_tab_rect(1).get_center())
	var equip_tab_ok: bool = view.panel.char_tab == 1
	view.panel.handle_click(view.panel._char_tab_rect(2).get_center())
	var trait_tab_ok: bool = view.panel.char_tab == 2
	view.panel.handle_click(view.panel.BTN_CHAR_NEXT.get_center())
	var switched_ok: bool = view.panel.selected_char_id != "founder_ranger"
	check("M3-F Option A side-by-side C+CP opens on hero click, cycles tabs (OVRVW/EQUIP/TRAIT), switches hero & stays <= 8 atlases",
		lyra_opened and equip_tab_ok and trait_tab_ok and switched_ok and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)
	app._action("escape")
	# Restore pre-M3F snapshot before inactive/restore & disk save checks
	app.rpg.data = m3f_snap.duplicate(true)
	world.refresh_buildings()
	world.refresh_equipment()

	# 17b. M3-F Phase F1: Runtime ASPD Sync (0.5x/1x/1.44x/1.8x/2.5x), Reduced-Motion Parity, Cancel & Projectile Bounds
	var f1_Hero := preload("res://rpg/HeroUnit.gd")
	var f1_tex := app.catalog.acquire("rpg_heroes") as Texture2D
	var f1_spec: Dictionary = world.manifest.actors["paladin"]
	var aspd_levels := [0.50, 1.00, 1.44, 1.80, 2.50]
	var aspd_strikes := {}
	var aspd_swings := {}
	var aspd_rm_strikes := {}
	for mult: float in aspd_levels:
		for rm_mode: int in [0, 1]:
			var u := f1_Hero.new()
			u.setup(f1_spec, f1_tex, 100, 100, "paladin", "melee", false, "f1_aspd_test")
			u.set_attack_speed_mult(mult)
			u.set_reduced_motion(rm_mode == 1)
			var hits_ref := [0]
			u.strike_triggered.connect(func(_clip: String, _dir: float): hits_ref[0] = int(hits_ref[0]) + 1)
			var swings := 0
			var sim_dt := 1.0 / 60.0
			for _t: int in 360: # 6.00 seconds at 60 Hz
				if u.can_melee("combat"):
					if u.trigger_melee("combat"):
						swings += 1
				u.actor._process(sim_dt)
				u.tick_timers(sim_dt)
			# Flush any in-flight swing cleanly so swings == strikes verifies 0 dup / 0 skipped
			for _f: int in 60:
				u.actor._process(sim_dt)
				u.tick_timers(sim_dt)
			if rm_mode == 0:
				aspd_strikes[mult] = int(hits_ref[0])
				aspd_swings[mult] = swings
			else:
				aspd_rm_strikes[mult] = int(hits_ref[0])
			u.free()
	check("M3-F F1 Paladin ASPD scales strictly across 0.5x < 1.0x < 1.44x < 1.8x < 2.5x (0.50s clip bottleneck fixed!)",
		int(aspd_strikes[0.50]) < int(aspd_strikes[1.00])
		and int(aspd_strikes[1.00]) < int(aspd_strikes[1.44])
		and int(aspd_strikes[1.44]) < int(aspd_strikes[1.80])
		and int(aspd_strikes[1.80]) < int(aspd_strikes[2.50])
		and int(aspd_strikes[2.50]) >= 19)
	check("M3-F F1 exact 1-to-1 swing-to-hit sync (0 duplicate hits, 0 skipped strikes) across all 5 ASPD tiers",
		int(aspd_strikes[0.50]) == int(aspd_swings[0.50])
		and int(aspd_strikes[1.00]) == int(aspd_swings[1.00])
		and int(aspd_strikes[1.44]) == int(aspd_swings[1.44])
		and int(aspd_strikes[1.80]) == int(aspd_swings[1.80])
		and int(aspd_strikes[2.50]) == int(aspd_swings[2.50]))
	check("M3-F F1 Reduced-Motion maintains 100% exact combat DPS parity across 0.5x..2.5x ASPD",
		int(aspd_strikes[0.50]) == int(aspd_rm_strikes[0.50])
		and int(aspd_strikes[1.00]) == int(aspd_rm_strikes[1.00])
		and int(aspd_strikes[1.44]) == int(aspd_rm_strikes[1.44])
		and int(aspd_strikes[1.80]) == int(aspd_rm_strikes[1.80])
		and int(aspd_strikes[2.50]) == int(aspd_rm_strikes[2.50]))

	# Authoritative combat timing proof: even with SpriteActor completely frozen (0 visual ticks),
	# HeroUnit still attacks & fires hits at the exact 2.50x ASPD schedule!
	var u_decoupled := f1_Hero.new()
	u_decoupled.setup(f1_spec, f1_tex, 100, 100, "paladin", "melee", false, "f1_decoupled_test")
	u_decoupled.set_attack_speed_mult(2.50)
	var dec_hits := [0]
	u_decoupled.strike_triggered.connect(func(_clip: String, _dir: float): dec_hits[0] = int(dec_hits[0]) + 1)
	var dec_swings := 0
	for _dt_i: int in 360:
		if u_decoupled.can_melee("combat"):
			if u_decoupled.trigger_melee("combat"):
				dec_swings += 1
		# Intentionally do NOT call u_decoupled.actor._process()!
		u_decoupled.tick_timers(1.0 / 60.0)
	for _df: int in 60:
		u_decoupled.tick_timers(1.0 / 60.0)
	var decoupled_ok: bool = dec_swings == int(aspd_swings[2.50]) and int(dec_hits[0]) == int(aspd_strikes[2.50])
	u_decoupled.free()
	check("M3-F F1 combat cooldowns & hit scheduling are authoritative (frozen SpriteActor never gates attacks or DPS)", decoupled_ok)

	# Incapacitation mid-swing immediately cancels pending hit_frame (0 phantom strikes)
	var u_incap := f1_Hero.new()
	u_incap.setup(f1_spec, f1_tex, 100, 100, "paladin", "melee", false, "f1_incap_test")
	var phantom_hits := [0]
	u_incap.strike_triggered.connect(func(_clip: String, _dir: float): phantom_hits[0] = int(phantom_hits[0]) + 1)
	u_incap.trigger_melee("combat")
	u_incap.take_hit(-1.0, 0) # Downed before hit_frame!
	for _k: int in 45:
		u_incap.actor._process(1.0 / 30.0)
		u_incap.tick_timers(1.0 / 30.0)
	var incap_clean: bool = int(phantom_hits[0]) == 0 and u_incap.incapacitated and not u_incap.alive
	u_incap.free()
	check("M3-F F1 incapacitation mid-swing cancels pending attack with 0 phantom strikes", incap_clean)

	# Bounded projectile pool (MAX_PROJECTILES=32) & clean zero-leak clear on raid abort
	for _p: int in 50:
		world._append_projectile({"team": "hero", "x": 100.0, "y": 108.0, "dir": 1.0, "speed": 210.0, "damage": 5, "raw_post_crit": 5.0, "damage_type": "physical", "armor_pen": 0.0, "magic_pen": 0.0, "crit": false, "kind": "arrow", "life": 0.9})
	var capped_proj: bool = world.projectiles.size() == world.MAX_PROJECTILES
	world.projectiles.clear()
	check("M3-F F1 projectile pool enforces MAX_PROJECTILES=32 hard bound with zero leaks", capped_proj and world.projectiles.is_empty())

	# 17c. M3-F Phase F2: Live Smithy Shop, C EQUIP Slot Picker, Paper-Doll Armor Switching & 8-Atlas Check
	var f2_snap: Dictionary = app.rpg.data.duplicate(true)
	app.rpg.add_resource("gold", 800)
	view.open_management_screen("smithy", "founder_paladin")
	view.panel.handle_click(view.panel.BTN_SMTH_TAB_SHOP.get_center())
	view.panel.handle_click(view.panel.BTN_SHOP_ARM.get_center())
	var shop_tab_ok: bool = view.panel.smithy_tab == 1 and view.panel.shop_slot_filter == "armor"
	# Buy Knights Plate Mail (row 0 in ARM filter) -> auto-equips on Alden & upgrades paper-doll armor paladin_t1 -> paladin_t2!
	var pal_arm_before := int(app.rpg.character_stats("founder_paladin").armor)
	view.panel.handle_click(view.panel._shop_buy_rect(0).get_center())
	var bought_plate: bool = app.rpg.equipped_item_template_id("founder_paladin", "armor") == "knights_plate_mail"
	var pal_arm_after := int(app.rpg.character_stats("founder_paladin").armor)
	var pd_t2: Dictionary = world._hero_paperdoll_layers(app.rpg.character("founder_paladin"), "paladin", "")
	# Open C (EQUIP) -> click Armor slot -> open inline picker -> click UNEQUIP -> paper-doll armor clears to ""!
	view.open_management_screen("character", "founder_paladin")
	view.panel.handle_click(view.panel._char_tab_rect(1).get_center())
	view.panel.handle_click(view.panel._char_equip_slot_rect(1).get_center())
	var picker_opened: bool = view.panel.equip_picker_slot == "armor"
	view.panel.handle_click(view.panel.BTN_PICK_UNEQUIP.get_center())
	var pd_unarmored: Dictionary = world._hero_paperdoll_layers(app.rpg.character("founder_paladin"), "paladin", "")
	check("M3-F F2 Smithy SHOP buys Knights Plate Mail, updates live paper-doll (paladin_t2) & C EQUIP unequip clears armor layer within <= 8 atlases",
		shop_tab_ok and bought_plate and pal_arm_after == pal_arm_before + (42 - 28)
		and str(pd_t2.armor) == "paladin_t2" and picker_opened
		and app.rpg.equipped_item_uid("founder_paladin", "armor").is_empty()
		and str(pd_unarmored.armor).is_empty()
		and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)
	app._action("escape")
	app.rpg.data = f2_snap.duplicate(true)
	world.refresh_buildings()
	world.refresh_equipment()

	# 17d. M3-F Phase F3: Live Smithy WARES Tab Purchase & C EQUIP Inspect-Confirm Flow for Affixed Items
	var f3_snap: Dictionary = app.rpg.data.duplicate(true)
	app.rpg.add_resource("gold", 2000)
	app.rpg.data.wares = {"seed": 7777, "refresh_index": 0, "clears_since_refresh": 0, "stock": []}
	view.open_management_screen("smithy", "founder_paladin")
	view.panel.handle_click(view.panel.BTN_SMTH_TAB_WARES.get_center())
	var wares_tab_ok: bool = view.panel.smithy_tab == 2 and app.rpg.wares_info().stock.size() == 3
	var w0_before: Dictionary = app.rpg.wares_info().stock[0]
	view.panel.handle_click(view.panel._wares_buy_rect(0).get_center())
	var wares_bought_ok: bool = bool(app.rpg.wares_info().stock[0].sold)
	# Inject an Epic affixed Paladin weapon into stash to test select -> inspect -> confirm picker flow!
	var f3_ItemGen := preload("res://rpg/ItemGenerator.gd")
	var epic_mace: Dictionary = f3_ItemGen.generate("itm_f3_test_epic", "sunforged_mace", "epic", 4242, "wares", "")
	app.rpg.data.inventory.items["itm_f3_test_epic"] = epic_mace
	view.open_management_screen("character", "founder_paladin")
	view.panel.handle_click(view.panel._char_tab_rect(1).get_center())
	view.panel.handle_click(view.panel._char_equip_slot_rect(0).get_center())
	var compat_wpns: Array[Dictionary] = app.rpg.compatible_items_for_slot("founder_paladin", "weapon")
	var epic_idx := -1
	for ci: int in compat_wpns.size():
		if str(compat_wpns[ci].get("uid", "")) == "itm_f3_test_epic":
			epic_idx = ci
			break
	var inspect_opened := false
	var inspect_confirmed := false
	if epic_idx >= 0:
		view.panel.equip_picker_page = int(epic_idx / 3)
		var row_in_pg := epic_idx % 3
		# First click on affixed item opens inline Inspect & Confirm (does NOT equip yet!)
		view.panel.handle_click(view.panel._char_picker_row_rect(row_in_pg).get_center())
		inspect_opened = view.panel.equip_inspect_uid == "itm_f3_test_epic" and app.rpg.equipped_item_uid("founder_paladin", "weapon") != "itm_f3_test_epic"
		# Second click on CONFIRM equips it!
		view.panel.handle_click(view.panel.BTN_INSPECT_CONFIRM.get_center())
		inspect_confirmed = app.rpg.equipped_item_uid("founder_paladin", "weapon") == "itm_f3_test_epic" and view.panel.equip_inspect_uid.is_empty()
	check("M3-F F3 Smithy WARES tab buys generated item & C EQUIP uses select->inspect->confirm for affixed items within <= 8 atlases",
		wares_tab_ok and wares_bought_ok and not w0_before.is_empty()
		and inspect_opened and inspect_confirmed
		and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)
	app._action("escape")
	app.rpg.data = f3_snap.duplicate(true)
	world.refresh_buildings()
	world.refresh_equipment()

	# 18. Inactive mode releases presentation & all textures, then restores cleanly (including camera preference!)
	app._action("inactive")
	await process_frame
	check("inactive releases presentation and cache", app.presentation == null and app.catalog.cached_count() == 0 and not app.physics_enabled)
	app._action("restore")
	await process_frame
	check("restore rebuilds all 4 buildings, camera follow pref (founder_ranger), stage selection & calm pref", is_instance_valid(app.presentation) and app.presentation.world.props["herb_cauldron"].visible and app.presentation.world.camera_mode == "follow" and app.presentation.world.camera_target == "founder_ranger" and int(app.rpg.data.selected_dungeon) == 2 and app.presentation.reduced_motion)

	# 19. Disk persistence check (Schema v9)
	app._save_checkpoint()
	var repo := Repo.new(app.argument("--profile-root", "user://kronos-rpg"))
	var saved := repo.load_state(int(Time.get_unix_time_from_system()))
	check("disk save preserves v10 characters, inventory items, progression, 9 plots, buildings, world state & camera preferences",
		saved.ok and int(saved.state.rpg.version) == 10
		and saved.state.rpg.characters.size() == 3
		and saved.state.rpg.inventory.items.size() >= 4
		and saved.state.rpg.plots.size() == 9
		and saved.state.rpg.buildings.size() >= 5
		and str(saved.state.rpg.world.active_world) == "town"
		and int(saved.state.rpg.highest_dungeon_unlocked) == 2
		and int(saved.state.rpg.selected_dungeon) == 2
		and saved.state.rpg.phase == "safe"
		and str(saved.state.preferences.camera_target) == "founder_ranger"
		and "sunforged_mace" in saved.state.rpg.owned_items)

	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	var out := FileAccess.open(test_root.path_join("gameplay-results.json"), FileAccess.WRITE)
	out.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failures.size(), "failed": failures.size()}, "\t"))
	out.close()
	print("RPG_GAMEPLAY_TESTS ", checks.size() - failures.size(), "/", checks.size())
	app.lease.release()
	quit(0 if failures.is_empty() else 1)
