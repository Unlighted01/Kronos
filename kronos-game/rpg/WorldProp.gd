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
var respawn_timer := 0.0
var respawn_duration := Balance.NODE_RESPAWN_SECONDS
var _shake := 0.0
var _spark := 0.0
var _anim_time := 0.0
var _anim_frame := 0
var _flash_timer := 0.0
var _base_offset := Vector2.ZERO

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

func _item_key() -> String:
	match kind:
		"cottage":
			return "cottage_%d" % clampi(stage, 0, 4)
		"smithy":
			return "smithy_site" if stage <= 0 else "smithy_%d" % (0 if reduced_motion else (_anim_frame % 6))
		"town_hall":
			return "town_hall_site" if stage <= 0 else "town_hall_%d" % (0 if reduced_motion else (_anim_frame % 4))
		"barracks":
			return "barracks_site" if stage <= 0 else "barracks_%d" % (0 if reduced_motion else (_anim_frame % 4))
		"medical_camp":
			return "medical_camp_site" if stage <= 0 else "medical_camp_%d" % (0 if reduced_motion else (_anim_frame % 4))
		"oak":
			return "oak_%d" % (0 if reduced_motion else (_anim_frame % 2))
		"stone_deposit":
			return "stone_%d" % (1 if (not reduced_motion and (_anim_frame % 6) == 5) else 0)
		"mine_entrance":
			return "mine_%d" % (0 if reduced_motion else (_anim_frame % 2))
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

func is_harvestable() -> bool:
	return kind in ["oak", "stone_deposit"] and respawn_timer <= 0.0

func resource_type() -> String:
	return "wood" if kind == "oak" else "stone" if kind == "stone_deposit" else ""

func strike_harvest() -> bool:
	if not is_harvestable():
		return false
	pulse_hit()
	hits_left -= 1
	if hits_left <= 0:
		respawn_timer = respawn_duration
		hits_left = max_hits
		sprite.modulate = Color(0.55, 0.58, 0.55, 0.55)
		return true
	return false

func pulse_hit() -> void:
	if not reduced_motion:
		_shake = 0.20
		_spark = 0.22
	queue_redraw()

func hit_rect() -> Rect2:
	if sprite == null:
		return Rect2(-16, -24, 32, 24)
	return Rect2(_base_offset, sprite.region_rect.size)

func _frame_period() -> float:
	match kind:
		"smithy": return 0.24
		"town_hall": return 0.34
		"barracks": return 0.26
		"medical_camp": return 0.32
		"campfire": return 0.22
		"herb_cauldron": return 0.28
		"mine_entrance": return 0.55
		"oak": return 0.95
		"stone_deposit": return 0.65
		_: return 0.0

func _process(delta: float) -> void:
	if respawn_timer > 0.0:
		respawn_timer = maxf(0.0, respawn_timer - delta)
		if respawn_timer <= 0.0 and sprite != null:
			sprite.modulate = Color.WHITE
			queue_redraw()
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
		if kind in ["smithy", "town_hall", "barracks", "medical_camp"] and stage <= 0:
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
	if kind in ["oak", "stone_deposit"] and respawn_timer > 0.0:
		var ratio := 1.0 - (respawn_timer / respawn_duration)
		draw_rect(Rect2(-12, -4, 24, 3), Color(0.15, 0.17, 0.2, 0.8))
		draw_rect(Rect2(-11, -3, int(roundf(22.0 * ratio)), 1), Color("95a35c"))
