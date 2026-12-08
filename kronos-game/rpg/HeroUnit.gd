extends Node2D
## Auto-moving Soldier hero with melee combos, ranged bow shot, hammer/build swing, and HP bar.
const Actor = preload("res://rpg/SpriteActor.gd")

signal strike_triggered(clip_name: String, facing_dir: float)
signal death_finished

const WALK_SPEED := 56.0
const MELEE_REACH := 25.0

var actor: Actor
var alive := true
var hp := 100
var max_hp := 100
var _attack_cd := 0.0
var _bow_cd := 0.0
var _hurt_lock := 0.0
var _death_timer := -1.0
var _combo := 0
var _action_context := ""

func setup(actor_spec: Dictionary, texture: Texture2D, initial_hp: int, initial_max_hp: int) -> void:
	hp = initial_hp
	max_hp = initial_max_hp
	alive = hp > 0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	actor = Actor.new()
	add_child(actor)
	actor.setup("soldier", actor_spec, texture)
	actor.hit_frame_reached.connect(_on_hit_frame)
	actor.clip_finished.connect(_on_clip_finished)

func sync_hp(current_hp: int, current_max_hp: int) -> void:
	hp = current_hp
	max_hp = current_max_hp
	queue_redraw()

func tick_timers(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_bow_cd = maxf(0.0, _bow_cd - delta)
	if not alive and _death_timer >= 0.0:
		_death_timer -= delta
		if _death_timer <= 0.0:
			_death_timer = -1.0
			death_finished.emit()
		return
	if _hurt_lock > 0.0:
		_hurt_lock = maxf(0.0, _hurt_lock - delta)
		if _hurt_lock <= 0.0 and actor.clip == "hurt":
			actor.play("idle")

func is_busy() -> bool:
	if not alive or _hurt_lock > 0.0:
		return true
	return actor.clip in ["attack01", "attack02", "attack03"] and not actor.is_clip_finished()

func can_melee() -> bool:
	return alive and not is_busy() and _attack_cd <= 0.0

func can_shoot() -> bool:
	return alive and not is_busy() and _bow_cd <= 0.0

func move_toward_x(target_x: float, delta: float, stop_dist := 4.0) -> bool:
	if is_busy():
		return false
	var diff := target_x - position.x
	if absf(diff) <= stop_dist:
		actor.play("idle")
		return true
	actor.set_facing(diff < 0.0)
	position.x = clampf(position.x + signf(diff) * WALK_SPEED * delta, 24.0, 1240.0)
	actor.play("walk")
	return false

func face_x(target_x: float) -> void:
	if absf(target_x - position.x) > 1.0:
		actor.set_facing(target_x < position.x)

func trigger_melee(context := "combat") -> bool:
	if not can_melee():
		return false
	_action_context = context
	_combo = (_combo + 1) % 2
	var clip_name := "attack01" if context != "combat" or _combo == 0 else "attack02"
	actor.play(clip_name, true)
	_attack_cd = 0.72 if context == "combat" else 0.68
	return true

func trigger_bow() -> bool:
	if not can_shoot():
		return false
	_action_context = "ranged"
	actor.play("attack03", true)
	_bow_cd = 4.2
	_attack_cd = 0.75
	return true

func take_hit(knock_dir: float, new_hp: int) -> void:
	if not alive:
		return
	hp = new_hp
	actor.flash_hurt(knock_dir)
	position.x = clampf(position.x + knock_dir * 3.0, 24.0, 1240.0)
	queue_redraw()
	if hp <= 0:
		alive = false
		_death_timer = 0.85
		actor.play("death", true)
	elif not (actor.clip in ["attack01", "attack02", "attack03"] and not actor.is_clip_finished()):
		_hurt_lock = 0.18
		actor.play("hurt", true)

func revive(at_x: float, new_hp: int, new_max_hp: int) -> void:
	alive = true
	hp = new_hp
	max_hp = new_max_hp
	position.x = at_x
	_attack_cd = 0.0
	_bow_cd = 0.0
	_hurt_lock = 0.0
	_death_timer = -1.0
	actor.set_facing(false)
	actor.play("idle", true)
	queue_redraw()

func action_context() -> String:
	return _action_context

func _on_hit_frame(clip_name: String) -> void:
	if alive:
		var dir := -1.0 if actor.facing_left else 1.0
		strike_triggered.emit(clip_name, dir)

func _on_clip_finished(clip_name: String) -> void:
	if alive and clip_name in ["attack01", "attack02", "attack03", "hurt"]:
		actor.play("idle")

func _draw() -> void:
	if not alive or hp >= max_hp:
		return
	var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	draw_rect(Rect2(-11, -30, 22, 4), Color(0.12, 0.13, 0.16, 0.9))
	draw_rect(Rect2(-10, -29, int(roundf(20.0 * ratio)), 2), Color("79b86b") if ratio > 0.35 else Color("e07b42"))
