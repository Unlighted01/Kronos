extends Node2D
## Hosts the 320x144 RPG SubViewport, crisp nearest-neighbor display, live Top Bar,
## 6-tab quick bottom drawer (inside 320x144), 320x144 vertical-unfold Building & Character
## Management Panel (expanding window to 320x288), Free Camera panning, and Hero Follow controls.
const Strip = preload("res://rpg/WorldStrip.gd")
const Hud = preload("res://rpg/RpgHud.gd")
const PanelUI = preload("res://rpg/ManagementPanel.gd")
const Balance = preload("res://rpg/RpgBalance.gd")
const Equip = preload("res://rpg/EquipmentCatalog.gd")

signal camp_requested
signal panel_mode_requested(open: bool)
signal move_requested(event: InputEvent)
signal action_requested(action: String)
signal scale_requested(value: float)
signal camera_pref_changed(cam_mode: String, cam_target: String)

const DRAG_THRESHOLD := 5.0
const PAN_KEY_SPEED := 190.0

var catalog: RefCounted
var state: RefCounted
var viewport: SubViewport
var world: Strip
var display: TextureRect
var hud: Hud
var panel: PanelUI
var camp_open := false
var panel_open := false
var menu_height := 0
var menu_above := false
var prefer_dropup := false
var view_mode := "ground"
var reduced_motion := false
var ui_scale := 1.0
var pinned := true
var initial_camera_mode := "follow"
var initial_camera_target := "founder_paladin"

var _origin := Vector2.ZERO
var _menu_origin := Vector2(0, 144)
var _size := Vector2(320, 144)
var _win_dragging := false
var _win_drag_started := false
var _win_drag_event: InputEventMouseButton
var _win_drag_point := Vector2.ZERO
var _world_pressing := false
var _world_panning := false
var _world_press_local := Vector2.ZERO
var _world_last_local := Vector2.ZERO
var _pan_left_held := false
var _pan_right_held := false
var _pointer_in_window := true

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	viewport = SubViewport.new()
	viewport.size = Vector2i(320, 144)
	viewport.world_2d = World2D.new()
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	world = Strip.new()
	world.catalog = catalog
	world.state = state
	world.view_mode = view_mode
	world.reduced_motion = reduced_motion
	viewport.add_child(world)
	world.apply_camera_preference(initial_camera_mode, initial_camera_target)
	world.world_changed.connect(_sync_hud)
	world.camera_pref_changed.connect(func(cm: String, ct: String): camera_pref_changed.emit(cm, ct))
	world.building_clicked.connect(_on_building_clicked)
	world.empty_plot_clicked.connect(_on_empty_plot_clicked)
	world.hero_clicked.connect(_on_hero_clicked)
	world.portal_clicked.connect(_on_portal_clicked)
	world.world_switched.connect(_on_world_switched)

	display = TextureRect.new()
	display.texture = viewport.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(display)
	get_window().mouse_entered.connect(func(): _pointer_in_window = true)
	get_window().mouse_exited.connect(func(): _pointer_in_window = false)

	var icons_tex := catalog.acquire("rpg_icons") as Texture2D
	var heroes_tex := catalog.acquire("rpg_heroes") as Texture2D

	hud = Hud.new()
	hud.setup(state, icons_tex, world.manifest.icons.items)
	hud.view_mode = view_mode
	hud.reduced_motion = reduced_motion
	hud.ui_scale = ui_scale
	hud.pinned = pinned
	hud.camp_toggled.connect(func(): camp_requested.emit())
	hud.camera_follow_requested.connect(_on_camera_follow)
	hud.camera_free_requested.connect(_on_camera_free)
	hud.character_info_requested.connect(func(cid: String): open_management_screen("character", cid))
	hud.portal_requested.connect(_on_portal_clicked)
	hud.return_town_requested.connect(_on_return_to_town)
	hud.raid_requested.connect(_on_raid_requested)
	hud.abort_raid_requested.connect(_on_abort_raid_requested)
	hud.scale_requested.connect(func(v: float): scale_requested.emit(v))
	hud.view_cycled.connect(func(): action_requested.emit("cycle_view"))
	hud.weather_cycled.connect(_on_weather_cycled)
	hud.reduced_motion_toggled.connect(func(): action_requested.emit("toggle_calm"))
	hud.pin_toggled.connect(func(): action_requested.emit("pin"))
	hud.save_requested.connect(_on_save_requested)
	hud.minimize_requested.connect(func(): action_requested.emit("inactive"))
	hud.reset_confirmed.connect(_on_reset_confirmed)
	hud.quit_requested.connect(func(): action_requested.emit("quit"))
	add_child(hud)

	panel = PanelUI.new()
	panel.setup(state, icons_tex, world.manifest.icons.items, heroes_tex, world.manifest.actors)
	panel.reduced_motion = reduced_motion
	panel.close_requested.connect(func(): panel_mode_requested.emit(false))
	panel.approve_build_requested.connect(_on_approve_build)
	panel.cancel_project_requested.connect(_on_cancel_project)
	panel.workshop_completed.connect(_on_workshop_completed)
	panel.item_action_for_char_requested.connect(_on_item_action_for_char)
	panel.buy_equipment_requested.connect(_on_buy_equipment)
	panel.buy_wares_requested.connect(_on_buy_wares)
	panel.equip_item_requested.connect(_on_equip_item)
	panel.build_changed.connect(_on_build_changed)
	panel.unequip_slot_requested.connect(_on_unequip_slot)
	panel.recover_starter_requested.connect(_on_recover_starter)
	panel.assign_med_bed_requested.connect(_on_assign_med_bed)
	panel.remove_med_bed_requested.connect(_on_remove_med_bed)
	panel.camera_follow_requested.connect(_on_camera_follow)
	panel.recruit_visitor_requested.connect(_on_recruit_visitor)
	panel.dismiss_visitor_requested.connect(_on_dismiss_visitor)
	panel.start_training_requested.connect(_on_start_training)
	panel.swap_party_requested.connect(_on_swap_party)
	panel.remove_party_requested.connect(_on_remove_party)
	panel.select_region_requested.connect(_on_select_region)
	panel.select_stage_requested.connect(_on_select_stage)
	panel.select_objective_requested.connect(_on_select_objective)
	panel.depart_expedition_requested.connect(_on_depart_expedition)
	panel.return_town_requested.connect(_on_return_to_town)
	panel.start_stage_requested.connect(_on_start_stage_from_panel)
	panel.start_outbreak_requested.connect(_on_start_outbreak_from_panel)
	panel.abort_stage_requested.connect(_on_abort_raid_requested)
	panel.monster_craft_requested.connect(_on_monster_craft)
	add_child(panel)

	resize(_size)
	_sync_hud()

func _process(delta: float) -> void:
	if world == null:
		return
	var dir := (1.0 if _pan_right_held else 0.0) - (1.0 if _pan_left_held else 0.0)
	if dir != 0.0:
		world.pan_camera(dir * PAN_KEY_SPEED * delta)
	var point := display.get_local_mouse_position()
	var over_world := _pointer_in_window and display.get_rect().size.x > 0 and Rect2(Vector2.ZERO, display.size).has_point(point)
	var allow_hover := over_world and not _world_panning and not _win_dragging and not hud.captures_point(point)
	world.update_hover(point, allow_hover)

func _sync_hud() -> void:
	if hud == null or world == null:
		return
	hud.hero_mode = world.brain.mode
	hud.view_mode = view_mode
	hud.weather_label = world.weather_mode_label()
	hud.reduced_motion = reduced_motion
	hud.ui_scale = ui_scale
	hud.pinned = pinned
	hud.camera_mode = world.camera_mode
	hud.camera_target = world.camera_target
	hud.dungeon_remaining = world.dungeon_remaining_count()
	hud.farm_active = world.is_farm_timer_active()
	hud.farm_remaining = world.farm_remaining_seconds()
	hud.combat_timed = world.is_timed_combat_active()
	hud.combat_remaining = world.combat_remaining_seconds()
	hud.combat_phase = world.combat_phase
	hud.combat_sealed = world.combat_portal_sealed
	hud.combat_boss = world.combat_boss_spawned
	hud.combat_kills = world.combat_kills
	hud.charges.clear()
	hud.guard_id = ""
	if state != null and state.is_dungeon_phase():
		for unit in world.party_members():
			if unit.alive and not unit.incapacitated:
				hud.charges[unit.char_id] = unit.followup_charge
				if unit.holds_line:
					hud.guard_id = unit.char_id
	hud.sync_threat(world.enemies if not hud.charges.is_empty() else [])
	var tasks: Dictionary = {}
	if state != null:
		for cid: String in state.active_party_ids():
			if state.is_dungeon_phase():
				tasks[cid] = "COMBAT"
			else:
				var c: Dictionary = state.character(cid)
				if bool(c.get("status", {}).get("in_med_bed", false)):
					tasks[cid] = "MED BED"
				elif bool(c.get("status", {}).get("incapacitated", false)):
					tasks[cid] = "DOWNED"
				else:
					var t: Dictionary = world.brain.coordinator.get_task(cid)
					tasks[cid] = str(t.get("kind", "IDLE")).to_upper() if not t.is_empty() else "IDLE"
	hud.party_tasks = tasks
	hud.queue_redraw()
	if panel != null:
		panel.party_tasks = tasks
		panel.camera_mode = world.camera_mode
		panel.camera_target = world.camera_target
		if panel_open:
			panel.queue_redraw()

func set_view_mode(value: String) -> void:
	view_mode = value
	if world != null:
		world.set_view_mode(value)
	if hud != null:
		hud.view_mode = value
		hud.queue_redraw()

func _on_weather_cycled() -> void:
	if world != null:
		world.cycle_weather_mode()
	if hud != null and world != null:
		hud.weather_label = world.weather_mode_label()
		hud.queue_redraw()

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	if world != null:
		world.set_reduced_motion(value)
	if hud != null:
		hud.reduced_motion = value
		hud.queue_redraw()
	if panel != null:
		panel.reduced_motion = value
		panel.queue_redraw()

func set_ui_scale(value: float) -> void:
	ui_scale = value
	if hud != null:
		hud.ui_scale = value
		hud.queue_redraw()

func set_pinned(value: bool) -> void:
	pinned = value
	if hud != null:
		hud.pinned = value
		hud.queue_redraw()

func set_camp_open(open: bool) -> void:
	if world == null:
		return
	camp_open = open
	world.process_mode = Node.PROCESS_MODE_INHERIT
	PhysicsServer2D.space_set_active(viewport.world_2d.space, true)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	display.visible = true
	hud.set_camp_open(open)

func set_panel_open(open: bool, default_screen := "") -> void:
	panel_open = open
	if open:
		set_camp_open(false)
		if panel != null:
			if default_screen.is_empty() and panel.panel_open and not panel.active_screen.is_empty():
				panel.visible = true
				panel.queue_redraw()
			else:
				var target_screen := default_screen
				if target_screen.is_empty():
					target_screen = "town_hall" if (state != null and int(state.data.town_hall_stage) >= 1) else "cottage"
				panel.open_screen(target_screen)
	elif panel != null:
		panel.close_panel()
	resize(_size)
	_sync_hud()

func open_management_screen(screen_id: String, char_id := "", instance_id := "", plot_id := "") -> void:
	if panel != null:
		panel.open_screen(screen_id, char_id, instance_id, plot_id)
	panel_open = true
	set_camp_open(false)
	panel_mode_requested.emit(true)
	_sync_hud()

func set_dock_layout(height: int, above: bool, next_prefer_dropup := false) -> void:
	menu_height = maxi(0, height)
	menu_above = above and menu_height > 0
	prefer_dropup = next_prefer_dropup
	if hud != null:
		hud.prefer_dropup = prefer_dropup
	if panel != null:
		panel.panel_above = menu_above
	resize(_size)
	_sync_hud()

func resize(value: Vector2) -> void:
	_size = value
	var ox := floorf((value.x - 320.0) * 0.5)
	if menu_height > 0:
		if menu_above:
			_menu_origin = Vector2(ox, 0.0)
			_origin = Vector2(ox, float(menu_height))
		else:
			_origin = Vector2(ox, 0.0)
			_menu_origin = Vector2(ox, 144.0)
	else:
		_origin = Vector2(ox, floorf((value.y - 144.0) * 0.5))
		_menu_origin = _origin + Vector2(0.0, 144.0)
	if display != null:
		display.position = _origin
		display.size = Vector2(320, 144)
	if hud != null:
		hud.position = _origin
		hud.set_drawer_dock(_menu_origin.y - _origin.y, menu_above)
	if panel != null:
		panel.position = _menu_origin

func handle_pointer(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var local: Vector2 = event.position - _origin
		var menu_local: Vector2 = event.position - _menu_origin
		var in_menu := menu_height > 0 and menu_local.y >= 0.0 and menu_local.y < float(menu_height) and menu_local.x >= 0.0 and menu_local.x <= 320.0
		if not event.pressed:
			if _win_drag_started:
				move_requested.emit(event)
			elif _world_pressing and not _world_panning and world != null and not in_menu and local.y >= 0.0 and local.y < 144.0:
				if not (hud != null and hud.captures_point(local)):
					world.click_world(local)
			_win_dragging = false
			_win_drag_started = false
			_world_pressing = false
			_world_panning = false
			return
		# External menu dock (dropup above OR dropdown below) strictly absorbs all pointer input
		if in_menu:
			if panel_open and panel != null:
				panel.handle_click(menu_local)
				return
			if camp_open and hud != null:
				hud.handle_drawer_click(menu_local)
				return
		# Live 320x144 game strip controls
		if local.y < 0.0 or local.y >= 144.0:
			return
		if hud != null and hud.handle_click(local):
			return
		if local.y <= Hud.TOP_BAR_Y:
			_win_dragging = true
			_win_drag_point = event.position
			_win_drag_event = event.duplicate()
			return
		if local.y >= Hud.BOTTOM_BAR_Y:
			return
		_world_pressing = true
		_world_panning = false
		_world_press_local = local
		_world_last_local = local
	elif event is InputEventMouseMotion:
		var local: Vector2 = event.position - _origin
		var menu_local: Vector2 = event.position - _menu_origin
		var in_strip := local.y >= 0.0 and local.y < 144.0
		var in_menu := menu_height > 0 and menu_local.y >= 0.0 and menu_local.y < float(menu_height)
		if hud != null:
			hud.set_hover(local if in_strip else Vector2(-100, -100))
			if camp_open:
				hud.set_drawer_hover(menu_local if in_menu else Vector2(-100, -100))
		if panel != null and panel_open:
			panel.set_hover(menu_local if in_menu else Vector2(-100, -100))
		if _win_dragging:
			if not _win_drag_started and event.position.distance_to(_win_drag_point) >= 4.0:
				move_requested.emit(_win_drag_event)
				_win_drag_started = true
			if _win_drag_started:
				move_requested.emit(event)
		elif _world_pressing and world != null:
			if not _world_panning and local.distance_to(_world_press_local) >= DRAG_THRESHOLD:
				_world_panning = true
			if _world_panning:
				var dx := local.x - _world_last_local.x
				world.pan_camera(-dx)
			_world_last_local = local

func handle_key(event: InputEvent) -> void:
	if event is InputEventKey:
		if panel.panel_open and panel.active_screen == "smithy" and panel.smithy_tab == 0 and panel.workshop_key(event):
			get_viewport().set_input_as_handled()
			return
		# Arrow keys pan Free Camera (A/D strictly reserved for potential manual hero controls!)
		if event.keycode == KEY_LEFT:
			_pan_left_held = event.pressed
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_RIGHT:
			_pan_right_held = event.pressed
			get_viewport().set_input_as_handled()
			return
		if event.pressed and not event.echo:
			if event.keycode == KEY_B:
				action_requested.emit("cycle_view")
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_R:
				_on_raid_requested()
				get_viewport().set_input_as_handled()

func release_controls() -> void:
	_win_dragging = false
	_win_drag_started = false
	_world_pressing = false
	_world_panning = false
	_pan_left_held = false
	_pan_right_held = false

func _on_building_clicked(building_key: String, instance_id := "", plot_id := "") -> void:
	open_management_screen(building_key, "", instance_id, plot_id)

func _on_empty_plot_clicked(plot_id: String) -> void:
	open_management_screen("plot_build", "", "", plot_id)

func _on_hero_clicked(char_id: String) -> void:
	open_management_screen("character", char_id)

func _on_portal_clicked() -> void:
	open_management_screen("expedition")

func _on_world_switched(_world_id: String) -> void:
	_sync_hud()

func _on_select_region(region_id: String) -> void:
	if state != null and state.select_expedition_region(region_id, 1):
		_sync_hud()

func _on_select_objective(obj_id: String) -> void:
	if state != null and state.set_expedition_objective(obj_id):
		if world != null and world.brain != null and world.brain.coordinator != null:
			world.brain.coordinator.clear_all()
		_sync_hud()

func _on_depart_expedition() -> void:
	if world == null or state == null or not state.can_enter_expedition():
		return
	if panel_open:
		panel_mode_requested.emit(false)
	world.request_depart_expedition()
	_sync_hud()

func _on_return_to_town() -> void:
	if world == null or state == null or not state.is_in_expedition():
		return
	if panel_open:
		panel_mode_requested.emit(false)
	world.request_return_to_town()
	_sync_hud()

func _on_select_stage(stage_idx: int) -> void:
	if state != null and state.select_expedition_stage(stage_idx):
		_sync_hud()

func _on_start_stage_from_panel() -> void:
	if panel_open:
		panel_mode_requested.emit(false)
	_on_raid_requested()

func _on_start_outbreak_from_panel() -> void:
	if world == null or state == null or state.is_in_town() or not state.is_safe_phase():
		return
	if panel_open:
		panel_mode_requested.emit(false)
	world.start_dungeon_raid(true)
	_sync_hud()

func _on_save_requested() -> void:
	action_requested.emit("save")
	if hud != null:
		hud.flash_saved()

func _on_camera_follow(hero_id: String) -> void:
	if world != null:
		world.set_camera_follow(hero_id)
		_sync_hud()

func _on_camera_free() -> void:
	if world != null:
		world.set_camera_free()
		_sync_hud()

func _on_approve_build(plot_id: String, bkey: String) -> void:
	if state != null and state.approve_build(plot_id, bkey):
		if world != null:
			world.refresh_buildings()
			if world.brain != null and world.brain.coordinator != null:
				world.brain.coordinator.trigger_immediate_recheck()
			var px := float(Balance.PLOT_SPECS.get(plot_id, {}).get("x", 158.0))
			var title := str(Balance.BUILDING_META.get(bkey, {}).get("label", bkey.to_upper()))
			world._add_popup(Vector2(px, world.REAR_Y - 40.0), "APPROVED %s" % title, Color("c4e68a"))
		_sync_hud()

func _on_cancel_project(plot_id: String) -> void:
	if state != null and state.cancel_project(plot_id):
		if world != null:
			world.brain.coordinator.on_build_finished(plot_id)
			world.refresh_buildings()
		_sync_hud()

func _on_item_action(item_id: String) -> void:
	_on_item_action_for_char(item_id, "")

func _on_item_action_for_char(item_id: String, char_id: String) -> void:
	if state == null:
		return
	var changed := false
	if state.is_item_owned(item_id):
		changed = state.toggle_equip(item_id, char_id)
	elif state.can_buy_item(item_id):
		changed = state.buy_item(item_id, char_id)
	if changed and world != null:
		world.refresh_equipment()
		var spec: Dictionary = Equip.template(item_id)
		var verb := "EQUIPPED" if state.is_item_equipped(item_id) else "UNEQUIPPED"
		var anchor: Vector2 = world.hero.position if world.hero != null else Vector2(120, 114)
		world._add_popup(anchor + Vector2(0, -36), "%s %s" % [verb, str(spec.get("short", item_id))], Color("ffd866"))
		_sync_hud()

func _on_buy_equipment(template_id: String, char_id: String) -> void:
	if state == null:
		return
	var res: Dictionary = state.buy_equipment(template_id, char_id)
	if res.get("ok", false) and world != null:
		world.refresh_equipment()
		var tpl: Dictionary = Equip.template(template_id)
		var eq_by := str(res.get("equipped_by", ""))
		var verb := "EQUIPPED" if not eq_by.is_empty() else "STASHED"
		var anchor: Vector2 = world.hero.position if world.hero != null else Vector2(120, 114)
		world._add_popup(anchor + Vector2(0, -36), "%s %s" % [verb, str(tpl.get("short", template_id))], Equip.rarity_color(str(tpl.get("rarity", "normal"))))
		_sync_hud()

func _on_monster_craft(template_id: String, char_id: String) -> void:
	if state == null:
		return
	var res: Dictionary = state.monster_craft_item(template_id, char_id)
	if res.get("ok", false) and world != null:
		world.refresh_equipment()
		world.trigger_forge_sequence(2)
		var tpl: Dictionary = Equip.template(template_id)
		var verb := "MW! " if bool(res.get("masterwork", false)) else ("EQUIP " if bool(res.get("equipped", false)) else "CRAFT ")
		var anchor: Vector2 = world.hero.position if world.hero != null else Vector2(120, 114)
		world._add_popup(anchor + Vector2(0, -38), "%s%s" % [verb, str(tpl.get("short", template_id))], Equip.rarity_color(str(res.get("rarity", "normal"))))
		_sync_hud()

func _on_buy_wares(slot_idx: int, char_id: String) -> void:
	if state == null:
		return
	var res: Dictionary = state.buy_wares(slot_idx, char_id)
	if res.get("ok", false) and world != null:
		world.refresh_equipment()
		var tpl: Dictionary = Equip.template(str(res.get("template_id", "")))
		var rar := str(res.get("rarity", "normal"))
		var eq_by := str(res.get("equipped_by", ""))
		var verb := "EQUIPPED" if not eq_by.is_empty() else "STASHED"
		var anchor: Vector2 = world.hero.position if world.hero != null else Vector2(120, 114)
		world._add_popup(anchor + Vector2(0, -36), "%s %s" % [verb, str(tpl.get("short", "ITEM"))], Equip.rarity_color(rar))
		_sync_hud()

func _on_build_changed() -> void:
	if world != null:
		world.refresh_equipment()
		_sync_hud()

func _on_equip_item(char_id: String, item_uid: String) -> void:
	if state == null:
		return
	var res: Dictionary = state.equip_item(char_id, item_uid)
	if res.get("ok", false) and world != null:
		world.refresh_equipment()
		var tpl: Dictionary = state.item_template(item_uid)
		var verb := "MOVED" if not str(res.get("transferred_from", "")).is_empty() else "EQUIPPED"
		var anchor: Vector2 = world.hero.position if world.hero != null else Vector2(120, 114)
		world._add_popup(anchor + Vector2(0, -36), "%s %s" % [verb, str(tpl.get("short", item_uid))], Color("9ee69a"))
		_sync_hud()

func _on_unequip_slot(char_id: String, slot: String) -> void:
	if state == null:
		return
	var res: Dictionary = state.unequip_slot(char_id, slot)
	if res.get("ok", false) and world != null:
		world.refresh_equipment()
		var anchor: Vector2 = world.hero.position if world.hero != null else Vector2(120, 114)
		world._add_popup(anchor + Vector2(0, -36), "UNEQUIPPED %s" % slot.to_upper().left(3), Color("d5dce4"))
		_sync_hud()

func _on_recover_starter(char_id: String) -> void:
	if state == null:
		return
	var res: Dictionary = state.recover_starter_armor(char_id)
	if res.get("ok", false) and world != null:
		world.refresh_equipment()
		var anchor: Vector2 = world.hero.position if world.hero != null else Vector2(120, 114)
		world._add_popup(anchor + Vector2(0, -36), "STARTER RESTORED", Color("9ee69a"))
		_sync_hud()

func _on_workshop_completed(action: String) -> void:
	world.refresh_equipment()
	if action in ["craft", "enhance"]:
		world.trigger_forge_sequence(2)
	_sync_hud()

func _on_assign_med_bed(char_id: String) -> void:
	if state != null and state.assign_med_bed(char_id):
		var c: Dictionary = state.character(char_id)
		if world != null and world.props.has("medical_camp"):
			world._add_popup(world.props["medical_camp"].position + Vector2(0, -36), "ADMIT %s" % str(c.get("name", "HERO")).left(6), Color("9ee69a"))
		_sync_hud()

func _on_remove_med_bed(char_id: String) -> void:
	if state != null and state.remove_med_bed(char_id):
		_sync_hud()

func _on_recruit_visitor(visitor_id: String) -> void:
	if state == null:
		return
	var res: Dictionary = state.recruit_visitor(visitor_id)
	if res.get("ok", false):
		var c: Dictionary = res.get("character", {})
		if world != null and world.props.has("tavern"):
			world._add_popup(world.props["tavern"].position + Vector2(0, -40), "HIRED %s!" % str(c.get("name", "HERO")).left(6), Color("9ee69a"))
		_sync_hud()

func _on_dismiss_visitor(visitor_id: String) -> void:
	if state != null and state.dismiss_visitor(visitor_id):
		_sync_hud()

func _on_start_training(char_id: String, target_class: String, barracks_id := "") -> void:
	if state != null and state.start_training(char_id, target_class, barracks_id):
		var c: Dictionary = state.character(char_id)
		var clbl := str(Balance.CLASS_SPECS.get(target_class, {}).get("short", "HERO"))
		var bpid: String = state.building_plot("barracks", barracks_id)
		var bprop: Node2D = world.plot_props.get(bpid, world.props.get("barracks")) if world != null else null
		if bprop != null and is_instance_valid(bprop):
			world._add_popup(bprop.position + Vector2(0, -40), "TRAIN %s %s" % [str(c.get("name", "CIV")).left(6), clbl], Color("ffd866"))
		_sync_hud()

func _on_swap_party(reserve_id: String, active_slot_idx: int) -> void:
	if state != null and state.swap_party_member(reserve_id, active_slot_idx):
		if world != null:
			world.rebuild_party()
			var c: Dictionary = state.character(reserve_id)
			if world.hero != null:
				world._add_popup(world.hero.position + Vector2(0, -36), "DEPLOY %s!" % str(c.get("name", "HERO")).left(6), Color("8ce8ff"))
		_sync_hud()

func _on_remove_party(char_id: String) -> void:
	if state != null and state.remove_from_party(char_id):
		if world != null:
			world.rebuild_party()
		_sync_hud()

func _on_raid_requested() -> void:
	if world == null or state == null:
		return
	if world.retry_settlement():
		return
	if state.is_in_town():
		_on_portal_clicked()
		return
	if state.is_safe_phase():
		world.start_dungeon_raid()

func _on_abort_raid_requested() -> void:
	if world != null and state != null and state.is_dungeon_phase():
		world.abort_dungeon_raid()

func _on_stage_cycled(delta_step: int) -> void:
	if state != null and state.cycle_selected_dungeon(delta_step):
		_sync_hud()

func _on_reset_confirmed() -> void:
	if state != null and state.reset_run():
		world.reset_world()
		_sync_hud()
