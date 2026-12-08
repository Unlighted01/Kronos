extends Node2D
## Dungeon raid enemy (Goblin, Orc Raider, Blood Monster, Demon) with melee combat & clean visual scaling.
const Actor = preload("res://rpg/SpriteActor.gd")

signal strike_hero(enemy: Node2D, raw_damage: int, knock_dir: float)
signal died(enemy: Node2D)

var kind := "goblin"
var stats: Dictionary = {}
var actor: Actor
var hp := 26
var max_hp := 26
var alive := true
var patrol_min := 960.0
var patrol_max := 1175.0
var patrol_dir := -1.0
var _attack_cd := 0.0
var _hurt_lock := 0.0
var _death_timer := -1.0
var _combo := 0

func setup(enemy_kind: String, enemy_stats: Dictionary, actor_spec: Dictionary, texture: Texture2D) -> void:
	kind = enemy_kind
	stats = enemy_stats.duplicate(true)
	max_hp = int(stats.max_hp)
	hp = max_hp
	alive = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	actor = Actor.new()
	add_child(actor)
	actor.setup(kind, actor_spec, texture)
	actor.set_facing(true)
	if stats.has("tint") and stats.tint is Color:
		actor.modulate = stats.tint
	var sc := float(stats.get("scale", 1.0))
	if sc != 1.0:
		actor.scale = Vector2(sc, sc)
	actor.hit_frame_reached.connect(_on_hit_frame)
	actor.clip_finished.connect(_on_clip_finished)

func step_ai(delta: float, hero_x: float, hero_alive: bool) -> void:
	if not alive:
		if _death_timer >= 0.0:
			_death_timer -= delta
			if _death_timer <= 0.0:
				died.emit(self)
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	if _hurt_lock > 0.0:
		_hurt_lock = maxf(0.0, _hurt_lock - delta)
		if _hurt_lock <= 0.0 and actor.clip == "hurt":
			actor.play("idle")
		return
	if actor.clip in ["attack01", "attack02"] and not actor.is_clip_finished():
		return

	var dist := hero_x - position.x
	var abs_dist := absf(dist)
	var reach := float(stats.reach)
	# During Dungeon raids, enemies actively march from the Mine toward the Hero
	if hero_alive and abs_dist <= 260.0:
		actor.set_facing(dist < 0.0)
		if abs_dist <= reach:
			if _attack_cd <= 0.0:
				_combo = (_combo + 1) % 2
				actor.play("attack01" if _combo == 0 else "attack02", true)
				_attack_cd = 1.45
			else:
				actor.play("idle")
		else:
			position.x = clampf(position.x + signf(dist) * float(stats.speed) * delta, 640.0, 1215.0)
			actor.play("walk")
	else:
		position.x += patrol_dir * (float(stats.speed) * 0.72) * delta
		if position.x <= patrol_min:
			position.x = patrol_min
			patrol_dir = 1.0
		elif position.x >= patrol_max:
			position.x = patrol_max
			patrol_dir = -1.0
		actor.set_facing(patrol_dir < 0.0)
		actor.play("walk")

func take_damage(raw: int, knock_dir: float) -> int:
	if not alive:
		return 0
	var dealt := maxi(1, raw - int(stats.def))
	hp = maxi(0, hp - dealt)
	actor.flash_hurt(knock_dir)
	position.x = clampf(position.x + knock_dir * 4.0, 640.0, 1220.0)
	queue_redraw()
	if hp <= 0:
		alive = false
		_death_timer = 0.65
		actor.play("death", true)
	else:
		_hurt_lock = 0.24
		actor.play("hurt", true)
	return dealt

func _on_hit_frame(clip_name: String) -> void:
	if alive and clip_name in ["attack01", "attack02"]:
		var dir := -1.0 if actor.facing_left else 1.0
		strike_hero.emit(self, int(stats.atk), dir)

func _on_clip_finished(clip_name: String) -> void:
	if alive and clip_name in ["attack01", "attack02", "hurt"]:
		actor.play("idle")

func hit_rect() -> Rect2:
	return Rect2(-14, -26, 28, 28)

func _draw() -> void:
	if not alive or hp >= max_hp:
		return
	var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	draw_rect(Rect2(-10, -29, 20, 4), Color(0.12, 0.13, 0.16, 0.9))
	draw_rect(Rect2(-9, -28, int(roundf(18.0 * ratio)), 2), Color("d94f4f"))
