extends Node2D
## Ground-anchored multi-frame pixel prop (5-stage cottage, 4 guild buildings + animated stations, oak, ore, mine).
const Balance = preload("res://rpg/RpgBalance.gd")

var kind := "oak"
var props_meta: Dictionary = {}
var texture: Texture2D
var sprite: Sprite2D
var stage := 0
var reduced_motion := false
var hits_left := Balance.NODE_MAX_HITS
var max_hits := Balance.NODE_MAX_HITS
var hits_done := 0
var remaining_yield := 4
var max_yield := 4
var clears_since_depleted := 0
var replenish_clears := 1
var respawn_timer := 0.0
var respawn_duration := Balance.NODE_RESPAWN_SECONDS
var regrowth_ratio := 0.0
var _shake := 0.0
var _spark := 0.0
var _anim_time := 0.0
var _anim_frame := 0
var _flash_timer := 0.0
var _base_offset := Vector2.ZERO
var active_state := false
var _hovered := false

func setup(prop_kind: String, atlas: Texture2D, meta: Dictionary, initial_stage := 0, calm := false) -> void:
	kind = prop_kind
	texture = atlas
	props_meta = meta
	stage = initial_stage
	reduced_motion = calm
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite = Sprite2D.new()
	sprite.centered = false
	sprite.region_enabled = true
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	_apply_visual()

func is_lively() -> bool:
	return active_state or _hovered

func set_active_state(value: bool) -> void:
	if active_state != value:
		active_state = value
		_apply_visual()

func _item_key() -> String:
	match kind:
		"cottage":
			if stage >= 4:
				var cf := 0 if reduced_motion else (_anim_frame % 8)
				return ("cottage_4_open_%d" if is_lively() else "cottage_4_%d") % cf
			return "cottage_%d" % clampi(stage, 0, 4)
		"smithy":
			if stage <= 0:
				return "smithy_site"
			var sf := 0 if reduced_motion else (_anim_frame % 8)
			return ("smithy_active_%d" if is_lively() else "smithy_%d") % sf
		"town_hall":
			if stage <= 0:
				return "town_hall_site"
			var thf := 0 if reduced_motion else (_anim_frame % 8)
			return ("town_hall_open_%d" if is_lively() else "town_hall_%d") % thf
		"barracks":
			if stage <= 0:
				return "barracks_site"
			var bf := 0 if reduced_motion else (_anim_frame % 8)
			return ("barracks_active_%d" if is_lively() else "barracks_%d") % bf
		"medical_camp":
			if stage <= 0:
				return "medical_camp_site"
			var mf := 0 if reduced_motion else (_anim_frame % 8)
			return ("medical_camp_active_%d" if is_lively() else "medical_camp_%d") % mf
		"tavern":
			if stage <= 0:
				return "tavern_site"
			var tf := 0 if reduced_motion else (_anim_frame % 8)
			return ("tavern_open_%d" if is_lively() else "tavern_%d") % tf
		"oak":
			return "oak_%d" % (0 if reduced_motion else (_anim_frame % 2))
		"stone_deposit":
			return "stone_%d" % (1 if (not reduced_motion and (_anim_frame % 6) == 5) else 0)
		"mine_entrance":
			return "mine_%d" % (0 if reduced_motion else (_anim_frame % 2))
		"expedition_portal":
			return "expedition_portal_%d" % (0 if reduced_motion else (_anim_frame % 8))
		"return_portal":
			return "return_portal_%d" % (0 if reduced_motion else (_anim_frame % 8))
		"monster_portal":
			return "monster_portal_%d" % (0 if reduced_motion else (_anim_frame % 8))
		"campfire":
			return "campfire_%d" % (0 if reduced_motion else (_anim_frame % 4))
		"herb_cauldron":
			return "herb_cauldron_%d" % (0 if reduced_motion else (_anim_frame % 4))
		"training_dummy":
			return "training_dummy_1" if (_flash_timer > 0.0 and not reduced_motion) else "training_dummy_0"
		"anvil":
			return "anvil_1" if _flash_timer > 0.0 else "anvil_0"
		"barrel":
			return "barrel_1" if _flash_timer > 0.0 else "barrel_0"
		_:
			return kind

func _apply_visual() -> void:
	var items: Dictionary = props_meta.get("items", {})
	var key := _item_key()
	if not items.has(key) or sprite == null:
		return
	var entry: Dictionary = items[key]
	var r: Array = entry.rect
	var anchor: Array = entry.anchor
	sprite.region_rect = Rect2(r[0], r[1], r[2], r[3])
	_base_offset = Vector2(-float(anchor[0]), -float(anchor[1]))
	if _shake <= 0.0:
		sprite.position = _base_offset

func set_hover_pointer(world_view_point: Vector2, over_world: bool) -> void:
	var next_hov := false
	if over_world and visible and stage > 0 and sprite != null:
		var local := sprite.to_local(world_view_point)
		# Ignore decorative chimney smoke above the roof; trigger on solid building pixels
		next_hov = local.y >= 16 and sprite.get_rect().has_point(local) and sprite.is_pixel_opaque(local)
	if next_hov != _hovered:
		_hovered = next_hov
		_apply_visual()

func set_tavern_pointer(world_view_point: Vector2, over_world: bool) -> void:
	set_hover_pointer(world_view_point, over_world)

func set_stage(value: int) -> void:
	stage = maxi(0, value)
	_apply_visual()
	pulse_hit()

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	if reduced_motion:
		_anim_frame = 0
		_anim_time = 0.0
		_shake = 0.0
		if sprite != null:
			sprite.position = _base_offset
	_apply_visual()
	queue_redraw()

func trigger_flash(duration := 0.20) -> void:
	_flash_timer = duration
	_apply_visual()

func sync_node_state(node_dict: Dictionary) -> void:
	if node_dict.is_empty():
		return
	var prev_rem := remaining_yield
	remaining_yield = int(node_dict.get("remaining", 0))
	max_yield = maxi(1, int(node_dict.get("max_yield", 1)))
	clears_since_depleted = int(node_dict.get("clears_since_depleted", 0))
	replenish_clears = maxi(1, int(node_dict.get("replenish_clears", 1)))
	if remaining_yield > 0 and prev_rem <= 0:
		hits_left = max_hits
		hits_done = 0
		regrowth_ratio = 0.0
	if sprite != null:
		sprite.modulate = Color.WHITE if remaining_yield > 0 else Color(0.55, 0.58, 0.55, 0.55)
	queue_redraw()

func set_regrowth_ratio(r: float) -> void:
	var clamped := clampf(r, 0.0, 1.0)
	if not is_equal_approx(regrowth_ratio, clamped):
		regrowth_ratio = clamped
		queue_redraw()

func is_harvestable() -> bool:
	return kind in ["oak", "stone_deposit", "mine_entrance"] and remaining_yield > 0

func resource_type() -> String:
	return "wood" if kind == "oak" else ("stone" if kind in ["stone_deposit", "mine_entrance"] else "")

func strike_harvest(required_hits := Balance.NODE_MAX_HITS) -> bool:
	if not is_harvestable():
		return false
	pulse_hit()
	var target_hits := maxi(1, required_hits)
	hits_done += 1
	hits_left = maxi(0, target_hits - hits_done)
	if hits_done >= target_hits:
		hits_done = 0
		hits_left = max_hits
		return true
	return false

func pulse_hit() -> void:
	if not reduced_motion and kind != "tavern":
		_shake = 0.20
		_spark = 0.22
	queue_redraw()

func hit_rect() -> Rect2:
	if sprite == null:
		return Rect2(-16, -24, 32, 24)
	return Rect2(_base_offset, sprite.region_rect.size)

func _frame_period() -> float:
	match kind:
		"cottage": return 0.24 if stage >= 4 else 0.0
		"smithy": return 0.15 if is_lively() else 0.22
		"town_hall": return 0.24
		"barracks": return 0.18 if is_lively() else 0.22
		"medical_camp": return 0.22
		"tavern": return 0.22
		"campfire": return 0.22
		"herb_cauldron": return 0.28
		"mine_entrance": return 0.55
		"expedition_portal": return 0.15
		"return_portal": return 0.15
		"monster_portal": return 0.13
		"oak": return 0.95
		"stone_deposit": return 0.65
		_: return 0.0

func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0:
			_apply_visual()
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		if sprite != null:
			var offset_x := sin(_shake * 55.0) * 1.5 if _shake > 0.0 else 0.0
			sprite.position = _base_offset + Vector2(roundf(offset_x), 0.0)
	if _spark > 0.0:
		_spark = maxf(0.0, _spark - delta)
		queue_redraw()
	var period := _frame_period()
	if period > 0.0 and not reduced_motion:
		if kind in ["smithy", "town_hall", "barracks", "medical_camp", "tavern"] and stage <= 0:
			return
		_anim_time += delta
		if _anim_time >= period:
			_anim_time -= period
			_anim_frame = (_anim_frame + 1) % 24
			_apply_visual()

func _draw() -> void:
	if _spark > 0.0 and not reduced_motion:
		var color := Color("e4bc7b") if kind != "oak" else Color("a8bf6e")
		draw_rect(Rect2(-4, -18, 2, 2), color)
		draw_rect(Rect2(4, -22, 2, 2), color)
		draw_rect(Rect2(1, -14, 1, 2), Color("fff0bc"))
	if kind in ["oak", "stone_deposit", "mine_entrance"]:
		if remaining_yield <= 0:
			if regrowth_ratio > 0.0:
				var rg_w := 18
				draw_rect(Rect2(-9, -4, rg_w, 3), Color(0.10, 0.14, 0.18, 0.88))
				var rg_fill := maxi(1, int(roundf(float(rg_w - 2) * regrowth_ratio)))
				draw_rect(Rect2(-8, -3, rg_fill, 1), Color("7be8ff") if kind == "mine_entrance" else Color("8cf0a4"))
			else:
				# Dungeon-clear replenishment pips (amber = clears remaining; bright green = ready)
				var pip_w := 5
				var total_w := replenish_clears * (pip_w + 2) + 2
				var x0 := -int(total_w / 2)
				draw_rect(Rect2(x0, -5, total_w, 4), Color(0.12, 0.14, 0.18, 0.88))
				for i: int in replenish_clears:
					var filled := i < clears_since_depleted
					draw_rect(Rect2(x0 + 2 + i * (pip_w + 2), -4, pip_w, 2), Color("ffd866") if filled else Color("4a545e"))
		elif remaining_yield < max_yield:
			# Subtle remaining-yield pips while partially harvested
			var bar_w := 18
			draw_rect(Rect2(-9, -4, bar_w, 3), Color(0.12, 0.14, 0.18, 0.78))
			var fill_w := int(roundf(float(bar_w - 2) * float(remaining_yield) / float(max_yield)))
			var bar_col := Color("a8bf6e") if kind == "oak" else (Color("ffd866") if kind == "mine_entrance" else Color("c8d4e0"))
			draw_rect(Rect2(-8, -3, fill_w, 1), bar_col)
