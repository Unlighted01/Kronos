extends Node2D
## Dedicated Contextual 320x144 External Management Panel (M3-F Overhaul):
## - Building Interfaces (B): Opens strictly the clicked building instance (no universal building nav bar!)
##   - Cottage #1..#3 (plot-specific stage, housing slots, independent upgrade/cancel, resident placeholder)
##   - Barracks #1..#2 (instance-specific 1-slot class training, NO waiting queue, +15% catch-up XP info)
##   - Blacksmith (per-hero forging, weapon shop buy/equip, crafting/armor placeholders)
##   - Tavern (visitors, hire/dismiss, Lv 1..4 upgrade)
##   - Medical Camp (2 treatment beds, recovery rates, injured roster)
##   - Town Hall (town overview + 9-plot construction manager + active party dispatch)
##   - Plot Build Picker (contextual empty-plot build menu respecting unique/repeatable caps)
##   - Expedition Portal (region/objective selection, depart, stage fight/abort, return)
## - Character Interface (Option A Side-by-Side):
##   - Left (C, 206px): 3 compact tabs (OVRVW | EQUIP | TRAIT) displaying real CharacterStats & placeholders
##   - Right (CP, 102px): Live animated 2x sculpted character sprite with real 6-layer paper-doll gear
##     reusing the already-cached rpg_heroes atlas (0 extra ContentCatalog slots!).
const Type = preload("res://ui/PixelType.gd")
const Balance = preload("res://rpg/RpgBalance.gd")
const Format = preload("res://core/StateFormat.gd")
const Stats = preload("res://rpg/CharacterStats.gd")
const ExpCatalog = preload("res://rpg/ExpeditionCatalog.gd")
const Equip = preload("res://rpg/EquipmentCatalog.gd")

signal close_requested
signal approve_build_requested(plot_id: String, building_key: String)
signal cancel_project_requested(plot_id: String)
signal workshop_completed(action: String)
signal item_action_for_char_requested(item_id: String, char_id: String)
signal buy_equipment_requested(template_id: String, char_id: String)
signal buy_wares_requested(slot_idx: int, char_id: String)
signal equip_item_requested(char_id: String, item_uid: String)
signal unequip_slot_requested(char_id: String, slot: String)
signal recover_starter_requested(char_id: String)
signal assign_med_bed_requested(char_id: String)
signal remove_med_bed_requested(char_id: String)
signal camera_follow_requested(char_id: String)
signal recruit_visitor_requested(visitor_id: String)
signal dismiss_visitor_requested(visitor_id: String)
signal start_training_requested(char_id: String, target_class: String, barracks_id: String)
signal swap_party_requested(reserve_id: String, active_slot_idx: int)
signal remove_party_requested(char_id: String)
signal select_region_requested(region_id: String)
signal select_objective_requested(obj_id: String)
signal depart_expedition_requested
signal return_town_requested
signal start_stage_requested
signal abort_stage_requested

const PANEL_RECT := Rect2(0, 0, 320, 144)
const BODY_RECT := Rect2(4, 21, 312, 119)
const BTN_CLOSE := Rect2(298, 3, 18, 15)

# Expedition Portal screen buttons
const BTN_EXP_DEPART := Rect2(8, 110, 194, 24)
const BTN_EXP_STAGE := Rect2(8, 110, 148, 24)
const BTN_EXP_RETURN := Rect2(162, 110, 150, 24)

# Cottage instance buttons
const BTN_COT_ACTION := Rect2(8, 108, 184, 24)
const BTN_COT_HEROES := Rect2(198, 108, 114, 24)

# Blacksmith screen buttons & sub-tabs (FORGE | SHOP | WARES)
const BTN_SMTH_TAB_FORGE := Rect2(132, 3, 50, 15)
const BTN_SMTH_TAB_SHOP := Rect2(185, 3, 50, 15)
const BTN_SMTH_TAB_WARES := Rect2(238, 3, 54, 15)
const BTN_SMTH_PREV := Rect2(8, 25, 18, 16)
const BTN_SMTH_NEXT := Rect2(294, 25, 18, 16)
const BTN_SMTH_FORGE := Rect2(14, 92, 138, 20)
const BTN_SMTH_ITEM := Rect2(168, 92, 138, 20)
const BTN_SHOP_WPN := Rect2(8, 24, 42, 14)
const BTN_SHOP_ARM := Rect2(53, 24, 42, 14)
const BTN_SHOP_ACC := Rect2(98, 24, 42, 14)
const BTN_SHOP_PG_PREV := Rect2(272, 24, 18, 14)
const BTN_SHOP_PG_NEXT := Rect2(294, 24, 18, 14)

# Tavern buttons
const BTN_TAV_UPGRADE := Rect2(246, 23, 66, 13)

# Barracks instance training buttons
const BTN_BRKS_PREV := Rect2(11, 41, 14, 14)
const BTN_BRKS_NEXT := Rect2(138, 41, 14, 14)
const BTN_BRKS_PAL := Rect2(156, 51, 48, 16)
const BTN_BRKS_RNG := Rect2(207, 51, 48, 16)
const BTN_BRKS_MAG := Rect2(258, 51, 48, 16)

# Town Hall sub-tabs
const BTN_HALL_TAB_OVRVW := Rect2(158, 3, 64, 15)
const BTN_HALL_TAB_PLOTS := Rect2(226, 3, 66, 15)
const BTN_HALL_OPEN_PLOTS := Rect2(16, 106, 136, 22)

# Character (Option A Side-by-Side: C on Left 206px, CP on Right 102px)
const CHAR_LEFT_RECT := Rect2(4, 21, 206, 119)
const CHAR_RIGHT_RECT := Rect2(214, 21, 102, 119)
const BTN_CHAR_PREV := Rect2(6, 3, 16, 15)
const BTN_CHAR_NEXT := Rect2(114, 3, 16, 15)
const BTN_CHAR_BENCH := Rect2(210, 3, 42, 15)
const BTN_CHAR_CAM := Rect2(254, 3, 40, 15)
const BTN_CHAR_DEPLOY := Rect2(228, 3, 66, 15)
const BTN_CHAR_SMTH := Rect2(158, 41, 48, 13)
const BTN_CHAR_RECOVER := Rect2(102, 41, 52, 13)
const BTN_PICK_UNEQUIP := Rect2(108, 41, 54, 13)
const BTN_PICK_BACK := Rect2(166, 41, 40, 13)
const BTN_PICK_PREV := Rect2(168, 122, 18, 13)
const BTN_PICK_NEXT := Rect2(188, 122, 18, 13)
const BTN_INSPECT_CONFIRM := Rect2(8, 118, 130, 17)
const BTN_INSPECT_CANCEL := Rect2(142, 118, 64, 17)
const CHAR_TABS := ["OVRVW", "EQUIP", "TRAIT"]

var state: RefCounted
var icons_tex: Texture2D
var icons_meta: Dictionary = {}
var heroes_tex: Texture2D
var actors_meta: Dictionary = {}
var party_tasks: Dictionary = {}
var camera_mode := "follow"
var camera_target := "founder_paladin"
var reduced_motion := false

var panel_open := false
var panel_above := false
var active_screen := "cottage"
var selected_char_id := "founder_paladin"
var selected_building_id := ""
var selected_plot_id := ""
var char_tab := 0        # 0=OVRVW, 1=EQUIP, 2=TRAIT
var town_hall_tab := 0   # 0=OVERVIEW, 1=PLOTS
var smithy_tab := 0      # 0=FORGE, 1=SHOP, 2=WARES
const WORK_ACTIONS := ["craft", "enhance", "dismantle", "graduate"]
const WORK_PREV := Rect2(8, 119, 38, 18)
const WORK_NEXT := Rect2(50, 119, 38, 18)
const WORK_CANCEL := Rect2(94, 119, 68, 18)
const WORK_ACCEPT := Rect2(168, 119, 144, 18)
var work_action := "craft"
var work_index := 0
var work_confirm_focus := false
var work_pending: Dictionary = {}
var work_message := ""
var work_result_detail := ""
var shop_slot_filter := "weapon"
var shop_page := 0
var equip_picker_slot := ""
var equip_picker_page := 0
var equip_inspect_uid := ""
var _train_civ_idx := 0
var _hover_pos := Vector2(-100, -100)
var _preview_time := 0.0

func setup(rpg_state: RefCounted, texture: Texture2D, meta: Dictionary, hero_sheet: Texture2D = null, actor_specs: Dictionary = {}) -> void:
	state = rpg_state
	icons_tex = texture
	icons_meta = meta
	heroes_tex = hero_sheet
	actors_meta = actor_specs
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false

func _process(delta: float) -> void:
	if not panel_open or active_screen != "character" or reduced_motion:
		return
	var prev_f := int(floorf(_preview_time * 6.0))
	_preview_time += delta
	if int(floorf(_preview_time * 6.0)) != prev_f:
		queue_redraw()

func open_screen(screen_id: String, char_id := "", instance_id := "", plot_id := "") -> void:
	if not char_id.is_empty() and state != null and state.data.characters.has(char_id):
		selected_char_id = char_id
	elif state != null and not state.data.characters.has(selected_char_id):
		selected_char_id = state.lead_character_id()

	work_pending.clear()
	work_message = ""
	selected_building_id = instance_id
	selected_plot_id = plot_id
	if screen_id in ["cottage", "barracks", "smithy", "town_hall", "medical_camp", "tavern"] and state != null:
		_resolve_building_context(screen_id)
	elif screen_id == "plot_build" and selected_plot_id.is_empty() and state != null:
		for pid: String in state.guild_plot_keys():
			if state.plot_building(pid).is_empty() and not state.data.projects.has(pid):
				selected_plot_id = pid
				break

	var fallback := "expedition" if (state != null and state.is_in_expedition()) else "cottage"
	active_screen = screen_id if _is_screen_available(screen_id) else fallback
	if active_screen == "town_hall":
		town_hall_tab = 0
	equip_picker_slot = ""
	equip_picker_page = 0
	equip_inspect_uid = ""
	panel_open = true
	visible = true
	queue_redraw()

func _resolve_building_context(bkey: String) -> void:
	if state == null:
		return
	if not selected_building_id.is_empty():
		var inst: Dictionary = state.building_instance(selected_building_id)
		if not inst.is_empty() and str(inst.get("type", "")) == bkey:
			selected_plot_id = str(inst.get("plot_id", ""))
			return
	if not selected_plot_id.is_empty():
		var on_plot: Dictionary = state.building_on_plot(selected_plot_id)
		if not on_plot.is_empty() and str(on_plot.get("type", "")) == bkey:
			selected_building_id = str(on_plot.get("id", ""))
			return
	var list: Array[Dictionary] = state.buildings_of_type(bkey)
	if not list.is_empty():
		selected_building_id = str(list[0].get("id", ""))
		selected_plot_id = str(list[0].get("plot_id", ""))

func close_panel() -> void:
	panel_open = false
	visible = false
	_hover_pos = Vector2(-100, -100)
	queue_redraw()

func set_hover(local_pos: Vector2) -> void:
	if not panel_open:
		return
	if local_pos != _hover_pos:
		_hover_pos = local_pos
		queue_redraw()

func _is_screen_available(screen_id: String) -> bool:
	if state == null:
		return false
	match screen_id:
		"character", "expedition":
			return true
		"plot_build":
			return state.is_in_town() and not selected_plot_id.is_empty()
		"cottage":
			return state.is_in_town()
		"smithy":
			return state.is_in_town() and int(state.data.smithy_stage) >= 1
		"town_hall":
			return state.is_in_town() and int(state.data.town_hall_stage) >= 1
		"barracks":
			return state.is_in_town() and state.built_building_count("barracks") >= 1
		"medical_camp":
			return state.is_in_town() and int(state.data.medical_camp_stage) >= 1
		"tavern":
			return state.is_in_town() and int(state.data.tavern_stage) >= 1
		_:
			return false

func _ensure_selected_char() -> String:
	if state == null:
		return ""
	if state.data.characters.has(selected_char_id):
		return selected_char_id
	selected_char_id = state.lead_character_id()
	return selected_char_id

# =============================================================================
# GEOMETRY HELPERS
# =============================================================================
func _char_tab_rect(idx: int) -> Rect2:
	return Rect2(8 + idx * 66, 25, 64, 14)

func _char_swap_slot_rect(slot_idx: int) -> Rect2:
	return Rect2(236 + slot_idx * 19, 3, 17, 15)

func _exp_region_rect(idx: int) -> Rect2:
	var col := idx % 2
	var row := int(idx / 2)
	return Rect2(8 + col * 154, 37 + row * 25, 150, 22)

func _exp_obj_rect(idx: int) -> Rect2:
	return Rect2(38 + idx * 55, 89, 53, 16)

func _tavern_hire_rect(idx: int) -> Rect2:
	return Rect2(216, 42 + idx * 24, 72, 16)

func _tavern_dismiss_rect(idx: int) -> Rect2:
	return Rect2(291, 42 + idx * 24, 18, 16)

func _med_bed_release_rect(bed_idx: int) -> Rect2:
	return Rect2(8 + bed_idx * 155 + 109, 42, 36, 14)

func _med_roster_btn_rect(row_idx: int) -> Rect2:
	return Rect2(254, 83 + row_idx * 18, 54, 14)

func _barracks_info_rect(row_idx: int) -> Rect2:
	return Rect2(262, 77 + row_idx * 20, 46, 15)

func _hall_project_cancel_rect(row_idx: int) -> Rect2:
	return Rect2(110, 68 + row_idx * 34, 46, 14)

func _hall_hero_row_rect(row_idx: int) -> Rect2:
	return Rect2(168, 52 + row_idx * 27, 140, 24)

func _hall_plot_cell_rect(idx: int) -> Rect2:
	var col := idx % 3
	var row := int(idx / 3)
	return Rect2(8 + col * 102, 26 + row * 37, 98, 33)

func _plot_build_card_rect(idx: int) -> Rect2:
	var col := idx % 2
	var row := int(idx / 2)
	return Rect2(8 + col * 154, 26 + row * 37, 150, 33)

# =============================================================================
# POINTER ROUTING
# =============================================================================
func handle_click(local_pos: Vector2) -> bool:
	if not panel_open or not PANEL_RECT.has_point(local_pos):
		return false
	if BTN_CLOSE.has_point(local_pos):
		close_requested.emit()
		return true
	if state == null:
		return true
	match active_screen:
		"cottage": _click_cottage(local_pos)
		"tavern": _click_tavern(local_pos)
		"smithy": _click_smithy(local_pos)
		"medical_camp": _click_medical_camp(local_pos)
		"barracks": _click_barracks(local_pos)
		"town_hall": _click_town_hall(local_pos)
		"plot_build": _click_plot_build(local_pos)
		"character": _click_character(local_pos)
		"expedition": _click_expedition(local_pos)
	return true

func _click_expedition(pos: Vector2) -> void:
	if state.is_in_town():
		for i: int in ExpCatalog.REGION_ORDER.size():
			if _exp_region_rect(i).has_point(pos):
				var rid: String = str(ExpCatalog.REGION_ORDER[i])
				if state.is_region_unlocked(rid):
					select_region_requested.emit(rid)
				return
	if not state.is_dungeon_phase():
		for i: int in ExpCatalog.OBJECTIVE_ORDER.size():
			if _exp_obj_rect(i).has_point(pos):
				select_objective_requested.emit(str(ExpCatalog.OBJECTIVE_ORDER[i]))
				return
	if state.is_in_town():
		if BTN_EXP_DEPART.has_point(pos) and state.can_enter_expedition():
			depart_expedition_requested.emit()
	else:
		if BTN_EXP_STAGE.has_point(pos):
			if state.is_safe_phase():
				start_stage_requested.emit()
			else:
				abort_stage_requested.emit()
		elif BTN_EXP_RETURN.has_point(pos):
			return_town_requested.emit()

func _click_cottage(pos: Vector2) -> void:
	_resolve_building_context("cottage")
	var pid := selected_plot_id if not selected_plot_id.is_empty() else "plot_0"
	if BTN_COT_HEROES.has_point(pos):
		open_screen("character", selected_char_id)
		return
	if BTN_COT_ACTION.has_point(pos):
		if state.data.projects.has(pid):
			var p: Dictionary = state.data.projects[pid]
			if not bool(p.get("cost_paid", false)):
				cancel_project_requested.emit(pid)
		elif state.can_approve_build(pid, "cottage"):
			approve_build_requested.emit(pid, "cottage")

func _click_tavern(pos: Vector2) -> void:
	if BTN_TAV_UPGRADE.has_point(pos):
		var tpid: String = state.building_plot("tavern")
		if not tpid.is_empty():
			if state.data.projects.has(tpid):
				var p: Dictionary = state.data.projects[tpid]
				if not bool(p.get("cost_paid", false)):
					cancel_project_requested.emit(tpid)
			elif state.can_approve_build(tpid, "tavern"):
				approve_build_requested.emit(tpid, "tavern")
		return
	var visitors: Array = state.tavern_visitors()
	for i: int in mini(4, visitors.size()):
		var v: Dictionary = visitors[i]
		var vid := str(v.get("id", ""))
		if _tavern_hire_rect(i).has_point(pos):
			if state.can_recruit_visitor(vid):
				recruit_visitor_requested.emit(vid)
			return
		if _tavern_dismiss_rect(i).has_point(pos):
			dismiss_visitor_requested.emit(vid)
			return

func _click_smithy(pos: Vector2) -> void:
	if BTN_SMTH_TAB_FORGE.has_point(pos):
		smithy_tab = 0
		queue_redraw()
		return
	if BTN_SMTH_TAB_SHOP.has_point(pos):
		work_pending.clear()
		smithy_tab = 1
		shop_page = 0
		queue_redraw()
		return
	if BTN_SMTH_TAB_WARES.has_point(pos):
		work_pending.clear()
		smithy_tab = 2
		queue_redraw()
		return
	if smithy_tab == 2:
		var info: Dictionary = state.wares_info()
		var stock: Array = info.get("stock", [])
		var sel_cid := _ensure_selected_char()
		for ri: int in mini(3, stock.size()):
			if _wares_buy_rect(ri).has_point(pos):
				buy_wares_requested.emit(ri, sel_cid)
				return
		return
	if smithy_tab == 1:
		if BTN_SHOP_WPN.has_point(pos):
			shop_slot_filter = "weapon"
			shop_page = 0
			queue_redraw()
			return
		if BTN_SHOP_ARM.has_point(pos):
			shop_slot_filter = "armor"
			shop_page = 0
			queue_redraw()
			return
		if BTN_SHOP_ACC.has_point(pos):
			shop_slot_filter = "accessory"
			shop_page = 0
			queue_redraw()
			return
		var tpls := Equip.shop_templates_for_slot(shop_slot_filter)
		var max_pg := maxi(0, int((tpls.size() - 1) / 3))
		if BTN_SHOP_PG_PREV.has_point(pos):
			shop_page = maxi(0, shop_page - 1)
			queue_redraw()
			return
		if BTN_SHOP_PG_NEXT.has_point(pos):
			shop_page = mini(max_pg, shop_page + 1)
			queue_redraw()
			return
		var start_idx := shop_page * 3
		for row_i: int in 3:
			var idx := start_idx + row_i
			if idx >= tpls.size():
				break
			if _shop_buy_rect(row_i).has_point(pos):
				var tid := tpls[idx]
				var sel_cid := _ensure_selected_char()
				buy_equipment_requested.emit(tid, sel_cid)
				return
		return
	_click_workshop(pos)

func workshop_key(event: InputEventKey) -> bool:
	if event.keycode not in [KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_BACKSPACE, KEY_TAB]:
		return false
	if not event.pressed or event.echo:
		return true
	match event.keycode:
		KEY_TAB:
			var direction := -1 if event.shift_pressed else 1
			var idx := posmod(WORK_ACTIONS.find(work_action) + direction, WORK_ACTIONS.size())
			_click_workshop(_work_tab(idx).get_center())
		KEY_LEFT, KEY_RIGHT:
			if work_pending.is_empty():
				_click_workshop((WORK_PREV if event.keycode == KEY_LEFT else WORK_NEXT).get_center())
			else:
				work_confirm_focus = event.keycode == KEY_RIGHT
				queue_redraw()
		KEY_ENTER, KEY_KP_ENTER:
			var accept := work_pending.is_empty() or work_confirm_focus
			_click_workshop((WORK_ACCEPT if accept else WORK_CANCEL).get_center())
		KEY_BACKSPACE:
			_click_workshop(WORK_CANCEL.get_center())
	return true

func _work_keys() -> Array:
	if work_action == "craft":
		return Equip.SHOP_ORDER
	if work_action == "graduate":
		var veterans := []
		for cid in state.all_character_ids():
			if state.character(cid).has("veteran"):
				veterans.append(cid)
		return veterans
	return state.inventory_items().keys()

func _work_tab(i: int) -> Rect2:
	return Rect2(8 + i * 77, 24, 74, 14)

func _work_button(rect: Rect2, label: String, active := false) -> void:
	draw_rect(rect, Color("453823") if active else Color("26333e"))
	draw_rect(rect, Color("e0b667") if active else Color("607485"), false, 1)
	_draw_centered(rect, label, Color("ffedc7") if active else Color("d4dee6"))

func _work_quote() -> Dictionary:
	var keys := _work_keys()
	if keys.is_empty():
		return {}
	work_index = clampi(work_index, 0, keys.size() - 1)
	var key := str(keys[work_index])
	var action := work_action
	if action == "dismantle":
		var item: Dictionary = state.item_instance(key)
		if item.locked and not Equip.is_starter_template(str(item.template_id)):
			action = "unlock"
	return state.workshop_quote(action, key)

func _click_workshop(pos: Vector2) -> void:
	for i in WORK_ACTIONS.size():
		if _work_tab(i).has_point(pos):
			work_action = WORK_ACTIONS[i]
			work_index = 0
			work_message = ""
			work_pending.clear()
			queue_redraw()
			return
	if WORK_CANCEL.has_point(pos):
		work_message = ""
		work_pending.clear()
	elif WORK_PREV.has_point(pos) or WORK_NEXT.has_point(pos):
		var size := _work_keys().size()
		if size > 0:
			work_index = posmod(work_index + (1 if WORK_NEXT.has_point(pos) else -1), size)
		work_message = ""
		work_pending.clear()
	elif WORK_ACCEPT.has_point(pos):
		if not work_message.is_empty():
			work_message = ""
		elif work_pending.is_empty():
			var q := _work_quote()
			if q.get("ok", false):
				work_pending = q
				work_confirm_focus = false
		else:
			var result: Dictionary = state.workshop_confirm(work_pending, true)
			work_message = str(result.get("reason", "Completed")).to_upper()
			work_result_detail = ""
			if result.get("ok", false):
				if result.action == "craft":
					var item: Dictionary = state.item_instance(result.uid)
					work_message = "%s %s" % ["MASTERWORK" if result.masterwork else "CRAFTED", Equip.template(item.template_id).short]
					work_result_detail = "%s  %s" % [Equip.rarity_short(item.rarity), Equip.instance_summary(item, 38)]
				else:
					work_message = "%s COMPLETE" % str(result.action).to_upper()
				workshop_completed.emit(result.action)
			work_pending.clear()
	queue_redraw()

func _cost_text(amounts: Dictionary) -> String:
	return "%dG %dW %dS" % [int(amounts.get("gold", 0)), int(amounts.get("wood", 0)), int(amounts.get("stone", 0))]

func _delta_text(delta: Dictionary) -> String:
	for stat in delta:
		return "+%d %s" % [delta[stat], str(stat).replace("phys_atk", "PATK").replace("magic_power", "MPOW").replace("max_hp", "HP").to_upper()]
	return "+0"

func _shop_buy_rect(row_i: int) -> Rect2:
	return Rect2(246, 44 + row_i * 27, 62, 19)

func _wares_buy_rect(row_i: int) -> Rect2:
	return Rect2(246, 42 + row_i * 29, 62, 20)

func _char_equip_slot_rect(slot_idx: int) -> Rect2:
	return Rect2(8, 56 + slot_idx * 22, 198, 20)

func _char_picker_row_rect(row_i: int) -> Rect2:
	return Rect2(8, 56 + row_i * 22, 198, 20)

func _click_medical_camp(pos: Vector2) -> void:
	var beds: Array[String] = state.med_bed_ids()
	for bi: int in mini(Balance.MEDICAL_BED_CAPACITY, beds.size()):
		if _med_bed_release_rect(bi).has_point(pos):
			remove_med_bed_requested.emit(beds[bi])
			return
	var injured := _injured_or_party_ids()
	for ri: int in mini(3, injured.size()):
		var cid := injured[ri]
		if _med_roster_btn_rect(ri).has_point(pos):
			var c: Dictionary = state.character(cid)
			if bool(c.status.get("in_med_bed", false)):
				remove_med_bed_requested.emit(cid)
			elif state.can_assign_med_bed(cid):
				assign_med_bed_requested.emit(cid)
			return

func _click_barracks(pos: Vector2) -> void:
	_resolve_building_context("barracks")
	var bid := selected_building_id
	var svc: Dictionary = state.barracks_slot_info(bid)
	var active_trainee := str(svc.get("trainee_id", ""))
	if active_trainee.is_empty():
		var civs: Array[String] = state.trainable_civilian_ids()
		if not civs.is_empty():
			_train_civ_idx = clampi(_train_civ_idx, 0, civs.size() - 1)
			if BTN_BRKS_PREV.has_point(pos):
				_train_civ_idx = (_train_civ_idx - 1 + civs.size()) % civs.size()
				queue_redraw()
				return
			if BTN_BRKS_NEXT.has_point(pos):
				_train_civ_idx = (_train_civ_idx + 1) % civs.size()
				queue_redraw()
				return
			var civ_id := civs[_train_civ_idx]
			if BTN_BRKS_PAL.has_point(pos) and state.can_start_training(civ_id, "paladin", bid):
				start_training_requested.emit(civ_id, "paladin", bid)
				return
			if BTN_BRKS_RNG.has_point(pos) and state.can_start_training(civ_id, "ranger", bid):
				start_training_requested.emit(civ_id, "ranger", bid)
				return
			if BTN_BRKS_MAG.has_point(pos) and state.can_start_training(civ_id, "mage", bid):
				start_training_requested.emit(civ_id, "mage", bid)
				return
	var party: Array[String] = state.active_party_ids()
	for i: int in mini(3, party.size()):
		if _barracks_info_rect(i).has_point(pos):
			open_screen("character", party[i])
			return

func _click_town_hall(pos: Vector2) -> void:
	if BTN_HALL_TAB_OVRVW.has_point(pos):
		town_hall_tab = 0
		queue_redraw()
		return
	if BTN_HALL_TAB_PLOTS.has_point(pos):
		town_hall_tab = 1
		queue_redraw()
		return
	if town_hall_tab == 1:
		for idx: int in Format.PLOT_KEYS.size():
			if _hall_plot_cell_rect(idx).has_point(pos):
				var pid: String = Format.PLOT_KEYS[idx]
				var inst: Dictionary = state.building_on_plot(pid)
				if not inst.is_empty():
					var bkey := str(inst.get("type", ""))
					var st := int(inst.get("stage", 0))
					if st >= 1 or pid == "plot_0":
						open_screen(bkey, "", str(inst.get("id", "")), pid)
				elif not state.data.projects.has(pid):
					open_screen("plot_build", "", "", pid)
				elif not bool(state.data.projects[pid].get("cost_paid", false)):
					cancel_project_requested.emit(pid)
				return
		return
	# Overview tab
	var row := 0
	for pid: String in Format.PLOT_KEYS:
		if not state.data.projects.has(pid):
			continue
		var p: Dictionary = state.data.projects[pid]
		if not bool(p.get("cost_paid", false)) and _hall_project_cancel_rect(row).has_point(pos):
			cancel_project_requested.emit(pid)
			return
		row += 1
		if row >= 2:
			break
	if row == 0 and BTN_HALL_OPEN_PLOTS.has_point(pos):
		town_hall_tab = 1
		queue_redraw()
		return
	var party: Array[String] = state.active_party_ids()
	for i: int in mini(3, party.size()):
		if _hall_hero_row_rect(i).has_point(pos):
			open_screen("character", party[i])
			return

func _click_plot_build(pos: Vector2) -> void:
	if selected_plot_id.is_empty():
		return
	for i: int in Format.BUILDING_KEYS.size():
		if _plot_build_card_rect(i).has_point(pos):
			var bkey: String = Format.BUILDING_KEYS[i]
			if state.can_approve_build(selected_plot_id, bkey):
				approve_build_requested.emit(selected_plot_id, bkey)
				close_requested.emit()
			return

func _click_character(pos: Vector2) -> void:
	var all_ids: Array[String] = state.all_character_ids()
	if all_ids.is_empty():
		return
	var cid := _ensure_selected_char()
	var idx := maxi(0, all_ids.find(cid))
	if BTN_CHAR_PREV.has_point(pos):
		selected_char_id = all_ids[(idx - 1 + all_ids.size()) % all_ids.size()]
		equip_picker_slot = ""
		equip_picker_page = 0
		queue_redraw()
		return
	if BTN_CHAR_NEXT.has_point(pos):
		selected_char_id = all_ids[(idx + 1) % all_ids.size()]
		equip_picker_slot = ""
		equip_picker_page = 0
		queue_redraw()
		return
	for ti: int in CHAR_TABS.size():
		if _char_tab_rect(ti).has_point(pos):
			char_tab = ti
			equip_picker_slot = ""
			equip_picker_page = 0
			queue_redraw()
			return
	var c: Dictionary = state.character(cid)
	var assign := str(c.get("assignment", "reserve"))
	if assign == "active_party":
		if BTN_CHAR_CAM.has_point(pos):
			camera_follow_requested.emit(cid)
			return
		if BTN_CHAR_BENCH.has_point(pos) and state.is_safe_phase() and state.is_in_town() and state.active_party_ids().size() > 1:
			remove_party_requested.emit(cid)
			return
	elif assign == "reserve":
		var active: Array[String] = state.active_party_ids()
		if active.size() < Balance.MAX_ACTIVE_PARTY:
			if BTN_CHAR_DEPLOY.has_point(pos) and state.can_swap_into_party(cid, active.size()):
				swap_party_requested.emit(cid, active.size())
				return
		else:
			for slot_i: int in Balance.MAX_ACTIVE_PARTY:
				if _char_swap_slot_rect(slot_i).has_point(pos) and state.can_swap_into_party(cid, slot_i):
					swap_party_requested.emit(cid, slot_i)
					return
	if char_tab == 1:
		if not equip_picker_slot.is_empty():
			if not equip_inspect_uid.is_empty():
				if BTN_PICK_BACK.has_point(pos) or BTN_INSPECT_CANCEL.has_point(pos):
					equip_inspect_uid = ""
					queue_redraw()
					return
				if BTN_INSPECT_CONFIRM.has_point(pos):
					if bool(state.can_equip_item(cid, equip_inspect_uid).get("ok", false)):
						equip_item_requested.emit(cid, equip_inspect_uid)
						equip_inspect_uid = ""
						equip_picker_slot = ""
						equip_picker_page = 0
					return
				return
			if BTN_PICK_BACK.has_point(pos):
				equip_picker_slot = ""
				equip_picker_page = 0
				equip_inspect_uid = ""
				queue_redraw()
				return
			if BTN_PICK_UNEQUIP.has_point(pos):
				if bool(state.can_unequip_slot(cid, equip_picker_slot).get("ok", false)):
					unequip_slot_requested.emit(cid, equip_picker_slot)
					equip_picker_slot = ""
					equip_picker_page = 0
					equip_inspect_uid = ""
				return
			var compat: Array[Dictionary] = state.compatible_items_for_slot(cid, equip_picker_slot)
			var max_p := maxi(0, int((compat.size() - 1) / 3))
			if BTN_PICK_PREV.has_point(pos):
				equip_picker_page = maxi(0, equip_picker_page - 1)
				queue_redraw()
				return
			if BTN_PICK_NEXT.has_point(pos):
				equip_picker_page = mini(max_p, equip_picker_page + 1)
				queue_redraw()
				return
			var base_i := equip_picker_page * 3
			for ri: int in 3:
				var ci := base_i + ri
				if ci >= compat.size():
					break
				if _char_picker_row_rect(ri).has_point(pos):
					var cand_rec: Dictionary = compat[ci]
					var cand_uid := str(cand_rec.get("uid", ""))
					if Equip.has_extras(cand_rec):
						equip_inspect_uid = cand_uid
						queue_redraw()
					elif bool(state.can_equip_item(cid, cand_uid).get("ok", false)):
						equip_item_requested.emit(cid, cand_uid)
						equip_picker_slot = ""
						equip_picker_page = 0
					return
			return
		if BTN_CHAR_SMTH.has_point(pos) and _is_screen_available("smithy"):
			smithy_tab = 1
			open_screen("smithy", cid)
			return
		if BTN_CHAR_RECOVER.has_point(pos) and state.can_recover_starter_armor(cid):
			recover_starter_requested.emit(cid)
			return
		if str(c.get("class_id", "civilian")) != "civilian":
			for si: int in Equip.SLOTS.size():
				if _char_equip_slot_rect(si).has_point(pos):
					equip_picker_slot = Equip.SLOTS[si]
					equip_picker_page = 0
					queue_redraw()
					return

func _shop_item_for_char(char_id: String) -> String:
	var c: Dictionary = state.character(char_id)
	var cls_id := str(c.get("class_id", ""))
	for item_id: String in Balance.ITEM_ORDER:
		var spec: Dictionary = Balance.ITEM_CATALOG[item_id]
		if str(spec.get("class_id", spec.get("hero", ""))) == cls_id:
			return item_id
	return ""

func _injured_or_party_ids() -> Array[String]:
	var out: Array[String] = []
	for cid: String in state.all_character_ids():
		var c: Dictionary = state.character(cid)
		if int(c.hp) < int(c.max_hp) or bool(c.status.get("incapacitated", false)) or bool(c.status.get("in_med_bed", false)):
			out.append(cid)
	for cid: String in state.active_party_ids():
		if not (cid in out):
			out.append(cid)
	return out

# =============================================================================
# DRAWING
# =============================================================================
func _draw() -> void:
	if not panel_open or state == null:
		return
	# Outer Panel Surface
	draw_rect(PANEL_RECT, Color("141a21"))
	var seam_y := 143.0 if panel_above else 0.0
	draw_rect(Rect2(0, seam_y, 320, 1), Color("c49767"))
	draw_rect(Rect2(0, 142.0 if panel_above else 1.0, 320, 1), Color("36404a"))
	draw_rect(Rect2(0, 0, 320, 20), Color("1d242c"))
	draw_rect(Rect2(0, 20, 320, 1), Color("3c4752"))

	# Contextual Screen Header (NO universal cross-building nav tabs!)
	if active_screen != "character":
		_draw_contextual_header()

	# Close Button [X]
	var close_hov := BTN_CLOSE.has_point(_hover_pos)
	draw_rect(BTN_CLOSE, Color("5a2626") if close_hov else Color("342224"))
	draw_rect(BTN_CLOSE, Color("e07070") if close_hov else Color("70484c"), false, 1)
	_draw_centered(BTN_CLOSE, "X", Color("ffe0e0"))

	# Body Container
	if active_screen != "character":
		draw_rect(BODY_RECT, Color("161c23"))
		draw_rect(BODY_RECT, Color("3c4752"), false, 1)

	match active_screen:
		"cottage": _draw_cottage()
		"tavern": _draw_tavern()
		"smithy": _draw_smithy()
		"medical_camp": _draw_medical_camp()
		"barracks": _draw_barracks()
		"town_hall": _draw_town_hall()
		"plot_build": _draw_plot_build()
		"character": _draw_character_side_by_side()
		"expedition": _draw_expedition()

func _draw_contextual_header() -> void:
	var title := ""
	var accent := Color("ffe8b8")
	match active_screen:
		"cottage":
			_resolve_building_context("cottage")
			var inst: Dictionary = state.building_instance(selected_building_id)
			var num: int = state.building_instance_number(selected_building_id)
			var ptag := str(Balance.PLOT_SPECS.get(selected_plot_id, {}).get("label", "P0"))
			var st := int(inst.get("stage", 0))
			title = "COTTAGE %d - %s  STG %d/4" % [num, ptag, st]
		"barracks":
			_resolve_building_context("barracks")
			var num: int = state.building_instance_number(selected_building_id)
			var ptag := str(Balance.PLOT_SPECS.get(selected_plot_id, {}).get("label", "P3"))
			var svc: Dictionary = state.barracks_slot_info(selected_building_id)
			var used := 0 if str(svc.get("trainee_id", "")).is_empty() else 1
			title = "BARRACKS %d - %s  SLOT %d/1" % [num, ptag, used]
		"smithy":
			title = "BLACKSMITH"
			var stabs := [[BTN_SMTH_TAB_FORGE, "FORGE"], [BTN_SMTH_TAB_SHOP, "SHOP"], [BTN_SMTH_TAB_WARES, "WARES"]]
			for si: int in stabs.size():
				var sr: Rect2 = stabs[si][0]
				var sact := smithy_tab == si
				var shov := sr.has_point(_hover_pos)
				draw_rect(sr, Color("463722") if sact else (Color("2d3640") if shov else Color("1d242c")))
				draw_rect(sr, Color("f0c66e") if sact else (Color("8aa2b8") if shov else Color("485460")), false, 1)
				_draw_centered(sr, str(stabs[si][1]), Color("fff4d4") if sact else Color("d5dce4"))
		"tavern":
			title = "TAVERN LV %d/4  VISITORS %d/%d" % [int(state.data.tavern_stage), state.tavern_visitors().size(), state.tavern_visitor_cap()]
		"medical_camp":
			title = "MEDICAL CAMP  BEDS %d/%d" % [state.med_bed_ids().size(), Balance.MEDICAL_BED_CAPACITY]
		"town_hall":
			title = "TOWN HALL"
			# Draw Town Hall's 2 internal tabs (OVRVW | PLOTS)
			for i: int in 2:
				var r := BTN_HALL_TAB_OVRVW if i == 0 else BTN_HALL_TAB_PLOTS
				var act := town_hall_tab == i
				var hov := r.has_point(_hover_pos)
				draw_rect(r, Color("463722") if act else (Color("2d3640") if hov else Color("1d242c")))
				draw_rect(r, Color("f0c66e") if act else (Color("8aa2b8") if hov else Color("485460")), false, 1)
				_draw_centered(r, "OVERVIEW" if i == 0 else "PLOTS 9", Color("fff4d4") if act else Color("d5dce4"))
		"plot_build":
			var ptag := str(Balance.PLOT_SPECS.get(selected_plot_id, {}).get("label", selected_plot_id.to_upper()))
			title = "BUILD ON PLOT %s  PROJ %d/%d" % [ptag, state.data.projects.size(), Balance.MAX_ACTIVE_PROJECTS]
			accent = Color("c4e68a")
		"expedition":
			title = "EXPEDITION PORTAL" if state.is_in_town() else "EXPEDITION CAMP"
			accent = Color("8ce8ff")
	Type.text(self, title, Vector2(8, 7), accent, 1)

# -----------------------------------------------------------------------------
# 1. COTTAGE INSTANCE SERVICE UI
# -----------------------------------------------------------------------------
func _draw_cottage() -> void:
	_resolve_building_context("cottage")
	var inst: Dictionary = state.building_instance(selected_building_id)
	var pid := selected_plot_id if not selected_plot_id.is_empty() else "plot_0"
	var st := int(inst.get("stage", 0))
	var st_name: String = Balance.COTTAGE_STAGE_NAMES[clampi(st, 0, Balance.COTTAGE_STAGE_NAMES.size() - 1)]
	var inst_slots := Balance.cottage_instance_slots(st)
	var total_cap: int = state.roster_capacity()

	Type.text(self, "STAGE: %s" % st_name, Vector2(10, 26), Color("ffe8b8"), 1)
	Type.text(self, "TOWN POP %d/%d" % [state.roster_count(), total_cap], Vector2(218, 26), Color("9ee69a"), 1)

	# Left card: This Cottage Instance Housing & Non-Stacking Global Bonus
	draw_rect(Rect2(8, 39, 152, 62), Color("1b222a"))
	draw_rect(Rect2(8, 39, 152, 62), Color("4f5c66"), false, 1)
	Type.text(self, "THIS COTTAGE: +%d SLOTS" % inst_slots, Vector2(13, 45), Color("c4e68a"), 1)
	Type.text(self, "COTTAGES BUILT: %d/%d" % [state.building_count("cottage"), Balance.max_instances_for("cottage")], Vector2(13, 58), Color("d5dce4"), 1)
	Type.text(self, "TOWN MAX HP: +%d" % (int(state.data.cottage_stage) * 15), Vector2(13, 71), Color("a8d8ff"), 1)
	Type.text(self, "HP/REGEN: HIGHEST ONLY", Vector2(13, 84), Color("858d94"), 1)

	# Right card: Residents Placeholder + Next Stage Preview
	draw_rect(Rect2(164, 39, 148, 62), Color("1b222a"))
	draw_rect(Rect2(164, 39, 148, 62), Color("4f5c66"), false, 1)
	Type.text(self, "RESIDENTS: SOON", Vector2(170, 45), Color("707a84"), 1)
	if st < Format.MAX_COTTAGE_STAGE:
		var next_slots := Balance.cottage_instance_slots(st + 1)
		var cost: Dictionary = state.cost_for_stage("cottage", st)
		Type.text(self, "NEXT STG %d: +%d SLOTS" % [st + 1, next_slots], Vector2(170, 61), Color("ffd866"), 1)
		Type.text(self, "COST: %dW %dS" % [int(cost.get("wood", 0)), int(cost.get("stone", 0))], Vector2(170, 74), Color("f0ead8"), 1)
		Type.text(self, "CLEARS REQ: %d" % Balance.building_clears_required("cottage", st), Vector2(170, 86), Color("a8c4dc"), 1)
	else:
		Type.text(self, "MAX STAGE REACHED!", Vector2(170, 66), Color("9ee69a"), 1)

	# Action button (Approve Upgrade / Under Construction / Cancel)
	var proj: Dictionary = state.data.projects.get(pid, {})
	if not proj.is_empty():
		var under := str(proj.status) == "under_construction"
		var can_cancel := not bool(proj.get("cost_paid", false))
		var hov := can_cancel and BTN_COT_ACTION.has_point(_hover_pos)
		draw_rect(BTN_COT_ACTION, Color("5a2626") if hov else (Color("2b2419") if under else Color("2b3428")))
		draw_rect(BTN_COT_ACTION, Color("e07070") if hov else (Color("e6b05c") if under else Color("8eb07c")), false, 1)
		var lbl := "BUILDING: %d/%d CLEARS" % [int(proj.clears_done), int(proj.clears_required)] if under else "CANCEL UPGRADE"
		_draw_centered(BTN_COT_ACTION, lbl, Color("ffe89e") if under else Color("ffd8d8"))
	elif st >= Format.MAX_COTTAGE_STAGE:
		draw_rect(BTN_COT_ACTION, Color("1f2a22"))
		draw_rect(BTN_COT_ACTION, Color("5a8a5e"), false, 1)
		_draw_centered(BTN_COT_ACTION, "COTTAGE MAXED", Color("9ee69a"))
	else:
		var ok: bool = state.can_approve_build(pid, "cottage")
		var hov := ok and BTN_COT_ACTION.has_point(_hover_pos)
		draw_rect(BTN_COT_ACTION, Color("385234") if hov else (Color("263e28") if ok else Color("1f242a")))
		draw_rect(BTN_COT_ACTION, Color("a8e69a") if hov else (Color("6ea868") if ok else Color("3c444d")), false, 1)
		_draw_centered(BTN_COT_ACTION, "UPGRADE TO STG %d" % (st + 1) if ok else "MAX 2 ACTIVE PROJ", Color("e8ffd8") if ok else Color("7c848c"))

	var hh := BTN_COT_HEROES.has_point(_hover_pos)
	draw_rect(BTN_COT_HEROES, Color("2e3a46") if hh else Color("202730"))
	draw_rect(BTN_COT_HEROES, Color("8ce8ff") if hh else Color("4f5c66"), false, 1)
	_draw_centered(BTN_COT_HEROES, "CHARACTERS", Color("e8f4ff"))

# -----------------------------------------------------------------------------
# 2. TAVERN SERVICE UI
# -----------------------------------------------------------------------------
func _draw_tavern() -> void:
	var st := int(state.data.tavern_stage)
	var v_cap: int = state.tavern_visitor_cap()
	var visitors: Array = state.tavern_visitors()
	var c_done := int(state.data.get("tavern_clear_counter", 0))
	var c_need: int = state.tavern_clears_required()
	var tpid: String = state.building_plot("tavern")

	var status_txt := "FULL!" if state.is_tavern_full() else "NEXT IN %d/%d CLR" % [c_done, c_need]
	Type.text(self, "POP %d/%d  %s" % [state.roster_count(), state.roster_capacity(), status_txt], Vector2(10, 26), Color("ffb05c") if state.is_tavern_full() else Color("9ee69a"), 1)

	if st < Format.MAX_TAVERN_STAGE:
		var has_proj: bool = not tpid.is_empty() and state.data.projects.has(tpid)
		var ok: bool = not tpid.is_empty() and state.can_approve_build(tpid, "tavern")
		var uh: bool = (ok or has_proj) and BTN_TAV_UPGRADE.has_point(_hover_pos)
		draw_rect(BTN_TAV_UPGRADE, Color("385234") if uh else (Color("263a28") if ok else Color("24262c")))
		draw_rect(BTN_TAV_UPGRADE, Color("a8e69a") if uh else (Color("6ea868") if ok else Color("4f5c66")), false, 1)
		_draw_centered(BTN_TAV_UPGRADE, "UPG.." if has_proj else "UPG LV%d" % (st + 1), Color("e8ffd8") if ok else Color("ffd866"))

	if visitors.is_empty():
		draw_rect(Rect2(8, 42, 304, 88), Color("1b222a"))
		draw_rect(Rect2(8, 42, 304, 88), Color("3c4752"), false, 1)
		Type.text(self, "NO VISITORS WAITING", Vector2(96, 66), Color("9aa6b2"), 1)
		Type.text(self, "CLEAR EXPEDITION STAGES TO ATTRACT CIVILIANS", Vector2(28, 84), Color("7b8692"), 1)
		return

	for i: int in mini(v_cap, visitors.size()):
		var v: Dictionary = visitors[i]
		var vid := str(v.get("id", ""))
		var rspec: Dictionary = Balance.RARITY_SPECS.get(str(v.get("rarity", "normal")), Balance.RARITY_SPECS["normal"])
		var ry := 40 + i * 24
		draw_rect(Rect2(8, ry, 304, 21), Color("1b222a"))
		draw_rect(Rect2(8, ry, 304, 21), Color("3c4752"), false, 1)
		Type.text(self, "%s %s P:%s" % [str(v.name).left(6), str(rspec.short), Stats.potential_grade(v.potential)], Vector2(12, ry + 3), rspec.color as Color, 1)
		var t_names: Array[String] = []
		for tv: Variant in v.get("traits", []):
			t_names.append(str(Balance.TRAIT_CATALOG.get(str(tv), {}).get("short", str(tv).to_upper())).left(7))
		Type.text(self, "/".join(t_names).left(28), Vector2(12, ry + 12), Color("a8c4dc"), 1)
		var cost := Balance.recruit_cost(str(v.get("rarity", "normal")))
		var can_hire: bool = state.can_recruit_visitor(vid)
		var hr := _tavern_hire_rect(i)
		var hh := can_hire and hr.has_point(_hover_pos)
		draw_rect(hr, Color("385234") if hh else (Color("243826") if can_hire else Color("1f242a")))
		draw_rect(hr, Color("a8e69a") if hh else (Color("6ea868") if can_hire else Color("3c444d")), false, 1)
		_draw_centered(hr, "HIRE %dG" % cost if state.roster_count() < state.roster_capacity() else "POP FULL", Color("e8ffd8") if can_hire else Color("858d94"))
		var dr := _tavern_dismiss_rect(i)
		var dh := dr.has_point(_hover_pos)
		draw_rect(dr, Color("5a2626") if dh else Color("342224"))
		draw_rect(dr, Color("e07070") if dh else Color("70484c"), false, 1)
		_draw_centered(dr, "X", Color("ffd8d8"))

# -----------------------------------------------------------------------------
# 3. BLACKSMITH SERVICE UI (FORGE + WEAPONS + CRAFTING PLACEHOLDERS)
# -----------------------------------------------------------------------------
func _draw_smithy() -> void:
	if smithy_tab == 1:
		_draw_smithy_shop()
		return
	if smithy_tab == 2:
		_draw_smithy_wares()
		return
	for i in WORK_ACTIONS.size():
		_work_button(_work_tab(i), "VETERAN" if i == 3 else str(WORK_ACTIONS[i]).to_upper(), work_action == WORK_ACTIONS[i])
	var wallet: Dictionary = state.data.resources
	Type.text(self, "%s    STASH %d/%d" % [_cost_text(wallet), state.stash_used(), state.stash_capacity()], Vector2(10, 42), Color("ffd866"), 1)
	if not work_message.is_empty():
		Type.text(self, work_message, Vector2(10, 65), Color("a9e597"), 1)
		Type.text(self, work_result_detail, Vector2(10, 80), Color("d4dee6"), 1)
		_work_button(WORK_ACCEPT, "CONTINUE", true)
		return
	var q := work_pending if not work_pending.is_empty() else _work_quote()
	if q.is_empty():
		Type.text(self, "NO VETERAN RECORDS" if work_action == "graduate" else "NO EQUIPMENT", Vector2(10, 64), Color("adb9c4"), 1)
		return
	var title := ""
	var detail := ""
	var budget := ""
	if work_action == "graduate":
		title = str(state.character(q.key).name)
		detail = "REMAINING +%d OFF / +%d DEF" % q.remaining
		budget = "ORIGINAL GEAR AFTER: -%d OFF -%d DEF" % [2 * int(q.rank), 3 * int(q.rank)]
	elif work_action == "craft":
		var tpl := Equip.template(q.key)
		title = str(tpl.name)
		detail = "T%d %s  %s  12%% MASTERWORK" % [tpl.tier, str(tpl.allowed_classes[0]).to_upper() if tpl.allowed_classes.size() == 1 else "MULTI", str(tpl.rarity).to_upper()]
		budget = "COST " + _cost_text(q.cost) + "   " + str(tpl.summary)
	else:
		var item: Dictionary = state.item_instance(q.key)
		title = "%s  %s +%d/%d" % [Equip.template(item.template_id).short, Equip.rarity_short(item.rarity), q.level, q.cap]
		detail = "%s  %s" % [q.key, "STASH" if str(q.owner).is_empty() else state.character(q.owner).name]
		if q.has("delta"):
			detail += "  ITEM " + _delta_text(q.delta)
			if q.has("wearer_delta"):
				detail += " HERO " + _delta_text(q.wearer_delta)
			budget = "COST " + _cost_text(q.cost)
		elif q.has("salvage"):
			budget = "RECOVER " + _cost_text(q.salvage)
	Type.text(self, "%d/%d  %s" % [work_index + 1, _work_keys().size(), title], Vector2(10, 56), Color("f2e9d8"), 1)
	Type.text(self, detail.to_upper(), Vector2(10, 71), Color("c1d3df"), 1)
	Type.text(self, budget, Vector2(10, 85), Color("ebcd91"), 1)
	var hint := str(q.reason).to_upper()
	if hint.is_empty() and q.has("balance_after"):
		hint = "AFTER " + _cost_text(q.balance_after)
	if not work_pending.is_empty():
		hint = "PERMANENT - CONFIRM SALVAGE" if work_action == "dismantle" and q.action != "unlock" else "CONFIRM " + str(q.action).to_upper()
	Type.text(self, hint, Vector2(10, 101), Color("f2ba96"), 1)
	_work_button(WORK_PREV, "<")
	_work_button(WORK_NEXT, ">")
	if not work_pending.is_empty():
		_work_button(WORK_CANCEL, "CANCEL", not work_confirm_focus)
	_work_button(WORK_ACCEPT, "CONFIRM" if not work_pending.is_empty() else str(q.action).to_upper(), q.ok and (work_pending.is_empty() or work_confirm_focus))

func _draw_smithy_shop() -> void:
	# Filter pills: WPN | ARM | ACC + Stash counter + Page controls
	for pair: Array in [[BTN_SHOP_WPN, "weapon", "WPN"], [BTN_SHOP_ARM, "armor", "ARM"], [BTN_SHOP_ACC, "accessory", "ACC"]]:
		var r: Rect2 = pair[0]
		var act := shop_slot_filter == str(pair[1])
		var h := r.has_point(_hover_pos)
		draw_rect(r, Color("463722") if act else (Color("2c3640") if h else Color("1d242c")))
		draw_rect(r, Color("f0c66e") if act else (Color("8aa2b8") if h else Color("444f5a")), false, 1)
		_draw_centered(r, str(pair[2]), Color("fff4d4") if act else Color("cbd4dc"))

	Type.text(self, "STASH %d/%d  %dG" % [state.stash_used(), state.stash_capacity(), int(state.data.resources.gold)], Vector2(146, 27), Color("ffd866"), 1)

	var tpls := Equip.shop_templates_for_slot(shop_slot_filter)
	var max_pg := maxi(0, int((tpls.size() - 1) / 3))
	shop_page = clampi(shop_page, 0, max_pg)

	var p_ok := shop_page > 0
	var n_ok := shop_page < max_pg
	draw_rect(BTN_SHOP_PG_PREV, Color("2c3640") if (p_ok and BTN_SHOP_PG_PREV.has_point(_hover_pos)) else Color("1d242c"))
	draw_rect(BTN_SHOP_PG_PREV, Color("8aa2b8") if p_ok else Color("343c44"), false, 1)
	_draw_h_chevron(BTN_SHOP_PG_PREV.position.x + 7.0, BTN_SHOP_PG_PREV.position.y + 7.0, false, Color("f0ead8") if p_ok else Color("545c64"))
	draw_rect(BTN_SHOP_PG_NEXT, Color("2c3640") if (n_ok and BTN_SHOP_PG_NEXT.has_point(_hover_pos)) else Color("1d242c"))
	draw_rect(BTN_SHOP_PG_NEXT, Color("8aa2b8") if n_ok else Color("343c44"), false, 1)
	_draw_h_chevron(BTN_SHOP_PG_NEXT.position.x + 8.0, BTN_SHOP_PG_NEXT.position.y + 7.0, true, Color("f0ead8") if n_ok else Color("545c64"))

	var sel_cid := _ensure_selected_char()
	var start_i := shop_page * 3
	for ri: int in 3:
		var idx := start_i + ri
		if idx >= tpls.size():
			break
		var tid := tpls[idx]
		var tpl: Dictionary = Equip.template(tid)
		var ry := 41 + ri * 27
		draw_rect(Rect2(8, ry, 304, 24), Color("1b222a"))
		draw_rect(Rect2(8, ry, 304, 24), Color("3c4752"), false, 1)
		var allowed: Array = tpl.get("allowed_classes", [])
		var ctag := "ALL" if allowed.size() >= 3 else ("P/R" if allowed.size() == 2 else str(Balance.CLASS_SPECS.get(str(allowed[0]), {}).get("short", "ALL")))
		var own_n: int = state.owned_count_for_template(tid)
		var own_str := " X%d" % own_n if own_n > 0 else ""
		var cur_tag := " CUR" if str(tpl.get("rarity", "normal")) == "rare" else ""
		Type.text(self, "%s (%s)%s%s" % [str(tpl.short).left(13), ctag, cur_tag, own_str], Vector2(13, ry + 3), Equip.rarity_color(str(tpl.rarity)), 1)
		Type.text(self, str(tpl.summary).left(32), Vector2(13, ry + 13), Color("a8c4dc"), 1)

		var chk: Dictionary = state.can_buy_equipment(tid, sel_cid)
		var ok := bool(chk.get("ok", false))
		var reason := str(chk.get("reason", ""))
		var br := _shop_buy_rect(ri)
		var bh := ok and br.has_point(_hover_pos)
		draw_rect(br, Color("385234") if bh else (Color("243826") if ok else Color("1f242a")))
		draw_rect(br, Color("a8e69a") if bh else (Color("6ea868") if ok else Color("3c444d")), false, 1)
		var blbl := "BUY %dG" % int(tpl.price) if ok else ("HALL" if reason == "need_town_hall" else ("FULL" if reason == "stash_full" else "%dG" % int(tpl.price)))
		_draw_centered(br, blbl, Color("e8ffd8") if ok else Color("7c848c"))

	Type.text(self, "CURATED GEAR - FIXED STATS   PG %d/%d" % [shop_page + 1, max_pg + 1], Vector2(12, 126), Color("7d8a96"), 1)

func _draw_smithy_wares() -> void:
	var info: Dictionary = state.wares_info()
	var stock: Array = info.get("stock", [])
	var rem := int(info.get("clears_remaining", Equip.WARES_REFRESH_CLEARS))
	var req := int(info.get("clears_required", Equip.WARES_REFRESH_CLEARS))
	Type.text(self, "REFRESH IN %d/%d CLR" % [rem, req], Vector2(10, 26), Color("a8d8ff"), 1)
	Type.text(self, "STASH %d/%d  %dG" % [state.stash_used(), state.stash_capacity(), int(state.data.resources.gold)], Vector2(174, 26), Color("ffd866"), 1)

	var sel_cid := _ensure_selected_char()
	for ri: int in mini(3, stock.size()):
		var entry: Dictionary = stock[ri]
		var preview: Dictionary = entry.get("preview", {})
		var tid := str(entry.get("template_id", ""))
		var tpl: Dictionary = Equip.template(tid)
		var rar := str(entry.get("rarity", "normal"))
		var sold := bool(entry.get("sold", false))
		var price := int(entry.get("price", 0))
		var ry := 39 + ri * 29
		var rar_col := Equip.rarity_color(rar)
		draw_rect(Rect2(8, ry, 304, 26), Color("161b21") if sold else Color("1b222a"))
		draw_rect(Rect2(8, ry, 304, 26), Color("343c44") if sold else rar_col, false, 1)

		var rshort := Equip.rarity_short(rar)
		var allowed: Array = tpl.get("allowed_classes", [])
		var ctag := "ALL" if allowed.size() >= 3 else ("P/R" if allowed.size() == 2 else str(Balance.CLASS_SPECS.get(str(allowed[0]), {}).get("short", "ALL")))
		var title_col := Color("6e767e") if sold else rar_col
		Type.text(self, "%s %s (%s)" % [rshort, str(tpl.get("short", tid)).left(13), ctag], Vector2(13, ry + 3), title_col, 1)
		var sum_txt := "SOLD OUT" if sold else Equip.instance_summary(preview)
		Type.text(self, sum_txt.left(34), Vector2(13, ry + 14), Color("66707a") if sold else Color("c4e68a"), 1)

		var chk: Dictionary = state.can_buy_wares(ri, sel_cid)
		var ok := bool(chk.get("ok", false))
		var reason := str(chk.get("reason", ""))
		var br := _wares_buy_rect(ri)
		var bh := ok and br.has_point(_hover_pos)
		draw_rect(br, Color("385234") if bh else (Color("243826") if ok else Color("1f242a")))
		draw_rect(br, Color("a8e69a") if bh else (Color("6ea868") if ok else Color("3c444d")), false, 1)
		var blbl := "SOLD" if sold else ("BUY %dG" % price if ok else ("FULL" if reason == "stash_full" else "%dG" % price))
		_draw_centered(br, blbl, Color("e8ffd8") if ok else Color("7c848c"))

	Type.text(self, "ROTATING AFFIXED STOCK - SEEDED PER CLEAR", Vector2(12, 128), Color("6e7c8a"), 1)

# -----------------------------------------------------------------------------
# 4. MEDICAL CAMP SERVICE UI
# -----------------------------------------------------------------------------
func _draw_medical_camp() -> void:
	var beds: Array[String] = state.med_bed_ids()
	var base_r: float = state.camp_regen_per_sec("")
	Type.text(self, "CAMP +30HP  AUTO %.1f/S  BED %.1f/S" % [base_r, base_r * 2.0], Vector2(10, 26), Color("9ee69a"), 1)

	for bi: int in Balance.MEDICAL_BED_CAPACITY:
		var bx := 8 + bi * 155
		draw_rect(Rect2(bx, 38, 150, 38), Color("1b222a"))
		draw_rect(Rect2(bx, 38, 150, 38), Color("5a8a60") if bi < beds.size() else Color("3c4752"), false, 1)
		if bi < beds.size():
			var cid := beds[bi]
			var c: Dictionary = state.character(cid)
			Type.text(self, "BED %d: %s" % [bi + 1, str(c.name).left(8)], Vector2(bx + 5, 43), Color("ffe8b8"), 1)
			_draw_hp_bar(Rect2(bx + 5, 58, 98, 7), int(c.hp), int(c.max_hp), Color("79b86b"), false, false)
			Type.text(self, "%d/%d" % [int(c.hp), int(c.max_hp)], Vector2(bx + 106, 58), Color("d5dce4"), 1)
			var rb := _med_bed_release_rect(bi)
			var rh := rb.has_point(_hover_pos)
			draw_rect(rb, Color("4a2e26") if rh else Color("302220"))
			draw_rect(rb, Color("e68c68") if rh else Color("7c5048"), false, 1)
			_draw_centered(rb, "FREE", Color("ffd8c8"))
		else:
			Type.text(self, "BED %d: OPEN" % (bi + 1), Vector2(bx + 36, 54), Color("788490"), 1)

	var injured := _injured_or_party_ids()
	for ri: int in mini(3, injured.size()):
		var cid := injured[ri]
		var c: Dictionary = state.character(cid)
		var ry := 80 + ri * 19
		draw_rect(Rect2(8, ry, 304, 17), Color("1b222a"))
		draw_rect(Rect2(8, ry, 304, 17), Color("3c4752"), false, 1)
		Type.text(self, str(c.name).left(7), Vector2(12, ry + 5), Color("f0ead8"), 1)
		_draw_hp_bar(Rect2(68, ry + 5, 110, 7), int(c.hp), int(c.max_hp), Color("79b86b"), false, false)
		Type.text(self, "%d/%d" % [int(c.hp), int(c.max_hp)], Vector2(184, ry + 5), Color("d5dce4"), 1)
		var in_bed := bool(c.status.get("in_med_bed", false))
		var can_admit: bool = state.can_assign_med_bed(cid)
		var ab := _med_roster_btn_rect(ri)
		var ah := (in_bed or can_admit) and ab.has_point(_hover_pos)
		draw_rect(ab, Color("385234") if ah else (Color("263a28") if can_admit else (Color("342820") if in_bed else Color("1c2026"))))
		draw_rect(ab, Color("a8e69a") if ah else (Color("6ea868") if can_admit else (Color("c48a54") if in_bed else Color("343c44"))), false, 1)
		_draw_centered(ab, "RELEASE" if in_bed else ("ADMIT" if can_admit else "FULL HP"), Color("e8ffd8") if (in_bed or can_admit) else Color("6c747c"))

# -----------------------------------------------------------------------------
# 5. BARRACKS INSTANCE SERVICE UI (1 ACTIVE SLOT, NO WAITING QUEUE)
# -----------------------------------------------------------------------------
func _draw_barracks() -> void:
	_resolve_building_context("barracks")
	var bid := selected_building_id
	var svc: Dictionary = state.barracks_slot_info(bid)
	var active_tid := str(svc.get("trainee_id", ""))
	var high_lv: int = state.highest_trained_level()

	Type.text(self, "CATCH-UP +15%% BELOW LV %d" % high_lv, Vector2(10, 26), Color("ffe8b8"), 1)
	Type.text(self, "BRKS %d/%d" % [state.built_building_count("barracks"), Balance.max_instances_for("barracks")], Vector2(252, 26), Color("9ee69a"), 1)

	# This Barracks Instance's Single Active Slot (NO automatic waiting queue!)
	draw_rect(Rect2(8, 37, 304, 34), Color("1b222a"))
	draw_rect(Rect2(8, 37, 304, 34), Color("4f5c66"), false, 1)
	if not active_tid.is_empty() and state.data.characters.has(active_tid):
		var tc: Dictionary = state.character(active_tid)
		var tcls := str(svc.get("target_class", "paladin"))
		var cls_lbl := str(Balance.CLASS_SPECS.get(tcls, Balance.CLASS_SPECS["paladin"]).label)
		var done := int(svc.get("clears_done", 0))
		var req := maxi(1, int(svc.get("clears_required", 1)))
		Type.text(self, "TRAINING: %s TO %s" % [str(tc.name).left(8), cls_lbl], Vector2(14, 42), Color("ffd866"), 1)
		Type.text(self, "COMPLETE %d/%d CLEAR  NO QUEUE" % [done, req], Vector2(14, 56), Color("9ee69a"), 1)
	else:
		var civs: Array[String] = state.trainable_civilian_ids()
		if civs.is_empty():
			Type.text(self, "SLOT OPEN - 40G / 1 RAID CLEAR", Vector2(14, 43), Color("a8c4dc"), 1)
			Type.text(self, "RECRUIT CIVILIANS AT TAVERN TO TRAIN", Vector2(14, 56), Color("858d94"), 1)
		else:
			_train_civ_idx = clampi(_train_civ_idx, 0, civs.size() - 1)
			var civ_id := civs[_train_civ_idx]
			var cc: Dictionary = state.character(civ_id)
			var rspec: Dictionary = Balance.RARITY_SPECS.get(str(cc.rarity), Balance.RARITY_SPECS["normal"])
			var fit: String = Stats.best_fit_class_hint(cc.traits)
			var ph := BTN_BRKS_PREV.has_point(_hover_pos)
			draw_rect(BTN_BRKS_PREV, Color("2c3640") if ph else Color("1d242c"))
			draw_rect(BTN_BRKS_PREV, Color("8aa2b8") if ph else Color("4f5c66"), false, 1)
			_draw_h_chevron(BTN_BRKS_PREV.position.x + 5.0, BTN_BRKS_PREV.position.y + 7.0, false, Color("f0ead8"))
			var nh := BTN_BRKS_NEXT.has_point(_hover_pos)
			draw_rect(BTN_BRKS_NEXT, Color("2c3640") if nh else Color("1d242c"))
			draw_rect(BTN_BRKS_NEXT, Color("8aa2b8") if nh else Color("4f5c66"), false, 1)
			_draw_h_chevron(BTN_BRKS_NEXT.position.x + 6.0, BTN_BRKS_NEXT.position.y + 7.0, true, Color("f0ead8"))
			_draw_centered(Rect2(26, 41, 110, 14), "%s %s P:%s" % [str(cc.name).left(6), str(rspec.short), Stats.potential_grade(cc.potential)], rspec.color as Color)
			Type.text(self, "FIT:%s  %d CIV" % [fit.left(7), civs.size()], Vector2(14, 58), Color("9ee69a"), 1)
			Type.text(self, "TRAIN 40G / 1 CLR:", Vector2(156, 40), Color("d5dce4"), 1)
			var cls_btns := [[BTN_BRKS_PAL, "paladin", "PAL"], [BTN_BRKS_RNG, "ranger", "RNG"], [BTN_BRKS_MAG, "mage", "MAG"]]
			for cb: Array in cls_btns:
				var r: Rect2 = cb[0]
				var clsk := str(cb[1])
				var clbl := str(cb[2])
				var ok: bool = state.can_start_training(civ_id, clsk, bid)
				var is_fit := clbl in fit
				var hov := ok and r.has_point(_hover_pos)
				draw_rect(r, Color("385234") if hov else (Color("243a28") if (ok and is_fit) else (Color("242e38") if ok else Color("1c2026"))))
				draw_rect(r, Color("a8e69a") if hov else (Color("8ce68a") if (ok and is_fit) else (Color("6e88a2") if ok else Color("343c44"))), false, 1)
				_draw_centered(r, clbl, Color("e8ffd8") if ok else Color("6c747c"))

	# Active Party Catch-Up XP overview
	var party: Array[String] = state.active_party_ids()
	for i: int in mini(3, party.size()):
		var cid := party[i]
		var c: Dictionary = state.character(cid)
		var st: Dictionary = state.character_stats(cid)
		var cls_spec: Dictionary = Balance.CLASS_SPECS.get(str(c.class_id), Balance.CLASS_SPECS["paladin"])
		var ry := 75 + i * 20
		draw_rect(Rect2(8, ry, 304, 18), Color("1b222a"))
		draw_rect(Rect2(8, ry, 304, 18), Color("3c4752"), false, 1)
		Type.text(self, "%s %s L%d" % [str(c.name).left(6), str(cls_spec.short), int(c.level)], Vector2(12, ry + 5), cls_spec.accent as Color, 1)
		Type.text(self, "XP %d/%d" % [int(c.xp), state.xp_to_next(cid)], Vector2(108, ry + 5), Color("d5dce4"), 1)
		var bonus_pct := int(roundf((float(st.xp_mult) - 1.0) * 100.0))
		var xp_tag := "+%d%% XP" % bonus_pct if bonus_pct > 0 else ("TOP LV" if int(c.level) >= high_lv else "BASE")
		Type.text(self, xp_tag, Vector2(204, ry + 5), Color("9ee69a") if bonus_pct > 0 else Color("ffd866"), 1)
		var ib := _barracks_info_rect(i)
		var ih := ib.has_point(_hover_pos)
		draw_rect(ib, Color("2e3a46") if ih else Color("202730"))
		draw_rect(ib, Color("8ce8ff") if ih else Color("4f5c66"), false, 1)
		_draw_centered(ib, "HERO", Color("e8f4ff"))

# -----------------------------------------------------------------------------
# 6. TOWN HALL SERVICE UI (OVERVIEW + 9-PLOT CONSTRUCTION MANAGER)
# -----------------------------------------------------------------------------
func _draw_town_hall() -> void:
	if town_hall_tab == 1:
		for idx: int in Format.PLOT_KEYS.size():
			var pid: String = Format.PLOT_KEYS[idx]
			var r := _hall_plot_cell_rect(idx)
			var inst: Dictionary = state.building_on_plot(pid)
			var proj: Dictionary = state.data.projects.get(pid, {})
			var hov := r.has_point(_hover_pos)
			var fill := Color("24303a") if hov else Color("1b222a")
			var border := Color("ffe89e") if hov else Color("4f5c66")
			if not proj.is_empty():
				border = Color("e6b05c")
			elif inst.is_empty():
				border = Color("6ea868") if hov else Color("3c4e40")
			draw_rect(r, fill)
			draw_rect(r, border, false, 1)
			var ptag := str(Balance.PLOT_SPECS.get(pid, {}).get("label", pid.to_upper()))
			if not inst.is_empty():
				var bkey := str(inst.get("type", ""))
				var blbl := str(Balance.BUILDING_META.get(bkey, {}).get("label", bkey.to_upper())).left(9)
				Type.text(self, "%s %s" % [ptag, blbl], Vector2(r.position.x + 4, r.position.y + 5), Color("ffe8b8"), 1)
				var st_txt := "STG %d" % int(inst.get("stage", 0))
				if not proj.is_empty():
					st_txt = "UPG %d/%d" % [int(proj.clears_done), int(proj.clears_required)]
				Type.text(self, st_txt, Vector2(r.position.x + 4, r.position.y + 18), Color("9ee69a"), 1)
			elif not proj.is_empty():
				var blbl := str(Balance.BUILDING_META.get(str(proj.building), {}).get("label", "BUILD")).left(9)
				Type.text(self, "%s %s" % [ptag, blbl], Vector2(r.position.x + 4, r.position.y + 5), Color("ffd866"), 1)
				Type.text(self, "SITE %d/%d" % [int(proj.clears_done), int(proj.clears_required)], Vector2(r.position.x + 4, r.position.y + 18), Color("e6b05c"), 1)
			else:
				Type.text(self, "%s EMPTY" % ptag, Vector2(r.position.x + 4, r.position.y + 5), Color("9ee69a"), 1)
				Type.text(self, "CLICK TO BUILD", Vector2(r.position.x + 4, r.position.y + 18), Color("7b8e80"), 1)
		return

	Type.text(self, "+25%%G  CAP20  COT %d/3  BRK %d/2" % [state.building_count("cottage"), state.building_count("barracks")], Vector2(10, 26), Color("ffe8b8"), 1)
	Type.text(self, "POP %d/%d" % [state.roster_count(), state.roster_capacity()], Vector2(256, 26), Color("9ee69a"), 1)

	# Left column: Active Projects
	draw_rect(Rect2(8, 38, 152, 96), Color("1b222a"))
	draw_rect(Rect2(8, 38, 152, 96), Color("4f5c66"), false, 1)
	Type.text(self, "ACTIVE PROJECTS", Vector2(14, 43), Color("a8c4dc"), 1)
	var row := 0
	for pid: String in Format.PLOT_KEYS:
		if not state.data.projects.has(pid):
			continue
		var p: Dictionary = state.data.projects[pid]
		var py := 55 + row * 34
		var under := str(p.status) == "under_construction"
		draw_rect(Rect2(12, py, 144, 30), Color("25211a") if under else Color("1c2520"))
		draw_rect(Rect2(12, py, 144, 30), Color("d49e54") if under else Color("6e9668"), false, 1)
		var ptag := str(Balance.PLOT_SPECS.get(pid, {}).get("label", pid.to_upper()))
		var btitle := str(Balance.BUILDING_META.get(str(p.building), {}).get("label", str(p.building).to_upper()))
		Type.text(self, "%s %s" % [ptag, btitle], Vector2(16, py + 4), Color("ffe8b8"), 1)
		var st_txt := "RAID %d/%d" % [int(p.clears_done), int(p.clears_required)] if under else ("READY!" if state.can_break_ground(pid) else "GATHERING")
		Type.text(self, st_txt, Vector2(16, py + 16), Color("c4e68a"), 1)
		if not bool(p.get("cost_paid", false)):
			var cb := _hall_project_cancel_rect(row)
			var ch := cb.has_point(_hover_pos)
			draw_rect(cb, Color("5a2626") if ch else Color("3a2426"))
			draw_rect(cb, Color("e07070") if ch else Color("855458"), false, 1)
			_draw_centered(cb, "CANCEL", Color("ffd8d8"))
		row += 1
		if row >= 2:
			break
	if row == 0:
		Type.text(self, "NO PROJECTS QUEUED", Vector2(18, 66), Color("858d94"), 1)
		Type.text(self, "CLICK ANY PLOT TO BUILD", Vector2(14, 80), Color("9aa6b2"), 1)
		var bh := BTN_HALL_OPEN_PLOTS.has_point(_hover_pos)
		draw_rect(BTN_HALL_OPEN_PLOTS, Color("344a32") if bh else Color("243626"))
		draw_rect(BTN_HALL_OPEN_PLOTS, Color("9ee69a") if bh else Color("5e8e60"), false, 1)
		_draw_centered(BTN_HALL_OPEN_PLOTS, "MANAGE 9 PLOTS", Color("e8ffd8"))

	# Right column: Party Roster Dispatch
	draw_rect(Rect2(164, 38, 148, 96), Color("1b222a"))
	draw_rect(Rect2(164, 38, 148, 96), Color("4f5c66"), false, 1)
	Type.text(self, "ACTIVE PARTY  CLICK", Vector2(170, 43), Color("a8c4dc"), 1)
	var party: Array[String] = state.active_party_ids()
	for i: int in mini(3, party.size()):
		var cid := party[i]
		var c: Dictionary = state.character(cid)
		var cls_spec: Dictionary = Balance.CLASS_SPECS.get(str(c.class_id), Balance.CLASS_SPECS["paladin"])
		var r := _hall_hero_row_rect(i)
		var hov := r.has_point(_hover_pos)
		draw_rect(r, Color("26303a") if hov else Color("161c22"))
		draw_rect(r, cls_spec.accent as Color if hov else Color("3c4752"), false, 1)
		Type.text(self, "%s L%d" % [str(c.name).left(6), int(c.level)], Vector2(r.position.x + 4, r.position.y + 3), cls_spec.accent as Color, 1)
		var tlbl := str(party_tasks.get(cid, "IDLE")).left(8)
		Type.text(self, tlbl, Vector2(r.position.x + 86, r.position.y + 3), Color("c4e68a") if state.is_safe_phase() else Color("ff9f68"), 1)
		Type.text(self, "HP %d/%d" % [int(c.hp), int(c.max_hp)], Vector2(r.position.x + 4, r.position.y + 13), Color("d5dce4"), 1)

# -----------------------------------------------------------------------------
# 7. CONTEXTUAL PLOT BUILD PICKER (CLICK EMPTY PLOT IN TOWN)
# -----------------------------------------------------------------------------
func _draw_plot_build() -> void:
	for i: int in Format.BUILDING_KEYS.size():
		var bkey: String = Format.BUILDING_KEYS[i]
		var r := _plot_build_card_rect(i)
		var ok: bool = state.can_approve_build(selected_plot_id, bkey)
		var hov := ok and r.has_point(_hover_pos)
		var cur_c: int = state.building_count(bkey) + state.pending_new_projects_of(bkey)
		var max_c := Balance.max_instances_for(bkey)
		draw_rect(r, Color("2e4430") if hov else (Color("1e2c22") if ok else Color("181d24")))
		draw_rect(r, Color("a8e69a") if hov else (Color("5e8e60") if ok else Color("343c44")), false, 1)
		var meta: Dictionary = Balance.BUILDING_META.get(bkey, {})
		Type.text(self, "%s %d/%d" % [str(meta.get("label", bkey.to_upper())).left(9), cur_c, max_c], Vector2(r.position.x + 5, r.position.y + 5), Color("e8ffd8") if ok else Color("7c848c"), 1)
		if ok:
			var cost: Dictionary = state.cost_for_stage(bkey, 0)
			var ctxt := "%dW %dS" % [int(cost.get("wood", 0)), int(cost.get("stone", 0))]
			if int(cost.get("gold", 0)) > 0:
				ctxt += " %dG" % int(cost.get("gold", 0))
			Type.text(self, ctxt, Vector2(r.position.x + 5, r.position.y + 18), Color("ffd866"), 1)
			Type.text(self, "BUILD", Vector2(r.position.x + 114, r.position.y + 18), Color("9ee69a"), 1)
		else:
			var reason := "CAP REACHED" if cur_c >= max_c else ("MAX 2 PROJ" if state.data.projects.size() >= Balance.MAX_ACTIVE_PROJECTS else "LOCKED")
			Type.text(self, reason, Vector2(r.position.x + 5, r.position.y + 18), Color("68727c"), 1)

# -----------------------------------------------------------------------------
# 8. OPTION A SIDE-BY-SIDE CHARACTER PANEL: C (LEFT 206PX) + CP (RIGHT 102PX)
# -----------------------------------------------------------------------------
func _draw_character_side_by_side() -> void:
	var cid := _ensure_selected_char()
	if cid.is_empty():
		return
	var c: Dictionary = state.character(cid)
	var st: Dictionary = state.character_stats(cid)
	var cls_spec: Dictionary = Balance.CLASS_SPECS.get(str(c.class_id), Balance.CLASS_SPECS["paladin"])
	var rar_spec: Dictionary = Balance.RARITY_SPECS.get(str(c.rarity), Balance.RARITY_SPECS["normal"])

	# Top Header Bar: < NAME >  CLS-RAR  [DEPLOY/SWAP/BENCH + CAM]  [X]
	var ph := BTN_CHAR_PREV.has_point(_hover_pos)
	draw_rect(BTN_CHAR_PREV, Color("2c3640") if ph else Color("1d242c"))
	draw_rect(BTN_CHAR_PREV, Color("8aa2b8") if ph else Color("4f5c66"), false, 1)
	_draw_h_chevron(BTN_CHAR_PREV.position.x + 6.0, BTN_CHAR_PREV.position.y + 7.0, false, Color("f0ead8"))

	var nh := BTN_CHAR_NEXT.has_point(_hover_pos)
	draw_rect(BTN_CHAR_NEXT, Color("2c3640") if nh else Color("1d242c"))
	draw_rect(BTN_CHAR_NEXT, Color("8aa2b8") if nh else Color("4f5c66"), false, 1)
	_draw_h_chevron(BTN_CHAR_NEXT.position.x + 7.0, BTN_CHAR_NEXT.position.y + 7.0, true, Color("f0ead8"))

	_draw_centered(Rect2(24, 3, 88, 15), str(c.name).left(10), cls_spec.accent as Color)
	Type.text(self, "%s-%s" % [str(cls_spec.short), str(rar_spec.short)], Vector2(134, 7), rar_spec.color as Color, 1)

	var assign := str(c.get("assignment", "reserve"))
	if assign == "active_party":
		if state.is_safe_phase() and state.is_in_town() and state.active_party_ids().size() > 1:
			var bh := BTN_CHAR_BENCH.has_point(_hover_pos)
			draw_rect(BTN_CHAR_BENCH, Color("3c2c24") if bh else Color("262224"))
			draw_rect(BTN_CHAR_BENCH, Color("e6a468") if bh else Color("685c54"), false, 1)
			_draw_centered(BTN_CHAR_BENCH, "BENCH", Color("ffd8b0"))
		var following := camera_mode == "follow" and camera_target == cid
		var ch := BTN_CHAR_CAM.has_point(_hover_pos)
		draw_rect(BTN_CHAR_CAM, Color("382e1e") if following else (Color("2c3640") if ch else Color("1e252d")))
		draw_rect(BTN_CHAR_CAM, cls_spec.accent as Color if following else (Color("8aa2b8") if ch else Color("4f5c66")), false, 1)
		_draw_centered(BTN_CHAR_CAM, "CAM*" if following else "CAM", cls_spec.accent as Color if following else Color("d5dce4"))
	elif assign == "training":
		draw_rect(BTN_CHAR_DEPLOY, Color("2e281a"))
		draw_rect(BTN_CHAR_DEPLOY, Color("d49e54"), false, 1)
		_draw_centered(BTN_CHAR_DEPLOY, "TRAINING", Color("ffe8b8"))
	else:
		var active: Array[String] = state.active_party_ids()
		if active.size() < Balance.MAX_ACTIVE_PARTY:
			var ok: bool = state.can_swap_into_party(cid, active.size())
			var dh := ok and BTN_CHAR_DEPLOY.has_point(_hover_pos)
			draw_rect(BTN_CHAR_DEPLOY, Color("385234") if dh else (Color("263e28") if ok else Color("1f242a")))
			draw_rect(BTN_CHAR_DEPLOY, Color("a8e69a") if dh else (Color("6ea868") if ok else Color("3c444d")), false, 1)
			_draw_centered(BTN_CHAR_DEPLOY, "DEPLOY" if ok else "RESERVE", Color("e8ffd8") if ok else Color("7c848c"))
		else:
			Type.text(self, "SWAP:", Vector2(204, 7), Color("9ee69a"), 1)
			for slot_i: int in Balance.MAX_ACTIVE_PARTY:
				var sb := _char_swap_slot_rect(slot_i)
				var ok: bool = state.can_swap_into_party(cid, slot_i)
				var out_c: Dictionary = state.character(active[slot_i])
				var out_acc: Color = Balance.CLASS_SPECS.get(str(out_c.get("class_id", "paladin")), Balance.CLASS_SPECS["paladin"]).accent
				var sh := ok and sb.has_point(_hover_pos)
				draw_rect(sb, Color("344a32") if sh else (Color("222c34") if ok else Color("1a1e24")))
				draw_rect(sb, Color("a8e69a") if sh else (out_acc if ok else Color("343c44")), false, 1)
				_draw_centered(sb, str(slot_i + 1), out_acc if ok else Color("6c747c"))

	# =========================================================================
	# LEFT PANE (C): CHARACTER MANAGEMENT (OVRVW | EQUIP | TRAIT)
	# =========================================================================
	draw_rect(CHAR_LEFT_RECT, Color("161c23"))
	draw_rect(CHAR_LEFT_RECT, Color("3c4752"), false, 1)

	for ti: int in CHAR_TABS.size():
		var tr := _char_tab_rect(ti)
		var active_t := char_tab == ti
		var hov_t := tr.has_point(_hover_pos)
		draw_rect(tr, Color("463722") if active_t else (Color("2c3640") if hov_t else Color("1d242c")))
		draw_rect(tr, Color("f0c66e") if active_t else (Color("8aa2b8") if hov_t else Color("444f5a")), false, 1)
		_draw_centered(tr, CHAR_TABS[ti], Color("fff4d4") if active_t else Color("cbd4dc"))

	if char_tab == 0:
		# OVERVIEW TAB: Level, XP, HP & Real Derived Stats
		var xp_req: int = state.xp_to_next(cid)
		Type.text(self, "LV %d" % int(c.level), Vector2(10, 44), Color("ffd866"), 1)
		_draw_hp_bar(Rect2(44, 45, 58, 6), int(c.xp), xp_req, Color("7cc6ff"), false, false)
		var xp_txt := "%d/%d" % [int(c.xp), xp_req]
		var xp_bonus := int(roundf((float(st.xp_mult) - 1.0) * 100.0))
		if xp_bonus > 0:
			xp_txt += " +%d%%" % xp_bonus
		Type.text(self, xp_txt, Vector2(106, 44), Color("9ee69a") if xp_bonus > 0 else Color("a8c4dc"), 1)

		var downed := bool(c.status.get("incapacitated", false))
		Type.text(self, "HP", Vector2(10, 56), Color("f07c74") if downed else Color("9ee69a"), 1)
		_draw_hp_bar(Rect2(28, 57, 74, 6), int(c.hp), int(c.max_hp), Color("79b86b"), false, false)
		Type.text(self, "DOWNED" if downed else "%d/%d" % [int(c.hp), int(c.max_hp)], Vector2(106, 56), Color("f07c74") if downed else Color("d5dce4"), 1)

		draw_rect(Rect2(8, 68, 198, 67), Color("1b222a"))
		draw_rect(Rect2(8, 68, 198, 67), Color("3c4752"), false, 1)
		Type.text(self, "PATK: %d" % int(st.patk), Vector2(14, 73), Color("f0ead8"), 1)
		Type.text(self, "ARM : %d" % int(st.armor), Vector2(112, 73), Color("d5dce4"), 1)
		Type.text(self, "MPOW: %d" % int(st.mpow), Vector2(14, 85), Color("8ce8ff"), 1)
		Type.text(self, "MRES: %d" % int(st.mres), Vector2(112, 85), Color("a8d8ff"), 1)
		Type.text(self, "CRIT: %d%%" % int(roundf(float(st.crit_chance) * 100.0)), Vector2(14, 97), Color("ffd866"), 1)
		Type.text(self, "CDMG: %.1fX" % float(st.crit_dmg), Vector2(112, 97), Color("ffd866"), 1)
		Type.text(self, "ASPD: %.2f" % float(st.attack_speed), Vector2(14, 109), Color("9ee69a"), 1)
		Type.text(self, "MOVE: %d" % int(roundf(float(st.walk_speed))), Vector2(112, 109), Color("d5dce4"), 1)
		Type.text(self, "POT : %s" % Stats.potential_grade(c.potential), Vector2(14, 122), Color("ffe8b8"), 1)
		if float(st.magic_pen) > 0.0:
			Type.text(self, "MPEN: %d%%" % int(roundf(float(st.magic_pen) * 100.0)), Vector2(112, 122), Color("8ce8ff"), 1)
		elif float(st.armor_pen) > 0.0:
			Type.text(self, "APEN: %d%%" % int(roundf(float(st.armor_pen) * 100.0)), Vector2(112, 122), Color("9ee69a"), 1)
		elif c.has("veteran"):
			Type.text(self, "VET +%d/+%d" % [st.legacy_off, st.legacy_def], Vector2(112, 122), Color("ffd866"), 1)
	elif char_tab == 1:
		# EQUIPMENT TAB (F2): 3 Interactive Slots (WPN/ARM/ACC), Direct Transfer Picker & Stat Delta Preview
		if not equip_picker_slot.is_empty():
			_draw_char_equip_picker(cid, c)
		else:
			Type.text(self, "STASH %d/%d" % [state.stash_used(), state.stash_capacity()], Vector2(10, 44), Color("a8c4dc"), 1)
			if state.can_recover_starter_armor(cid):
				var rh := BTN_CHAR_RECOVER.has_point(_hover_pos)
				draw_rect(BTN_CHAR_RECOVER, Color("385234") if rh else Color("243826"))
				draw_rect(BTN_CHAR_RECOVER, Color("a8e69a") if rh else Color("6ea868"), false, 1)
				_draw_centered(BTN_CHAR_RECOVER, "RECOVER", Color("e8ffd8"))
			if _is_screen_available("smithy"):
				var sh := BTN_CHAR_SMTH.has_point(_hover_pos)
				draw_rect(BTN_CHAR_SMTH, Color("4a3822") if sh else Color("2e261c"))
				draw_rect(BTN_CHAR_SMTH, Color("f0b868") if sh else Color("8a6a44"), false, 1)
				_draw_centered(BTN_CHAR_SMTH, "SHOP", Color("ffe8b8"))

			var slot_labels := ["WPN", "ARM", "ACC"]
			var is_civ := str(c.get("class_id", "civilian")) == "civilian"
			for si: int in Equip.SLOTS.size():
				var sk: String = Equip.SLOTS[si]
				var sr := _char_equip_slot_rect(si)
				var inst: Dictionary = state.equipped_item_instance(cid, sk)
				var tpl: Dictionary = Equip.template(str(inst.get("template_id", ""))) if not inst.is_empty() else {}
				var hov := (not is_civ) and sr.has_point(_hover_pos)
				var rar_col := Equip.rarity_color(str(inst.get("rarity", "normal"))) if not inst.is_empty() else Color("58626c")
				draw_rect(sr, Color("26323e") if hov else (Color("1c2624") if not inst.is_empty() else Color("171c22")))
				draw_rect(sr, Color("f0c66e") if hov else (rar_col if not inst.is_empty() else Color("3c4752")), false, 1)
				var item_lbl := str(tpl.get("short", "NONE")).left(12) if not tpl.is_empty() else ("STARTER" if sk == "weapon" else "EMPTY")
				var rtag := ""
				if not inst.is_empty():
					var rshort := Equip.rarity_short(str(inst.get("rarity", "normal")))
					if not Equip.is_generated(inst) and str(inst.get("rarity", "normal")) == "rare":
						rtag = " CUR"
					elif str(inst.get("rarity", "normal")) != "normal":
						rtag = " %s" % rshort
				if int(inst.get("enhance_level", 0)) > 0:
					rtag += " +%d" % int(inst.enhance_level)
				Type.text(self, "%s:%s%s" % [slot_labels[si], item_lbl, rtag], Vector2(sr.position.x + 4, sr.position.y + 3), rar_col if not inst.is_empty() else Color("858d94"), 1)
				var sub_txt := Equip.instance_summary(inst).left(28) if not inst.is_empty() else ("TRAIN AT BARRACKS" if is_civ else "CLICK TO EQUIP")
				Type.text(self, sub_txt, Vector2(sr.position.x + 4, sr.position.y + 11), Color("ffd866") if not Equip.instance_signatures(inst).is_empty() else (Color("9ee69a") if not tpl.is_empty() else Color("687480")), 1)
				if not is_civ:
					var cnt: int = state.compatible_items_for_slot(cid, sk).size()
					if cnt > 0:
						Type.text(self, "+%d" % cnt, Vector2(sr.end.x - 18, sr.position.y + 3), Color("ffd866"), 1)

			# Bottom non-interactive placeholders (Skills & Evolution)
			draw_rect(Rect2(8, 123, 97, 13), Color("141920"))
			draw_rect(Rect2(8, 123, 97, 13), Color("2c343d"), false, 1)
			_draw_centered(Rect2(8, 123, 97, 13), "SKILLS: SOON", Color("66707a"))
			draw_rect(Rect2(109, 123, 97, 13), Color("141920"))
			draw_rect(Rect2(109, 123, 97, 13), Color("2c343d"), false, 1)
			_draw_centered(Rect2(109, 123, 97, 13), "EVOLVE: SOON", Color("66707a"))
	else:
		# TRAITS TAB: Rarity, Potential, Best-Fit Hint & Real Traits
		Type.text(self, "RARITY: %s" % str(rar_spec.label), Vector2(10, 44), rar_spec.color as Color, 1)
		Type.text(self, "POT: %s" % Stats.potential_grade(c.potential), Vector2(148, 44), Color("ffe8b8"), 1)
		var traits: Array = c.get("traits", [])
		var fit_hint: String = Stats.best_fit_class_hint(traits)
		Type.text(self, "BEST FIT: %s" % fit_hint.left(18), Vector2(10, 56), Color("9ee69a"), 1)
		if traits.is_empty():
			draw_rect(Rect2(8, 68, 198, 66), Color("1b222a"))
			draw_rect(Rect2(8, 68, 198, 66), Color("3c4752"), false, 1)
			Type.text(self, "NO TRAITS", Vector2(72, 96), Color("858d94"), 1)
		else:
			for ti: int in mini(3, traits.size()):
				var tid := str(traits[ti])
				var tspec: Dictionary = Balance.TRAIT_CATALOG.get(tid, {})
				var ty := 68 + ti * 22
				draw_rect(Rect2(8, ty, 198, 20), Color("1b222a"))
				draw_rect(Rect2(8, ty, 198, 20), Color("4f5c66"), false, 1)
				Type.text(self, str(tspec.get("label", tid.to_upper())).left(18), Vector2(13, ty + 3), Color("ffd866"), 1)
				Type.text(self, str(tspec.get("summary", "")).left(28), Vector2(13, ty + 11), Color("a8d8ff"), 1)

	# =========================================================================
	# RIGHT PANE (CP): LIVE 2X SCULPTED CHARACTER PREVIEW (REUSES rpg_heroes!)
	# =========================================================================
	draw_rect(CHAR_RIGHT_RECT, Color("141922"))
	draw_rect(CHAR_RIGHT_RECT, rar_spec.color as Color, false, 1)
	draw_rect(Rect2(218, 25, 94, 78), Color("1c2230"))
	draw_rect(Rect2(218, 25, 94, 78), Color("323c4e"), false, 1)
	# Ground pedestal shadow
	draw_rect(Rect2(246, 91, 38, 4), Color(0.08, 0.10, 0.14, 0.85))
	_draw_character_preview_sprite(c, Vector2(265.0, 92.0), 2.0)

	# CP Footer: Class & Status badge
	var status_lbl := "ACTIVE" if assign == "active_party" else ("TRAIN" if assign == "training" else "RESERVE")
	if bool(c.status.get("in_med_bed", false)):
		status_lbl = "MED BED"
	elif bool(c.status.get("incapacitated", false)):
		status_lbl = "DOWNED"
	_draw_centered(Rect2(216, 106, 98, 12), str(cls_spec.label), cls_spec.accent as Color)
	_draw_centered(Rect2(216, 120, 98, 14), "%s  LV%d" % [status_lbl, int(c.level)], Color("c4e68a") if assign == "active_party" else Color("a8c4dc"))

func _draw_character_preview_sprite(c: Dictionary, foot: Vector2, scale_f: float) -> void:
	if heroes_tex == null or actors_meta.is_empty():
		return
	var cls_id := str(c.get("class_id", "paladin"))
	var spec: Dictionary = actors_meta.get(cls_id, actors_meta.get("paladin", {}))
	if spec.is_empty():
		return
	var cell: Array = spec.get("cell", [52, 48])
	var cw := float(cell[0])
	var ch := float(cell[1])
	var cx := float(spec.get("center_x", 24))
	var fy := float(spec.get("foot_y", 44))
	var idle_info: Dictionary = spec.get("clips", {}).get("idle", {"col_start": 0, "frames": 6})
	var f_idx := 0 if reduced_motion else (int(floorf(_preview_time * 6.0)) % maxi(1, int(idle_info.get("frames", 6))))
	var col := int(idle_info.get("col_start", 0)) + f_idx
	var dst := Rect2(roundf(foot.x - cx * scale_f), roundf(foot.y - fy * scale_f), cw * scale_f, ch * scale_f)

	if str(spec.get("mode", "")) == "paperdoll_6layer":
		var rows: Dictionary = spec.get("rows", {})
		var base_row := int(spec.get("base_row", 0))
		var pd := Equip.paperdoll_layers(c, state.data if state != null else {})
		var draw_rows: Array[int] = [
			int(rows.get("back:" + str(pd.back), -1)) if not str(pd.back).is_empty() else -1,
			base_row,
			int(rows.get("armor:" + str(pd.armor), -1)) if not str(pd.armor).is_empty() else -1,
			int(rows.get("head:" + str(pd.head), -1)) if not str(pd.head).is_empty() else -1,
			int(rows.get("weapon:" + str(pd.weapon), -1)) if not str(pd.weapon).is_empty() else -1,
			int(rows.get("offhand:" + str(pd.offhand), -1)) if not str(pd.offhand).is_empty() else -1
		]
		for row_idx: int in draw_rows:
			if row_idx >= 0:
				draw_texture_rect_region(heroes_tex, dst, Rect2(float(col) * cw, float(row_idx) * ch, cw, ch))
	else:
		var row_idx := int(idle_info.get("row", 0))
		draw_texture_rect_region(heroes_tex, dst, Rect2(float(f_idx) * cw, float(row_idx) * ch, cw, ch))

func _draw_char_equip_picker(cid: String, _c: Dictionary) -> void:
	if not equip_inspect_uid.is_empty():
		_draw_char_equip_inspect(cid, equip_inspect_uid)
		return
	var slot_title := equip_picker_slot.to_upper().left(6)
	Type.text(self, "PICK %s" % slot_title, Vector2(10, 44), Color("ffd866"), 1)

	var un_chk: Dictionary = state.can_unequip_slot(cid, equip_picker_slot)
	var un_ok := bool(un_chk.get("ok", false))
	var uh := un_ok and BTN_PICK_UNEQUIP.has_point(_hover_pos)
	draw_rect(BTN_PICK_UNEQUIP, Color("5a2e26") if uh else (Color("3a2220") if un_ok else Color("1c2026")))
	draw_rect(BTN_PICK_UNEQUIP, Color("f08c78") if uh else (Color("a85c54") if un_ok else Color("343c44")), false, 1)
	var ulbl := "UNEQUIP" if un_ok else ("FULL" if str(un_chk.get("reason", "")) == "stash_full" else "EMPTY")
	_draw_centered(BTN_PICK_UNEQUIP, ulbl, Color("ffe0d8") if un_ok else Color("6c747c"))

	var bh := BTN_PICK_BACK.has_point(_hover_pos)
	draw_rect(BTN_PICK_BACK, Color("2c3640") if bh else Color("1d242c"))
	draw_rect(BTN_PICK_BACK, Color("8aa2b8") if bh else Color("4f5c66"), false, 1)
	_draw_centered(BTN_PICK_BACK, "BACK", Color("e8f0f8"))

	var compat: Array[Dictionary] = state.compatible_items_for_slot(cid, equip_picker_slot)
	if compat.is_empty():
		draw_rect(Rect2(8, 58, 198, 60), Color("1b222a"))
		draw_rect(Rect2(8, 58, 198, 60), Color("3c4752"), false, 1)
		Type.text(self, "NO OTHER ITEMS OWNED", Vector2(36, 78), Color("858d94"), 1)
		Type.text(self, "VISIT BLACKSMITH SHOP", Vector2(38, 92), Color("a8c4dc"), 1)
		return

	var max_p := maxi(0, int((compat.size() - 1) / 3))
	equip_picker_page = clampi(equip_picker_page, 0, max_p)
	var base_i := equip_picker_page * 3
	for ri: int in 3:
		var idx := base_i + ri
		if idx >= compat.size():
			break
		var rec: Dictionary = compat[idx]
		var uid := str(rec.get("uid", ""))
		var tpl: Dictionary = Equip.template(str(rec.get("template_id", "")))
		var wearer := str(rec.get("equipped_by", ""))
		var chk: Dictionary = state.can_equip_item(cid, uid)
		var ok := bool(chk.get("ok", false))
		var r := _char_picker_row_rect(ri)
		var hov := ok and r.has_point(_hover_pos)
		var rar_col := Equip.rarity_color(str(rec.get("rarity", "normal")))
		draw_rect(r, Color("2a3a30") if hov else Color("1b222a"))
		draw_rect(r, Color("a8e69a") if hov else (rar_col if ok else Color("3c444d")), false, 1)
		var wtag := ""
		if not wearer.is_empty():
			wtag = " (%s)" % str(state.character(wearer).get("name", "?")).left(4)
		var xtag := " *" if Equip.has_extras(rec) else ""
		Type.text(self, ("%s%s%s" % [str(tpl.get("short", uid)).left(13), xtag, wtag]).left(24), Vector2(r.position.x + 4, r.position.y + 3), Color("ffb86c") if not wearer.is_empty() else rar_col, 1)
		var delta: Dictionary = state.preview_equip_delta(cid, equip_picker_slot, uid)
		var dtxt := _format_delta_summary(delta)
		var pos_gain := int(delta.get("patk", 0)) + int(delta.get("mpow", 0)) + int(delta.get("armor", 0)) + int(delta.get("mres", 0)) + int(delta.get("max_hp", 0)) >= 0
		Type.text(self, dtxt.left(28), Vector2(r.position.x + 4, r.position.y + 11), Color("9ee69a") if pos_gain else Color("f08c78"), 1)

	Type.text(self, "PG %d/%d  * INSPECT" % [equip_picker_page + 1, max_p + 1], Vector2(10, 125), Color("858d94"), 1)
	if max_p > 0:
		var pok := equip_picker_page > 0
		var nok := equip_picker_page < max_p
		draw_rect(BTN_PICK_PREV, Color("2c3640") if (pok and BTN_PICK_PREV.has_point(_hover_pos)) else Color("1d242c"))
		draw_rect(BTN_PICK_PREV, Color("8aa2b8") if pok else Color("343c44"), false, 1)
		_draw_h_chevron(BTN_PICK_PREV.position.x + 7.0, BTN_PICK_PREV.position.y + 6.0, false, Color("f0ead8") if pok else Color("545c64"))
		draw_rect(BTN_PICK_NEXT, Color("2c3640") if (nok and BTN_PICK_NEXT.has_point(_hover_pos)) else Color("1d242c"))
		draw_rect(BTN_PICK_NEXT, Color("8aa2b8") if nok else Color("343c44"), false, 1)
		_draw_h_chevron(BTN_PICK_NEXT.position.x + 8.0, BTN_PICK_NEXT.position.y + 6.0, true, Color("f0ead8") if nok else Color("545c64"))

func _draw_char_equip_inspect(cid: String, item_uid: String) -> void:
	var rec: Dictionary = state.item_instance(item_uid)
	if rec.is_empty():
		equip_inspect_uid = ""
		return
	var tpl: Dictionary = Equip.template(str(rec.get("template_id", "")))
	var rar := str(rec.get("rarity", "normal"))
	var rar_col := Equip.rarity_color(rar)
	var rshort := Equip.rarity_short(rar)
	Type.text(self, "%s %s" % [rshort, str(tpl.get("short", item_uid)).left(15)], Vector2(10, 44), rar_col, 1)

	var bh := BTN_PICK_BACK.has_point(_hover_pos)
	draw_rect(BTN_PICK_BACK, Color("2c3640") if bh else Color("1d242c"))
	draw_rect(BTN_PICK_BACK, Color("8aa2b8") if bh else Color("4f5c66"), false, 1)
	_draw_centered(BTN_PICK_BACK, "BACK", Color("e8f0f8"))

	draw_rect(Rect2(8, 56, 198, 58), Color("1b222a"))
	draw_rect(Rect2(8, 56, 198, 58), rar_col, false, 1)

	var affixes: Array = rec.get("affixes", []) if rec.get("affixes") is Array else []
	var sig_id := str(rec.get("signature_effect", ""))
	var y_cur := 60
	var rmult := float(rec.get("roll_mult", 1.0))
	var roll_pct := int(roundf((rmult - 1.0) * 100.0))
	var roll_str := "ROLL %s%d%%" % ["+" if roll_pct >= 0 else "", roll_pct]
	Type.text(self, ("%s  %s" % [str(tpl.get("summary", "")).left(18), roll_str]).left(30), Vector2(12, y_cur), Color("d5dce4"), 1)
	y_cur += 10
	for ai: int in mini(2, affixes.size()):
		if affixes[ai] is Dictionary:
			var af: Dictionary = affixes[ai]
			var af_txt := Equip.format_affix(str(af.get("id", "")), float(af.get("value", 0.0)))
			Type.text(self, "AFFIX: %s" % af_txt.left(23), Vector2(12, y_cur), Color("8ce8ff"), 1)
			y_cur += 10
	if not sig_id.is_empty() and Equip.SIGNATURES.has(sig_id):
		var sspec: Dictionary = Equip.SIGNATURES[sig_id]
		Type.text(self, ("SIG: %s" % str(sspec.get("short", sig_id))).left(30), Vector2(12, y_cur), Color("ffd866"), 1)
		y_cur += 10
	var delta: Dictionary = state.preview_equip_delta(cid, equip_picker_slot, item_uid)
	var pos_gain := int(delta.get("patk", 0)) + int(delta.get("mpow", 0)) + int(delta.get("armor", 0)) + int(delta.get("mres", 0)) + int(delta.get("max_hp", 0)) >= 0
	Type.text(self, ("DELTA: %s" % _format_delta_summary(delta)).left(30), Vector2(12, mini(y_cur, 102)), Color("9ee69a") if pos_gain else Color("f08c78"), 1)

	var chk: Dictionary = state.can_equip_item(cid, item_uid)
	var ok := bool(chk.get("ok", false))
	var wearer := str(rec.get("equipped_by", ""))
	var confirm_lbl := "EQUIP ITEM"
	if not ok:
		confirm_lbl = "STASH FULL" if str(chk.get("reason", "")) == "stash_full" else "UNAVAILABLE"
	elif not wearer.is_empty():
		confirm_lbl = "MOVE (%s)" % str(state.character(wearer).get("name", "?")).left(6)
	var ch := ok and BTN_INSPECT_CONFIRM.has_point(_hover_pos)
	draw_rect(BTN_INSPECT_CONFIRM, Color("385234") if ch else (Color("243826") if ok else Color("1f242a")))
	draw_rect(BTN_INSPECT_CONFIRM, Color("a8e69a") if ch else (Color("6ea868") if ok else Color("3c444d")), false, 1)
	_draw_centered(BTN_INSPECT_CONFIRM, confirm_lbl, Color("e8ffd8") if ok else Color("7c848c"))

	var cah := BTN_INSPECT_CANCEL.has_point(_hover_pos)
	draw_rect(BTN_INSPECT_CANCEL, Color("4a2e26") if cah else Color("302220"))
	draw_rect(BTN_INSPECT_CANCEL, Color("e68c68") if cah else Color("7c5048"), false, 1)
	_draw_centered(BTN_INSPECT_CANCEL, "CANCEL", Color("ffd8c8"))

func _format_delta_summary(d: Dictionary) -> String:
	var parts: Array[String] = []
	for pair: Array in [["max_hp", "HP"], ["patk", "ATK"], ["mpow", "MAG"], ["armor", "ARM"], ["mres", "MR"]]:
		var v := int(d.get(pair[0], 0))
		if v != 0:
			parts.append("%s%d%s" % ["+" if v > 0 else "", v, pair[1]])
	for pair: Array in [["crit_chance", "CR"], ["crit_dmg", "CD"], ["attack_speed", "SP"], ["armor_pen", "AP"], ["magic_pen", "MP"]]:
		var pct := int(roundf(float(d.get(pair[0], 0.0)) * 100.0))
		if pct != 0:
			parts.append("%s%d%%%s" % ["+" if pct > 0 else "", pct, pair[1]])
	return "NO CHANGE" if parts.is_empty() else " ".join(parts.slice(0, 3))

# -----------------------------------------------------------------------------
# 9. EXPEDITION PORTAL SCREEN
# -----------------------------------------------------------------------------
func _draw_expedition() -> void:
	var in_town: bool = state.is_in_town()
	var sel_rid: String = state.selected_region_id()
	var sel_obj: String = state.expedition_objective()
	var cargo_now: int = state.cargo_total()
	var cargo_cap: int = state.cargo_capacity()

	if in_town:
		Type.text(self, "SELECT REGION / OBJECTIVE", Vector2(10, 26), Color("8ce8ff"), 1)
		Type.text(self, "CARGO CAP %d" % cargo_cap, Vector2(236, 26), Color("ffd866"), 1)
		for i: int in ExpCatalog.REGION_ORDER.size():
			var rid: String = str(ExpCatalog.REGION_ORDER[i])
			var rspec: Dictionary = ExpCatalog.region_spec(rid)
			var rrec: Dictionary = state.region_data(rid)
			var unlocked := bool(rrec.get("unlocked", false))
			var selected := rid == sel_rid
			var r := _exp_region_rect(i)
			var hov := unlocked and r.has_point(_hover_pos)
			var fill := Color("2d3c4a") if selected else (Color("24303a") if hov else (Color("1a222a") if unlocked else Color("14171c")))
			var border: Color = (rspec.accent as Color) if selected else (Color("8aa2b8") if hov else (Color("485664") if unlocked else Color("2a3038")))
			draw_rect(r, fill)
			draw_rect(r, border, false, 1)
			Type.text(self, str(rspec.short), Vector2(r.position.x + 5, r.position.y + 4), rspec.accent as Color if unlocked else Color("5c646c"), 1)
			var clrs := int(rrec.get("stage_clears", {}).get("1", 0))
			var sub := ("CLR:%d" % clrs) if unlocked else "LOCKED"
			Type.text(self, sub, Vector2(r.position.x + 104, r.position.y + 12), Color("9ee69a") if unlocked else Color("687078"), 1)
	else:
		var rspec: Dictionary = ExpCatalog.region_spec(sel_rid)
		Type.text(self, "%s  CARGO %d/%d" % [str(rspec.label), cargo_now, cargo_cap], Vector2(10, 26), rspec.accent as Color, 1)
		draw_rect(Rect2(8, 38, 304, 44), Color("1b222a"))
		draw_rect(Rect2(8, 38, 304, 44), Color("4f5c66"), false, 1)
		Type.text(self, "WOOD:%d  STONE:%d  BANKED:%d CLR" % [state.cargo_wood(), state.cargo_stone(), state.pending_return_clears()], Vector2(14, 45), Color("f0ead8"), 1)
		Type.text(self, "RETURN TRANSFERS 100%% CARGO + BANKED CLEARS", Vector2(14, 62), Color("9ee69a"), 1)

	# Objective pills
	Type.text(self, "OBJ:", Vector2(10, 93), Color("a8c4dc"), 1)
	for i: int in ExpCatalog.OBJECTIVE_ORDER.size():
		var oid: String = str(ExpCatalog.OBJECTIVE_ORDER[i])
		var ospec: Dictionary = ExpCatalog.OBJECTIVES[oid]
		var r := _exp_obj_rect(i)
		var act := oid == sel_obj
		var hov: bool = (not state.is_dungeon_phase()) and r.has_point(_hover_pos)
		draw_rect(r, Color("385234") if act else (Color("2c3640") if hov else Color("1d242c")))
		draw_rect(r, Color("a8e69a") if act else (Color("8aa2b8") if hov else Color("444f5a")), false, 1)
		_draw_centered(r, str(ospec.short), Color("e8ffd8") if act else Color("d5dce4"))

	if in_town:
		var can_dep: bool = state.can_enter_expedition()
		var dh := can_dep and BTN_EXP_DEPART.has_point(_hover_pos)
		draw_rect(BTN_EXP_DEPART, Color("2e5668") if dh else (Color("1e3d4c") if can_dep else Color("1c2026")))
		draw_rect(BTN_EXP_DEPART, Color("8ce8ff") if dh else (Color("58b8d8") if can_dep else Color("343c44")), false, 1)
		_draw_centered(BTN_EXP_DEPART, "DEPART EXPEDITION", Color("e8faff") if can_dep else Color("6c747c"))
	else:
		var fighting: bool = state.is_dungeon_phase()
		var sh := BTN_EXP_STAGE.has_point(_hover_pos)
		draw_rect(BTN_EXP_STAGE, Color("6b2824") if fighting else (Color("523a22") if sh else Color("36281a")))
		draw_rect(BTN_EXP_STAGE, Color("ff8070") if fighting else Color("f0b468"), false, 1)
		_draw_centered(BTN_EXP_STAGE, "ABORT FIGHT" if fighting else "START STAGE", Color("ffe8d0"))

		var rh := BTN_EXP_RETURN.has_point(_hover_pos)
		draw_rect(BTN_EXP_RETURN, Color("345238") if rh else Color("223828"))
		draw_rect(BTN_EXP_RETURN, Color("9ee69a") if rh else Color("629e68"), false, 1)
		_draw_centered(BTN_EXP_RETURN, "RETURN TO TOWN", Color("e8ffd8"))

# =============================================================================
# SHARED DRAWING UTILITIES
# =============================================================================
func _draw_centered(rect: Rect2, label: String, color: Color) -> void:
	var tw := float(Type.width(label))
	var tx := roundf(rect.position.x + (rect.size.x - tw) * 0.5)
	var ty := roundf(rect.position.y + (rect.size.y - 7.0) * 0.5)
	Type.text(self, label, Vector2(tx, ty), color, 1)

func _draw_h_chevron(cx: float, cy: float, right: bool, color: Color) -> void:
	var dir := 1.0 if right else -1.0
	draw_rect(Rect2(cx - dir, cy - 3.0, 1, 1), color)
	draw_rect(Rect2(cx, cy - 2.0, 1, 1), color)
	draw_rect(Rect2(cx + dir, cy - 1.0, 1, 3), color)
	draw_rect(Rect2(cx, cy + 2.0, 1, 1), color)
	draw_rect(Rect2(cx - dir, cy + 3.0, 1, 1), color)

func _draw_hp_bar(rect: Rect2, cur: int, max_v: int, fill_col: Color, _show_text := false, _border := false) -> void:
	draw_rect(rect, Color("10151b"))
	var ratio := clampf(float(cur) / float(maxi(1, max_v)), 0.0, 1.0)
	var fw := int(roundf(rect.size.x * ratio))
	if fw > 0:
		draw_rect(Rect2(rect.position.x, rect.position.y, float(fw), rect.size.y), fill_col)
