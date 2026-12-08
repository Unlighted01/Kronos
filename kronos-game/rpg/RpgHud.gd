extends Node2D
## Compact pixel HUD over the 320x144 strip (with SAFE/RAID trigger & Exit X)
## + non-overlay F1 Camp screen with < D1 > Dungeon Stage selector, 4 Camp buildings, SAFE goal & Forge cap/cost.
const Type = preload("res://ui/PixelType.gd")
const Balance = preload("res://rpg/RpgBalance.gd")

signal camp_toggled
signal view_cycled
signal reduced_motion_toggled
signal forge_requested
signal raid_requested
signal stage_cycled(delta_step: int)
signal reset_confirmed
signal quit_requested

var state: RefCounted
var icons_tex: Texture2D
var icons_meta: Dictionary = {}
var hero_mode := "PATROL"
var view_mode := "ground"
var reduced_motion := false
var camp_open := false
var dungeon_remaining := 0
var _reset_armed := false
var _hover_pos := Vector2(-100, -100)

const PARTY_BADGE := Rect2(128, 3, 18, 20)
const BTN_EXIT := Rect2(302, 3, 14, 20)
const BTN_RAID := Rect2(154, 128, 66, 13)
const BTN_VIEW := Rect2(224, 128, 48, 13)
const BTN_CAMP := Rect2(276, 128, 40, 13)
const CAMP_BTN_STAGE_PREV := Rect2(114, 10, 14, 18)
const CAMP_STAGE_BOX := Rect2(130, 10, 86, 18)
const CAMP_BTN_STAGE_NEXT := Rect2(218, 10, 14, 18)
const CAMP_BTN_BACK := Rect2(238, 10, 48, 18)
const CAMP_BTN_EXIT := Rect2(290, 10, 18, 18)
const CAMP_BTN_FORGE := Rect2(165, 86, 138, 20)
const CAMP_BTN_VIEW := Rect2(12, 116, 102, 18)
const CAMP_BTN_CALM := Rect2(118, 116, 86, 18)
const CAMP_BTN_RESET := Rect2(208, 116, 100, 18)

func setup(rpg_state: RefCounted, texture: Texture2D, meta: Dictionary) -> void:
	state = rpg_state
	icons_tex = texture
	icons_meta = meta
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func set_camp_open(open: bool) -> void:
	camp_open = open
	_reset_armed = false
	queue_redraw()

func set_hover(point: Vector2) -> void:
	if point != _hover_pos:
		_hover_pos = point
		queue_redraw()

func handle_click(point: Vector2) -> bool:
	if camp_open:
		if CAMP_BTN_EXIT.has_point(point):
			quit_requested.emit()
			return true
		if CAMP_BTN_BACK.has_point(point):
			camp_toggled.emit()
			return true
		if CAMP_BTN_STAGE_PREV.has_point(point):
			if state != null and state.is_safe_phase() and int(state.data.highest_dungeon_unlocked) > 1:
				stage_cycled.emit(-1)
			return true
		if CAMP_BTN_STAGE_NEXT.has_point(point):
			if state != null and state.is_safe_phase() and int(state.data.highest_dungeon_unlocked) > 1:
				stage_cycled.emit(1)
			return true
		if CAMP_BTN_FORGE.has_point(point):
			if state != null and state.can_forge_upgrade():
				forge_requested.emit()
			return true
		if CAMP_BTN_VIEW.has_point(point):
			view_cycled.emit()
			return true
		if CAMP_BTN_CALM.has_point(point):
			reduced_motion_toggled.emit()
			return true
		if CAMP_BTN_RESET.has_point(point):
			if _reset_armed:
				_reset_armed = false
				reset_confirmed.emit()
			else:
				_reset_armed = true
				queue_redraw()
			return true
		return true
	if BTN_EXIT.has_point(point):
		quit_requested.emit()
		return true
	if BTN_RAID.has_point(point):
		if state != null and state.is_safe_phase():
			raid_requested.emit()
		return true
	if BTN_CAMP.has_point(point):
		camp_toggled.emit()
		return true
	if BTN_VIEW.has_point(point):
		view_cycled.emit()
		return true
	return false

func _draw_icon(name: String, at: Vector2) -> void:
	if icons_tex == null or not icons_meta.has(name):
		return
	var r: Array = icons_meta[name]
	draw_texture_rect_region(icons_tex, Rect2(at, Vector2(16, 16)), Rect2(r[0], r[1], r[2], r[3]))

func _draw_centered(box: Rect2, label: String, color: Color) -> void:
	var tx := box.position.x + floorf((box.size.x - float(Type.width(label))) * 0.5)
	var ty := box.position.y + floorf((box.size.y - 7.0) * 0.5)
	Type.text(self, label, Vector2(tx, ty), color, 1)

func _draw() -> void:
	if state == null:
		return
	if camp_open:
		_draw_camp_screen()
	else:
		_draw_strip_hud()

func _draw_strip_hud() -> void:
	var hero: Dictionary = state.data.hero
	var res: Dictionary = state.data.resources
	var hp := int(hero.hp)
	var max_hp := maxi(1, int(hero.max_hp))
	var safe: bool = state.is_safe_phase()
	var sel_stage := int(state.data.selected_dungeon)
	var stag := Balance.stage_tag(sel_stage)

	# Top-left Hero status pill (HP + Level)
	draw_rect(Rect2(4, 3, 122, 20), Color(0.11, 0.14, 0.17, 0.84))
	draw_rect(Rect2(4, 3, 122, 20), Color("4f5c66"), false, 1)
	_draw_icon("heart", Vector2(6, 5))
	draw_rect(Rect2(24, 6, 52, 5), Color("23272c"))
	var hp_w := int(roundf(50.0 * clampf(float(hp) / float(max_hp), 0.0, 1.0)))
	draw_rect(Rect2(25, 7, hp_w, 3), Color("79b86b") if hp * 3 > max_hp else Color("e07b42"))
	Type.text(self, "%d/%d" % [hp, max_hp], Vector2(24, 13), Color("d5dce4"), 1)
	Type.text(self, "LV%d" % int(hero.level), Vector2(82, 9), Color("ffd866"), 1, Color(0.06, 0.07, 0.09, 0.9))

	# Compact 3-Hero Party badge (Paladin + Ranger + Mage active together)
	draw_rect(PARTY_BADGE, Color(0.18, 0.16, 0.12, 0.90))
	draw_rect(PARTY_BADGE, Color("c8a048"), false, 1)
	_draw_centered(PARTY_BADGE, "3H", Color("ffe89e"))

	# Top-right Resource pill (Wood / Stone / Gold) + dedicated Exit (X) button
	draw_rect(Rect2(148, 3, 150, 20), Color(0.11, 0.14, 0.17, 0.84))
	draw_rect(Rect2(148, 3, 150, 20), Color("4f5c66"), false, 1)
	_draw_icon("wood", Vector2(151, 5))
	Type.text(self, str(int(res.wood)), Vector2(169, 9), Color("e6c89a"), 1)
	_draw_icon("stone", Vector2(198, 5))
	Type.text(self, str(int(res.stone)), Vector2(216, 9), Color("d5dce4"), 1)
	_draw_icon("gold", Vector2(245, 5))
	Type.text(self, str(int(res.gold)), Vector2(263, 9), Color("ffd866"), 1)

	var exit_hover := BTN_EXIT.has_point(_hover_pos)
	draw_rect(BTN_EXIT, Color("6e2828") if exit_hover else Color(0.15, 0.13, 0.15, 0.88))
	draw_rect(BTN_EXIT, Color("f07c74") if exit_hover else Color("785558"), false, 1)
	_draw_centered(BTN_EXIT, "X", Color("fff0ec") if exit_hover else Color("e0b8b8"))

	# Bottom-left Phase + Hero status pill
	draw_rect(Rect2(4, 128, 146, 13), Color(0.11, 0.14, 0.17, 0.84) if safe else Color(0.24, 0.12, 0.12, 0.88))
	draw_rect(Rect2(4, 128, 146, 13), Color("587860") if safe else Color("c4544c"), false, 1)
	var tag := "SAFE %s" % hero_mode if safe else "%s  %d LEFT" % [stag, dungeon_remaining]
	Type.text(self, tag, Vector2(8, 131), Color("b8e6b0") if safe else Color("ffbe9e"), 1)

	# Bottom-center RAID trigger button (active in SAFE phase; launches selected_dungeon)
	var raid_hover := safe and BTN_RAID.has_point(_hover_pos)
	draw_rect(BTN_RAID, Color("5a2b22") if raid_hover else (Color(0.36, 0.18, 0.16, 0.92) if safe else Color(0.18, 0.14, 0.16, 0.85)))
	draw_rect(BTN_RAID, Color("ffb07c") if raid_hover else (Color("e67e56") if safe else Color("6b4b4b")), false, 1)
	_draw_centered(BTN_RAID, ("RAID %s" % stag) if safe else "IN RAID", Color("ffe8b8") if safe else Color("a88e8e"))

	# Bottom-right view & camp buttons
	var view_hover := BTN_VIEW.has_point(_hover_pos)
	draw_rect(BTN_VIEW, Color(0.20, 0.25, 0.29, 0.92) if view_hover else Color(0.15, 0.19, 0.22, 0.88))
	draw_rect(BTN_VIEW, Color("9eb4c4") if view_hover else Color("667580"), false, 1)
	_draw_centered(BTN_VIEW, view_mode.to_upper(), Color("f0f4f8") if view_hover else Color("d5dce4"))

	var camp_hover := BTN_CAMP.has_point(_hover_pos)
	draw_rect(BTN_CAMP, Color(0.32, 0.25, 0.19, 0.94) if camp_hover else Color(0.24, 0.19, 0.15, 0.92))
	draw_rect(BTN_CAMP, Color("e6b07c") if camp_hover else Color("b78458"), false, 1)
	_draw_centered(BTN_CAMP, "CAMP", Color("ffe8b8"))

func _draw_building_pill(box: Rect2, label: String, built: bool, unlocked: bool) -> void:
	var fill := Color("24382a") if built else (Color("2c2920") if unlocked else Color("1d2126"))
	var border := Color("7ab872") if built else (Color("b59058") if unlocked else Color("3b444d"))
	var fg := Color("b8f0a8") if built else (Color("ffe09e") if unlocked else Color("77808a"))
	draw_rect(box, fill)
	draw_rect(box, border, false, 1)
	_draw_centered(box, label, fg)

func _draw_camp_screen() -> void:
	var hero: Dictionary = state.data.hero
	var kills: Dictionary = state.data.kills
	var stage := int(state.data.cottage_stage)
	var smithy := int(state.data.smithy_stage)
	var hall := int(state.data.town_hall_stage)
	var barracks := int(state.data.barracks_stage)
	var med := int(state.data.medical_camp_stage)
	var gear := int(state.data.gear_level)
	var max_gear: int = state.max_gear_level()

	draw_rect(Rect2(2, 2, 316, 140), Color("22282e"))
	draw_rect(Rect2(2, 2, 316, 140), Color("9a724d"), false, 2)
	draw_rect(Rect2(5, 5, 310, 134), Color("3c4752"), false, 1)

	_draw_icon("cottage", Vector2(12, 10))
	Type.text(self, "KRONOS CAMP", Vector2(30, 15), Color("ffe8b8"), 1)

	# Compact Dungeon Stage selector (< D1..D4+ >) inside F1 Camp header
	var sel_stage := int(state.data.selected_dungeon)
	var max_u := int(state.data.highest_dungeon_unlocked)
	var can_pick: bool = bool(state.is_safe_phase()) and max_u > 1
	var prev_h: bool = can_pick and CAMP_BTN_STAGE_PREV.has_point(_hover_pos)
	var next_h: bool = can_pick and CAMP_BTN_STAGE_NEXT.has_point(_hover_pos)
	draw_rect(CAMP_BTN_STAGE_PREV, Color("384858") if prev_h else (Color("26303a") if can_pick else Color("1c2026")))
	draw_rect(CAMP_BTN_STAGE_PREV, Color("9ec4e0") if prev_h else (Color("5a6d7e") if can_pick else Color("343c44")), false, 1)
	_draw_centered(CAMP_BTN_STAGE_PREV, "-", Color("f0f4f8") if can_pick else Color("5c646c"))

	draw_rect(CAMP_STAGE_BOX, Color("1a222b"))
	draw_rect(CAMP_STAGE_BOX, Color("7290ab") if can_pick else Color("44505c"), false, 1)
	var st_spec: Dictionary = Balance.dungeon_stage(sel_stage)
	var st_label := "%s %s" % [str(st_spec.tag), str(st_spec.label).left(7)]
	_draw_centered(CAMP_STAGE_BOX, st_label, Color("a8d8ff") if sel_stage < 4 else Color("ffb48a"))

	draw_rect(CAMP_BTN_STAGE_NEXT, Color("384858") if next_h else (Color("26303a") if can_pick else Color("1c2026")))
	draw_rect(CAMP_BTN_STAGE_NEXT, Color("9ec4e0") if next_h else (Color("5a6d7e") if can_pick else Color("343c44")), false, 1)
	_draw_centered(CAMP_BTN_STAGE_NEXT, "+", Color("f0f4f8") if can_pick else Color("5c646c"))

	draw_rect(CAMP_BTN_BACK, Color("4b614e") if CAMP_BTN_BACK.has_point(_hover_pos) else Color("3c4d3e"))
	draw_rect(CAMP_BTN_BACK, Color("b2d4a0") if CAMP_BTN_BACK.has_point(_hover_pos) else Color("8eb07c"), false, 1)
	_draw_centered(CAMP_BTN_BACK, "BACK", Color("f0ead8"))

	var camp_exit_hover := CAMP_BTN_EXIT.has_point(_hover_pos)
	draw_rect(CAMP_BTN_EXIT, Color("6e2828") if camp_exit_hover else Color("3a2628"))
	draw_rect(CAMP_BTN_EXIT, Color("f07c74") if camp_exit_hover else Color("96585c"), false, 1)
	_draw_centered(CAMP_BTN_EXIT, "X", Color("fff0ec") if camp_exit_hover else Color("e0b8b8"))

	# Left column: Hero stats, kills & current SAFE goal
	draw_rect(Rect2(12, 30, 142, 82), Color("1a2026"))
	draw_rect(Rect2(12, 30, 142, 82), Color("44505c"), false, 1)
	_draw_icon("star", Vector2(15, 32))
	Type.text(self, "LV%d XP %d/%d" % [int(hero.level), int(hero.xp), state.xp_to_next()], Vector2(33, 37), Color("ffd866"), 1)
	_draw_icon("heart", Vector2(15, 48))
	Type.text(self, "HP %d/%d" % [int(hero.hp), int(hero.max_hp)], Vector2(33, 53), Color("9ee08c"), 1)
	_draw_icon("sword", Vector2(15, 64))
	Type.text(self, "ATK%d" % state.effective_atk(), Vector2(33, 69), Color("f0ead8"), 1)
	_draw_icon("shield", Vector2(82, 64))
	Type.text(self, "DEF%d" % int(hero.def), Vector2(100, 69), Color("b8d4ee"), 1)
	Type.text(self, "G%d O%d B%d D%d" % [int(kills.goblin), int(kills.orc), int(kills.blood_monster), int(kills.demon)], Vector2(17, 84), Color("c4ccd4"), 1)
	var goal: Dictionary = state.next_safe_goal()
	Type.text(self, str(goal.label), Vector2(17, 98), Color("ffd884"), 1)

	# Right column: 4 Camp Buildings status grid + Cottage/Gear + FORGE button
	draw_rect(Rect2(160, 30, 148, 82), Color("1a2026"))
	draw_rect(Rect2(160, 30, 148, 82), Color("44505c"), false, 1)
	_draw_building_pill(Rect2(165, 35, 67, 14), "1.SMTH OK" if smithy >= 1 else ("1.SMTH" if state.smithy_unlocked() else "1.LOCK"), smithy >= 1, state.smithy_unlocked())
	_draw_building_pill(Rect2(236, 35, 67, 14), "2.HALL OK" if hall >= 1 else ("2.HALL" if state.town_hall_unlocked() else "2.LOCK"), hall >= 1, state.town_hall_unlocked())
	_draw_building_pill(Rect2(165, 52, 67, 14), "3.BRKS OK" if barracks >= 1 else ("3.BRKS" if state.barracks_unlocked() else "3.LOCK"), barracks >= 1, state.barracks_unlocked())
	_draw_building_pill(Rect2(236, 52, 67, 14), "4.MED OK" if med >= 1 else ("4.MED" if state.medical_camp_unlocked() else "4.LOCK"), med >= 1, state.medical_camp_unlocked())

	Type.text(self, "COT %d/4  GEAR %d/%d" % [stage, gear, max_gear], Vector2(166, 72), Color("e6c89a"), 1)

	var can_forge: bool = state.can_forge_upgrade()
	draw_rect(CAMP_BTN_FORGE, Color("4d3822") if can_forge else Color("242930"))
	draw_rect(CAMP_BTN_FORGE, Color("e6a95c") if can_forge else Color("444d56"), false, 1)
	var fcost: Dictionary = state.forge_cost_spec()
	var forge_label := "SMITHY NOT BUILT"
	if smithy >= 1:
		if gear >= max_gear:
			forge_label = "BUILD HALL (CAP 5)" if hall < 1 else "GEAR MAXED!"
		elif int(fcost.wood) > 0 or int(fcost.stone) > 0:
			forge_label = "FORGE %dG %dW%dS" % [int(fcost.gold), int(fcost.wood), int(fcost.stone)]
		else:
			forge_label = "FORGE +GEAR %dG" % int(fcost.gold)
	_draw_centered(CAMP_BTN_FORGE, forge_label, Color("fff0bc") if can_forge else Color("858d94"))

	# Bottom controls: View, Calm Motion, Reset
	draw_rect(CAMP_BTN_VIEW, Color("2d3742"))
	draw_rect(CAMP_BTN_VIEW, Color("6c7e90"), false, 1)
	_draw_centered(CAMP_BTN_VIEW, "VIEW:%s" % view_mode.to_upper(), Color("f0ead8"))

	draw_rect(CAMP_BTN_CALM, Color("3c4d3e") if reduced_motion else Color("2d3742"))
	draw_rect(CAMP_BTN_CALM, Color("8eb07c") if reduced_motion else Color("6c7e90"), false, 1)
	_draw_centered(CAMP_BTN_CALM, "CALM:%s" % ("ON" if reduced_motion else "OFF"), Color("ffe8b8") if reduced_motion else Color("d5dce4"))

	draw_rect(CAMP_BTN_RESET, Color("5a2626") if _reset_armed else Color("3a2b2b"))
	draw_rect(CAMP_BTN_RESET, Color("e06c6c") if _reset_armed else Color("855858"), false, 1)
	_draw_centered(CAMP_BTN_RESET, "CONFIRM!" if _reset_armed else "RESET RUN", Color("ffd8d8"))
