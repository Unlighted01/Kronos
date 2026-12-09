extends Node2D
## Dungeon raid enemy (Goblin, Orc Raider, Blood Monster, Demon, Demon Overlord Boss).
## Phase D1: targets nearest living active hero, with readable limited backline specials on
## Blood Monster (every 3rd attack fires Blood Bolt at backline) & Demon Boss (Hellfire Shockwave AoE).
const Actor = preload("res://rpg/SpriteActor.gd")
const Combat = preload("res://rpg/CombatResolver.gd")

signal strike_hero(enemy: Node2D, target: Node2D, raw_damage: int, knock_dir: float)
signal special_triggered(enemy: Node2D, special_kind: String, target: Node2D, raw_damage: int)
signal died(enemy: Node2D)

var kind := "goblin"
var stats: Dictionary = {}
var actor: Actor
var weapon_id := ""
var offhand_id := ""
var hp := 26
var max_hp := 26
var alive := true
var patrol_min := 960.0
var patrol_max := 1175.0
var patrol_dir := -1.0
var _attack_cd := 0.0
var _hurt_lock := 0.0
var _swing_lock_timer := 0.0
var _pending_strike := false
var _pending_strike_timer := 0.0
var _death_timer := -1.0
var _combo := 0
var _attack_count := 0
var _pending_target: Node2D
var _pending_special := ""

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
	# Combat hit scheduling is authoritative in EnemyUnit.step_ai(); SpriteActor follows visually only.
	actor.clip_finished.connect(_on_clip_finished)

func set_visual_equipment(equip_tex: Texture2D, equip_meta: Dictionary, new_weapon_id: String, new_offhand_id := "") -> void:
	weapon_id = new_weapon_id
	offhand_id = new_offhand_id
	if actor != null:
		actor.set_equipment(equip_tex, equip_meta, new_weapon_id, new_offhand_id)

func _pick_nearest_living(party: Array) -> Node2D:
	var best: Node2D = null
	var best_d := 1.0e9
	for u: Variant in party:
		if is_instance_valid(u) and u.alive:
			var d := absf(u.position.x - position.x)
			if d < best_d:
				best_d = d
				best = u
	return best

func _pick_farthest_living(party: Array) -> Node2D:
	var best: Node2D = null
	var best_d := -1.0
	for u: Variant in party:
		if is_instance_valid(u) and u.alive:
			var d := absf(u.position.x - position.x)
			if d > best_d:
				best_d = d
				best = u
	return best

func step_ai(delta: float, party: Array) -> void:
	if not alive:
		_pending_strike = false
		_pending_strike_timer = 0.0
		if _death_timer >= 0.0:
			_death_timer -= delta
			if _death_timer <= 0.0:
				died.emit(self)
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_swing_lock_timer = maxf(0.0, _swing_lock_timer - delta)
	if _hurt_lock > 0.0:
		_hurt_lock = maxf(0.0, _hurt_lock - delta)
		if _hurt_lock <= 0.0 and actor != null and actor.clip == "hurt":
			actor.play("idle")
		return
	if _pending_strike:
		_pending_strike_timer -= delta
		if _pending_strike_timer <= 0.0:
			_pending_strike = false
			_pending_strike_timer = 0.0
			_emit_scheduled_strike()
	if _swing_lock_timer > 0.0:
		return

	var target := _pick_nearest_living(party)
	var reach := float(stats.reach)
	var special := str(stats.get("special", ""))

	if target != null and absf(target.position.x - position.x) <= 280.0:
		var dist := target.position.x - position.x
		var abs_dist := absf(dist)
		actor.set_facing(dist < 0.0)

		# Limited backline Blood Bolt every 3rd attack if Blood Monster is within 165px
		if special == "blood_bolt" and _attack_cd <= 0.0 and not _pending_strike and ((_attack_count + 1) % 3 == 0) and abs_dist <= 165.0:
			var back := _pick_farthest_living(party)
			if back != null and absf(back.position.x - position.x) <= 175.0:
				_attack_count += 1
				_pending_target = back
				_pending_special = "blood_bolt"
				actor.set_facing(back.position.x < position.x)
				_schedule_attack("attack02", 1.60)
				return

		if abs_dist <= reach:
			if _attack_cd <= 0.0 and not _pending_strike:
				_attack_count += 1
				_pending_target = target
				if special == "hellfire_wave" and (_attack_count % 3 == 0):
					_pending_special = "hellfire_wave"
					_schedule_attack("attack02", 1.75)
				else:
					_pending_special = ""
					_combo = (_combo + 1) % 2
					_schedule_attack("attack01" if _combo == 0 else "attack02", 1.45)
			else:
				actor.play("idle")
		else:
			position.x = clampf(position.x + signf(dist) * float(stats.speed) * delta, 690.0, 1215.0)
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

func _schedule_attack(clip_name: String, cooldown: float) -> void:
	var clip_dur := actor.clip_base_duration(clip_name) if actor != null else 0.50
	var hit_ratio := actor.clip_hit_ratio(clip_name) if actor != null else 0.333
	_attack_cd = cooldown
	_pending_strike = true
	_pending_strike_timer = clampf(clip_dur * hit_ratio, 0.04, cooldown * 0.45)
	_swing_lock_timer = minf(cooldown * 0.85, clip_dur)
	if actor != null:
		actor.play(clip_name, true, 1.0)

func _emit_scheduled_strike() -> void:
	if not alive:
		return
	if not _pending_special.is_empty():
		var sp := _pending_special
		_pending_special = ""
		special_triggered.emit(self, sp, _pending_target, int(stats.atk))
		return
	var dir := -1.0 if (actor != null and actor.facing_left) else 1.0
	strike_hero.emit(self, _pending_target, int(stats.atk), dir)

func apply_resolved_damage(dealt: int, knock_dir: float) -> int:
	if not alive:
		return 0
	var dmg := maxi(0, dealt)
	hp = maxi(0, hp - dmg)
	if actor != null:
		actor.flash_hurt(knock_dir)
	position.x = clampf(position.x + knock_dir * 4.0, 690.0, 1220.0)
	queue_redraw()
	if hp <= 0:
		alive = false
		_pending_strike = false
		_pending_strike_timer = 0.0
		_swing_lock_timer = 0.0
		_pending_target = null
		_pending_special = ""
		_death_timer = 0.65
		if actor != null:
			actor.cancel_attack()
			actor.play("death", true, 1.0)
	elif dmg > 0:
		var mid_attack := _pending_strike or _swing_lock_timer > 0.0
		var is_boss := kind == "demon_boss"
		if not mid_attack and not is_boss:
			_hurt_lock = 0.24
			if actor != null:
				actor.play("hurt", true, 1.0)
	return dmg

func take_damage(raw: int, knock_dir: float, damage_type := "physical", penetration_pct := 0.0, extra_ctx: Dictionary = {}) -> int:
	if not alive:
		return 0
	var ctx := {
		"raw_override": float(raw),
		"defender_stats": stats,
		"damage_type": damage_type,
		"can_crit": false,
		"armor_pen": penetration_pct if damage_type == "physical" else 0.0,
		"magic_pen": penetration_pct if damage_type == "magic" else 0.0,
		"defender_shield": int(extra_ctx.get("defender_shield", 0)),
		"defender_immune": bool(extra_ctx.get("defender_immune", false)),
		"dmg_taken_mult": float(extra_ctx.get("dmg_taken_mult", 1.0))
	}
	var res: Dictionary = Combat.resolve_hit(ctx)
	return apply_resolved_damage(int(res.final_damage), knock_dir)

func _on_hit_frame(clip_name: String) -> void:
	if not alive or not (clip_name in ["attack01", "attack02"]):
		return
	if not _pending_special.is_empty():
		var sp := _pending_special
		_pending_special = ""
		special_triggered.emit(self, sp, _pending_target, int(stats.atk))
		return
	var dir := -1.0 if actor.facing_left else 1.0
	strike_hero.emit(self, _pending_target, int(stats.atk), dir)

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
