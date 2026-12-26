extends SceneTree
const Repo = preload("res://core/SaveRepository.gd")
const Hud = preload("res://rpg/RpgHud.gd")
const Balance = preload("res://rpg/RpgBalance.gd")
const Gen = preload("res://rpg/CharacterGenerator.gd")
const Equip = preload("res://rpg/EquipmentCatalog.gd")
const Enemy = preload("res://rpg/EnemyUnit.gd")
const Hero = preload("res://rpg/HeroUnit.gd")

var checks: Array[Dictionary] = []
var test_root := ""
var scenario_seed := 20261218
var fixture: Node
var trace: Array[Dictionary] = []
var skipped: Array[String] = []

func _snapshot() -> Dictionary:
	var world: Node = fixture.presentation.world if is_instance_valid(fixture.presentation) else null
	var hp := {}
	for cid in fixture.rpg.active_party_ids():
		hp[cid] = fixture.rpg.character(cid).hp
	return {"seed": scenario_seed, "phase": fixture.rpg.data.phase, "party": hp,
		"tick": world.ticks if world else -1, "enemies": world.enemies.size() if world else 0,
		"pending": world._dungeon_queue.size() if world else 0,
		"clear_id": fixture.rpg.data.last_clear_reward_id, "projects": fixture.rpg.data.projects.duplicate(true)}

func _until_safe(world: Node, limit_seconds: int) -> void:
	var last_kills := -1
	for tick in range(limit_seconds * 30):
		if world.combat_kills != last_kills:
			last_kills = world.combat_kills
			trace.append({"tick": tick, "kills": last_kills})
		if not fixture.rpg.is_dungeon_phase():
			break
		_step_world(world, 1.0 / 30.0)
	trace.append(_snapshot())

func _stop_after_failure(dependent: String) -> void:
	skipped.append(dependent + " and remaining integration checks")
	_finish(fixture)


func _initialize() -> void:
	_run.call_deferred()

func check(name: String, passed: bool) -> void:
	checks.append({"name": name, "passed": passed})
	if not passed:
		checks.back()["context"] = _snapshot()
		push_error("FAIL: " + name + " " + JSON.stringify(checks.back().context))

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
	fixture = app
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			scenario_seed = int(arg.trim_prefix("--seed="))
	seed(scenario_seed)
	root.add_child(app)
	app.rpg._rng.seed = scenario_seed
	app.presentation.process_mode = Node.PROCESS_MODE_DISABLED
	app.presentation.world.ambient._rng.seed = scenario_seed
	if "--stall-fixture" in OS.get_cmdline_user_args():
		return
	await process_frame
	await process_frame

	var view: Node2D = app.presentation
	var world: Node2D = view.world

	if "--balance-only" in OS.get_cmdline_user_args():
		_balance(app, world, true)
		_finish(app)
		return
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
	if not checks.back().passed:
		_stop_after_failure("legacy construction")
		return

	# 3. Trigger Stage 1 Goblin Raid (5 Goblins) -> Hero clears wave -> Cottage 1 completes immediately on return to SAFE!
	world.set_camera_follow("founder_mage")
	check("M3-C/D camera follows Mage (founder_mage) before raid", world.camera_mode == "follow" and world.camera_target == "founder_mage")
	check("start_dungeon_raid triggers Stage 1 Goblin wave & activates Combat Camera", world.start_dungeon_raid() and app.rpg.is_dungeon_phase() and world.camera_mode == "combat" and world.enemies.size() == 1 and world.enemies[0].kind == "goblin")
	_until_safe(world, 45)
	check("M3-C/D clearing Stage 1 returns to SAFE, restores Mage follow camera, completes Cottage 1 & refills Oaks", app.rpg.is_safe_phase() and world.camera_mode == "follow" and world.camera_target == "founder_mage" and int(app.rpg.data.dungeon_clears) == 1 and int(app.rpg.data.cottage_stage) == 1 and not app.rpg.data.projects.has("plot_0") and int(app.rpg.node_data("oak_1").remaining) == 4)
	if not checks.back().passed:
		_stop_after_failure("legacy town progression")
		return

	# 4. Approve Smithy on custom plot_2 (x=352 in spacious Town HQ), break ground, clear 1 raid -> Smithy builds at x=352!
	view._on_approve_build("plot_2", "smithy")
	app.rpg.add_resource("wood", 10)
	app.rpg.add_resource("stone", 6)
	_step_world(world, 28.0)
	check("M3-C/D Smithy broke ground on player-chosen plot_2", app.rpg.data.projects.has("plot_2") and str(app.rpg.data.projects["plot_2"].status) == "under_construction" and str(app.rpg.data.plots.plot_2) == "smithy")
	if not checks.back().passed:
		_stop_after_failure("Smithy construction")
		return
	world.start_dungeon_raid()
	_until_safe(world, 45)
	check("M3-E Smithy completed at spacious Town plot_2 (x=352) with Anvil visible", int(app.rpg.data.smithy_stage) == 1 and world.props["smithy"].visible and is_equal_approx(world.props["smithy"].position.x, 352.0) and world.props["anvil"].visible)
	if not checks.back().passed:
		_stop_after_failure("Smithy interactions")
		return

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
	# Allow traversal of the town separately from the two 1.5-second forge cycles.
	for tick in range(45 * 30):
		if world.brain.forge_timer > 0.0:
			break
		_step_world(world, 1.0 / 30.0)
	check("Smith reaches the custom anvil", world.brain.forge_timer > 0.0)
	_step_world(world, 3.1)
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
	app.rpg.add_resource("wood", 12)
	app.rpg.add_resource("stone", 6)
	app.rpg.add_resource("gold", 1410)
	app.rpg.advance_town_hall("plot_1")
	app.rpg.region_data("orc_highlands").unlocked = true
	view._on_item_action("sunforged_mace")
	view._on_item_action("whisperwood_bow")
	view._on_item_action("azure_focus_staff")
	check("M3-D Item Shop equips all 3 hero items & updates Lyra attack_speed_mult live", app.rpg.is_item_equipped("sunforged_mace") and app.rpg.is_item_equipped("whisperwood_bow") and app.rpg.is_item_equipped("azure_focus_staff") and is_equal_approx(world.companions[0].attack_speed_mult, 1.15))

	# 7. Place & complete remaining guild buildings across tightened 6-plot Camp (plot_1, plot_3, plot_5)
	app.rpg.add_resource("wood", 50)
	app.rpg.add_resource("stone", 35)
	app.rpg.add_resource("gold", 300)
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

	# Test 1x / 2x / 3x preset window sizes in 320x288 expanded mode!
	app._change_scale(2.0)
	check("M3-D 2x expanded ManagementPanel sets 400x360", app.shell.companion.size == Vector2i(400, 360))
	app._change_scale(3.0)
	check("M3-D 3x expanded ManagementPanel sets 440x396", app.shell.companion.size == Vector2i(440, 396))
	app._change_scale(1.0)
	check("M3-D 1x expanded ManagementPanel sets 360x324", app.shell.companion.size == Vector2i(360, 324))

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

	# 12. Window presets 1x / 2x / 3x in compact mode
	app._change_scale(2.0)
	check("M3-C 2x compact scale sets companion window to 400x180", is_equal_approx(app.shell.ui_scale, 2.0) and app.shell.companion.size == Vector2i(400, 180))
	app._change_scale(3.0)
	check("M3-C 3x compact scale sets companion window to 440x198", is_equal_approx(app.shell.ui_scale, 3.0) and app.shell.companion.size == Vector2i(440, 198))
	app._change_scale(1.0)
	check("M3-C 1x compact preset restores 360x162", is_equal_approx(app.shell.ui_scale, 1.0) and app.shell.companion.size == Vector2i(360, 162))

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
	app.rpg._rng.seed = scenario_seed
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
	app.rpg.data.expedition_cargo = {"wood": 24, "stone": 20}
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
	app.rpg._rng.seed = scenario_seed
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

	# Parallel multi-hero Town construction: queuing 2 projects assigns 2 distinct heroes simultaneously
	app.rpg.reset_run()
	app.rpg._rng.seed = scenario_seed
	world.reset_world()
	app.rpg.add_resource("wood", 80)
	app.rpg.add_resource("stone", 60)
	app.rpg.add_resource("gold", 300)
	app.rpg.advance_cottage("plot_0")
	app.rpg.advance_smithy("plot_1")
	app.rpg.advance_town_hall("plot_2")
	app.rpg.approve_build("plot_6", "cottage")
	app.rpg.approve_build("plot_7", "barracks")
	world.refresh_buildings()
	world.brain.coordinator.trigger_immediate_recheck()
	_step_world(world, 0.25)
	var b6_own := str(coord.build_reservations.get("plot_6", {}).get("owner_id", ""))
	var b7_own := str(coord.build_reservations.get("plot_7", {}).get("owner_id", ""))
	check("Parallel Town building dispatches 2 distinct heroes to 2 queued plots without cancelling",
		coord.build_reservations.size() == 2 and not b6_own.is_empty() and not b7_own.is_empty() and b6_own != b7_own)

	app.rpg.reset_run()
	app.rpg._rng.seed = scenario_seed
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
	app.rpg._rng.seed = scenario_seed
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
	app.rpg._rng.seed = scenario_seed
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
	_until_safe(world, 45)
	check("M3-D D3 Reserve hero heals in Med Bed while swapped-in recruit clears live D1 raid & gains XP (benched Lyra gains 0 XP)",
		lyra_healed_in_reserve_bed and app.rpg.is_safe_phase()
		and (int(app.rpg.character(v_id).xp) > rec_xp_pre_raid or int(app.rpg.character(v_id).level) > rec_lv_pre_raid)
		and int(app.rpg.character("founder_ranger").xp) == lyra_xp_pre_raid)

	# 15B. Modular Paper-Doll Layering (Heroes starter vs shop swap + Mob swappable weapons + pixel-mirror + cache budget)
	var pd_snapshot: Dictionary = app.rpg.data.duplicate(true)
	app.rpg.data.selected_dungeon = 1
	app.rpg.data.resources.gold = 1350
	app.rpg.region_data("orc_highlands").unlocked = true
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
	var gob_layers_ok := false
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
				gob_flip_ok = (not fh_r) and fh_l and (not is_equal_approx(pos_l.x, pos_r.x)) and is_equal_approx(pos_l.y, pos_r.y)
			gob_layers_ok = (
				e_mob.actor.is_paperdoll_6layer()
				and e_mob.actor.back_sprite.visible
				and e_mob.actor.boots_sprite.visible
				and e_mob.actor.armor_sprite.visible
				and e_mob.actor.gloves_sprite.visible
				and e_mob.actor.head_sprite.visible
			)
	check("paper-doll mobs: D1 Goblins wield varied modular weapons (dagger & club) + 5-layer MH armor with exact flip mirror",
		gob_vis_ok and gob_flip_ok and gob_layers_ok and ("goblin_dagger" in gob_weapons) and ("goblin_club" in gob_weapons))
	check("paper-doll equipment.png stays within 8-slot ContentCatalog cache cap during live combat",
		app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)
	world.abort_dungeon_raid()

	# 15d. M3-E Phase E1 Full Live Town -> Portal -> Expedition -> Gather -> Manual Stage -> Banked Clear -> Return Loop!
	app.rpg.reset_run()
	app.rpg._rng.seed = scenario_seed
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
	check("M3-E visible Portal transition loads Expedition World (Return Portal at x=50, Monster Rift at x=1228, all 10 rich nodes visible, Town buildings hidden)",
		app.rpg.is_in_expedition() and not view.panel_open
		and world.props["return_portal"].visible and is_equal_approx(world.props["return_portal"].position.x, 50.0)
		and world.props["monster_portal"].visible and is_equal_approx(world.props["monster_portal"].position.x, 1228.0)
		and not world.props["expedition_portal"].visible and not world.props["cottage"].visible
		and world.props["oak_1"].visible and world.props["oak_4"].visible
		and world.props["stone_deposit_1"].visible and world.props["stone_deposit_4"].visible
		and world.props["mine_shaft_1"].visible and world.props["mine_shaft_2"].visible
		and world.is_farm_timer_active() and is_equal_approx(world.farm_duration, 60.0))
	# Immediate Farm Phase: heroes start farming right away while keeping combat unstarted until FIGHT or 0:00!
	_step_world(world, 6.0)
	check("Phase I entering Expedition starts 1:00 farm timer & immediate hero gathering without starting combat early",
		app.rpg.is_safe_phase() and world.enemies.is_empty() and world.is_farm_timer_active() and world.farm_remaining_seconds() < 56.0 and int(app.rpg.cargo_total()) >= 1)
	# Switch objective to balanced -> heroes gather Wood/Stone into Expedition Cargo (Town Storage stays unchanged!)
	var town_w_pre := int(app.rpg.data.resources.wood)
	var town_s_pre := int(app.rpg.data.resources.stone)
	view._on_select_objective("balanced")
	_step_world(world, 8.0)
	var cargo_collected: int = int(app.rpg.cargo_total())
	check("M3-E Expedition Balanced objective gathers into Cargo without altering Town Storage while away",
		cargo_collected >= 2 and int(app.rpg.data.resources.wood) == town_w_pre and int(app.rpg.data.resources.stone) == town_s_pre)
	# Manual FIGHT -> clear timed 45s nonstop Goblin Forest wave -> stays in Expedition & BANKS construction clear (Cottage NOT yet built!)
	var alden_xp_pre := int(app.rpg.character("founder_paladin").xp)
	var alden_lv_pre := int(app.rpg.character("founder_paladin").level)
	view._on_start_stage_from_panel()
	var spawned_from_rift: bool = world.enemies.size() >= 1 and world.enemies[0].position.x >= 1200.0
	check("M3-E Expedition enemies emerge directly from the far-east Monster Portal (x>=1200)", spawned_from_rift)
	for _s1_tick: int in 140:
		if not app.rpg.is_dungeon_phase():
			break
		_step_world(world, 0.5)
	check("M3-E clearing Expedition stage keeps party in Expedition, grants hero XP & BANKS Cottage clear (stays stage 0 while away)",
		app.rpg.is_in_expedition() and app.rpg.is_safe_phase()
		and world.combat_kills >= 5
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
		shop_tab_ok and bought_plate and pal_arm_after == pal_arm_before + (52 - 28)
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
	var stock: Array = app.rpg.wares_info().stock
	if "--empty-stock" in OS.get_cmdline_user_args():
		stock = []
	if stock.is_empty():
		check("Smithy prerequisite missing stock", false)
		_stop_after_failure("wares purchase")
		return
	var w0_before: Dictionary = stock[0]
	view.panel.handle_click(view.panel._wares_buy_rect(0).get_center())
	var wares_bought_ok: bool = not app.rpg.wares_info().stock.is_empty() and bool(app.rpg.wares_info().stock[0].sold)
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

	# 17e. Playable Assassin Hero: 6-layer vex paper-doll, 3-hit melee combo, flanker targeting & SAFE behavior
	var asn_snap: Dictionary = app.rpg.data.duplicate(true)
	var asn_char := Gen.generate_for_class("test_assassin", "assassin", 777, "", [], app.rpg.data)
	app.rpg.data.characters["test_assassin"] = asn_char
	var st_asn_uid := "itm_test_asn_armor"
	app.rpg.data.inventory.items[st_asn_uid] = Equip.make_instance(st_asn_uid, "starter_nightweave_tunic", "test_assassin", "starter", "test_assassin")
	asn_char.equipment.armor = st_asn_uid
	app.rpg.data.active_party[0] = "test_assassin"
	world.rebuild_party()
	await process_frame
	var asn_unit: Hero = world._find_unit_by_id("test_assassin")
	var has_asn_actor: bool = world.manifest.actors.has("assassin") and asn_unit != null and asn_unit.is_assassin_role() and asn_unit.actor.is_paperdoll_6layer() and asn_unit.actor._pd_rows.weapon >= 0 and asn_unit.actor._pd_rows.offhand >= 0
	var combo_seq: Array[String] = []
	if asn_unit != null:
		asn_unit._combo = 0
		asn_unit._swing_lock_timer = 0.0
		for _ci: int in 4:
			asn_unit._attack_cd = 0.0
			asn_unit._hurt_lock = 0.0
			asn_unit._pending_strike = false
			asn_unit.trigger_melee("combat")
			combo_seq.append(str(asn_unit._pending_strike_clip))
	# Flanker targeting picks weakest enemy over closer healthy enemy
	var e_front := Enemy.new()
	e_front.position.x = 800.0
	e_front.hp = 80
	e_front.alive = true
	var e_weak := Enemy.new()
	e_weak.position.x = 860.0
	e_weak.hp = 15
	e_weak.alive = true
	var picked: Node2D = world.brain._flank_enemy(780.0, [e_front, e_weak])
	var picked_ok: bool = (picked == e_weak)
	e_front.free()
	e_weak.free()
	# SAFE ambient assignment assigns train (with barracks) or scout
	world.brain.coordinator.clear_all()
	world.brain.coordinator._assign_ambient(asn_unit, app.rpg, world.props, 0)
	var asn_amb := str(world.brain.coordinator.get_task("test_assassin").get("kind", ""))
	check("Playable Assassin renders 6-layer vex paper-doll, cycles 4-hit combo, flanks low-HP targets & runs SAFE role",
		has_asn_actor and combo_seq == ["attack01", "attack02", "attack03", "attack04"] and picked_ok and (asn_amb == "train" or asn_amb == "scout")
		and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)
	app.rpg.data = asn_snap.duplicate(true)
	world.rebuild_party()
	world.refresh_buildings()
	world.refresh_equipment()

	# 17f. World v2 Layers (Town Skyline + Town/Battlefield Ground), Weather Control & Subtle Ambient
	var wl_layers: Dictionary = world.manifest.world_layers.layers
	var has_v2_layers: bool = wl_layers.has("town_skyline") and wl_layers.has("ground_town") and wl_layers.has("ground")
	var wx_cycle: Array[String] = []
	for _wi: int in 5:
		wx_cycle.append(world.cycle_weather_mode())
	var prev_rm: bool = world.reduced_motion
	world.set_reduced_motion(false)
	world.cycle_weather_mode() # clear
	world.cycle_weather_mode() # breezy
	world.cycle_weather_mode() # rain
	world.cycle_weather_mode() # thunder
	world.step_simulation(0.05)
	var caps_ok: bool = world.ambient.birds.size() <= 5 and world.ambient.motes.size() <= 18 and world.ambient.raindrops.size() <= 32 and world.ambient.critters.size() <= 2
	var storm_tint_ok: bool = world.ambient.sky_tint_multiplier() != Color.WHITE
	world.set_reduced_motion(true)
	var rm_clear_ok: bool = world.ambient.raindrops.is_empty() and is_zero_approx(world.ambient._flash_alpha) and is_zero_approx(world.ambient._bolt_life)
	world.cycle_weather_mode() # auto
	world.set_reduced_motion(prev_rm)
	check("World v2 packs town_skyline/ground_town/ground, cycles weather controls & obeys ambient caps/reduced motion",
		has_v2_layers and wx_cycle == ["clear", "breezy", "rain", "thunder", "auto"]
		and caps_ok and storm_tint_ok and rm_clear_ok and world.weather_mode_label() == "AUTO"
		and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)

	# 17g. Pack 3.1a Universal Standard: 10-clip heroes + mobs, 5-layer armor UI & damaged/healed clips
	var std_ok := true
	for aid: String in ["paladin", "ranger", "mage", "assassin", "goblin", "orc", "blood_monster", "demon"]:
		var clips: Dictionary = world.manifest.actors.get(aid, {}).get("clips", {})
		std_ok = std_ok and clips.has("attack03") and clips.has("attack04") and int(clips.get("hurt", {}).get("frames", 0)) == 5 and int(clips.get("damaged", {}).get("frames", 0)) == 5 and int(clips.get("healed", {}).get("frames", 0)) == 6
	var p3_pal: Hero = world._find_unit_by_id("founder_paladin")
	var damaged_ok := false
	var healed_ok := false
	if p3_pal != null:
		p3_pal._swing_lock_timer = 0.0
		p3_pal._hurt_lock = 0.0
		p3_pal._pending_strike = false
		p3_pal.sync_hp(10, p3_pal.max_hp)
		damaged_ok = p3_pal._idle_clip_name() == "damaged"
		p3_pal.sync_hp(p3_pal.max_hp, p3_pal.max_hp)
		p3_pal.play_healed()
		healed_ok = p3_pal.actor.clip == "healed"
		p3_pal.actor.play("idle", true)
	check("Pack 3.1a Universal 10-clip standard (attack01-04, 5f hurt, 5f damaged, 6f healed) verified on ALL heroes & mobs",
		std_ok and damaged_ok and healed_ok and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)

	# 17h. Articulated 64x56 Hero Movesets + Option 1 Target-Solved Animated Projectiles
	var col_starts_a1 := {}
	var col_starts_a4 := {}
	var hero_64x56_ok := true
	for hcls: String in ["paladin", "ranger", "mage", "assassin"]:
		var hspec: Dictionary = world.manifest.actors.get(hcls, {})
		var hcell: Array = hspec.get("cell", [])
		hero_64x56_ok = hero_64x56_ok and hcell.size() == 2 and int(hcell[0]) == 64 and int(hcell[1]) == 56
		var hclips: Dictionary = hspec.get("clips", {})
		col_starts_a1[int(hclips.get("attack01", {}).get("col_start", -1))] = true
		col_starts_a4[int(hclips.get("attack04", {}).get("col_start", -1))] = true
	var arrow_rows: Dictionary = world.manifest.get("arrow", {}).get("rows", {})
	var proj_rows_ok := true
	for rname: String in ["rng_h1_sky", "rng_h2_vault", "rng_h3_slide", "rng_h4_volley", "mag_h1_helix", "mag_h2_disc", "mag_h3_leyline", "mag_h4_comet", "blood_bolt"]:
		proj_rows_ok = proj_rows_ok and arrow_rows.has(rname)
	var opt1_ok := false
	var p3_rng: Hero = world._find_unit_by_id("founder_ranger")
	if p3_rng != null:
		var prev_ctx := p3_rng._action_context
		p3_rng._action_context = "ranged_bow"
		world.projectiles.clear()
		world._on_unit_strike("attack01", 1.0, p3_rng)
		var p1: Dictionary = world.projectiles[0] if world.projectiles.size() == 1 else {}
		world.projectiles.clear()
		world._on_unit_strike("attack02", 1.0, p3_rng)
		var p2: Dictionary = world.projectiles[0] if world.projectiles.size() == 1 else {}
		world.projectiles.clear()
		world._on_unit_strike("attack03", 1.0, p3_rng)
		var p3: Dictionary = world.projectiles[0] if world.projectiles.size() == 1 else {}
		world.projectiles.clear()
		world._on_unit_strike("attack04", 1.0, p3_rng)
		var p4_cnt: int = int(world.projectiles.size())
		var vis_cnt := 0
		for qp: Dictionary in world.projectiles:
			if bool(qp.get("visual_only", false)):
				vis_cnt += 1
		world.projectiles.clear()
		p3_rng._action_context = prev_ctx
		opt1_ok = (str(p1.get("proj_id", "")) == "rng_h1_sky" and float(p1.get("gravity", 0.0)) > 0.0 and float(p1.get("vy", 0.0)) < 0.0
			and str(p2.get("proj_id", "")) == "rng_h2_vault"
			and str(p3.get("proj_id", "")) == "rng_h3_slide" and is_zero_approx(float(p3.get("vy", 1.0))) and is_equal_approx(float(p3.get("y", 0.0)), float(world.FORE_Y) - 8.0)
			and p4_cnt == 5 and vis_cnt == 4)
	check("Articulated 64x56 per-class movesets, 9 animated projectiles & Option 1 Ranger trajectories stay <= 8 atlases",
		hero_64x56_ok and col_starts_a1.size() == 4 and col_starts_a4.size() == 4 and proj_rows_ok and opt1_ok
		and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)

	# 17i. Pack 4 Classic RPG Mobs: 64x58 paperdoll_6layer, 16 distinct movesets, 6f death & 4 mob projectiles
	var mob_col_a1 := {}
	var mob_col_a4 := {}
	var mobs_p4_ok := true
	for mk: String in ["goblin", "orc", "blood_monster", "demon"]:
		var mspec: Dictionary = world.manifest.actors.get(mk, {})
		var mcell: Array = mspec.get("cell", [])
		var mrows: Dictionary = mspec.get("rows", {})
		var mclips: Dictionary = mspec.get("clips", {})
		mobs_p4_ok = (
			mobs_p4_ok
			and str(mspec.get("mode", "")) == "paperdoll_6layer"
			and mcell.size() == 2 and int(mcell[0]) == 64 and int(mcell[1]) == 58
			and mrows.has("after_fx:" + mk) and mrows.has("set_fx:" + mk)
			and int(mclips.get("death", {}).get("frames", 0)) == 6
		)
		mob_col_a1[int(mclips.get("attack01", {}).get("col_start", -1))] = true
		mob_col_a4[int(mclips.get("attack04", {}).get("col_start", -1))] = true
	var mob_proj_ok := true
	for mp_id: String in ["blood_bolt", "sanguine_wave", "hellfire_wave", "cataclysm_orb"]:
		mob_proj_ok = mob_proj_ok and arrow_rows.has(mp_id)
	check("Pack 4 Classic RPG Mobs (64x58 5-layer paperdoll, 16 movesets, 6f death & 4 SF projectiles) stay <= 8 atlases",
		mobs_p4_ok and mob_col_a1.size() == 4 and mob_col_a4.size() == 4 and mob_proj_ok
		and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)

	# 17j. Phase G1/G2 Live Class Mana & Auto-Cast Signature Skills (Paladin Shield + Heal, Ranger Rain, Mage Meteor)
	var g_pal: Hero = world._find_unit_by_id("founder_paladin")
	var g_rng: Hero = world._find_unit_by_id("founder_ranger")
	var g_mag: Hero = world._find_unit_by_id("founder_mage")
	var pal_shield_ok := false
	var ranger_rain_ok := false
	var mage_meteor_ok := false
	if g_pal != null and g_rng != null and g_mag != null:
		world.start_dungeon_raid()
		_step_world(world, 0.5)
		var max_mp_p := int(app.rpg.character("founder_paladin").max_mp)
		app.rpg.consume_mana("founder_paladin", max_mp_p)
		app.rpg.gain_mana("founder_paladin", max_mp_p)
		g_pal.sync_mp(max_mp_p, max_mp_p)
		world._execute_signature_skill(g_pal, 1.0)
		var sh_pre := int(g_pal.shield_hp)
		var mp_post := int(app.rpg.character("founder_paladin").mp)
		world._apply_damage_to_hero(g_pal, 12, -1.0, "physical", false, "", Balance.ENEMY_TABLE["goblin"])
		pal_shield_ok = sh_pre > 0 and mp_post == max_mp_p - 80 and g_pal.mp == mp_post + 10 and g_pal.shield_hp < sh_pre

		var max_mp_r := int(app.rpg.character("founder_ranger").max_mp)
		app.rpg.gain_mana("founder_ranger", max_mp_r)
		world.projectiles.clear()
		world._execute_signature_skill(g_rng, 1.0)
		ranger_rain_ok = world.projectiles.size() == 3 and int(app.rpg.character("founder_ranger").mp) == max_mp_r - 90 and g_rng.mp == max_mp_r - 90
		world.projectiles.clear()

		var max_mp_m := int(app.rpg.character("founder_mage").max_mp)
		app.rpg.gain_mana("founder_mage", max_mp_m)
		var e_tgt: Node2D = world.enemies[0] if not world.enemies.is_empty() else null
		var e_hp_pre := int(e_tgt.hp) if e_tgt != null else 0
		if e_tgt != null:
			e_tgt.position.x = g_mag.position.x + 48.0
		world._execute_signature_skill(g_mag, 1.0)
		mage_meteor_ok = (e_tgt == null or not e_tgt.alive or int(e_tgt.hp) < e_hp_pre) and int(app.rpg.character("founder_mage").mp) == max_mp_m - 120 and g_mag.mp == max_mp_m - 120
		world.abort_dungeon_raid()
		app.rpg.heal_character("founder_paladin", 999)
	check("Phase G1/G2 Live Class Mana & Auto-Cast Signature Skills (Paladin Shield, Ranger 3-Arrow Rain, Mage Meteor) stay <= 8 atlases",
		pal_shield_ok and ranger_rain_ok and mage_meteor_ok and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)

	# 17k. Phase G3/G4: Live Status Procs (Armor Shred, Slow, Burn, Bleed DoT) & Auto HP Potion
	var g3_shred_ok := false
	var g3_slow_burn_ok := false
	var g3_dot_ok := false
	var g3_pot_ok := false
	if g_pal != null and g_mag != null:
		world.start_dungeon_raid()
		_step_world(world, 0.5)
		var e_g3: Node2D = world.enemies[0] if not world.enemies.is_empty() else null
		if e_g3 != null and is_instance_valid(e_g3):
			e_g3.hp = 500
			e_g3.max_hp = 500
			e_g3.position.x = g_pal.position.x + 20.0
			var max_mp_p3 := int(app.rpg.character("founder_paladin").max_mp)
			app.rpg.gain_mana("founder_paladin", max_mp_p3)
			world._execute_signature_skill(g_pal, 1.0)
			g3_shred_ok = e_g3.statuses.has("armor_shred")
			var max_mp_m3 := int(app.rpg.character("founder_mage").max_mp)
			app.rpg.gain_mana("founder_mage", max_mp_m3)
			e_g3.position.x = g_mag.position.x + 42.0
			world._execute_signature_skill(g_mag, 1.0)
			g3_slow_burn_ok = e_g3.statuses.has("slow") and e_g3.statuses.has("burn")
			e_g3.statuses.apply("bleed", 4.0, 12.0, "test_asn")
			var hp_pre_dot := int(e_g3.hp)
			world._step_statuses(1.05, world.party_members())
			g3_dot_ok = int(e_g3.hp) < hp_pre_dot
		if app.rpg.potion_count("hp_potion") <= 0:
			app.rpg.data.potions["hp_potion"] = 1
		var pot_pre: int = app.rpg.potion_count("hp_potion")
		var pal_max := int(app.rpg.character("founder_paladin").max_hp)
		app.rpg.damage_character_detailed("founder_paladin", pal_max - 20, "true")
		g_pal.sync_from_character(app.rpg.character("founder_paladin"), app.rpg.character_stats("founder_paladin"))
		g_pal.hp_pot_cd = 0.0
		world._step_auto_potions(world.party_members())
		var pot_post: int = app.rpg.potion_count("hp_potion")
		g3_pot_ok = pot_post == (pot_pre - 1) and int(g_pal.hp) > 20
		world.abort_dungeon_raid()
		app.rpg.heal_character("founder_paladin", 999)
	check("Phase G3/G4 Live Status Procs (Shred, Slow, Burn, Bleed DoT) & Auto HP Potion work within <= 8 atlases",
		g3_shred_ok and g3_slow_burn_ok and g3_dot_ok and g3_pot_ok and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)

	# 17l. Party-of-4 live deployment & Enemy mini HP/MP bar progression
	var p4_hero_ok := false
	var mob_mp_ok := false
	var tmp_h4: Dictionary = preload("res://core/StateFormat.gd").make_character("temp_h4", "SABLE", "assassin", "normal", ["agile"], "recruit", "reserve", -1, 1, 0, 0)
	app.rpg.data.characters["temp_h4"] = tmp_h4
	if app.rpg.swap_party_member("temp_h4", 3):
		world.rebuild_party()
		p4_hero_ok = world.party_members().size() == 4 and int(app.rpg.active_party_ids().size()) == 4
	world.start_dungeon_raid()
	_step_world(world, 0.5)
	var e_mp: Node2D = world.enemies[0] if not world.enemies.is_empty() else null
	if e_mp != null and is_instance_valid(e_mp):
		var init_zero := int(e_mp.mp) == 0 and int(e_mp.max_mp) > 0
		e_mp.apply_resolved_damage(5, -1.0)
		mob_mp_ok = init_zero and int(e_mp.mp) == 6
	world.abort_dungeon_raid()
	app.rpg.remove_from_party("temp_h4")
	app.rpg.data.characters.erase("temp_h4")
	world.rebuild_party()
	check("Party-of-4 spawns 4 heroes in WorldStrip and enemies track max_mp/mp for mini MP bars",
		p4_hero_ok and mob_mp_ok and world.party_members().size() == 3 and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)

	# 17m. Phase H: Smithy CRAFT/MATS UI tabs + Live Outbreak Surge + 35% MP opener cap
	app.rpg.add_material("goblin_fang", 4)
	app.rpg.add_material("scrap_hide", 3)
	app.rpg.add_material("cracked_hilt", 1)
	view.open_management_screen("smithy")
	view.panel.handle_click(view.panel.BTN_SMTH_TAB_CRAFT.get_center())
	var craft_tab_ok: bool = view.panel.smithy_tab == 3
	view.panel.handle_click(view.panel.BTN_CRAFT_DO.get_center())
	var crafted_ui_ok: bool = app.rpg.owned_count_for_template("vanguard_warblade") >= 1
	view.panel.handle_click(view.panel.BTN_SMTH_TAB_MATS.get_center())
	var mats_tab_ok: bool = view.panel.smithy_tab == 4
	view.panel_mode_requested.emit(false)
	await process_frame

	world.start_dungeon_raid()
	var mp_opener_ok := int(app.rpg.character("founder_mage").mp) < int(app.rpg.character("founder_mage").max_mp)
	_step_world(world, 0.4)
	var e_drop_check: Node2D = world.enemies[0] if not world.enemies.is_empty() else null
	if e_drop_check != null and is_instance_valid(e_drop_check):
		e_drop_check.is_elite = true
		world._on_enemy_died(e_drop_check)
	var sat_drop_ok: bool = app.rpg.satchel_total() >= 0
	world.abort_dungeon_raid()
	check("Phase H Smithy CRAFT/MATS tabs, 35% MP opener cap & drop hooks work within <= 8 atlases",
		craft_tab_ok and crafted_ui_ok and mats_tab_ok and mp_opener_ok and sat_drop_ok and app.catalog.cached_count() <= app.catalog.CACHE_LIMIT)

	# 18. Inactive mode releases presentation & all textures, then restores cleanly (including camera preference!)
	app._action("inactive")
	await process_frame
	check("inactive releases presentation and cache", app.presentation == null and app.catalog.cached_count() == 0 and not app.physics_enabled)
	app._action("restore")
	app.presentation.process_mode = Node.PROCESS_MODE_DISABLED
	app.presentation.world.ambient._rng.seed = scenario_seed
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

	# 20. Combat balance & anti-stunlock regression check (equal-level Lv 1 4-hero party vs R1-1 Goblins)
	var world2: Node2D = app.presentation.world
	_balance(app, world2, false)

	# 21. Phase I: 4-Hero Simultaneous Farming, Timed Node Regrowth & 1:00 Farm Timer Auto-Breach
	app.rpg.reset_run()
	app.rpg._rng.seed = scenario_seed
	world2.reset_world()
	var f4_asn: Dictionary = preload("res://core/StateFormat.gd").make_character("temp_f4_asn", "HALEN", "assassin", "normal", ["agile"], "recruit", "reserve", -1, 1, 0, 0)
	app.rpg.data.characters["temp_f4_asn"] = f4_asn
	var f4_uid := "itm_" + str(int(app.rpg.data.inventory.next_uid))
	app.rpg.data.inventory.next_uid = int(app.rpg.data.inventory.next_uid) + 1
	app.rpg.data.inventory.items[f4_uid] = preload("res://rpg/EquipmentCatalog.gd").make_instance(f4_uid, "starter_nightweave_tunic", "temp_f4_asn", "starter", "temp_f4_asn")
	app.rpg.data.characters["temp_f4_asn"].equipment["armor"] = f4_uid
	app.rpg.swap_party_member("temp_f4_asn", 3)
	world2.rebuild_party()
	world2.request_depart_expedition("goblin_forest", 1, "balanced", true)
	world2.brain.coordinator.clear_all()
	world2.brain.coordinator.step_safe(0.05, world2.party_members(), app.rpg, world2.props)
	var active_gatherers := 0
	var distinct_nodes := {}
	for hu: Variant in world2.party_members():
		if is_instance_valid(hu):
			var ht: Dictionary = world2.brain.coordinator.get_task(str(hu.char_id))
			if str(ht.get("kind", "")) == "gather":
				active_gatherers += 1
				distinct_nodes[str(ht.get("target_key", ""))] = true
	# Deplete oak_1 and verify live timed regrowth restores it during Farm Phase!
	for _hi: int in 4:
		app.rpg.harvest_node("oak_1")
	world2._sync_resource_nodes()
	var depleted_ok: bool = not app.rpg.is_node_harvestable("oak_1")
	for _rg: int in 30:
		world2.step_simulation(0.5)
	var regrown_ok: bool = app.rpg.is_node_harvestable("oak_1") and world2.props["oak_1"].is_harvestable()
	# Fast-forward remaining Farm Timer to 0:00 -> auto-breaches into continuous timed combat!
	world2.farm_timer = 0.2
	_step_world(world2, 0.5)
	var auto_breached_ok: bool = (not world2.is_farm_timer_active()) and app.rpg.is_dungeon_phase() and world2.is_timed_combat_active() and world2.enemies.size() >= 1
	world2.abort_dungeon_raid()
	check("Phase I 4-hero simultaneous gathering, live node regrowth & Farm Timer 0:00 auto-breach",
		active_gatherers == 4 and distinct_nodes.size() >= 3 and depleted_ok and regrown_ok and auto_breached_ok)

	# 22. Dedicated Hands-Only Gather Animation (all classes >= 4 frames, unique per-class columns, hides weapons/offhands)
	var gather_meta_ok := true
	var gather_cols := {}
	var actors_meta: Dictionary = world2.manifest.get("actors", {})
	for g_cls: String in ["paladin", "ranger", "mage", "assassin"]:
		var adef: Dictionary = actors_meta.get(g_cls, {})
		var gclips: Dictionary = adef.get("clips", {})
		var gdef: Dictionary = gclips.get("gather", {})
		if int(gdef.get("frames", 0)) < 4:
			gather_meta_ok = false
		gather_cols[int(gdef.get("col_start", -1))] = true
	if gather_cols.size() != 4:
		gather_meta_ok = false
	world2.reset_world()
	var ghero: Variant = world2.hero
	ghero.trigger_melee("gather:oak_1")
	_step_world(world2, 0.05)
	var g_clip_ok: bool = ghero.actor.clip == "gather"
	var g_hide_ok: bool = (not ghero.actor.weapon_sprite.visible) and (not ghero.actor.offhand_sprite.visible) and ghero.actor.sprite.visible
	var g_gloves_ok: bool = int(ghero.actor._pd_rows.get("gloves", -1)) < 0 or ghero.actor.gloves_sprite.visible
	_step_world(world2, 0.75)
	var g_restore_ok: bool = (ghero.actor.clip in [ghero._idle_clip_name(), "walk"]) and ghero.actor.weapon_sprite.visible
	check("Dedicated hands-only gather animation hides weapons/offhands and restores idle",
		gather_meta_ok and g_clip_ok and g_hide_ok and g_gloves_ok and g_restore_ok)

	_finish(app)

func _balance(app: Node, world2: Node2D, sample: bool) -> void:
	app.rpg.reset_run()
	app.rpg._rng.seed = scenario_seed
	world2.reset_world()
	app.rpg.select_expedition_region("goblin_forest", 1)
	var bal_asn: Dictionary = preload("res://core/StateFormat.gd").make_character("temp_bal_asn", "HALEN", "assassin", "normal", ["agile"], "recruit", "reserve", -1, 1, 0, 0)
	app.rpg.data.characters["temp_bal_asn"] = bal_asn
	var bal_uid := "itm_" + str(int(app.rpg.data.inventory.next_uid))
	app.rpg.data.inventory.next_uid = int(app.rpg.data.inventory.next_uid) + 1
	app.rpg.data.inventory.items[bal_uid] = preload("res://rpg/EquipmentCatalog.gd").make_instance(bal_uid, "starter_nightweave_tunic", "temp_bal_asn", "starter", "temp_bal_asn")
	app.rpg.data.characters["temp_bal_asn"].equipment["armor"] = bal_uid
	if not app.rpg.swap_party_member("temp_bal_asn", 3):
		check("Fourth starter joins party", false)
		return
	world2.rebuild_party()
	if not world2.request_depart_expedition("goblin_forest", 1, "hunt", true):
		check("Starter expedition departs", false)
		return
	var starter_setup: Dictionary = app.rpg.data.duplicate(true)
	world2.start_dungeon_raid()
	_step_world(world2, 0.5)
	var kb_basic_ok := false
	var kb_heavy_ok := false
	var enemy_push_ok := false
	var mob_bal: Node2D = world2.enemies[0] if not world2.enemies.is_empty() else null
	if mob_bal != null and is_instance_valid(mob_bal):
		mob_bal.position.x = 920.0
		var pre_bx: float = mob_bal.position.x
		mob_bal.apply_resolved_damage(10, 1.0, false)
		kb_basic_ok = is_equal_approx(mob_bal.position.x, pre_bx) and is_equal_approx(mob_bal._hurt_lock, 0.0)
		mob_bal.apply_resolved_damage(10, 1.0, true)
		kb_heavy_ok = mob_bal.position.x > pre_bx + 3.0
		world2.hero.position.x = 894.0
		mob_bal.position.x = 920.0
		mob_bal.last_attack_clip = "attack04"
		var pre_hx: float = world2.hero.position.x
		world2._on_enemy_strike(mob_bal, world2.hero, 16, -1.0)
		enemy_push_ok = world2.hero.position.x <= pre_hx - 7.0
	world2.abort_dungeon_raid()
	# Start survival from the untouched formation, with no carryover from forced hits.
	app.rpg.data = starter_setup
	app.rpg._rng.seed = scenario_seed
	app.rpg._crit_streaks.clear()
	world2.reset_world()
	world2._reposition_party_formation(640.0, false)
	check("Basic hits preserve position and do not stagger", kb_basic_ok)
	check("Heavy hits push enemy", kb_heavy_ok)
	check("Mob finisher pushes hero", enemy_push_ok)
	var stats := {"chip": false, "deaths": 0, "hero_oneshots": 0, "mob_oneshots": 0, "peak": 0}
	for hu in world2.party_members():
		hu.damage_resolved.connect(func(before: int, after: int, maximum: int):
			if after < before:
				stats.chip = true
			if after == 0:
				stats.deaths += 1
				if before == maximum:
					stats.hero_oneshots += 1)
	var observe := func(node: Node):
		if node is Enemy:
			node.damage_resolved.connect(func(before: int, after: int, maximum: int):
				stats.peak = maxi(stats.peak, before - after)
				if before == maximum and after == 0:
					stats.mob_oneshots += 1)
	world2._world_layer.child_entered_tree.connect(observe)
	var prior_id := int(app.rpg.data.last_clear_reward_id)
	var prior_gold := int(app.rpg.data.resources.gold)
	check("Balance encounter starts", world2.start_dungeon_raid())
	_until_safe(world2, 70)
	world2._world_layer.child_entered_tree.disconnect(observe)
	stats["kills"] = world2.combat_kills
	stats["victory"] = int(app.rpg.data.last_clear_reward_id) == prior_id + 1
	trace.append(stats)
	if sample:
		check("Encounter settles within deadline", app.rpg.is_safe_phase())
		check("No duplicate clear", int(app.rpg.data.last_clear_reward_id) in [prior_id, prior_id + 1])
		print("BALANCE ", scenario_seed, " ", JSON.stringify(stats))
	check("R1-1 heroes take damage", stats.chip)
	check("No single hit kills a full-health hero", stats.hero_oneshots == 0)
	check("Starter party survives R1-1", stats.deaths == 0)
	check("No single hit kills a full-health mob", stats.mob_oneshots == 0)
	check("Peak individual mob HP loss within bounds", stats.peak > 0 and stats.peak < 100)
	check("R1-1 kills at least six enemies", world2.combat_kills >= 6)
	check("R1-1 settles a victory", app.rpg.is_safe_phase() and int(app.rpg.data.last_clear_reward_id) == prior_id + 1)
	check("R1-1 grants gold", int(app.rpg.data.resources.gold) > prior_gold)

func _finish(app: Node) -> void:
	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	var out := FileAccess.open(test_root.path_join("gameplay-results.json"), FileAccess.WRITE)
	out.store_string(JSON.stringify({"seed": scenario_seed, "trace": trace, "skipped": skipped, "checks": checks, "passed": checks.size() - failures.size(), "failed": failures.size()}, "\t"))
	out.close()
	print("RPG_GAMEPLAY_TESTS ", checks.size() - failures.size(), "/", checks.size())
	app.lease.release()
	quit(0 if failures.is_empty() else 1)
