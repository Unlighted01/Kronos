extends Node2D
## Compact 320x144 pixel HUD with live Top Bar (Clickable Stacked Hero HP/LV, Camera [P][R][M][F], Resources, Exit X),
## Bottom Action Bar (Status, HERO, PORTAL / FIGHT+TOWN, SETTINGS),
## and an external 320x96 Settings-Only Dropup/Dropdown Dock (rendered OUTSIDE the 320x144 game strip!).
const Type = preload("res://ui/PixelType.gd")
const Balance = preload("res://rpg/RpgBalance.gd")
const Format = preload("res://core/StateFormat.gd")
const ExpCatalog = preload("res://rpg/ExpeditionCatalog.gd")

signal camp_toggled
signal camera_follow_requested(hero_id: String)
signal camera_free_requested
signal character_info_requested(char_id: String)
signal portal_requested
signal return_town_requested
signal raid_requested
signal abort_raid_requested
signal scale_requested(value: float)
signal view_cycled
signal reduced_motion_toggled
signal pin_toggled
signal save_requested
signal minimize_requested
signal reset_confirmed
signal quit_requested

# Top bar (always live)
const TOP_BAR_Y := 24.0
const HP_BOX_RECT := Rect2(4, 3, 96, 20)
const BTN_CAM_P := Rect2(102, 4, 15, 18)
const BTN_CAM_R := Rect2(118, 4, 15, 18)
const BTN_CAM_M := Rect2(134, 4, 15, 18)
const BTN_CAM_F := Rect2(150, 4, 15, 18)
const BTN_EXIT := Rect2(302, 3, 14, 20)

# Collapsed bottom bar (Town & Expedition layouts)
const BOTTOM_BAR_Y := 126.0
const BTN_HERO_TOWN := Rect2(108, 128, 46, 13)
const BTN_RAID := Rect2(156, 128, 70, 13)
const BTN_MENU := Rect2(228, 128, 88, 13)

const BTN_HERO_EXP := Rect2(96, 128, 40, 13)
const BTN_EXP_FIGHT := Rect2(138, 128, 46, 13)
const BTN_EXP_RETURN := Rect2(186, 128, 48, 13)
const BTN_MENU_EXP := Rect2(236, 128, 80, 13)

# External 320x96 Settings-Only Dock (rendered OUTSIDE 320x144 game strip: dropup above OR dropdown below!)
const DRAWER_HEIGHT := 96.0
const DRAWER_RECT := Rect2(0, 0, 320, 96)
const BTN_DRAWER_CLOSE := Rect2(299, 3, 17, 14)

# Settings-only buttons (in external 320x96 local coordinates)
const BTN_SCALE_1 := Rect2(46, 23, 34, 17)
const BTN_SCALE_2 := Rect2(84, 23, 34, 17)
const BTN_SCALE_3 := Rect2(122, 23, 34, 17)
const BTN_PIN := Rect2(166, 23, 68, 17)
const BTN_CALM := Rect2(238, 23, 74, 17)

const BTN_VIEW := Rect2(8, 45, 168, 17)
const AUDIO_BOX := Rect2(182, 45, 130, 17)

const BTN_SAVE := Rect2(8, 68, 70, 19)
const BTN_HIDE := Rect2(84, 68, 70, 19)
const BTN_RESET := Rect2(160, 68, 78, 19)
const BTN_QUIT := Rect2(244, 68, 68, 19)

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
var dungeon_remaining := 0

var _reset_armed := false
var _save_flash := 0.0
var _hover_pos := Vector2(-100, -100)
var _drawer_hover_pos := Vector2(-100, -100)

func setup(rpg_state: RefCounted, texture: Texture2D, meta: Dictionary) -> void:
	state = rpg_state
	icons_tex = texture
	icons_meta = meta
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _process(delta: float) -> void:
	if _save_flash > 0.0:
		_save_flash = maxf(0.0, _save_flash - delta)
		if _save_flash <= 0.0:
			queue_redraw()

func flash_saved() -> void:
	_save_flash = 1.4
	queue_redraw()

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

func handle_drawer_click(drawer_local: Vector2) -> bool:
	if not camp_open or not DRAWER_RECT.has_point(drawer_local):
		return false
	if BTN_DRAWER_CLOSE.has_point(drawer_local):
		camp_toggled.emit()
		return true
	_handle_settings_click(drawer_local)
	return true

func handle_click(point: Vector2) -> bool:
	# 1. External Settings-only dock (outside 320x144 strip)
	if camp_open and DRAWER_RECT.has_point(point - Vector2(0.0, drawer_offset_y)):
		return handle_drawer_click(point - Vector2(0.0, drawer_offset_y))

	# 2. Always-active top bar controls on the 320x144 strip
	if BTN_EXIT.has_point(point):
		quit_requested.emit()
		return true
	var party: Array[String] = state.active_party_ids() if state != null else []
	if HP_BOX_RECT.has_point(point) and not party.is_empty():
		var row_idx := clampi(int(floorf((point.y - 4.0) / 6.0)), 0, party.size() - 1)
		character_info_requested.emit(party[row_idx])
		return true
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
		if BTN_HERO_EXP.has_point(point):
			var focus_id: String = camera_target if (camera_mode == "follow" and state.data.characters.has(camera_target)) else str(state.lead_character_id())
			character_info_requested.emit(focus_id)
			return true
		if BTN_EXP_FIGHT.has_point(point):
			if state.is_safe_phase():
				raid_requested.emit()
			else:
				abort_raid_requested.emit()
			return true
		if BTN_EXP_RETURN.has_point(point):
			return_town_requested.emit()
			return true
		if BTN_MENU_EXP.has_point(point):
			camp_toggled.emit()
			return true
	else:
		if BTN_HERO_TOWN.has_point(point):
			var focus_id: String = camera_target if (camera_mode == "follow" and state != null and state.data.characters.has(camera_target)) else (str(state.lead_character_id()) if state != null else "founder_paladin")
			character_info_requested.emit(focus_id)
			return true
		if BTN_RAID.has_point(point):
			if state != null and state.is_safe_phase():
				portal_requested.emit()
			return true
		if BTN_MENU.has_point(point):
			camp_toggled.emit()
			return true
	return false

func _handle_settings_click(point: Vector2) -> void:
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
	elif BTN_SAVE.has_point(point):
		save_requested.emit()
	elif BTN_HIDE.has_point(point):
		minimize_requested.emit()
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
		_draw_settings_drawer()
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

	# Top-left Clickable Party Stacked HP Bars (3 compact rows) & Selected Hero Level
	var hp_hov := HP_BOX_RECT.has_point(_hover_pos)
	draw_rect(HP_BOX_RECT, Color(0.16, 0.20, 0.25, 0.92) if hp_hov else Color(0.11, 0.14, 0.17, 0.86))
	draw_rect(HP_BOX_RECT, Color("8ce8ff") if hp_hov else Color("4f5c66"), false, 1)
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
		draw_rect(Rect2(4, 128, 102, 13), Color(0.11, 0.14, 0.17, 0.86))
		draw_rect(Rect2(4, 128, 102, 13), Color("587860"), false, 1)
		Type.text(self, ("TOWN %s" % hero_mode).left(15), Vector2(8, 131), Color("b8e6b0"), 1)

		var h_hov := BTN_HERO_TOWN.has_point(_hover_pos)
		draw_rect(BTN_HERO_TOWN, Color("2e3c4c") if h_hov else Color(0.14, 0.20, 0.27, 0.94))
		draw_rect(BTN_HERO_TOWN, Color("8ce8ff") if h_hov else Color("547694"), false, 1)
		_draw_centered(BTN_HERO_TOWN, "HERO", Color("e8f4ff"))

		var p_hover := safe and BTN_RAID.has_point(_hover_pos)
		draw_rect(BTN_RAID, Color("1f4f5e") if p_hover else Color(0.13, 0.28, 0.34, 0.94))
		draw_rect(BTN_RAID, Color("8ce8ff") if p_hover else Color("4ec4dc"), false, 1)
		_draw_centered(BTN_RAID, "PORTAL", Color("e8fcff"))

		_draw_settings_toggle_btn(BTN_MENU, "SETTINGS")
	else:
		var rspec: Dictionary = ExpCatalog.region_spec(state.selected_region_id())
		var rshort := str(rspec.short)
		draw_rect(Rect2(4, 128, 90, 13), Color(0.10, 0.16, 0.20, 0.90) if safe else Color(0.24, 0.12, 0.12, 0.92))
		draw_rect(Rect2(4, 128, 90, 13), Color("4eb8a8") if safe else Color("c4544c"), false, 1)
		var etag := ("C:%d/%d %s" % [state.cargo_total(), state.cargo_capacity(), rshort.left(6)]) if safe else ("%d LEFT" % dungeon_remaining)
		Type.text(self, etag.left(14), Vector2(7, 131), Color("a8f0e0") if safe else Color("ffbe9e"), 1)

		var h_hov := BTN_HERO_EXP.has_point(_hover_pos)
		draw_rect(BTN_HERO_EXP, Color("2e3c4c") if h_hov else Color(0.14, 0.20, 0.27, 0.94))
		draw_rect(BTN_HERO_EXP, Color("8ce8ff") if h_hov else Color("547694"), false, 1)
		_draw_centered(BTN_HERO_EXP, "HERO", Color("e8f4ff"))

		var f_hover := BTN_EXP_FIGHT.has_point(_hover_pos)
		draw_rect(BTN_EXP_FIGHT, Color("5a2b22") if (safe and f_hover) else (Color(0.36, 0.18, 0.16, 0.92) if safe else Color(0.42, 0.16, 0.18, 0.92)))
		draw_rect(BTN_EXP_FIGHT, Color("ffb07c") if f_hover else (Color("e67e56") if safe else Color("e06868")), false, 1)
		_draw_centered(BTN_EXP_FIGHT, "FIGHT" if safe else "ABORT", Color("ffe8b8") if safe else Color("ffd8d8"))

		var r_hover := BTN_EXP_RETURN.has_point(_hover_pos)
		draw_rect(BTN_EXP_RETURN, Color("24543e") if r_hover else Color(0.14, 0.30, 0.22, 0.94))
		draw_rect(BTN_EXP_RETURN, Color("84f0b8") if r_hover else Color("4ec48a"), false, 1)
		_draw_centered(BTN_EXP_RETURN, "TOWN", Color("e4fff0"))

		_draw_settings_toggle_btn(BTN_MENU_EXP, "SET")

func _draw_settings_toggle_btn(box: Rect2, label: String) -> void:
	var hov := box.has_point(_hover_pos)
	var fill := Color("3b2f1f") if camp_open else (Color(0.32, 0.25, 0.19, 0.94) if hov else Color(0.24, 0.19, 0.15, 0.92))
	var bord := Color("f0b868") if camp_open else (Color("e6b07c") if hov else Color("b78458"))
	draw_rect(box, fill)
	draw_rect(box, bord, false, 1)
	var tw := float(Type.width(label))
	var tx := roundf(box.position.x + (box.size.x - tw - 8.0) * 0.5)
	Type.text(self, label, Vector2(tx, box.position.y + 3.0), Color("ffe8b8"), 1)
	var chev_up := (not drawer_above) if camp_open else prefer_dropup
	_draw_chevron(tx + tw + 5.0, box.position.y + 5.0, chev_up, Color("ffe8b8"))

func _draw_settings_drawer() -> void:
	# External 320x96 Settings-Only Dropup/Dropdown Dock
	draw_rect(DRAWER_RECT, Color(0.08, 0.10, 0.13, 0.97))
	var seam_y := 95.0 if drawer_above else 0.0
	draw_rect(Rect2(0, seam_y, 320, 1), Color("c49767"))
	draw_rect(Rect2(0, 0, 320, 19), Color("161c24"))
	draw_rect(Rect2(0, 19, 320, 1), Color("3c4752"))
	Type.text(self, "SETTINGS  APP / DISPLAY", Vector2(8, 6), Color("ffe8b8"), 1)

	var ch := BTN_DRAWER_CLOSE.has_point(_drawer_hover_pos)
	draw_rect(BTN_DRAWER_CLOSE, Color("5a2626") if ch else Color("342224"))
	draw_rect(BTN_DRAWER_CLOSE, Color("e07070") if ch else Color("70484c"), false, 1)
	_draw_centered(BTN_DRAWER_CLOSE, "X", Color("ffe0e0"))

	# Row 1: Window Scale [1X][2X][3X] + Always On Top [PIN] + Reduced Motion [CALM]
	Type.text(self, "SIZE:", Vector2(8, 28), Color("9aa6b2"), 1)
	for pair: Array in [[BTN_SCALE_1, 1.0, "1X"], [BTN_SCALE_2, 2.0, "2X"], [BTN_SCALE_3, 3.0, "3X"]]:
		var r: Rect2 = pair[0]
		var act := is_equal_approx(ui_scale, float(pair[1]))
		var h := r.has_point(_drawer_hover_pos)
		draw_rect(r, Color("463722") if act else (Color("2c3640") if h else Color("1d242c")))
		draw_rect(r, Color("f0c66e") if act else (Color("8aa2b8") if h else Color("444f5a")), false, 1)
		_draw_centered(r, str(pair[2]), Color("fff4d4") if act else Color("d5dce4"))

	var ph := BTN_PIN.has_point(_drawer_hover_pos)
	draw_rect(BTN_PIN, Color("263a28") if pinned else (Color("2c3640") if ph else Color("1d242c")))
	draw_rect(BTN_PIN, Color("7ec478") if pinned else (Color("8aa2b8") if ph else Color("444f5a")), false, 1)
	_draw_centered(BTN_PIN, "PIN:ON" if pinned else "PIN:OFF", Color("e8ffd8") if pinned else Color("cbd4dc"))

	var cmh := BTN_CALM.has_point(_drawer_hover_pos)
	draw_rect(BTN_CALM, Color("263842") if reduced_motion else (Color("2c3640") if cmh else Color("1d242c")))
	draw_rect(BTN_CALM, Color("7cc6ff") if reduced_motion else (Color("8aa2b8") if cmh else Color("444f5a")), false, 1)
	_draw_centered(BTN_CALM, "CALM:ON" if reduced_motion else "CALM:OFF", Color("e8f4ff") if reduced_motion else Color("cbd4dc"))

	# Row 2: Backdrop Mode [VIEW] + Audio Placeholder [N/A]
	var vh := BTN_VIEW.has_point(_drawer_hover_pos)
	draw_rect(BTN_VIEW, Color("2c3640") if vh else Color("1d242c"))
	draw_rect(BTN_VIEW, Color("8aa2b8") if vh else Color("444f5a"), false, 1)
	_draw_centered(BTN_VIEW, "BACKDROP: %s" % view_mode.to_upper(), Color("e8f0f8"))

	draw_rect(AUDIO_BOX, Color("141920"))
	draw_rect(AUDIO_BOX, Color("2c343d"), false, 1)
	_draw_centered(AUDIO_BOX, "MUSIC/SFX: N/A", Color("66707a"))

	# Row 3: Application Controls [SAVE] [HIDE] [RESET] [QUIT]
	var sh := BTN_SAVE.has_point(_drawer_hover_pos)
	draw_rect(BTN_SAVE, Color("26422c") if _save_flash > 0.0 else (Color("2e4434") if sh else Color("1e2c22")))
	draw_rect(BTN_SAVE, Color("9ee69a") if (_save_flash > 0.0 or sh) else Color("54825a"), false, 1)
	_draw_centered(BTN_SAVE, "SAVED!" if _save_flash > 0.0 else "SAVE", Color("e8ffd8"))

	var hh := BTN_HIDE.has_point(_drawer_hover_pos)
	draw_rect(BTN_HIDE, Color("2c3640") if hh else Color("1d242c"))
	draw_rect(BTN_HIDE, Color("8aa2b8") if hh else Color("444f5a"), false, 1)
	_draw_centered(BTN_HIDE, "MINIMIZE", Color("d5dce4"))

	var rh := BTN_RESET.has_point(_drawer_hover_pos)
	draw_rect(BTN_RESET, Color("5a2626") if _reset_armed else (Color("3a2426") if rh else Color("261c1e")))
	draw_rect(BTN_RESET, Color("ff8070") if _reset_armed else (Color("c47070") if rh else Color("664448")), false, 1)
	_draw_centered(BTN_RESET, "CONFIRM?" if _reset_armed else "RESET RUN", Color("ffe0e0"))

	var qh := BTN_QUIT.has_point(_drawer_hover_pos)
	draw_rect(BTN_QUIT, Color("5a2626") if qh else Color("341e20"))
	draw_rect(BTN_QUIT, Color("f07c74") if qh else Color("78484c"), false, 1)
	_draw_centered(BTN_QUIT, "QUIT", Color("ffe8e8"))
