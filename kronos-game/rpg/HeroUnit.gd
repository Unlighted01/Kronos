extends Node2D
## Role-restricted individual RPG Hero unit (M3-D Phase D1).
## Supports unique char_id, class_id, individual HP/incapacitation, walk_speed, attack_speed_mult,
## and overhead HP bars whenever injured.
const Actor = preload("res://rpg/SpriteActor.gd")
const Balance = preload("res://rpg/RpgBalance.gd")
const Combat = preload("res://rpg/CombatResolver.gd")

signal strike_triggered(clip_name: String, facing_dir: float)
signal death_finished(unit: Node2D)

const DEFAULT_WALK_SPEED := 56.0
const MELEE_REACH := 25.0

var actor: Actor
var char_id := "founder_paladin"
var class_id := "paladin"
var combat_role := "melee"
var show_hp_bar := true
var walk_speed := DEFAULT_WALK_SPEED
var safe_walk_speed := DEFAULT_WALK_SPEED
var attack_speed_mult := 1.0
var reduced_motion := false
var alive := true
var incapacitated := false
var hp := 100
var max_hp := 100
var _attack_cd := 0.0
var _bow_cd := 0.0
var _hurt_lock := 0.0
var _swing_lock_timer := 0.0
var _pending_strike := false
var _pending_strike_timer := 0.0
var _pending_strike_clip := ""
var _death_timer := -1.0
var _combo := 0
var _action_context := ""

func setup(actor_spec: Dictionary, texture: Texture2D, initial_hp: int, initial_max_hp: int, id := "paladin", role := "melee", draw_hp := true, unique_char_id := "") -> void:
	class_id = id
	char_id = unique_char_id if not unique_char_id.is_empty() else ("founder_" + id)
	hp = initial_hp
	max_hp = maxi(1, initial_max_hp)
	combat_role = role
	show_hp_bar = draw_hp
	alive = hp > 0
	incapacitated = not alive
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	actor = Actor.new()
	add_child(actor)
	actor.setup(id, actor_spec, texture)
	# Combat hit scheduling is authoritative in HeroUnit.tick_timers(); SpriteActor follows visually only.
	actor.clip_finished.connect(_on_clip_finished)

func sync_from_character(char_dict: Dictionary, derived_stats: Dictionary) -> void:
	if char_dict.is_empty():
		return
	hp = int(char_dict.get("hp", hp))
	max_hp = maxi(1, int(char_dict.get("max_hp", max_hp)))
	incapacitated = bool(char_dict.get("status", {}).get("incapacitated", false))
	var was_alive := alive
	alive = hp > 0 and not incapacitated
	if not derived_stats.is_empty():
		walk_speed = float(derived_stats.get("walk_speed", DEFAULT_WALK_SPEED))
		safe_walk_speed = float(derived_stats.get("safe_walk_speed", walk_speed))
		set_attack_speed_mult(float(derived_stats.get("attack_speed", 1.0)))
	if alive and not was_alive and actor != null:
		_death_timer = -1.0
		actor.play("idle", true)
	queue_redraw()

func set_visual_equipment(equip_tex: Texture2D, equip_meta: Dictionary, weapon_id: String, offhand_id := "") -> void:
	if actor != null:
		actor.set_equipment(equip_tex, equip_meta, weapon_id, offhand_id)

func set_paperdoll_loadout(back_key: String, armor_key: String, head_key: String, weapon_key: String, offhand_key: String, logical_weapon_id: String, logical_offhand_id := "") -> void:
	if actor != null:
		actor.set_paperdoll_loadout(back_key, armor_key, head_key, weapon_key, offhand_key, logical_weapon_id, logical_offhand_id)

func is_melee_role() -> bool:
	return combat_role == "melee"

func is_ranged_role() -> bool:
	return combat_role == "ranged_bow" or combat_role == "ranged_magic"

func sync_hp(current_hp: int, current_max_hp: int) -> void:
	hp = current_hp
	max_hp = maxi(1, current_max_hp)
	queue_redraw()

func tick_timers(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_bow_cd = maxf(0.0, _bow_cd - delta)
	_swing_lock_timer = maxf(0.0, _swing_lock_timer - delta)
	if not alive:
		_pending_strike = false
		_pending_strike_timer = 0.0
		if _death_timer >= 0.0:
			_death_timer -= delta
			if _death_timer <= 0.0:
				_death_timer = -1.0
				death_finished.emit(self)
		return
	if _hurt_lock > 0.0:
		_hurt_lock = maxf(0.0, _hurt_lock - delta)
		if _hurt_lock <= 0.0 and actor != null and actor.clip == "hurt":
			actor.play("idle")
	if _pending_strike and not incapacitated:
		_pending_strike_timer -= delta
		if _pending_strike_timer <= 0.0:
			_pending_strike = false
			_pending_strike_timer = 0.0
			var clip_to_emit := _pending_strike_clip
			_pending_strike_clip = ""
			var dir := -1.0 if (actor != null and actor.facing_left) else 1.0
			strike_triggered.emit(clip_to_emit, dir)

func is_busy() -> bool:
	return (not alive) or incapacitated or (_hurt_lock > 0.0) or (_swing_lock_timer > 0.0)

func can_melee(context := "combat") -> bool:
	if context == "combat" and not is_melee_role():
		return false
	return alive and not incapacitated and _hurt_lock <= 0.0 and not _pending_strike and _attack_cd <= 0.0

func can_shoot() -> bool:
	if not is_ranged_role():
		return false
	return alive and not incapacitated and _hurt_lock <= 0.0 and not _pending_strike and _bow_cd <= 0.0

func move_toward_x(target_x: float, delta: float, stop_dist := 4.0, speed_override := -1.0) -> bool:
	if is_busy():
		return false
	var diff := target_x - position.x
	if absf(diff) <= stop_dist:
		actor.play("idle")
		return true
	actor.set_facing(diff < 0.0)
	var spd := speed_override if speed_override > 0.0 else walk_speed
	position.x = clampf(position.x + signf(diff) * spd * delta, 24.0, 1560.0)
	actor.play("walk")
	return false

func hit_rect() -> Rect2:
	return Rect2(-10.0, -25.0, 20.0, 26.0)

func face_x(target_x: float) -> void:
	if actor != null and absf(target_x - position.x) > 1.0:
		actor.set_facing(target_x < position.x)

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	if actor != null:
		actor.set_reduced_motion(value)

func cancel_action() -> void:
	_action_context = ""
	_pending_strike = false
	_pending_strike_timer = 0.0
	_pending_strike_clip = ""
	_swing_lock_timer = 0.0
	if actor != null:
		actor.cancel_attack()
		if alive:
			actor.play("idle", true, 1.0)

func trigger_melee(context := "combat") -> bool:
	if not can_melee(context):
		return false
	_action_context = context
	_combo = (_combo + 1) % 2
	var clip_name := "attack01" if context != "combat" or _combo == 0 else "attack02"
	var base_cd := 0.72 if context == "combat" else 0.68
	var speed_scale := Combat.clamp_attack_speed(attack_speed_mult) if context == "combat" else 1.0
	var final_cd := Combat.attack_cooldown(base_cd, speed_scale) if context == "combat" else base_cd
	var clip_dur := actor.clip_base_duration(clip_name) if actor != null else 0.50
	var hit_ratio := actor.clip_hit_ratio(clip_name) if actor != null else 0.333
	var anim_speed := maxf(speed_scale, clip_dur / maxf(0.08, final_cd * 0.92)) if context == "combat" else 1.0
	_attack_cd = final_cd
	_pending_strike = true
	_pending_strike_clip = clip_name
	_pending_strike_timer = clampf((clip_dur / anim_speed) * hit_ratio, 0.02, final_cd * 0.45)
	_swing_lock_timer = minf(final_cd * 0.85, clip_dur / anim_speed)
	if actor != null:
		actor.play(clip_name, true, anim_speed)
	return true

func set_attack_speed_mult(mult: float) -> void:
	attack_speed_mult = Combat.clamp_attack_speed(mult)

func trigger_bow() -> bool:
	if not can_shoot():
		return false
	_action_context = "ranged_magic" if combat_role == "ranged_magic" else "ranged_bow"
	var base_cd := 2.05 if combat_role == "ranged_magic" else 1.55
	var speed_scale := Combat.clamp_attack_speed(attack_speed_mult)
	var final_cd := Combat.attack_cooldown(base_cd, speed_scale)
	var clip_dur := actor.clip_base_duration("attack03") if actor != null else 0.545
	var hit_ratio := actor.clip_hit_ratio("attack03") if actor != null else 0.333
	var anim_speed := maxf(speed_scale, clip_dur / maxf(0.08, final_cd * 0.92))
	_bow_cd = final_cd
	_pending_strike = true
	_pending_strike_clip = "attack03"
	_pending_strike_timer = clampf((clip_dur / anim_speed) * hit_ratio, 0.02, final_cd * 0.45)
	_swing_lock_timer = minf(final_cd * 0.85, clip_dur / anim_speed)
	if actor != null:
		actor.play("attack03", true, anim_speed)
	return true

func trigger_ranged() -> bool:
	return trigger_bow()

func take_hit(knock_dir: float, new_hp: int) -> void:
	if not alive:
		return
	hp = new_hp
	if actor != null:
		actor.flash_hurt(knock_dir)
	position.x = clampf(position.x + knock_dir * 3.0, 24.0, 1560.0)
	queue_redraw()
	if hp <= 0:
		alive = false
		incapacitated = true
		_attack_cd = 0.0
		_bow_cd = 0.0
		_hurt_lock = 0.0
		_swing_lock_timer = 0.0
		_pending_strike = false
		_pending_strike_timer = 0.0
		_pending_strike_clip = ""
		_action_context = ""
		_death_timer = 0.85
		if actor != null:
			actor.cancel_attack()
			actor.play("death", true, 1.0)
	elif not _pending_strike and _swing_lock_timer <= 0.0:
		_hurt_lock = 0.18
		if actor != null:
			actor.play("hurt", true, 1.0)

func revive(at_x: float, new_hp: int, new_max_hp: int, is_incap := false) -> void:
	hp = new_hp
	max_hp = maxi(1, new_max_hp)
	incapacitated = is_incap
	alive = hp > 0 and not incapacitated
	position.x = at_x
	_attack_cd = 0.0
	_bow_cd = 0.0
	_hurt_lock = 0.0
	_swing_lock_timer = 0.0
	_pending_strike = false
	_pending_strike_timer = 0.0
	_pending_strike_clip = ""
	_death_timer = -1.0
	if actor != null:
		actor.set_facing(false)
		actor.play("idle" if alive else "hurt", true)
	queue_redraw()

func action_context() -> String:
	return _action_context

func _on_hit_frame(clip_name: String) -> void:
	if alive and not incapacitated and actor != null:
		var dir := -1.0 if actor.facing_left else 1.0
		strike_triggered.emit(clip_name, dir)

func _on_clip_finished(clip_name: String) -> void:
	if alive and clip_name in ["attack01", "attack02", "attack03", "hurt"]:
		actor.play("idle")

func _draw() -> void:
	if not show_hp_bar:
		return
	if alive and not incapacitated and hp >= max_hp:
		return
	var ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	draw_rect(Rect2(-11, -31, 22, 4), Color(0.10, 0.11, 0.14, 0.92))
	var fill_col := Color("6e747c") if incapacitated else (Color("79b86b") if ratio > 0.35 else Color("e07b42"))
	draw_rect(Rect2(-10, -30, int(roundf(20.0 * ratio)), 2), fill_col)
