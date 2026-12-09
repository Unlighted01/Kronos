extends Node2D
## 320x144 vertical-unfold Building & Character Management Panel (M3-D Phase D1).
## Rendered below the live 320x144 world strip when expanded (total 320x288 logical viewport).
## Draws purely with vector pixel rects, PixelType, and the already-cached icons atlas (0 new textures).
const Type = preload("res://ui/PixelType.gd")
const Balance = preload("res://rpg/RpgBalance.gd")
const Format = preload("res://core/StateFormat.gd")
const Stats = preload("res://rpg/CharacterStats.gd")
const ExpCatalog = preload("res://rpg/ExpeditionCatalog.gd")

signal close_requested
signal open_build_tab_requested
signal approve_build_requested(plot_id: String, building_key: String)
signal cancel_project_requested(plot_id: String)
signal forge_character_requested(char_id: String)
signal item_action_for_char_requested(item_id: String, char_id: String)
signal assign_med_bed_requested(char_id: String)
signal remove_med_bed_requested(char_id: String)
signal camera_follow_requested(char_id: String)
signal recruit_visitor_requested(visitor_id: String)
signal dismiss_visitor_requested(visitor_id: String)
signal start_training_requested(char_id: String, target_class: String)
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

const NAV_SCREENS := [
	{"id": "town_hall", "label": "HALL", "building": "town_hall"},
	{"id": "tavern", "label": "TAV", "building": "tavern"},
	{"id": "smithy", "label": "SMTH", "building": "smithy"},
	{"id": "medical_camp", "label": "MED", "building": "medical_camp"},
	{"id": "barracks", "label": "BRKS", "building": "barracks"},
	{"id": "cottage", "label": "COT", "building": "cottage"},
	{"id": "character", "label": "HERO", "building": ""},
	{"id": "expedition", "label": "EXP", "building": ""}
]

# Expedition Portal screen buttons (M3-E)
const BTN_EXP_DEPART := Rect2(8, 110, 194, 24)
const BTN_EXP_STAGE := Rect2(8, 110, 148, 24)
const BTN_EXP_RETURN := Rect2(162, 110, 150, 24)

# Cottage screen buttons
const BTN_COT_ACTION := Rect2(8, 108, 174, 24)
const BTN_COT_HEROES := Rect2(188, 108, 124, 24)

# Blacksmith screen buttons
const BTN_SMTH_PREV := Rect2(8, 25, 18, 16)
const BTN_SMTH_NEXT := Rect2(294, 25, 18, 16)
const BTN_SMTH_FORGE := Rect2(14, 106, 138, 22)
const BTN_SMTH_ITEM := Rect2(170, 106, 136, 22)

# Tavern buttons
const BTN_TAV_UPGRADE := Rect2(246, 23, 66, 13)

# Barracks training buttons
const BTN_BRKS_PREV := Rect2(11, 41, 14, 14)
const BTN_BRKS_NEXT := Rect2(138, 41, 14, 14)
const BTN_BRKS_PAL := Rect2(156, 51, 48, 16)
const BTN_BRKS_RNG := Rect2(207, 51, 48, 16)
const BTN_BRKS_MAG := Rect2(258, 51, 48, 16)

# Town Hall buttons
const BTN_HALL_BUILD := Rect2(16, 106, 136, 22)

# Character screen buttons
const BTN_CHAR_PREV := Rect2(8, 24, 18, 16)
const BTN_CHAR_NEXT := Rect2(106, 24, 18, 16)
const BTN_CHAR_BENCH := Rect2(226, 24, 42, 16)
const BTN_CHAR_CAM := Rect2(270, 24, 42, 16)
const BTN_CHAR_DEPLOY := Rect2(246, 24, 66, 16)
const BTN_CHAR_SMTH := Rect2(262, 101, 46, 13)

var state: RefCounted
var icons_tex: Texture2D
var icons_meta: Dictionary = {}
var party_tasks: Dictionary = {}
var camera_mode := "follow"
var camera_target := "founder_paladin"

var panel_open := false
var panel_above := false
var active_screen := "cottage"
var selected_char_id := "founder_paladin"
var _train_civ_idx := 0
var _hover_pos := Vector2(-100, -100)

func setup(rpg_state: RefCounted, texture: Texture2D, meta: Dictionary) -> void:
	state = rpg_state
	icons_tex = texture
	icons_meta = meta
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false

func open_screen(screen_id: String, char_id := "") -> void:
	if not char_id.is_empty() and state != null and state.data.characters.has(char_id):
		selected_char_id = char_id
	elif state != null and not state.data.characters.has(selected_char_id):
		selected_char_id = state.lead_character_id()
	var fallback := "expedition" if (state != null and state.is_in_expedition()) else "cottage"
	active_screen = screen_id if _is_screen_available(screen_id) else fallback
	panel_open = true
	visible = true
	queue_redraw()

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
		"cottage":
			return state.is_in_town()
		"smithy":
			return state.is_in_town() and int(state.data.smithy_stage) >= 1
		"town_hall":
			return state.is_in_town() and int(state.data.town_hall_stage) >= 1
		"barracks":
			return state.is_in_town() and int(state.data.barracks_stage) >= 1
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

func _nav_rect(idx: int) -> Rect2:
	return Rect2(4 + idx * 36, 3, 35, 15)

func _exp_region_rect(idx: int) -> Rect2:
	var col := idx % 2
	var row := int(idx / 2)
	return Rect2(8 + col * 154, 37 + row * 25, 150, 22)

func _exp_obj_rect(idx: int) -> Rect2:
	return Rect2(38 + idx * 55, 89, 53, 16)

func _smithy_hero_rect(idx: int) -> Rect2:
	return Rect2(8 + idx * 103, 25, 98, 16)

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

func _char_swap_slot_rect(slot_idx: int) -> Rect2:
	return Rect2(256 + slot_idx * 19, 24, 17, 16)

func _hall_project_cancel_rect(row_idx: int) -> Rect2:
	return Rect2(110, 68 + row_idx * 34, 46, 14)

func _hall_hero_row_rect(row_idx: int) -> Rect2:
	return Rect2(168, 52 + row_idx * 27, 140, 24)

func handle_click(local_pos: Vector2) -> bool:
	if not panel_open or not PANEL_RECT.has_point(local_pos):
		return false
	if BTN_CLOSE.has_point(local_pos):
		close_requested.emit()
		return true
	for i: int in NAV_SCREENS.size():
		if _nav_rect(i).has_point(local_pos):
			var sid := str(NAV_SCREENS[i].id)
			if _is_screen_available(sid):
				active_screen = sid
				queue_redraw()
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
		"character": _click_character(local_pos)
		"expedition": _click_expedition(local_pos)
	return true

func _click_expedition(pos: Vector2) -> void:
	# Region cards (selectable while in Town)
	if state.is_in_town():
		for i: int in ExpCatalog.REGION_ORDER.size():
			if _exp_region_rect(i).has_point(pos):
				var rid: String = str(ExpCatalog.REGION_ORDER[i])
				if state.is_region_unlocked(rid):
					select_region_requested.emit(rid)
				return
	# Objective pills (selectable in Town or while exploring Expedition)
	if not state.is_dungeon_phase():
		for i: int in ExpCatalog.OBJECTIVE_ORDER.size():
			if _exp_obj_rect(i).has_point(pos):
				select_objective_requested.emit(str(ExpCatalog.OBJECTIVE_ORDER[i]))
				return
	# Footer primary actions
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
	if BTN_COT_HEROES.has_point(pos):
		active_screen = "character"
		queue_redraw()
		return
	if BTN_COT_ACTION.has_point(pos):
		if state.data.projects.has("plot_0"):
			var p: Dictionary = state.data.projects["plot_0"]
			if not bool(p.get("cost_paid", false)):
				cancel_project_requested.emit("plot_0")
		elif state.can_approve_build("plot_0", "cottage"):
			approve_build_requested.emit("plot_0", "cottage")

func _click_tavern(pos: Vector2) -> void:
	if BTN_TAV_UPGRADE.has_point(pos):
		var tpid: String = state.building_plot("tavern")
		if not tpid.is_empty() and state.can_approve_build(tpid, "tavern"):
			approve_build_requested.emit(tpid, "tavern")
		return
	var visitors: Array = state.tavern_visitors()
	for i: int in mini(4, visitors.size()):
		var vid := str(visitors[i].get("id", ""))
		if _tavern_hire_rect(i).has_point(pos):
			if state.can_recruit_visitor(vid):
				recruit_visitor_requested.emit(vid)
			return
		if _tavern_dismiss_rect(i).has_point(pos):
			dismiss_visitor_requested.emit(vid)
			return

func _trained_roster_ids() -> Array[String]:
	var out: Array[String] = []
	for cid: String in state.all_character_ids():
		if str(state.character(cid).get("class_id", "civilian")) != "civilian":
			out.append(cid)
	return out

func _med_display_ids() -> Array[String]:
	# Prioritize injured / bed-assigned heroes (active OR reserve!), then fill up to 3 rows with active party
	var out: Array[String] = []
	for cid: String in state.all_character_ids():
		var c: Dictionary = state.character(cid)
		if bool(c.get("status", {}).get("in_med_bed", false)) or bool(c.get("status", {}).get("incapacitated", false)) or int(c.get("hp", 0)) < int(c.get("max_hp", 1)):
			if str(c.get("assignment", "")) != "training":
				out.append(cid)
	for cid: String in state.active_party_ids():
		if not (cid in out):
			out.append(cid)
	return out

func _click_smithy(pos: Vector2) -> void:
	var roster := _trained_roster_ids()
	if roster.size() > 3:
		var idx := roster.find(_ensure_selected_char())
		if idx < 0:
			idx = 0
		if BTN_SMTH_PREV.has_point(pos):
			selected_char_id = roster[(idx - 1 + roster.size()) % roster.size()]
			queue_redraw()
			return
		if BTN_SMTH_NEXT.has_point(pos):
			selected_char_id = roster[(idx + 1) % roster.size()]
			queue_redraw()
			return
	else:
		for i: int in mini(3, roster.size()):
			if _smithy_hero_rect(i).has_point(pos):
				selected_char_id = roster[i]
				queue_redraw()
				return
	var cid := _ensure_selected_char()
	if cid.is_empty():
		return
	if BTN_SMTH_FORGE.has_point(pos) and state.can_forge_character(cid):
		forge_character_requested.emit(cid)
		return
	if BTN_SMTH_ITEM.has_point(pos):
		var item_id := _weapon_for_char(cid)
		if not item_id.is_empty():
			item_action_for_char_requested.emit(item_id, cid)

func _click_medical_camp(pos: Vector2) -> void:
	var beds: Array[String] = state.med_bed_ids()
	for b_idx: int in mini(Balance.MEDICAL_BED_CAPACITY, beds.size()):
		if _med_bed_release_rect(b_idx).has_point(pos):
			remove_med_bed_requested.emit(beds[b_idx])
			return
	var rows := _med_display_ids()
	for i: int in mini(3, rows.size()):
		if _med_roster_btn_rect(i).has_point(pos):
			var cid := rows[i]
			var c: Dictionary = state.character(cid)
			if bool(c.get("status", {}).get("in_med_bed", false)):
				remove_med_bed_requested.emit(cid)
			elif state.can_assign_med_bed(cid):
				assign_med_bed_requested.emit(cid)
			return

func _click_barracks(pos: Vector2) -> void:
	var trainees: Array[String] = state.training_character_ids()
	if trainees.is_empty():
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
			if BTN_BRKS_PAL.has_point(pos) and state.can_start_training(civ_id, "paladin"):
				start_training_requested.emit(civ_id, "paladin")
				return
			if BTN_BRKS_RNG.has_point(pos) and state.can_start_training(civ_id, "ranger"):
				start_training_requested.emit(civ_id, "ranger")
				return
			if BTN_BRKS_MAG.has_point(pos) and state.can_start_training(civ_id, "mage"):
				start_training_requested.emit(civ_id, "mage")
				return
	var party: Array[String] = state.active_party_ids()
	for i: int in mini(3, party.size()):
		if _barracks_info_rect(i).has_point(pos):
			selected_char_id = party[i]
			active_screen = "character"
			queue_redraw()
			return

func _click_town_hall(pos: Vector2) -> void:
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
	if row == 0 and BTN_HALL_BUILD.has_point(pos):
		open_build_tab_requested.emit()
		return
	var party: Array[String] = state.active_party_ids()
	for i: int in mini(3, party.size()):
		if _hall_hero_row_rect(i).has_point(pos):
			selected_char_id = party[i]
			active_screen = "character"
			queue_redraw()
			return

func _click_character(pos: Vector2) -> void:
	var roster: Array[String] = state.all_character_ids()
	if roster.is_empty():
		return
	var cid := _ensure_selected_char()
	var cur_idx := roster.find(cid)
	if cur_idx < 0:
		cur_idx = 0
	if BTN_CHAR_PREV.has_point(pos):
		selected_char_id = roster[(cur_idx - 1 + roster.size()) % roster.size()]
		queue_redraw()
		return
	if BTN_CHAR_NEXT.has_point(pos):
		selected_char_id = roster[(cur_idx + 1) % roster.size()]
		queue_redraw()
		return
	var c: Dictionary = state.character(cid)
	var assign := str(c.get("assignment", "reserve"))
	if assign == "active_party":
		if BTN_CHAR_CAM.has_point(pos):
			camera_follow_requested.emit(cid)
			return
		if BTN_CHAR_BENCH.has_point(pos) and state.is_safe_phase() and state.active_party_ids().size() > 1:
			remove_party_requested.emit(cid)
			return
	elif assign == "reserve" and state.is_safe_phase():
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
	if BTN_CHAR_SMTH.has_point(pos) and _is_screen_available("smithy"):
		active_screen = "smithy"
		queue_redraw()

func _weapon_for_char(char_id: String) -> String:
	var cls := str(state.character(char_id).get("class_id", ""))
	for item_id: String in Balance.ITEM_ORDER:
		var spec: Dictionary = Balance.ITEM_CATALOG[item_id]
		if str(spec.get("class_id", spec.get("hero", ""))) == cls:
			return item_id
	return ""

func _draw_icon(name: String, at: Vector2, tint := Color.WHITE) -> void:
	if icons_tex == null or not icons_meta.has(name):
		return
	var r: Array = icons_meta[name]
	draw_texture_rect_region(icons_tex, Rect2(at, Vector2(16, 16)), Rect2(r[0], r[1], r[2], r[3]), tint)

func _draw_centered(box: Rect2, label: String, color: Color) -> void:
	var tx := box.position.x + floorf((box.size.x - float(Type.width(label))) * 0.5)
	var ty := box.position.y + floorf((box.size.y - 7.0) * 0.5)
	Type.text(self, label, Vector2(tx, ty), color, 1)

func _draw_h_chevron(cx: float, cy: float, right: bool, color: Color) -> void:
	if right:
		draw_rect(Rect2(cx, cy - 2, 1, 5), color)
		draw_rect(Rect2(cx + 1, cy - 1, 1, 3), color)
		draw_rect(Rect2(cx + 2, cy, 1, 1), color)
	else:
		draw_rect(Rect2(cx + 2, cy - 2, 1, 5), color)
		draw_rect(Rect2(cx + 1, cy - 1, 1, 3), color)
		draw_rect(Rect2(cx, cy, 1, 1), color)

func _draw_hp_bar(box: Rect2, hp: int, max_hp: int, accent: Color, downed := false, low_warn := true) -> void:
	draw_rect(box, Color("10151a"))
	draw_rect(box, Color("3c4752"), false, 1)
	var ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	var fill_w := int(roundf((box.size.x - 2.0) * ratio))
	if fill_w > 0:
		var col := Color("788088") if downed else (Color("e07b42") if (low_warn and ratio < 0.35) else accent)
		draw_rect(Rect2(box.position.x + 1.0, box.position.y + 1.0, fill_w, box.size.y - 2.0), col)

func _draw() -> void:
	if not panel_open or state == null:
		return
	if not _is_screen_available(active_screen):
		active_screen = "expedition" if state.is_in_expedition() else "cottage"

	# Outer timber/slate shell cleanly separated from live 320x144 world strip
	draw_rect(PANEL_RECT, Color("11161c"))
	draw_rect(Rect2(0, 0, 320, 1), Color("9a724d") if not panel_above else Color("4f5c66"))
	draw_rect(Rect2(0, 143, 320, 1), Color("9a724d") if panel_above else Color("4f5c66"))
	draw_rect(Rect2(0, 0, 1, 144), Color("4f5c66"))
	draw_rect(Rect2(319, 0, 1, 144), Color("4f5c66"))

	# Header nav tabs
	for i: int in NAV_SCREENS.size():
		var item: Dictionary = NAV_SCREENS[i]
		var sid := str(item.id)
		var r := _nav_rect(i)
		var avail := _is_screen_available(sid)
		var sel := sid == active_screen
		var hov := avail and r.has_point(_hover_pos)
		var fill := Color("3b2f1f") if sel else (Color("242e38") if hov else (Color("1a2129") if avail else Color("13171c")))
		var border := Color("f0b868") if sel else (Color("8aa2b8") if hov else (Color("485664") if avail else Color("283038")))
		var fg := Color("ffe8b8") if sel else (Color("d5dce4") if avail else Color("545e68"))
		draw_rect(r, fill)
		draw_rect(r, border, false, 1)
		_draw_centered(r, str(item.label), fg)

	# Close [X] button
	var cl_hov := BTN_CLOSE.has_point(_hover_pos)
	draw_rect(BTN_CLOSE, Color("6e2828") if cl_hov else Color("2b2024"))
	draw_rect(BTN_CLOSE, Color("f07c74") if cl_hov else Color("785558"), false, 1)
	_draw_centered(BTN_CLOSE, "X", Color("fff0ec") if cl_hov else Color("e0b8b8"))

	# Inner body container
	draw_rect(BODY_RECT, Color("161c22"))
	draw_rect(BODY_RECT, Color("3c4752"), false, 1)

	match active_screen:
		"cottage": _draw_cottage()
		"tavern": _draw_tavern()
		"smithy": _draw_smithy()
		"medical_camp": _draw_medical_camp()
		"barracks": _draw_barracks()
		"town_hall": _draw_town_hall()
		"character": _draw_character()
		"expedition": _draw_expedition()

func _draw_expedition() -> void:
	var in_exp: bool = state.is_in_expedition()
	var sel_rid: String = state.selected_region_id()
	var sel_spec: Dictionary = ExpCatalog.region_spec(sel_rid)
	var cur_obj: String = state.expedition_objective()
	var cargo_now: int = state.cargo_total()
	var cargo_cap: int = state.cargo_capacity()
	var banked: int = state.pending_return_clears()

	# Header
	var title := ("IN EXP: %s" % str(sel_spec.short)) if in_exp else "EXPEDITION PORTAL"
	Type.text(self, title, Vector2(10, 25), Color("8ce8ff"), 1)
	var cargo_col := Color("ffb05c") if cargo_now >= cargo_cap else Color("9ee69a")
	Type.text(self, "CARGO %d/%d" % [cargo_now, cargo_cap], Vector2(174, 25), cargo_col, 1)
	if banked > 0:
		Type.text(self, "CLR+%d" % banked, Vector2(262, 25), Color("ffd866"), 1)
	else:
		Type.text(self, "W:%d S:%d" % [state.cargo_wood(), state.cargo_stone()], Vector2(252, 25), Color("d5dce4"), 1)

	# 2x2 Region Selector Cards
	for i: int in ExpCatalog.REGION_ORDER.size():
		var rid: String = str(ExpCatalog.REGION_ORDER[i])
		var rspec: Dictionary = ExpCatalog.region_spec(rid)
		var rdata: Dictionary = state.region_data(rid)
		var unlocked: bool = bool(rdata.get("unlocked", false))
		var boss_ok: bool = bool(rdata.get("boss_defeated", false))
		var is_sel: bool = rid == sel_rid
		var box := _exp_region_rect(i)
		var hov := (not in_exp) and unlocked and box.has_point(_hover_pos)
		var fill := Color("1e323c") if is_sel else (Color("242e38") if hov else (Color("1b222a") if unlocked else Color("14181e")))
		var bord := Color("66e0ff") if is_sel else (Color("98c8dc") if hov else (Color("485866") if unlocked else Color("2a3038")))
		draw_rect(box, fill)
		draw_rect(box, bord, false, 1)
		var lbl := "R%d %s" % [int(rspec.index), str(rspec.label)]
		Type.text(self, lbl.left(23), Vector2(box.position.x + 5, box.position.y + 3), Color("e8f8ff") if is_sel else (Color("d5dce4") if unlocked else Color("646e78")), 1)
		var sub := ""
		var sub_col := Color("9aa6b2")
		if not unlocked:
			sub = "LOCKED - CLEAR PREV BOSS"
			sub_col = Color("646e78")
		elif boss_ok:
			sub = "CLEARED  STAGES:%d" % int(rspec.stage_count)
			sub_col = Color("9ee69a")
		elif is_sel and in_exp:
			sub = "ACTIVE   S%d/%d" % [state.selected_stage_index(), int(rspec.stage_count)]
			sub_col = Color("ffd866")
		else:
			sub = "UNLOCKED S%d/%d  D%d" % [int(rdata.get("highest_stage_unlocked", 1)), int(rspec.stage_count), int(rspec.legacy_stage_id)]
			sub_col = Color("a8d8ff")
		Type.text(self, sub.left(24), Vector2(box.position.x + 5, box.position.y + 12), sub_col, 1)

	# 5 Expedition Objective Pills
	Type.text(self, "OBJ:", Vector2(10, 93), Color("a8c4dc"), 1)
	var obj_locked: bool = state.is_dungeon_phase()
	for i: int in ExpCatalog.OBJECTIVE_ORDER.size():
		var oid: String = str(ExpCatalog.OBJECTIVE_ORDER[i])
		var ospec: Dictionary = ExpCatalog.OBJECTIVES[oid]
		var ob := _exp_obj_rect(i)
		var osel := oid == cur_obj
		var ohov := (not obj_locked) and ob.has_point(_hover_pos)
		draw_rect(ob, Color("382e1e") if osel else (Color("26323c") if ohov else Color("1b222a")))
		draw_rect(ob, Color("ffd866") if osel else (Color("8aa8c0") if ohov else Color("44525e")), false, 1)
		_draw_centered(ob, str(ospec.label), Color("ffe8b8") if osel else Color("c8d4e0"))

	# Footer Action Buttons
	if not in_exp:
		var can_go: bool = state.can_enter_expedition()
		var dhov := can_go and BTN_EXP_DEPART.has_point(_hover_pos)
		draw_rect(BTN_EXP_DEPART, Color("1f4f5e") if dhov else (Color("183c48") if can_go else Color("1c2026")))
		draw_rect(BTN_EXP_DEPART, Color("8ce8ff") if dhov else (Color("48b8d8") if can_go else Color("3a424a")), false, 1)
		_draw_centered(BTN_EXP_DEPART, "DEPART EXPEDITION" if can_go else "PARTY INCAPACITATED", Color("e8fcff") if can_go else Color("78828c"))

		draw_rect(Rect2(208, 110, 104, 24), Color("1b222a"))
		draw_rect(Rect2(208, 110, 104, 24), Color("3c4752"), false, 1)
		_draw_centered(Rect2(208, 112, 104, 10), "MANUAL STAGE", Color("d5dce4"))
		_draw_centered(Rect2(208, 122, 104, 10), "CARGO CAP 20", Color("9ee69a"))
	else:
		var safe: bool = state.is_safe_phase()
		var shov := BTN_EXP_STAGE.has_point(_hover_pos)
		draw_rect(BTN_EXP_STAGE, Color("5a2b22") if (safe and shov) else (Color("3a221d") if safe else Color("4a2428")))
		draw_rect(BTN_EXP_STAGE, Color("ffb07c") if shov else (Color("e67e56") if safe else Color("d86464")), false, 1)
		_draw_centered(BTN_EXP_STAGE, "START STAGE" if safe else "ABORT STAGE", Color("ffe8b8") if safe else Color("ffd8d8"))

		var rhov := BTN_EXP_RETURN.has_point(_hover_pos)
		draw_rect(BTN_EXP_RETURN, Color("24543e") if rhov else Color("1a3e2e"))
		draw_rect(BTN_EXP_RETURN, Color("84f0b8") if rhov else Color("4ec48a"), false, 1)
		_draw_centered(BTN_EXP_RETURN, "RETURN TO TOWN", Color("e4fff0"))

func _draw_cottage() -> void:
	var st := int(state.data.cottage_stage)
	var st_name := str(Balance.COTTAGE_STAGE_NAMES[clampi(st, 0, Balance.COTTAGE_STAGE_NAMES.size() - 1)])
	Type.text(self, "COTTAGE %d/4 - %s" % [st, st_name], Vector2(10, 26), Color("ffe8b8"), 1)
	Type.text(self, "ROSTER %d/%d" % [state.roster_count(), state.roster_capacity()], Vector2(236, 26), Color("9ee69a"), 1)

	# Housing card
	draw_rect(Rect2(8, 39, 148, 34), Color("1b222a"))
	draw_rect(Rect2(8, 39, 148, 34), Color("3c4752"), false, 1)
	Type.text(self, "HOUSING CAPACITY", Vector2(13, 43), Color("a8c4dc"), 1)
	Type.text(self, "CURRENT: %d HEROES" % state.roster_capacity(), Vector2(13, 54), Color("f0ead8"), 1)
	if st < Format.MAX_COTTAGE_STAGE:
		Type.text(self, "NEXT STG: %d CAP" % Balance.cottage_roster_cap(st + 1), Vector2(13, 63), Color("9ee69a"), 1)
	else:
		Type.text(self, "MAX HOUSING REACHED", Vector2(13, 63), Color("ffd866"), 1)

	# Camp Passive card
	draw_rect(Rect2(162, 39, 150, 34), Color("1b222a"))
	draw_rect(Rect2(162, 39, 150, 34), Color("3c4752"), false, 1)
	Type.text(self, "CAMP BONUSES", Vector2(167, 43), Color("a8c4dc"), 1)
	Type.text(self, "ALL HEROES +%d HP" % (st * 15), Vector2(167, 54), Color("f0ead8"), 1)
	Type.text(self, "REGEN %.1f HP/S" % state.camp_regen_per_sec(), Vector2(167, 63), Color("9ee69a"), 1)

	# Upgrade / Project status bar
	draw_rect(Rect2(8, 79, 304, 22), Color("1b222a"))
	draw_rect(Rect2(8, 79, 304, 22), Color("4f5c66"), false, 1)
	var has_proj: bool = state.data.projects.has("plot_0")
	if has_proj:
		var p: Dictionary = state.data.projects["plot_0"]
		var under := str(p.status) == "under_construction"
		var msg := "UPGRADING TO STG %d - RAID %d/%d" % [int(p.stage_target), int(p.clears_done), int(p.clears_required)] if under else ("READY TO BREAK GROUND!" if state.can_break_ground("plot_0") else "APPROVED - PARTY GATHERING")
		Type.text(self, msg, Vector2(14, 86), Color("ffe8b8") if under else Color("c4e68a"), 1)
	elif st < Format.MAX_COTTAGE_STAGE:
		var cost: Dictionary = state.next_cottage_cost()
		var clrs := Balance.building_clears_required("cottage", st)
		Type.text(self, "NEXT STG %d: %dW %dS - %d RAID %s" % [st + 1, int(cost.wood), int(cost.stone), clrs, "CLEAR" if clrs == 1 else "CLEARS"], Vector2(14, 86), Color("d5dce4"), 1)
	else:
		Type.text(self, "COTTAGE FULLY RESTORED - ALL BONUSES ACTIVE", Vector2(14, 86), Color("9ee69a"), 1)

	# Action button
	var can_app: bool = state.can_approve_build("plot_0", "cottage")
	var can_cancel := has_proj and not bool(state.data.projects["plot_0"].get("cost_paid", false))
	var act_hov := (can_app or can_cancel) and BTN_COT_ACTION.has_point(_hover_pos)
	var fill := Color("5a2626") if (can_cancel and act_hov) else (Color("3a2426") if can_cancel else (Color("385234") if act_hov else (Color("283e28") if can_app else Color("1f242a"))))
	var border := Color("e07070") if can_cancel else (Color("a8e69a") if act_hov else (Color("6ea868") if can_app else Color("404850")))
	draw_rect(BTN_COT_ACTION, fill)
	draw_rect(BTN_COT_ACTION, border, false, 1)
	var lbl := "CANCEL UPGRADE" if can_cancel else ("APPROVE STG %d UPGRADE" % (st + 1) if can_app else ("UNDER CONSTRUCTION" if has_proj else "COTTAGE MAXED"))
	_draw_centered(BTN_COT_ACTION, lbl, Color("ffd8d8") if can_cancel else (Color("e8ffd8") if can_app else Color("858d94")))

	var hh := BTN_COT_HEROES.has_point(_hover_pos)
	draw_rect(BTN_COT_HEROES, Color("2e3a46") if hh else Color("202832"))
	draw_rect(BTN_COT_HEROES, Color("8ce8ff") if hh else Color("586c80"), false, 1)
	_draw_centered(BTN_COT_HEROES, "PARTY ROSTER", Color("e8f4ff"))

func _draw_tavern() -> void:
	var st := int(state.data.tavern_stage)
	var cap: int = state.tavern_visitor_cap()
	var need: int = state.tavern_clears_required()
	var ctr := int(state.data.tavern_clear_counter)
	var visitors: Array = state.tavern_visitors()
	var is_full: bool = state.is_tavern_full()

	var hdr := "TAVERN %d/4  CLR %d/%d  %s" % [st, ctr, need, "FULL!" if is_full else ("POP %d/%d" % [state.roster_count(), state.roster_capacity()])]
	Type.text(self, hdr, Vector2(10, 26), Color("ffb05c") if is_full else Color("ffe8b8"), 1)

	# Upgrade Tavern button
	var tpid: String = state.building_plot("tavern")
	var can_upg: bool = st < Format.MAX_TAVERN_STAGE and not tpid.is_empty() and state.can_approve_build(tpid, "tavern")
	var has_proj: bool = state.building_has_project("tavern")
	var uhov := can_upg and BTN_TAV_UPGRADE.has_point(_hover_pos)
	draw_rect(BTN_TAV_UPGRADE, Color("385234") if uhov else (Color("263a26") if can_upg else Color("1d232a")))
	draw_rect(BTN_TAV_UPGRADE, Color("a8e69a") if uhov else (Color("6ea868") if can_upg else Color("3c444d")), false, 1)
	var ulbl := "UPG LV%d" % (st + 1) if can_upg else ("UPGRADING" if has_proj else "MAX LV4")
	_draw_centered(BTN_TAV_UPGRADE, ulbl, Color("e8ffd8") if can_upg else Color("7c8690"))

	# 4 Visitor Slots (22px tall each)
	for i: int in 4:
		var ry := 39 + i * 24
		var box := Rect2(8, ry, 304, 22)
		if i >= cap:
			draw_rect(box, Color("14191f"))
			draw_rect(box, Color("2a323a"), false, 1)
			Type.text(self, "SLOT %d LOCKED - UPGRADE TAVERN TO LV %d" % [i + 1, i + 1], Vector2(14, ry + 7), Color("586470"), 1)
			continue
		if i >= visitors.size():
			draw_rect(box, Color("181f26"))
			draw_rect(box, Color("34404c"), false, 1)
			var rem := maxi(1, need - ctr)
			Type.text(self, "SLOT %d OPEN - ARRIVES IN %d RAID %s" % [i + 1, rem, "CLEAR" if rem == 1 else "CLEARS"], Vector2(14, ry + 7), Color("8898a6"), 1)
			continue

		var v: Dictionary = visitors[i]
		var vid := str(v.get("id", ""))
		var rar := str(v.get("rarity", "normal"))
		var rspec: Dictionary = Balance.RARITY_SPECS.get(rar, Balance.RARITY_SPECS["normal"])
		var rcol: Color = rspec.color
		var traits: Array = v.get("traits", [])
		var grade: String = Stats.potential_grade(v.get("potential", {}))
		var fit: String = Stats.best_fit_class_hint(traits)
		var cost := Balance.recruit_cost(rar)

		draw_rect(box, Color("1b222a"))
		draw_rect(box, rcol.darkened(0.35), false, 1)
		Type.text(self, "%s %s P:%s FIT:%s" % [str(v.get("name", "VIS")).left(7), str(rspec.short), grade, fit.left(7)], Vector2(12, ry + 3), rcol, 1)
		var tnames: Array[String] = []
		for tv: Variant in traits:
			tnames.append(str(Balance.TRAIT_CATALOG.get(str(tv), {}).get("short", str(tv).to_upper())).left(7))
		Type.text(self, "/".join(tnames).left(32), Vector2(12, ry + 12), Color("a8c4dc"), 1)

		var hb := _tavern_hire_rect(i)
		var can_h: bool = state.can_recruit_visitor(vid)
		var hhov := can_h and hb.has_point(_hover_pos)
		draw_rect(hb, Color("385234") if hhov else (Color("263e28") if can_h else Color("1f242a")))
		draw_rect(hb, Color("a8e69a") if hhov else (Color("6ea868") if can_h else Color("3c444d")), false, 1)
		var cap_full: bool = state.roster_count() >= state.roster_capacity()
		var hlbl := "HIRE %dG" % cost if can_h else ("CAP FULL" if cap_full else ("%dG" % cost))
		_draw_centered(hb, hlbl, Color("e8ffd8") if can_h else Color("7c848c"))

		var db := _tavern_dismiss_rect(i)
		var dhov := db.has_point(_hover_pos)
		draw_rect(db, Color("6e2828") if dhov else Color("342024"))
		draw_rect(db, Color("f07c74") if dhov else Color("785558"), false, 1)
		_draw_centered(db, "X", Color("fff0ec") if dhov else Color("e0b8b8"))

func _draw_smithy() -> void:
	var roster := _trained_roster_ids()
	var cid := _ensure_selected_char()
	if not (cid in roster) and not roster.is_empty():
		cid = roster[0]
		selected_char_id = cid
	# Hero selector strip (3 direct tabs when <= 3 trained heroes; crisp pager when > 3!)
	if roster.size() <= 3:
		for i: int in roster.size():
			var hid := roster[i]
			var c: Dictionary = state.character(hid)
			var cls_spec: Dictionary = Balance.CLASS_SPECS.get(str(c.class_id), Balance.CLASS_SPECS["paladin"])
			var accent: Color = cls_spec.accent
			var r := _smithy_hero_rect(i)
			var sel := hid == cid
			var hov := r.has_point(_hover_pos)
			draw_rect(r, Color("382e1e") if sel else (Color("26303a") if hov else Color("1c232b")))
			draw_rect(r, accent if sel else (Color("8aa2b8") if hov else Color("3c4752")), false, 1)
			_draw_centered(r, "%s T%d" % [str(c.name).left(6), int(c.forge_tier)], accent if sel else Color("d5dce4"))
	else:
		var idx := maxi(0, roster.find(cid))
		var ph := BTN_SMTH_PREV.has_point(_hover_pos)
		draw_rect(BTN_SMTH_PREV, Color("2c3640") if ph else Color("1d242c"))
		draw_rect(BTN_SMTH_PREV, Color("8aa2b8") if ph else Color("4f5c66"), false, 1)
		_draw_h_chevron(BTN_SMTH_PREV.position.x + 7.0, BTN_SMTH_PREV.position.y + 8.0, false, Color("f0ead8"))
		var nh := BTN_SMTH_NEXT.has_point(_hover_pos)
		draw_rect(BTN_SMTH_NEXT, Color("2c3640") if nh else Color("1d242c"))
		draw_rect(BTN_SMTH_NEXT, Color("8aa2b8") if nh else Color("4f5c66"), false, 1)
		_draw_h_chevron(BTN_SMTH_NEXT.position.x + 8.0, BTN_SMTH_NEXT.position.y + 8.0, true, Color("f0ead8"))
		var c: Dictionary = state.character(cid)
		var cls_spec: Dictionary = Balance.CLASS_SPECS.get(str(c.class_id), Balance.CLASS_SPECS["paladin"])
		var mid := Rect2(30, 25, 260, 16)
		draw_rect(mid, Color("222a32"))
		draw_rect(mid, cls_spec.accent as Color, false, 1)
		_draw_centered(mid, "%s %s T%d  -  HERO %d/%d" % [str(c.name).left(7), str(cls_spec.short), int(c.forge_tier), idx + 1, roster.size()], cls_spec.accent as Color)

	if cid.is_empty():
		return
	var hero: Dictionary = state.character(cid)
	var cls_id := str(hero.class_id)
	var is_mag := cls_id == "mage"
	var ft := int(hero.forge_tier)
	var cap: int = state.max_gear_level()

	# Left Card: Per-Hero Forge
	draw_rect(Rect2(8, 46, 150, 88), Color("1b222a"))
	draw_rect(Rect2(8, 46, 150, 88), Color("4f5c66"), false, 1)
	Type.text(self, "FORGE TIER %d/%d" % [ft, cap], Vector2(14, 51), Color("ffe8b8"), 1)
	var cur_off := ft * 2
	var cur_def := int((ft + 1) / 2)
	Type.text(self, "NOW: +%d %s +%d %s" % [cur_off, "MAG" if is_mag else "ATK", cur_def, "MRS" if is_mag else "ARM"], Vector2(14, 64), Color("9ee69a"), 1)
	if ft < cap:
		var next_def_gain := int((ft + 2) / 2) - cur_def
		var next_txt := "NEXT: +2 %s%s" % ["MAG" if is_mag else "ATK", (" +1 %s" % ("MRS" if is_mag else "ARM")) if next_def_gain > 0 else ""]
		Type.text(self, next_txt, Vector2(14, 77), Color("a8d8ff"), 1)
		var fcost: Dictionary = state.forge_cost_for(cid)
		var ctxt := "COST: %dG" % int(fcost.gold)
		if int(fcost.wood) > 0 or int(fcost.stone) > 0:
			ctxt += " %dW %dS" % [int(fcost.wood), int(fcost.stone)]
		Type.text(self, ctxt, Vector2(14, 90), Color("ffd866"), 1)
	else:
		Type.text(self, "MAX FORGE TIER!", Vector2(14, 77), Color("ffd866"), 1)
		Type.text(self, "TOWN HALL RAISES CAP" if int(state.data.town_hall_stage) < 1 else "FULLY FORGED", Vector2(14, 90), Color("9aa6b2"), 1)

	var can_f: bool = state.can_forge_character(cid)
	var fhov := can_f and BTN_SMTH_FORGE.has_point(_hover_pos)
	draw_rect(BTN_SMTH_FORGE, Color("5c4228") if fhov else (Color("483420") if can_f else Color("20252c")))
	draw_rect(BTN_SMTH_FORGE, Color("f0b868") if fhov else (Color("d49850") if can_f else Color("3c444d")), false, 1)
	_draw_centered(BTN_SMTH_FORGE, "FORGE +1" if can_f else ("MAXED" if ft >= cap else "NEED RES"), Color("fff0bc") if can_f else Color("77808a"))

	# Right Card: Class Weapon Shop / Equip
	draw_rect(Rect2(164, 46, 148, 88), Color("1b222a"))
	draw_rect(Rect2(164, 46, 148, 88), Color("4f5c66"), false, 1)
	var item_id := _weapon_for_char(cid)
	if item_id.is_empty():
		_draw_centered(Rect2(164, 76, 148, 20), "NO CLASS WEAPON", Color("858d94"))
		return
	var spec: Dictionary = Balance.ITEM_CATALOG[item_id]
	_draw_icon(str(spec.icon), Vector2(170, 51), spec.get("tint", Color.WHITE) as Color)
	Type.text(self, str(spec.short), Vector2(190, 52), Color("ffe8b8"), 1)
	Type.text(self, str(spec.summary), Vector2(170, 72), Color("a8d8ff"), 1)

	var owned: bool = state.is_item_owned(item_id)
	var eq_by_this := str(hero.equipment.get("weapon", "")) == item_id
	var can_buy: bool = state.can_buy_item(item_id)
	var status_str := "EQUIPPED" if eq_by_this else ("OWNED - READY" if owned else "PRICE: %d GOLD" % int(spec.price))
	Type.text(self, status_str, Vector2(170, 88), Color("9ee69a") if eq_by_this else Color("ffd866"), 1)

	var active_btn := owned or can_buy
	var ihov := active_btn and BTN_SMTH_ITEM.has_point(_hover_pos)
	var ifill := Color("244028") if eq_by_this else (Color("3a301e") if active_btn else Color("20242a"))
	if ihov:
		ifill = ifill.lightened(0.14)
	var ibord := Color("8cf0a4") if eq_by_this else (Color("e6b05c") if active_btn else Color("3c444d"))
	draw_rect(BTN_SMTH_ITEM, ifill)
	draw_rect(BTN_SMTH_ITEM, ibord, false, 1)
	var ilbl := "UNEQUIP" if eq_by_this else ("EQUIP" if owned else "BUY %dG" % int(spec.price))
	_draw_centered(BTN_SMTH_ITEM, ilbl, Color("c4ffc8") if eq_by_this else (Color("fff0bc") if active_btn else Color("77808a")))

func _draw_medical_camp() -> void:
	var beds: Array[String] = state.med_bed_ids()
	Type.text(self, "MED CAMP  +30HP  2X SAFE  4X BED", Vector2(10, 26), Color("ffe8b8"), 1)
	Type.text(self, "BEDS %d/%d" % [beds.size(), Balance.MEDICAL_BED_CAPACITY], Vector2(258, 26), Color("9ee69a"), 1)

	# Two Treatment Bed cards
	for b_idx: int in Balance.MEDICAL_BED_CAPACITY:
		var bx := 8 + b_idx * 155
		var card := Rect2(bx, 38, 149, 40)
		var occ_id := beds[b_idx] if b_idx < beds.size() else ""
		draw_rect(card, Color("1c2924") if not occ_id.is_empty() else Color("1b222a"))
		draw_rect(card, Color("76c486") if not occ_id.is_empty() else Color("3c4752"), false, 1)
		if occ_id.is_empty():
			Type.text(self, "BED %d - OPEN" % (b_idx + 1), Vector2(bx + 6, 44), Color("9aa6b2"), 1)
			Type.text(self, "4.0X RAPID RECOVERY", Vector2(bx + 6, 56), Color("708878"), 1)
			Type.text(self, "ADMIT INJURED BELOW", Vector2(bx + 6, 66), Color("728290"), 1)
		else:
			var c: Dictionary = state.character(occ_id)
			var cls_spec: Dictionary = Balance.CLASS_SPECS.get(str(c.class_id), Balance.CLASS_SPECS["paladin"])
			var downed := bool(c.status.get("incapacitated", false))
			Type.text(self, "BED %d: %s" % [b_idx + 1, str(c.name).left(7)], Vector2(bx + 6, 44), cls_spec.accent as Color, 1)
			_draw_hp_bar(Rect2(bx + 6, 56, 84, 7), int(c.hp), int(c.max_hp), Color("79d07c"), downed)
			Type.text(self, "%d/%d" % [int(c.hp), int(c.max_hp)], Vector2(bx + 94, 56), Color("d5dce4"), 1)
			Type.text(self, "REVIVING 4X" if downed else "HEALING %.1f/S" % state.camp_regen_per_sec(occ_id), Vector2(bx + 6, 67), Color("9ee69a"), 1)
			var rb := _med_bed_release_rect(b_idx)
			var rhov := rb.has_point(_hover_pos)
			draw_rect(rb, Color("5a2c2c") if rhov else Color("382628"))
			draw_rect(rb, Color("f08880") if rhov else Color("855458"), false, 1)
			_draw_centered(rb, "OUT", Color("ffd8d8"))

	# Active & Reserve injured health / admit list
	var rows := _med_display_ids()
	for i: int in mini(3, rows.size()):
		var cid := rows[i]
		var c: Dictionary = state.character(cid)
		var cls_spec: Dictionary = Balance.CLASS_SPECS.get(str(c.class_id), Balance.CLASS_SPECS["paladin"])
		var ry := 82 + i * 18
		draw_rect(Rect2(8, ry, 304, 16), Color("1b222a"))
		draw_rect(Rect2(8, ry, 304, 16), Color("3c4752"), false, 1)
		Type.text(self, str(c.name).left(6), Vector2(12, ry + 5), cls_spec.accent as Color, 1)
		var downed := bool(c.status.get("incapacitated", false))
		var in_bed := bool(c.status.get("in_med_bed", false))
		_draw_hp_bar(Rect2(54, ry + 5, 68, 6), int(c.hp), int(c.max_hp), cls_spec.accent as Color, downed)
		Type.text(self, "%d/%d" % [int(c.hp), int(c.max_hp)], Vector2(126, ry + 5), Color("d5dce4"), 1)
		var st_lbl := "IN BED" if in_bed else ("DOWNED" if downed else ("INJURED" if int(c.hp) < int(c.max_hp) else "FULL"))
		var st_col := Color("9ee69a") if (in_bed or st_lbl == "FULL") else (Color("f07c74") if downed else Color("ffd866"))
		Type.text(self, st_lbl, Vector2(198, ry + 5), st_col, 1)

		var btn := _med_roster_btn_rect(i)
		var can_admit: bool = state.can_assign_med_bed(cid)
		var clickable := in_bed or can_admit
		var hov := clickable and btn.has_point(_hover_pos)
		var bfill := Color("4a2a2c") if (in_bed and hov) else (Color("342226") if in_bed else (Color("345234") if hov else (Color("243e28") if can_admit else Color("1d2228"))))
		var bcol := Color("e07878") if in_bed else (Color("a8e69a") if hov else (Color("6ea868") if can_admit else Color("343c44")))
		draw_rect(btn, bfill)
		draw_rect(btn, bcol, false, 1)
		var blbl := "RELEASE" if in_bed else ("ADMIT" if can_admit else ("RAID" if not state.is_safe_phase() else ("FULL" if int(c.hp) >= int(c.max_hp) else "BUSY")))
		_draw_centered(btn, blbl, Color("ffd8d8") if in_bed else (Color("e8ffd8") if can_admit else Color("727c86")))

func _draw_barracks() -> void:
	var high_lv: int = state.highest_trained_level()
	var trainees: Array[String] = state.training_character_ids()
	Type.text(self, "BARRACKS  +15%% BELOW LV %d" % high_lv, Vector2(10, 26), Color("ffe8b8"), 1)
	Type.text(self, "SLOT %d/%d" % [trainees.size(), Balance.BARRACKS_TRAIN_CAPACITY], Vector2(262, 26), Color("9ee69a") if trainees.is_empty() else Color("ffd866"), 1)

	# Interactive Civilian Class Training Panel (y=37..71)
	draw_rect(Rect2(8, 37, 304, 34), Color("1b222a"))
	draw_rect(Rect2(8, 37, 304, 34), Color("4f5c66"), false, 1)
	if not trainees.is_empty():
		var tid := trainees[0]
		var tc: Dictionary = state.character(tid)
		var tcls := str(tc.status.get("training_target_class", "paladin"))
		var cls_lbl := str(Balance.CLASS_SPECS.get(tcls, Balance.CLASS_SPECS["paladin"]).label)
		var done := int(tc.status.get("training_clears_done", 0))
		var req := maxi(1, int(tc.status.get("training_clears_required", 1)))
		Type.text(self, "TRAINING: %s TO %s" % [str(tc.name).left(8), cls_lbl], Vector2(14, 42), Color("ffd866"), 1)
		Type.text(self, "COMPLETE %d/%d RAID CLEAR TO GRADUATE" % [done, req], Vector2(14, 56), Color("9ee69a"), 1)
	else:
		var civs: Array[String] = state.trainable_civilian_ids()
		if civs.is_empty():
			Type.text(self, "CLASS TRAINING OPEN - 40G / 1 RAID CLEAR", Vector2(14, 43), Color("a8c4dc"), 1)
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
			var cls_btns := [
				[BTN_BRKS_PAL, "paladin", "PAL"],
				[BTN_BRKS_RNG, "ranger", "RNG"],
				[BTN_BRKS_MAG, "mage", "MAG"]
			]
			for cb: Array in cls_btns:
				var r: Rect2 = cb[0]
				var clsk := str(cb[1])
				var clbl := str(cb[2])
				var ok: bool = state.can_start_training(civ_id, clsk)
				var is_fit := clbl in fit
				var hov := ok and r.has_point(_hover_pos)
				draw_rect(r, Color("385234") if hov else (Color("243a28") if (ok and is_fit) else (Color("242e38") if ok else Color("1c2026"))))
				draw_rect(r, Color("a8e69a") if hov else (Color("8ce68a") if (ok and is_fit) else (Color("6e88a2") if ok else Color("343c44"))), false, 1)
				_draw_centered(r, clbl, Color("e8ffd8") if ok else Color("6c747c"))

	# Active Party Catch-Up XP overview (3 compact rows y=75..134)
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
		var xp_col := Color("9ee69a") if bonus_pct > 0 else Color("ffd866")
		Type.text(self, xp_tag, Vector2(204, ry + 5), xp_col, 1)

		var ib := _barracks_info_rect(i)
		var ih := ib.has_point(_hover_pos)
		draw_rect(ib, Color("2e3a46") if ih else Color("202730"))
		draw_rect(ib, Color("8ce8ff") if ih else Color("4f5c66"), false, 1)
		_draw_centered(ib, "INFO", Color("e8f4ff"))

func _draw_town_hall() -> void:
	Type.text(self, "TOWN HALL  +25% GOLD  FORGE CAP 20", Vector2(10, 26), Color("ffe8b8"), 1)
	Type.text(self, "POP %d/%d" % [state.roster_count(), state.roster_capacity()], Vector2(262, 26), Color("9ee69a"), 1)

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
		Type.text(self, "SELECT A PLOT TO BUILD", Vector2(14, 80), Color("9aa6b2"), 1)
		var bh := BTN_HALL_BUILD.has_point(_hover_pos)
		draw_rect(BTN_HALL_BUILD, Color("344a32") if bh else Color("243626"))
		draw_rect(BTN_HALL_BUILD, Color("9ee69a") if bh else Color("5e8e60"), false, 1)
		_draw_centered(BTN_HALL_BUILD, "OPEN BUILD TAB", Color("e8ffd8"))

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
		Type.text(self, "HP %d/%d  F%d" % [int(c.hp), int(c.max_hp), int(c.forge_tier)], Vector2(r.position.x + 4, r.position.y + 13), Color("d5dce4"), 1)

func _draw_character() -> void:
	var cid := _ensure_selected_char()
	if cid.is_empty():
		return
	var c: Dictionary = state.character(cid)
	var st: Dictionary = state.character_stats(cid)
	var cls_spec: Dictionary = Balance.CLASS_SPECS.get(str(c.class_id), Balance.CLASS_SPECS["paladin"])
	var rar_spec: Dictionary = Balance.RARITY_SPECS.get(str(c.rarity), Balance.RARITY_SPECS["normal"])

	# Hero switcher bar
	var ph := BTN_CHAR_PREV.has_point(_hover_pos)
	draw_rect(BTN_CHAR_PREV, Color("2c3640") if ph else Color("1d242c"))
	draw_rect(BTN_CHAR_PREV, Color("8aa2b8") if ph else Color("4f5c66"), false, 1)
	_draw_h_chevron(BTN_CHAR_PREV.position.x + 7.0, BTN_CHAR_PREV.position.y + 8.0, false, Color("f0ead8"))

	var nh := BTN_CHAR_NEXT.has_point(_hover_pos)
	draw_rect(BTN_CHAR_NEXT, Color("2c3640") if nh else Color("1d242c"))
	draw_rect(BTN_CHAR_NEXT, Color("8aa2b8") if nh else Color("4f5c66"), false, 1)
	_draw_h_chevron(BTN_CHAR_NEXT.position.x + 8.0, BTN_CHAR_NEXT.position.y + 8.0, true, Color("f0ead8"))

	_draw_centered(Rect2(28, 24, 76, 16), str(c.name).left(8), cls_spec.accent as Color)
	Type.text(self, "%s-%s" % [str(cls_spec.short), str(rar_spec.short)], Vector2(128, 28), rar_spec.color as Color, 1)

	var assign := str(c.get("assignment", "reserve"))
	if assign == "active_party":
		if state.is_safe_phase() and state.active_party_ids().size() > 1:
			var bh := BTN_CHAR_BENCH.has_point(_hover_pos)
			draw_rect(BTN_CHAR_BENCH, Color("3c2c24") if bh else Color("262224"))
			draw_rect(BTN_CHAR_BENCH, Color("e6a468") if bh else Color("685c54"), false, 1)
			_draw_centered(BTN_CHAR_BENCH, "BENCH", Color("ffd8b0"))
		var following := camera_mode == "follow" and camera_target == cid
		var ch := BTN_CHAR_CAM.has_point(_hover_pos)
		draw_rect(BTN_CHAR_CAM, Color("382e1e") if following else (Color("2c3640") if ch else Color("1e252d")))
		draw_rect(BTN_CHAR_CAM, cls_spec.accent as Color if following else (Color("8aa2b8") if ch else Color("4f5c66")), false, 1)
		_draw_centered(BTN_CHAR_CAM, "FOLLOW" if following else "CAM", cls_spec.accent as Color if following else Color("d5dce4"))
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
			Type.text(self, "SWAP:", Vector2(224, 28), Color("9ee69a"), 1)
			for slot_i: int in Balance.MAX_ACTIVE_PARTY:
				var sb := _char_swap_slot_rect(slot_i)
				var ok: bool = state.can_swap_into_party(cid, slot_i)
				var out_c: Dictionary = state.character(active[slot_i])
				var out_acc: Color = Balance.CLASS_SPECS.get(str(out_c.get("class_id", "paladin")), Balance.CLASS_SPECS["paladin"]).accent
				var sh := ok and sb.has_point(_hover_pos)
				draw_rect(sb, Color("344a32") if sh else (Color("222c34") if ok else Color("1a1e24")))
				draw_rect(sb, Color("a8e69a") if sh else (out_acc if ok else Color("343c44")), false, 1)
				_draw_centered(sb, str(slot_i + 1), out_acc if ok else Color("6c747c"))

	# Level / XP / HP strip
	draw_rect(Rect2(8, 43, 304, 17), Color("1b222a"))
	draw_rect(Rect2(8, 43, 304, 17), Color("3c4752"), false, 1)
	Type.text(self, "LV%d" % int(c.level), Vector2(12, 48), Color("ffd866"), 1)
	var xp_req: int = state.xp_to_next(cid)
	_draw_hp_bar(Rect2(44, 48, 66, 6), int(c.xp), xp_req, Color("7cc6ff"), false, false)
	var xp_txt := "XP %d/%d" % [int(c.xp), xp_req]
	var xp_bonus := int(roundf((float(st.xp_mult) - 1.0) * 100.0))
	if xp_bonus > 0:
		xp_txt += " +%d%%" % xp_bonus
	Type.text(self, xp_txt, Vector2(114, 48), Color("9ee69a") if xp_bonus > 0 else Color("a8c4dc"), 1)
	var downed := bool(c.status.get("incapacitated", false))
	var hp_txt := "DOWNED" if downed else "HP %d/%d" % [int(c.hp), int(c.max_hp)]
	Type.text(self, hp_txt, Vector2(244, 48), Color("f07c74") if downed else Color("d5dce4"), 1)

	# Left Box: Derived Combat Stats
	draw_rect(Rect2(8, 63, 154, 73), Color("1b222a"))
	draw_rect(Rect2(8, 63, 154, 73), Color("4f5c66"), false, 1)
	Type.text(self, "PATK:%d" % int(st.patk), Vector2(13, 68), Color("f0ead8"), 1)
	Type.text(self, "ARM:%d" % int(st.armor), Vector2(92, 68), Color("d5dce4"), 1)
	Type.text(self, "MPOW:%d" % int(st.mpow), Vector2(13, 80), Color("8ce8ff"), 1)
	Type.text(self, "MRES:%d" % int(st.mres), Vector2(92, 80), Color("a8d8ff"), 1)
	Type.text(self, "CRIT:%d%%" % int(roundf(float(st.crit_chance) * 100.0)), Vector2(13, 92), Color("ffd866"), 1)
	Type.text(self, "CDMG:%.1fX" % float(st.crit_dmg), Vector2(92, 92), Color("ffd866"), 1)
	Type.text(self, "ASPD:%.2f" % float(st.attack_speed), Vector2(13, 104), Color("9ee69a"), 1)
	Type.text(self, "MOVE:%d" % int(roundf(float(st.walk_speed))), Vector2(92, 104), Color("d5dce4"), 1)
	if float(st.magic_pen) > 0.0:
		Type.text(self, "MPEN:%d%%" % int(roundf(float(st.magic_pen) * 100.0)), Vector2(13, 116), Color("8ce8ff"), 1)
		Type.text(self, "POT:%s" % Stats.potential_grade(c.potential), Vector2(92, 116), Color("ffe8b8"), 1)
	else:
		Type.text(self, "POTENTIAL GRADE: %s" % Stats.potential_grade(c.potential), Vector2(13, 118), Color("ffe8b8"), 1)

	# Right Top Box: Traits (supports 1, 2, or 3 traits + Best-Fit Class Hint cleanly!)
	draw_rect(Rect2(166, 63, 146, 33), Color("1b222a"))
	draw_rect(Rect2(166, 63, 146, 33), Color("4f5c66"), false, 1)
	var traits: Array = c.get("traits", [])
	if traits.is_empty():
		Type.text(self, "TRAITS: NONE", Vector2(171, 75), Color("858d94"), 1)
	elif traits.size() == 1:
		var tspec: Dictionary = Balance.TRAIT_CATALOG.get(str(traits[0]), {})
		Type.text(self, "TRAIT: %s" % str(tspec.get("label", str(traits[0]).to_upper())).left(15), Vector2(171, 68), Color("ffd866"), 1)
		Type.text(self, str(tspec.get("summary", "")).left(22), Vector2(171, 81), Color("a8d8ff"), 1)
	else:
		var fit_hint: String = Stats.best_fit_class_hint(traits)
		Type.text(self, "TRAITS %d  FIT:%s" % [traits.size(), fit_hint.left(7)], Vector2(171, 66), Color("a8c4dc"), 1)
		var labels: Array[String] = []
		for tv: Variant in traits:
			var ts: Dictionary = Balance.TRAIT_CATALOG.get(str(tv), {})
			labels.append(str(ts.get("short", str(tv).to_upper())).left(7))
		if labels.size() == 2:
			Type.text(self, "%s / %s" % [labels[0], labels[1]], Vector2(171, 76), Color("ffd866"), 1)
			var s0 := str(Balance.TRAIT_CATALOG.get(str(traits[0]), {}).get("summary", "")).left(22)
			Type.text(self, s0, Vector2(171, 86), Color("9ee69a"), 1)
		else:
			Type.text(self, "%s / %s" % [labels[0], labels[1]], Vector2(171, 76), Color("ffd866"), 1)
			Type.text(self, "+ %s" % labels[2], Vector2(171, 86), Color("c896ff"), 1)

	# Right Bottom Box: Gear & Reserved Slots
	draw_rect(Rect2(166, 99, 146, 37), Color("1b222a"))
	draw_rect(Rect2(166, 99, 146, 37), Color("4f5c66"), false, 1)
	var wspec: Dictionary = state.equipped_weapon_spec(cid)
	var wlbl := str(wspec.get("short", "NONE")).left(9) if not wspec.is_empty() else "NONE"
	Type.text(self, "WPN:%s" % wlbl, Vector2(171, 104), Color("ffe8b8"), 1)
	if _is_screen_available("smithy"):
		var sh := BTN_CHAR_SMTH.has_point(_hover_pos)
		draw_rect(BTN_CHAR_SMTH, Color("4a3822") if sh else Color("2e261c"))
		draw_rect(BTN_CHAR_SMTH, Color("f0b868") if sh else Color("8a6a44"), false, 1)
		_draw_centered(BTN_CHAR_SMTH, "FORGE%d" % int(c.forge_tier), Color("ffe8b8"))
	else:
		Type.text(self, "F%d" % int(c.forge_tier), Vector2(288, 104), Color("9aa6b2"), 1)
	Type.text(self, "ARMOR:--  ACC:--", Vector2(171, 116), Color("707a84"), 1)
	Type.text(self, "SKL:--  EVOLVE:--", Vector2(171, 126), Color("707a84"), 1)
