extends Node2D
## Compact 320x144 pixel HUD with live Top Bar (Hero HP/LV, Camera [P][R][M][F], Resources, Exit X)
## and non-pausing 6-tab Expandable Bottom Drawer (TOWN | BUILD | ITEMS | PARTY | DNG | SET).
const Type = preload("res://ui/PixelType.gd")
const Balance = preload("res://rpg/RpgBalance.gd")
const Format = preload("res://core/StateFormat.gd")
const ExpCatalog = preload("res://rpg/ExpeditionCatalog.gd")

signal camp_toggled
signal camera_follow_requested(hero_id: String)
signal camera_free_requested
signal character_info_requested(char_id: String)
signal approve_build_requested(plot_id: String, building_key: String)
signal cancel_project_requested(plot_id: String)
signal item_action_requested(item_id: String)
signal forge_requested
signal portal_requested
signal return_town_requested
signal raid_requested
signal abort_raid_requested
signal stage_cycled(delta_step: int)
signal scale_requested(value: float)
signal view_cycled
signal reduced_motion_toggled
signal pin_toggled
signal reset_confirmed
signal quit_requested

const TABS := ["TOWN", "BUILD", "ITEMS", "PARTY", "DNG", "SET"]
const BUILDING_KEYS := ["cottage", "smithy", "town_hall", "barracks", "medical_camp", "tavern"]
const BUILDING_SHORT := {
	"cottage": "COT",
	"smithy": "SMTH",
	"town_hall": "HALL",
	"barracks": "BRKS",
	"medical_camp": "MED",
	"tavern": "TAV"
}

# Top bar (always live)
const TOP_BAR_Y := 24.0
const BTN_CAM_P := Rect2(102, 4, 15, 18)
const BTN_CAM_R := Rect2(118, 4, 15, 18)
const BTN_CAM_M := Rect2(134, 4, 15, 18)
const BTN_CAM_F := Rect2(150, 4, 15, 18)
const BTN_EXIT := Rect2(302, 3, 14, 20)

# Collapsed bottom bar
const BOTTOM_BAR_Y := 126.0
const BTN_RAID := Rect2(156, 128, 70, 13)
const BTN_EXP_FIGHT := Rect2(120, 128, 52, 13)
const BTN_EXP_RETURN := Rect2(174, 128, 52, 13)
const BTN_MENU := Rect2(228, 128, 88, 13)

# External 320x96 Quick Menu dock (rendered OUTSIDE 320x144 game strip: dropup above or dropdown below!)
const DRAWER_HEIGHT := 96.0
const DRAWER_RECT := Rect2(0, 0, 320, 96)
const BTN_DRAWER_CLOSE := Rect2(299, 3, 17, 14)

# Tab-specific buttons (in external 320x96 Quick Menu local coordinates)
const BTN_DNG_PREV := Rect2(8, 25, 20, 18)
const BTN_DNG_BOX := Rect2(30, 25, 160, 18)
const BTN_DNG_NEXT := Rect2(192, 25, 20, 18)
const BTN_DNG_RAID := Rect2(218, 25, 94, 18)

const BTN_FORGE := Rect2(232, 60, 76, 22)

const BTN_SCALE_1 := Rect2(54, 25, 36, 18)
const BTN_SCALE_2 := Rect2(94, 25, 36, 18)
const BTN_SCALE_3 := Rect2(134, 25, 36, 18)
const BTN_PIN := Rect2(182, 25, 62, 18)
const BTN_CALM := Rect2(248, 25, 64, 18)
const BTN_VIEW := Rect2(10, 50, 124, 18)
const BTN_RESET := Rect2(140, 50, 92, 18)
const BTN_QUIT := Rect2(238, 50, 74, 18)

var state: RefCounted
var icons_tex: Texture2D
var icons_meta: Dictionary = {}
var hero_mode := "PATROL"
var party_tasks: Dictionary = {}
var view_mode := "ground"
var reduced_motion := false
var ui_scale := 1.0
var pinned := true
var camera_mode := "follow"
var camera_target := "founder_paladin"
var camp_open := false
var drawer_offset_y := 144.0
var drawer_above := false
var prefer_dropup := false
var active_tab := 0
var selected_building := "cottage"
var dungeon_remaining := 0

var _reset_armed := false
var _hover_pos := Vector2(-100, -100)
var _drawer_hover_pos := Vector2(-100, -100)

func setup(rpg_state: RefCounted, texture: Texture2D, meta: Dictionary) -> void:
	state = rpg_state
	icons_tex = texture
	icons_meta = meta
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func set_camp_open(open: bool) -> void:
	camp_open = open
	_reset_armed = false
	if not open:
		_drawer_hover_pos = Vector2(-100, -100)
	queue_redraw()

func set_drawer_dock(offset_y: float, is_above: bool) -> void:
	drawer_offset_y = offset_y
	drawer_above = is_above
	queue_redraw()

func set_active_tab(idx: int) -> void:
	active_tab = clampi(idx, 0, TABS.size() - 1)
	_reset_armed = false
	queue_redraw()

func set_hover(point: Vector2) -> void:
	if point != _hover_pos:
		_hover_pos = point
		queue_redraw()

func set_drawer_hover(drawer_local: Vector2) -> void:
	if drawer_local != _drawer_hover_pos:
		_drawer_hover_pos = drawer_local
		queue_redraw()

func is_in_drawer(strip_local: Vector2) -> bool:
	return camp_open and DRAWER_RECT.has_point(strip_local - Vector2(0.0, drawer_offset_y))

func captures_point(strip_local: Vector2) -> bool:
	if strip_local.y <= TOP_BAR_Y:
		return true
	if strip_local.y >= BOTTOM_BAR_Y and strip_local.y <= 144.0:
		return true
	if camp_open and DRAWER_RECT.has_point(strip_local - Vector2(0.0, drawer_offset_y)):
		return true
	return false

func _tab_rect(idx: int) -> Rect2:
	return Rect2(4 + idx * 49, 3, 47, 14)

func _build_pill_rect(idx: int) -> Rect2:
	return Rect2(8 + idx * 51, 23, 49, 14)

func _plot_btn_rect(idx: int) -> Rect2:
	return Rect2(8 + idx * 61, 66, 59, 20)

func _cottage_btn_rect() -> Rect2:
	return Rect2(8, 66, 150, 20)

func _item_btn_rect(idx: int) -> Rect2:
	return Rect2(174, 24 + idx * 23, 48, 16)

func _party_info_rect(idx: int) -> Rect2:
	return Rect2(236, 25 + idx * 23, 36, 16)

func _party_cam_rect(idx: int) -> Rect2:
	return Rect2(276, 25 + idx * 23, 32, 16)

func _project_cancel_rect(row_idx: int) -> Rect2:
	return Rect2(262, 50 + row_idx * 21, 46, 14)

func handle_drawer_click(drawer_local: Vector2) -> bool:
	if not camp_open or not DRAWER_RECT.has_point(drawer_local):
		return false
	if BTN_DRAWER_CLOSE.has_point(drawer_local):
		camp_toggled.emit()
		return true
	for i: int in TABS.size():
		if _tab_rect(i).has_point(drawer_local):
			set_active_tab(i)
			return true
	match active_tab:
		0: _handle_town_click(drawer_local)
		1: _handle_build_click(drawer_local)
		2: _handle_items_click(drawer_local)
		3: _handle_party_click(drawer_local)
		4: _handle_dng_click(drawer_local)
		5: _handle_set_click(drawer_local)
	return true

func handle_click(point: Vector2) -> bool:
	# 1. External Quick Menu dock (outside 320x144 strip)
	if camp_open and DRAWER_RECT.has_point(point - Vector2(0.0, drawer_offset_y)):
		return handle_drawer_click(point - Vector2(0.0, drawer_offset_y))

	# 2. Always-active top bar controls on the 320x144 strip
	if BTN_EXIT.has_point(point):
		quit_requested.emit()
		return true
	var party: Array[String] = state.active_party_ids() if state != null else []
	var cam_btns := [BTN_CAM_P, BTN_CAM_R, BTN_CAM_M]
	for i: int in mini(cam_btns.size(), party.size()):
		if (cam_btns[i] as Rect2).has_point(point):
			camera_follow_requested.emit(party[i])
			return true
	if BTN_CAM_F.has_point(point):
		camera_free_requested.emit()
		return true

	# 3. Always-active bottom bar controls on the 320x144 strip
	if state != null and state.is_in_expedition():
		if BTN_EXP_FIGHT.has_point(point):
			if state.is_safe_phase():
				raid_requested.emit()
			else:
				abort_raid_requested.emit()
			return true
		if BTN_EXP_RETURN.has_point(point):
			return_town_requested.emit()
			return true
	else:
		if BTN_RAID.has_point(point):
			if state != null and state.is_safe_phase():
				portal_requested.emit()
			return true
	if BTN_MENU.has_point(point):
		camp_toggled.emit()
		return true
	return false

func _handle_town_click(point: Vector2) -> void:
	if state == null:
		return
	var row := 0
	for pid: String in Format.PLOT_KEYS:
		if not state.data.projects.has(pid):
			continue
		var p: Dictionary = state.data.projects[pid]
		if not bool(p.get("cost_paid", false)) and _project_cancel_rect(row).has_point(point):
			cancel_project_requested.emit(pid)
			return
		row += 1
		if row >= 2:
			break

func _handle_build_click(point: Vector2) -> void:
	if state == null:
		return
	for i: int in BUILDING_KEYS.size():
		if _build_pill_rect(i).has_point(point):
			selected_building = BUILDING_KEYS[i]
			queue_redraw()
			return
	if selected_building == "cottage":
		if _cottage_btn_rect().has_point(point) and state.can_approve_build("plot_0", "cottage"):
			approve_build_requested.emit("plot_0", "cottage")
		return
	if selected_building == "tavern" and int(state.data.tavern_stage) >= 1:
		var tpid: String = state.building_plot("tavern")
		if not tpid.is_empty() and _cottage_btn_rect().has_point(point) and state.can_approve_build(tpid, "tavern"):
			approve_build_requested.emit(tpid, "tavern")
		return
	var guild_plots: Array[String] = state.guild_plot_keys()
	for i: int in guild_plots.size():
		if _plot_btn_rect(i).has_point(point):
			var pid: String = guild_plots[i]
			if state.can_approve_build(pid, selected_building):
				approve_build_requested.emit(pid, selected_building)
			return

func _handle_items_click(point: Vector2) -> void:
	if state == null:
		return
	for i: int in Balance.ITEM_ORDER.size():
		if _item_btn_rect(i).has_point(point):
			item_action_requested.emit(str(Balance.ITEM_ORDER[i]))
			return
	if BTN_FORGE.has_point(point) and state.can_forge_upgrade():
		forge_requested.emit()

func _handle_party_click(point: Vector2) -> void:
	if state == null:
		return
	var party: Array[String] = state.active_party_ids()
	for i: int in mini(3, party.size()):
		if _party_info_rect(i).has_point(point):
			character_info_requested.emit(party[i])
			return
		if _party_cam_rect(i).has_point(point):
			camera_follow_requested.emit(party[i])
			return

func _handle_dng_click(point: Vector2) -> void:
	if state == null:
		return
	if BTN_DNG_PREV.has_point(point):
		if state.is_safe_phase() and int(state.data.highest_dungeon_unlocked) > 1:
			stage_cycled.emit(-1)
		return
	if BTN_DNG_NEXT.has_point(point):
		if state.is_safe_phase() and int(state.data.highest_dungeon_unlocked) > 1:
			stage_cycled.emit(1)
		return
	if BTN_DNG_RAID.has_point(point):
		if state.is_in_town():
			portal_requested.emit()
		elif state.is_safe_phase():
			raid_requested.emit()
		else:
			abort_raid_requested.emit()

func _handle_set_click(point: Vector2) -> void:
	if BTN_SCALE_1.has_point(point):
		scale_requested.emit(1.0)
	elif BTN_SCALE_2.has_point(point):
		scale_requested.emit(2.0)
	elif BTN_SCALE_3.has_point(point):
		scale_requested.emit(3.0)
	elif BTN_PIN.has_point(point):
		pin_toggled.emit()
	elif BTN_CALM.has_point(point):
		reduced_motion_toggled.emit()
	elif BTN_VIEW.has_point(point):
		view_cycled.emit()
	elif BTN_RESET.has_point(point):
		if _reset_armed:
			_reset_armed = false
			reset_confirmed.emit()
		else:
			_reset_armed = true
			queue_redraw()
	elif BTN_QUIT.has_point(point):
		quit_requested.emit()

func _draw_icon(name: String, at: Vector2, tint := Color.WHITE) -> void:
	if icons_tex == null or not icons_meta.has(name):
		return
	var r: Array = icons_meta[name]
	draw_texture_rect_region(icons_tex, Rect2(at, Vector2(16, 16)), Rect2(r[0], r[1], r[2], r[3]), tint)

func _draw_centered(box: Rect2, label: String, color: Color) -> void:
	var tx := box.position.x + floorf((box.size.x - float(Type.width(label))) * 0.5)
	var ty := box.position.y + floorf((box.size.y - 7.0) * 0.5)
	Type.text(self, label, Vector2(tx, ty), color, 1)

func _draw_chevron(cx: float, cy: float, up: bool, color: Color) -> void:
	if up:
		draw_rect(Rect2(cx, cy, 1, 1), color)
		draw_rect(Rect2(cx - 1, cy + 1, 3, 1), color)
		draw_rect(Rect2(cx - 2, cy + 2, 5, 1), color)
	else:
		draw_rect(Rect2(cx - 2, cy, 5, 1), color)
		draw_rect(Rect2(cx - 1, cy + 1, 3, 1), color)
		draw_rect(Rect2(cx, cy + 2, 1, 1), color)

func _draw() -> void:
	if state == null:
		return
	_draw_top_bar()
	_draw_bottom_bar()
	if camp_open:
		draw_set_transform(Vector2(0.0, drawer_offset_y))
		_draw_drawer()
		draw_set_transform(Vector2.ZERO)

func _draw_cam_button(box: Rect2, label: String, active: bool, accent: Color) -> void:
	var hov := box.has_point(_hover_pos)
	var fill := Color(0.24, 0.22, 0.16, 0.94) if active else (Color(0.20, 0.25, 0.30, 0.92) if hov else Color(0.11, 0.14, 0.17, 0.86))
	var border := accent if active else (Color("9eb4c4") if hov else Color("4f5c66"))
	var fg := accent if active else Color("d5dce4")
	draw_rect(box, fill)
	draw_rect(box, border, false, 1)
	_draw_centered(box, label, fg)

func _draw_top_bar() -> void:
	var res: Dictionary = state.data.resources
	var party: Array[String] = state.active_party_ids()

	# Top-left Party Stacked HP Bars (3 compact rows) & Selected Hero Level
	draw_rect(Rect2(4, 3, 96, 20), Color(0.11, 0.14, 0.17, 0.86))
	draw_rect(Rect2(4, 3, 96, 20), Color("4f5c66"), false, 1)
	_draw_icon("heart", Vector2(5, 5))

	var focus_cid: String = camera_target if (camera_mode == "follow" and state.data.characters.has(camera_target)) else str(state.lead_character_id())
	for i: int in mini(3, party.size()):
		var cid := party[i]
		var c: Dictionary = state.character(cid)
		var cls_spec: Dictionary = Balance.CLASS_SPECS.get(str(c.get("class_id", "paladin")), Balance.CLASS_SPECS["paladin"])
		var hp := int(c.get("hp", 0))
		var max_hp := maxi(1, int(c.get("max_hp", 1)))
		var downed := bool(c.get("status", {}).get("incapacitated", false))
		var by := 5 + i * 6
		var is_focus := cid == focus_cid
		draw_rect(Rect2(22, by, 47, 4), Color("1f252c"))
		if is_focus:
			draw_rect(Rect2(22, by, 47, 4), Color("8898a8"), false, 1)
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		var hp_w := int(roundf(45.0 * ratio))
		if hp_w > 0:
			var col := Color("788088") if downed else (Color("e07b42") if ratio < 0.35 else (cls_spec.accent as Color))
			draw_rect(Rect2(23, by + 1, hp_w, 2), col)

	var focus_lv := int(state.character(focus_cid).get("level", 1))
	Type.text(self, "L%d" % focus_lv, Vector2(72, 9), Color("ffd866"), 1, Color(0.06, 0.07, 0.09, 0.9))

	# Camera controls: [P] [R] [M] [F]
	var in_combat := camera_mode == "combat"
	var cam_btns := [BTN_CAM_P, BTN_CAM_R, BTN_CAM_M]
	for i: int in cam_btns.size():
		if i < party.size():
			var cid := party[i]
			var c: Dictionary = state.character(cid)
			var cls_spec: Dictionary = Balance.CLASS_SPECS.get(str(c.get("class_id", "paladin")), Balance.CLASS_SPECS["paladin"])
			var initial := str(cls_spec.short).left(1)
			_draw_cam_button(cam_btns[i] as Rect2, initial, camera_mode == "follow" and camera_target == cid, cls_spec.accent as Color)
		else:
			_draw_cam_button(cam_btns[i] as Rect2, "-", false, Color("6c747c"))
	_draw_cam_button(BTN_CAM_F, "C" if in_combat else "F", in_combat or camera_mode == "free", Color("ff9f68") if in_combat else Color("a8d4ff"))

	# Top-right Resource pill (Town Storage in Town, Expedition Cargo + Gold in Expedition)
	var in_exp: bool = state.is_in_expedition()
	var disp_wood: int = state.cargo_wood() if in_exp else int(res.wood)
	var disp_stone: int = state.cargo_stone() if in_exp else int(res.stone)
	draw_rect(Rect2(167, 3, 133, 20), Color(0.10, 0.16, 0.19, 0.90) if in_exp else Color(0.11, 0.14, 0.17, 0.86))
	draw_rect(Rect2(167, 3, 133, 20), Color("4eb8a8") if in_exp else Color("4f5c66"), false, 1)
	_draw_icon("wood", Vector2(168, 5))
	Type.text(self, str(disp_wood), Vector2(185, 9), Color("b8f0c8") if in_exp else Color("e6c89a"), 1)
	_draw_icon("stone", Vector2(211, 5))
	Type.text(self, str(disp_stone), Vector2(228, 9), Color("b8e6f0") if in_exp else Color("d5dce4"), 1)
	_draw_icon("gold", Vector2(254, 5))
	Type.text(self, str(int(res.gold)), Vector2(271, 9), Color("ffd866"), 1)

	# Exit [X]
	var exit_hover := BTN_EXIT.has_point(_hover_pos)
	draw_rect(BTN_EXIT, Color("6e2828") if exit_hover else Color(0.15, 0.13, 0.15, 0.88))
	draw_rect(BTN_EXIT, Color("f07c74") if exit_hover else Color("785558"), false, 1)
	_draw_centered(BTN_EXIT, "X", Color("fff0ec") if exit_hover else Color("e0b8b8"))

func _draw_bottom_bar() -> void:
	var safe: bool = state.is_safe_phase()
	var in_exp: bool = state.is_in_expedition()

	if not in_exp:
		# Town status pill
		draw_rect(Rect2(4, 128, 150, 13), Color(0.11, 0.14, 0.17, 0.86))
		draw_rect(Rect2(4, 128, 150, 13), Color("587860"), false, 1)
		var tag := ("TOWN %s" % hero_mode).left(23)
		Type.text(self, tag, Vector2(8, 131), Color("b8e6b0"), 1)

		# PORTAL button (opens Expedition Portal selector)
		var p_hover := safe and BTN_RAID.has_point(_hover_pos)
		draw_rect(BTN_RAID, Color("1f4f5e") if p_hover else Color(0.13, 0.28, 0.34, 0.94))
		draw_rect(BTN_RAID, Color("8ce8ff") if p_hover else Color("4ec4dc"), false, 1)
		_draw_centered(BTN_RAID, "PORTAL", Color("e8fcff"))
	else:
		var rspec: Dictionary = ExpCatalog.region_spec(state.selected_region_id())
		var rshort := str(rspec.short)
		# Expedition status pill (Region + Cargo or Combat Remaining)
		draw_rect(Rect2(4, 128, 114, 13), Color(0.10, 0.16, 0.20, 0.90) if safe else Color(0.24, 0.12, 0.12, 0.92))
		draw_rect(Rect2(4, 128, 114, 13), Color("4eb8a8") if safe else Color("c4544c"), false, 1)
		var etag := ("%s C:%d/%d" % [rshort, state.cargo_total(), state.cargo_capacity()]) if safe else ("%s %d LEFT" % [rshort, dungeon_remaining])
		Type.text(self, etag.left(18), Vector2(8, 131), Color("a8f0e0") if safe else Color("ffbe9e"), 1)

		# FIGHT / ABORT manual stage trigger
		var f_hover := BTN_EXP_FIGHT.has_point(_hover_pos)
		draw_rect(BTN_EXP_FIGHT, Color("5a2b22") if (safe and f_hover) else (Color(0.36, 0.18, 0.16, 0.92) if safe else Color(0.42, 0.16, 0.18, 0.92)))
		draw_rect(BTN_EXP_FIGHT, Color("ffb07c") if f_hover else (Color("e67e56") if safe else Color("e06868")), false, 1)
		_draw_centered(BTN_EXP_FIGHT, "FIGHT" if safe else "ABORT", Color("ffe8b8") if safe else Color("ffd8d8"))

		# RETURN TO TOWN button (always available in Expedition!)
		var r_hover := BTN_EXP_RETURN.has_point(_hover_pos)
		draw_rect(BTN_EXP_RETURN, Color("24543e") if r_hover else Color(0.14, 0.30, 0.22, 0.94))
		draw_rect(BTN_EXP_RETURN, Color("84f0b8") if r_hover else Color("4ec48a"), false, 1)
		_draw_centered(BTN_EXP_RETURN, "RETURN", Color("e4fff0"))

	# MENU expand/collapse button (chevron indicates dropup/dropdown direction!)
	var menu_hover := BTN_MENU.has_point(_hover_pos)
	var fill_m := Color("3b2f1f") if camp_open else (Color(0.32, 0.25, 0.19, 0.94) if menu_hover else Color(0.24, 0.19, 0.15, 0.92))
	var bord_m := Color("f0b868") if camp_open else (Color("e6b07c") if menu_hover else Color("b78458"))
	draw_rect(BTN_MENU, fill_m)
	draw_rect(BTN_MENU, bord_m, false, 1)
	Type.text(self, "MENU", Vector2(252, 131), Color("ffe8b8"), 1)
	var chev_up := (not drawer_above) if camp_open else prefer_dropup
	_draw_chevron(288, 133, chev_up, Color("ffe8b8"))

func _draw_drawer() -> void:
	draw_rect(DRAWER_RECT, Color("11161c"))
	draw_rect(Rect2(0, 0, 320, 1), Color("9a724d") if not drawer_above else Color("4f5c66"))
	draw_rect(Rect2(0, 95, 320, 1), Color("9a724d") if drawer_above else Color("4f5c66"))
	draw_rect(Rect2(0, 0, 1, 96), Color("4f5c66"))
	draw_rect(Rect2(319, 0, 1, 96), Color("4f5c66"))
	draw_rect(Rect2(4, 20, 312, 72), Color("161c22"))
	draw_rect(Rect2(4, 20, 312, 72), Color("3c4752"), false, 1)

	# Tab strip
	for i: int in TABS.size():
		var r := _tab_rect(i)
		var sel := i == active_tab
		var hov := r.has_point(_drawer_hover_pos)
		draw_rect(r, Color("382d22") if sel else (Color("242c35") if hov else Color("1b2128")))
		draw_rect(r, Color("e6b07c") if sel else (Color("7a8fa2") if hov else Color("3c4752")), false, 1)
		_draw_centered(r, TABS[i], Color("ffe8b8") if sel else Color("c0cad4"))

	# Collapse button
	var cl_hov := BTN_DRAWER_CLOSE.has_point(_drawer_hover_pos)
	draw_rect(BTN_DRAWER_CLOSE, Color("38444e") if cl_hov else Color("242b33"))
	draw_rect(BTN_DRAWER_CLOSE, Color("9eb4c4") if cl_hov else Color("4f5c66"), false, 1)
	_draw_chevron(BTN_DRAWER_CLOSE.position.x + 8.0, BTN_DRAWER_CLOSE.position.y + 5.0, not drawer_above, Color("f0ead8"))

	match active_tab:
		0: _draw_tab_town()
		1: _draw_tab_build()
		2: _draw_tab_items()
		3: _draw_tab_party()
		4: _draw_tab_dng()
		5: _draw_tab_set()

func _draw_tab_town() -> void:
	var goal: Dictionary = state.next_safe_goal()
	var gtxt := str(goal.get("label", "READY")).left(28)
	Type.text(self, gtxt, Vector2(9, 24), Color("ffd884"), 1)
	Type.text(self, "COT%d/4 POP%d/%d" % [int(state.data.cottage_stage), state.roster_count(), state.roster_capacity()], Vector2(224, 24), Color("d5dce4"), 1)

	var o1 := int(state.node_data("oak_1").get("remaining", 0))
	var o2 := int(state.node_data("oak_2").get("remaining", 0))
	var s1 := int(state.node_data("stone_deposit_1").get("remaining", 0))
	var s2 := int(state.node_data("stone_deposit_2").get("remaining", 0))
	Type.text(self, "OAK1:%d/4 OAK2:%d/4 STN1:%d/3 STN2:%d/3" % [o1, o2, s1, s2], Vector2(9, 35), Color("b8d8b0"), 1)
	if state.is_tavern_full():
		Type.text(self, "TAV FULL", Vector2(262, 35), Color("ffb05c"), 1)

	var row := 0
	for pid: String in Format.PLOT_KEYS:
		if not state.data.projects.has(pid):
			continue
		var p: Dictionary = state.data.projects[pid]
		var box := Rect2(8, 48 + row * 21, 304, 18)
		var under := str(p.status) == "under_construction"
		draw_rect(box, Color("25211a") if under else Color("1c2520"))
		draw_rect(box, Color("d49e54") if under else Color("6e9668"), false, 1)
		var ptag := str(Balance.PLOT_SPECS.get(pid, {}).get("label", pid.to_upper()))
		var bkey := str(p.building)
		var btitle := str(Balance.BUILDING_META.get(bkey, {}).get("label", bkey.to_upper()))
		var status_txt := "RAID %d/%d" % [int(p.clears_done), int(p.clears_required)] if under else ("READY!" if state.can_break_ground(pid) else "GATHERING")
		Type.text(self, "%s %s - %s" % [ptag, btitle, status_txt], Vector2(12, box.position.y + 5), Color("ffe8b8") if under else Color("c4e68a"), 1)
		if not bool(p.get("cost_paid", false)):
			var cb := _project_cancel_rect(row)
			var ch := cb.has_point(_drawer_hover_pos)
			draw_rect(cb, Color("5a2626") if ch else Color("3a2426"))
			draw_rect(cb, Color("e07070") if ch else Color("855458"), false, 1)
			_draw_centered(cb, "CANCEL", Color("ffd8d8"))
		row += 1
		if row >= 2:
			break
	if row == 0:
		draw_rect(Rect2(8, 50, 304, 34), Color("1a2128"))
		draw_rect(Rect2(8, 50, 304, 34), Color("36404a"), false, 1)
		_draw_centered(Rect2(8, 50, 304, 18), "NO ACTIVE BUILD PROJECTS", Color("9aa6b2"))
		_draw_centered(Rect2(8, 66, 304, 16), "OPEN BUILD TAB TO PLACE BUILDINGS", Color("ffe09e"))

func _draw_tab_build() -> void:
	for i: int in BUILDING_KEYS.size():
		var bkey: String = str(BUILDING_KEYS[i])
		var r := _build_pill_rect(i)
		var sel: bool = bkey == selected_building
		var st: int = state.building_stage(bkey)
		var max_st := int(Balance.BUILDING_META[bkey].max_stage)
		var built := st >= max_st
		var unlocked: bool = state.building_unlocked(bkey)
		var fill := Color("3b2f1f") if sel else (Color("223426") if built else (Color("222830") if unlocked else Color("181c20")))
		var border := Color("f0b868") if sel else (Color("72b06a") if built else (Color("687888") if unlocked else Color("343c44")))
		var fg := Color("ffe8b8") if sel else (Color("a8e89e") if built else (Color("d5dce4") if unlocked else Color("6c747c")))
		draw_rect(r, fill)
		draw_rect(r, border, false, 1)
		var lbl: String = BUILDING_SHORT[bkey]
		if bkey == "cottage":
			lbl = "COT%d" % st
		elif bkey == "tavern":
			lbl = "TAV%d" % st
		elif built:
			lbl += " OK"
		_draw_centered(r, lbl, fg)

	var meta: Dictionary = Balance.BUILDING_META[selected_building]
	var cur_st: int = state.building_stage(selected_building)
	var max_st := int(meta.max_stage)
	var cost: Dictionary = state.building_cost(selected_building)
	var clr_req := Balance.building_clears_required(selected_building, cur_st)

	var line1 := "%s %d/%d - %s" % [str(meta.label), cur_st, max_st, str(meta.bonus)]
	Type.text(self, line1.left(48), Vector2(10, 41), Color("ffe8b8"), 1)
	if cur_st >= max_st:
		Type.text(self, "MAXED OUT - BONUS ACTIVE", Vector2(10, 53), Color("9ee69a"), 1)
	elif not state.building_unlocked(selected_building):
		var req_txt := "LOCKED - BUILD PREVIOUS TIER FIRST"
		if selected_building == "smithy":
			req_txt = "LOCKED - UPGRADE COTTAGE TO STAGE 1"
		elif selected_building == "town_hall":
			req_txt = "LOCKED - BUILD BLACKSMITH FIRST"
		elif selected_building in ["barracks", "medical_camp", "tavern"]:
			req_txt = "LOCKED - BUILD TOWN HALL FIRST"
		Type.text(self, req_txt, Vector2(10, 53), Color("c48a8a"), 1)
	else:
		var ctxt := "COST %dW %dS" % [int(cost.get("wood", 0)), int(cost.get("stone", 0))]
		if int(cost.get("gold", 0)) > 0:
			ctxt += " %dG" % int(cost.get("gold", 0))
		ctxt += "  -  %d RAID %s" % [clr_req, "CLEAR" if clr_req == 1 else "CLEARS"]
		Type.text(self, ctxt, Vector2(10, 53), Color("d5dce4"), 1)

	if selected_building == "cottage":
		var r := _cottage_btn_rect()
		var ok: bool = state.can_approve_build("plot_0", "cottage")
		var hov := ok and r.has_point(_drawer_hover_pos)
		draw_rect(r, Color("385234") if hov else (Color("283e28") if ok else Color("1f242a")))
		draw_rect(r, Color("a8e69a") if hov else (Color("6ea868") if ok else Color("404850")), false, 1)
		var lbl := "APPROVE P0 UPGRADE" if ok else ("PROJECT ACTIVE" if state.building_has_project("cottage") else "COTTAGE MAXED")
		_draw_centered(r, lbl, Color("e8ffd8") if ok else Color("858d94"))
		return
	if selected_building == "tavern" and cur_st >= 1:
		var tpid: String = state.building_plot("tavern")
		var ttag := str(Balance.PLOT_SPECS.get(tpid, {}).get("label", "P4"))
		var r := _cottage_btn_rect()
		var ok: bool = not tpid.is_empty() and state.can_approve_build(tpid, "tavern")
		var hov := ok and r.has_point(_drawer_hover_pos)
		draw_rect(r, Color("385234") if hov else (Color("283e28") if ok else Color("1f242a")))
		draw_rect(r, Color("a8e69a") if hov else (Color("6ea868") if ok else Color("404850")), false, 1)
		var lbl := "APPROVE %s LV%d" % [ttag, cur_st + 1] if ok else ("PROJECT ACTIVE" if state.building_has_project("tavern") else "TAVERN MAXED")
		_draw_centered(r, lbl, Color("e8ffd8") if ok else Color("858d94"))
		return

	var guild_plots: Array[String] = state.guild_plot_keys()
	for i: int in guild_plots.size():
		var pid: String = guild_plots[i]
		var r := _plot_btn_rect(i)
		var occ: String = state.plot_building(pid)
		var has_p: bool = state.data.projects.has(pid)
		var ok: bool = state.can_approve_build(pid, selected_building)
		var hov := ok and r.has_point(_drawer_hover_pos)
		draw_rect(r, Color("385234") if hov else (Color("283e28") if ok else Color("1d2228")))
		draw_rect(r, Color("a8e69a") if hov else (Color("6ea868") if ok else Color("3c444d")), false, 1)
		var ptag := "P%d" % (i + 1)
		var lbl := ""
		if has_p:
			var pb := str(state.data.projects[pid].building)
			lbl = "%s:%s" % [ptag, BUILDING_SHORT.get(pb, "PRJ")]
		elif not occ.is_empty():
			lbl = "%s:%s" % [ptag, BUILDING_SHORT.get(occ, "OK")]
		elif ok:
			lbl = "%s BUILD" % ptag
		else:
			lbl = "%s OPEN" % ptag
		_draw_centered(r, lbl, Color("e8ffd8") if ok else Color("858d94"))

func _draw_tab_items() -> void:
	for i: int in Balance.ITEM_ORDER.size():
		var item_id := str(Balance.ITEM_ORDER[i])
		var spec: Dictionary = Balance.ITEM_CATALOG[item_id]
		var ry := 22 + i * 23
		draw_rect(Rect2(8, ry, 216, 20), Color("1b222a"))
		draw_rect(Rect2(8, ry, 216, 20), Color("3c4752"), false, 1)
		_draw_icon(str(spec.icon), Vector2(10, ry + 2), spec.get("tint", Color.WHITE) as Color)
		Type.text(self, str(spec.get("short", item_id)), Vector2(28, ry + 2), Color("ffe8b8"), 1)
		Type.text(self, str(spec.get("summary", "")), Vector2(28, ry + 11), Color("a8d4ee"), 1)

		var btn := _item_btn_rect(i)
		var owned: bool = state.is_item_owned(item_id)
		var eqpd: bool = state.is_item_equipped(item_id)
		var can_buy: bool = state.can_buy_item(item_id)
		var hov := btn.has_point(_drawer_hover_pos)
		var fill := Color("244028") if eqpd else (Color("3a301e") if (owned or can_buy) else Color("20242a"))
		if hov and (owned or can_buy):
			fill = fill.lightened(0.14)
		var border := Color("8cf0a4") if eqpd else (Color("e6b05c") if (owned or can_buy) else Color("444c54"))
		draw_rect(btn, fill)
		draw_rect(btn, border, false, 1)
		var blbl := "EQPD" if eqpd else ("EQUIP" if owned else "%dG" % int(spec.price))
		_draw_centered(btn, blbl, Color("c4ffc8") if eqpd else (Color("fff0bc") if (owned or can_buy) else Color("7c848c")))

	# Right column: Lead Hero Quick Forge (click Blacksmith building for all heroes)
	draw_rect(Rect2(228, 22, 84, 66), Color("1b222a"))
	draw_rect(Rect2(228, 22, 84, 66), Color("4a5562"), false, 1)
	var lead_id: String = state.lead_character_id()
	var lead_c: Dictionary = state.character(lead_id)
	var gear := int(lead_c.get("forge_tier", 0))
	var max_g: int = state.max_gear_level()
	var smithy := int(state.data.smithy_stage) >= 1
	_draw_centered(Rect2(228, 24, 84, 12), "%s T%d/%d" % [str(lead_c.get("name", "LEAD")).left(5), gear, max_g], Color("ffe8b8"))
	var fcost: Dictionary = state.forge_cost_for(lead_id)
	var cstr := "NO SMITHY"
	if smithy:
		if gear >= max_g:
			cstr = "MAXED!"
		elif int(fcost.wood) > 0 or int(fcost.stone) > 0:
			cstr = "%dG %dW%dS" % [int(fcost.gold), int(fcost.wood), int(fcost.stone)]
		else:
			cstr = "%dG" % int(fcost.gold)
	_draw_centered(Rect2(228, 40, 84, 12), cstr, Color("d5dce4"))

	var can_f: bool = state.can_forge_character(lead_id)
	var fhov := can_f and BTN_FORGE.has_point(_drawer_hover_pos)
	draw_rect(BTN_FORGE, Color("5c4228") if fhov else (Color("483420") if can_f else Color("22272e")))
	draw_rect(BTN_FORGE, Color("f0b868") if fhov else (Color("d49850") if can_f else Color("404850")), false, 1)
	_draw_centered(BTN_FORGE, "FORGE +1" if can_f else "FORGE", Color("fff0bc") if can_f else Color("77808a"))

func _draw_tab_party() -> void:
	var party: Array[String] = state.active_party_ids()
	for i: int in mini(3, party.size()):
		var cid := party[i]
		var c: Dictionary = state.character(cid)
		var cls_spec: Dictionary = Balance.CLASS_SPECS.get(str(c.get("class_id", "paladin")), Balance.CLASS_SPECS["paladin"])
		var accent: Color = cls_spec.accent
		var ry := 23 + i * 23
		draw_rect(Rect2(8, ry, 304, 20), Color("1b222a"))
		draw_rect(Rect2(8, ry, 304, 20), Color("3c4752"), false, 1)
		Type.text(self, "%s L%d" % [str(c.get("name", "HERO")).left(5), int(c.get("level", 1))], Vector2(12, ry + 6), accent, 1)
		var downed := bool(c.get("status", {}).get("incapacitated", false))
		var in_bed := bool(c.get("status", {}).get("in_med_bed", false))
		var task_lbl := "MED BED" if in_bed else ("DOWNED" if downed else str(party_tasks.get(cid, "IDLE")).left(8))
		var task_col := Color("f07c74") if downed else (Color("9ee69a") if in_bed else (Color("c4e68a") if state.is_safe_phase() else Color("ff9f68")))
		Type.text(self, task_lbl, Vector2(68, ry + 6), task_col, 1)
		Type.text(self, "%d/%d T%d" % [int(c.get("hp", 0)), int(c.get("max_hp", 1)), int(c.get("forge_tier", 0))], Vector2(126, ry + 6), Color("d5dce4"), 1)

		var ib := _party_info_rect(i)
		var ihov := ib.has_point(_drawer_hover_pos)
		draw_rect(ib, Color("2e3a46") if ihov else Color("202730"))
		draw_rect(ib, Color("8ce8ff") if ihov else Color("4f5c66"), false, 1)
		_draw_centered(ib, "INFO", Color("e8f4ff"))

		var cb := _party_cam_rect(i)
		var following := camera_mode == "follow" and camera_target == cid
		var hov := cb.has_point(_drawer_hover_pos)
		draw_rect(cb, Color("342e1e") if following else (Color("2c3640") if hov else Color("202730")))
		draw_rect(cb, accent if following else (Color("9eb4c4") if hov else Color("4f5c66")), false, 1)
		_draw_centered(cb, "CAM", accent if following else Color("d5dce4"))

func _draw_tab_dng() -> void:
	var sel_stage := int(state.data.selected_dungeon)
	var max_u := int(state.data.highest_dungeon_unlocked)
	var safe: bool = state.is_safe_phase()
	var can_pick := safe and max_u > 1

	draw_rect(BTN_DNG_PREV, Color("384858") if (can_pick and BTN_DNG_PREV.has_point(_drawer_hover_pos)) else (Color("26303a") if can_pick else Color("1c2026")))
	draw_rect(BTN_DNG_PREV, Color("84a8c4") if can_pick else Color("343c44"), false, 1)
	_draw_centered(BTN_DNG_PREV, "-", Color("f0f4f8") if can_pick else Color("5c646c"))

	draw_rect(BTN_DNG_BOX, Color("1a222b"))
	draw_rect(BTN_DNG_BOX, Color("7290ab") if can_pick else Color("44505c"), false, 1)
	var st_spec: Dictionary = Balance.dungeon_stage(sel_stage)
	_draw_centered(BTN_DNG_BOX, "%s %s" % [str(st_spec.tag), str(st_spec.label)], Color("a8d8ff") if sel_stage < 4 else Color("ffb48a"))

	draw_rect(BTN_DNG_NEXT, Color("384858") if (can_pick and BTN_DNG_NEXT.has_point(_drawer_hover_pos)) else (Color("26303a") if can_pick else Color("1c2026")))
	draw_rect(BTN_DNG_NEXT, Color("84a8c4") if can_pick else Color("343c44"), false, 1)
	_draw_centered(BTN_DNG_NEXT, "+", Color("f0f4f8") if can_pick else Color("5c646c"))

	var rhov := BTN_DNG_RAID.has_point(_drawer_hover_pos)
	var in_town: bool = state.is_in_town()
	if in_town:
		draw_rect(BTN_DNG_RAID, Color("1f4f5e") if rhov else Color("183c48"))
		draw_rect(BTN_DNG_RAID, Color("8ce8ff") if rhov else Color("4ec4dc"), false, 1)
		_draw_centered(BTN_DNG_RAID, "OPEN PORTAL", Color("e8fcff"))
	else:
		draw_rect(BTN_DNG_RAID, Color("5a2b22") if (safe and rhov) else (Color("3a221d") if safe else Color("4a2428")))
		draw_rect(BTN_DNG_RAID, Color("ffb07c") if rhov else (Color("e67e56") if safe else Color("d86464")), false, 1)
		_draw_centered(BTN_DNG_RAID, ("FIGHT %s" % str(st_spec.tag)) if safe else "ABORT STAGE", Color("ffe8b8") if safe else Color("ffd8d8"))

	var rspec: Dictionary = ExpCatalog.region_spec(state.selected_region_id())
	Type.text(self, "REG:%s  CLRS:%d  CARGO:%d/%d" % [str(rspec.short), int(state.data.dungeon_clears), state.cargo_total(), state.cargo_capacity()], Vector2(10, 50), Color("d5dce4"), 1)
	Type.text(self, "NEXT: %s" % state.next_unlock_hint(), Vector2(10, 63), Color("ffd884"), 1)
	Type.text(self, "RETURN TO TOWN TO BANK CARGO/CLRS" if not in_town else "USE PORTAL TO ENTER EXPEDITION", Vector2(10, 76), Color("9ee69a"), 1)

func _draw_tab_set() -> void:
	Type.text(self, "SCALE:", Vector2(10, 31), Color("d5dce4"), 1)
	var cur_s := int(roundf(ui_scale))
	var s_btns := [[BTN_SCALE_1, 1, "1X"], [BTN_SCALE_2, 2, "2X"], [BTN_SCALE_3, 3, "3X"]]
	for sb: Array in s_btns:
		var r: Rect2 = sb[0]
		var sv := int(sb[1])
		var act := sv == cur_s
		var hov := r.has_point(_drawer_hover_pos)
		draw_rect(r, Color("483822") if act else (Color("2c3640") if hov else Color("202730")))
		draw_rect(r, Color("f0b868") if act else (Color("9eb4c4") if hov else Color("4f5c66")), false, 1)
		_draw_centered(r, str(sb[2]), Color("ffe8b8") if act else Color("d5dce4"))

	draw_rect(BTN_PIN, Color("364a38") if pinned else Color("242c34"))
	draw_rect(BTN_PIN, Color("8eb07c") if pinned else Color("586878"), false, 1)
	_draw_centered(BTN_PIN, "PIN:ON" if pinned else "PIN:OFF", Color("ffe8b8") if pinned else Color("d5dce4"))

	draw_rect(BTN_CALM, Color("364a38") if reduced_motion else Color("242c34"))
	draw_rect(BTN_CALM, Color("8eb07c") if reduced_motion else Color("586878"), false, 1)
	_draw_centered(BTN_CALM, "CALM:ON" if reduced_motion else "CALM:OFF", Color("ffe8b8") if reduced_motion else Color("d5dce4"))

	draw_rect(BTN_VIEW, Color("2d3742"))
	draw_rect(BTN_VIEW, Color("6c7e90"), false, 1)
	_draw_centered(BTN_VIEW, "VIEW:%s" % view_mode.to_upper(), Color("f0ead8"))

	draw_rect(BTN_RESET, Color("5a2626") if _reset_armed else Color("3a2b2b"))
	draw_rect(BTN_RESET, Color("e06c6c") if _reset_armed else Color("855858"), false, 1)
	_draw_centered(BTN_RESET, "CONFIRM!" if _reset_armed else "RESET RUN", Color("ffd8d8"))

	draw_rect(BTN_QUIT, Color("4a2428") if BTN_QUIT.has_point(_drawer_hover_pos) else Color("342024"))
	draw_rect(BTN_QUIT, Color("f07c74") if BTN_QUIT.has_point(_drawer_hover_pos) else Color("855458"), false, 1)
	_draw_centered(BTN_QUIT, "QUIT", Color("ffd8d8"))

	Type.text(self, "ARROWS:PAN  R:RAID  B:VIEW  F1:MENU", Vector2(10, 76), Color("96a4b0"), 1)
