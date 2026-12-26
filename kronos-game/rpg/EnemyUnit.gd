extends Node2D
## Dungeon raid enemy (Goblin, Orc Raider, Blood Monster, Demon, Demon Overlord Boss).
## Phase D1: targets nearest living active hero, with readable limited backline specials on
## Blood Monster (every 3rd attack fires Blood Bolt at backline) & Demon Boss (Hellfire Shockwave AoE).
const Balance = preload("res://rpg/RpgBalance.gd")
const Actor = preload("res://rpg/SpriteActor.gd")
const Combat = preload("res://rpg/CombatResolver.gd")
const Statuses = preload("res://rpg/StatusSystem.gd")

signal damage_resolved(before: int, after: int, maximum: int)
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
var mp := 0
var max_mp := 80
var is_elite := false
var is_boss := false
var alive := true
var patrol_min := 960.0
var patrol_max := 1175.0
var patrol_dir := -1.0
var _attack_cd := 0.0
var _hurt_lock := 0.0
var _kb_icd := 0.0
var _stagger_icd := 0.0
var _swing_lock_timer := 0.0
var _pending_strike := false
var _pending_strike_timer := 0.0
var _death_timer := -1.0
var _combo := 0
var _attack_count := 0
var _pending_target: Node2D
var _pending_special := ""
var _pending_clip := "attack01"
var last_attack_clip := "attack01"
var statuses: Statuses = Statuses.new()

# These counters are independent of ordinary attacks. Only plain data crosses tray suspension.
var tactic_index := 0
var tactic_delay := 0.0
var tactic_target := ""
const TACTIC_REACH := 175.0
const ELITE_TACTICS := {"goblin": "SCOUT", "orc": "BANNER", "blood_monster": "HEX", "demon": "SUNDER"}
const BOSS_TACTICS := {
	"goblin": ["HUNT", "AMBUSH"], "orc": ["RALLY", "CRUSH"],
	"blood_monster": ["CURSE", "DRAIN"], "demon_boss": ["BREAK", "INFERNO"]
}

func next_tactic() -> String:
	if is_boss:
		var phases: Array = BOSS_TACTICS.get(kind, [])
		return phases[tactic_index] if tactic_index < phases.size() else ""
	return ELITE_TACTICS.get(kind, "") if is_elite and tactic_index == 0 else ""

func tactic_due() -> bool:
	if not alive or hp <= 0 or tactic_target != "" or tactic_delay > 0.0:
		return false
	if is_boss:
		return tactic_index < 2 and hp * 100 <= max_hp * (70 if tactic_index == 0 else 35)
	return is_elite and tactic_index == 0


func setup(enemy_kind: String, enemy_stats: Dictionary, actor_spec: Dictionary, texture: Texture2D) -> void:
	kind = enemy_kind
	stats = enemy_stats.duplicate(true)
	max_hp = int(stats.max_hp)
	hp = max_hp
	max_mp = maxi(1, int(stats.get("max_mp", 80)))
	mp = 0
	is_elite = bool(stats.get("is_elite", false))
	is_boss = bool(stats.get("is_boss", false))
	statuses.configure_enemy(kind, is_elite, is_boss)
	alive = true
	queue_redraw()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var actor_key := str(stats.get("actor", kind))
	actor = Actor.new()
	add_child(actor)
	actor.setup(actor_key, actor_spec, texture)
	actor.set_facing(true)
	if actor.is_paperdoll_6layer():
		actor.set_paperdoll_loadout(actor_key, actor_key, actor_key, actor_key, "", weapon_id, offhand_id, actor_key, actor_key, actor_key)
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
		if actor.is_paperdoll_6layer():
			var actor_key := str(stats.get("actor", kind))
			actor.set_paperdoll_loadout(actor_key, actor_key, actor_key, actor_key, "", new_weapon_id, new_offhand_id, actor_key, actor_key, actor_key)
		else:
			actor.set_equipment(equip_tex, equip_meta, new_weapon_id, new_offhand_id)

func _pick_nearest_living(party: Array, max_distance := INF) -> Node2D:
	var best: Node2D = null
	var best_score := 1.0e9
	for u: Variant in party:
		if is_instance_valid(u) and u.alive and not u.incapacitated:
			var d := absf(u.position.x - position.x)
			if d > max_distance:
				continue
			var threat_bias := -28.0 if str(u.class_id) == "paladin" or u.holds_line else 0.0
			var score := d + threat_bias
			if score < best_score:
				best_score = score
				best = u
	return best

func _pick_farthest_living(party: Array) -> Node2D:
	var best: Node2D = null
	var best_d := -1.0
	for u: Variant in party:
		if is_instance_valid(u) and u.alive and not u.incapacitated:
			var d := absf(u.position.x - position.x)
			if d <= TACTIC_REACH and d > best_d:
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
	_kb_icd = maxf(0.0, _kb_icd - delta)
	_stagger_icd = maxf(0.0, _stagger_icd - delta)
	if _hurt_lock > 0.0:
		_hurt_lock = maxf(0.0, _hurt_lock - delta)
		if _hurt_lock <= 0.0 and actor != null and actor.clip == "hurt":
			actor.play(_idle_clip_name())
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

		# Limited backline Blood Bolt / Sanguine Wave every 3rd attack if Blood Fiend is within 165px
		if special == "blood_bolt" and _attack_cd <= 0.0 and not _pending_strike and ((_attack_count + 1) % 3 == 0) and abs_dist <= 165.0:
			var back := _pick_farthest_living(party)
			if back != null:
				_attack_count += 1
				_pending_target = back
				var use_wave := (_attack_count % 6 == 0)
				_pending_special = "sanguine_wave" if use_wave else "blood_bolt"
				actor.set_facing(back.position.x < position.x)
				mp = 0
				queue_redraw()
				_schedule_attack("attack04" if use_wave else "attack02", Balance.BLOOD_BOLT_CD)
				return

		if abs_dist <= reach:
			if _attack_cd <= 0.0 and not _pending_strike:
				_attack_count += 1
				_pending_target = target
				if special == "hellfire_wave" and (_attack_count % 3 == 0):
					var use_cataclysm := (_attack_count % 6 == 0)
					_pending_special = "cataclysm_orb" if use_cataclysm else "hellfire_wave"
					mp = 0
					queue_redraw()
					_schedule_attack("attack04" if use_cataclysm else "attack03", Balance.HELLFIRE_CD)
				else:
					_pending_special = ""
					var combo_clips := ["attack01", "attack02", "attack03", "attack04"]
					var mclip: String = combo_clips[_combo % 4]
					_combo = (_combo + 1) % 4
					if mclip == "attack04":
						mp = 0
					else:
						mp = mini(max_mp, mp + maxi(1, int(roundf(float(max_mp) / 3.0))))
					queue_redraw()
					_schedule_attack(mclip, Balance.ENEMY_FINISHER_CD if mclip == "attack04" else Balance.ENEMY_BASIC_CD)
			else:
				if actor.clip != "healed":
					actor.play(_idle_clip_name())
		else:
			position.x = clampf(move_toward(position.x, target.position.x, float(stats.speed) * delta), Balance.COMBAT_LEFT_X, Balance.COMBAT_RIGHT_X)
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
	_pending_clip = clip_name
	var clip_dur := actor.clip_base_duration(clip_name) if actor != null else 0.50
	var hit_ratio := actor.clip_hit_ratio(clip_name) if actor != null else 0.333
	var spd_mult := statuses.attack_speed_mult()
	var adj_cd := cooldown / maxf(0.45, spd_mult)
	_attack_cd = adj_cd
	_pending_strike = true
	_pending_strike_timer = clampf(clip_dur * hit_ratio, 0.04, adj_cd * 0.45)
	_swing_lock_timer = minf(adj_cd * 0.85, clip_dur)
	if actor != null:
		actor.play(clip_name, true, 1.0)

func _emit_scheduled_strike() -> void:
	if not alive:
		return
	last_attack_clip = _pending_clip
	if not _pending_special.is_empty():
		var sp := _pending_special
		_pending_special = ""
		special_triggered.emit(self, sp, _pending_target, int(stats.atk))
		return
	var dir := -1.0 if (actor != null and actor.facing_left) else 1.0
	var scaled := maxi(1, int(roundf(float(stats.atk) * Combat.mob_combo_coeff(_pending_clip))))
	strike_hero.emit(self, _pending_target, scaled, dir)

func strike_pushback_px() -> float:
	var is_fin := last_attack_clip == "attack04"
	if kind == "demon_boss" or is_boss:
		return 16.0 if is_fin else 7.0
	if kind == "orc" or kind == "demon":
		return 13.0 if is_fin else 5.5
	return 9.0 if is_fin else 3.5

func apply_resolved_damage(dealt: int, knock_dir: float, heavy_hit := false) -> int:
	if not alive:
		return 0
	var dmg := maxi(0, dealt)
	var before := hp
	hp = maxi(0, hp - dmg)
	damage_resolved.emit(before, hp, max_hp)
	var has_poise := kind in ["orc", "demon", "demon_boss"] or is_boss
	if dmg > 0 and actor != null:
		actor.flash_hurt(knock_dir)
	if dmg > 0 and heavy_hit and not is_zero_approx(knock_dir) and _kb_icd <= 0.0:
		var push := 2.5 if has_poise else 4.5
		position.x = clampf(position.x + knock_dir * push, Balance.COMBAT_LEFT_X, Balance.COMBAT_RIGHT_X)
		_kb_icd = 0.85
	queue_redraw()
	if hp <= 0:
		alive = false
		tactic_target = ""
		tactic_delay = 0.0
		mp = 0
		statuses.clear_all()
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
		mp = mini(max_mp, mp + 6)
		var mid_attack := _pending_strike or _swing_lock_timer > 0.0
		if heavy_hit and not mid_attack and not has_poise and _stagger_icd <= 0.0:
			_hurt_lock = 0.10
			_stagger_icd = 1.40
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
		"flat_shred": statuses.shred_for(damage_type) + float(extra_ctx.get("flat_shred", 0.0)),
		"dmg_taken_mult": float(extra_ctx.get("dmg_taken_mult", statuses.direct_multiplier()))
	}
	var res: Dictionary = Combat.resolve_hit(ctx)
	return apply_resolved_damage(int(res.final_damage), knock_dir, false)

func _idle_clip_name() -> String:
	if alive and float(hp) < float(maxi(1, max_hp)) * 0.35:
		return "damaged"
	return "idle"

func play_healed() -> void:
	if alive and actor != null and _hurt_lock <= 0.0 and not _pending_strike:
		actor.play("healed", true, 1.0)

func _on_hit_frame(clip_name: String) -> void:
	if not alive or not (clip_name in ["attack01", "attack02", "attack03", "attack04"]):
		return
	if not _pending_special.is_empty():
		var sp := _pending_special
		_pending_special = ""
		special_triggered.emit(self, sp, _pending_target, int(stats.atk))
		return
	var dir := -1.0 if actor.facing_left else 1.0
	var scaled := maxi(1, int(roundf(float(stats.atk) * Combat.mob_combo_coeff(clip_name))))
	strike_hero.emit(self, _pending_target, scaled, dir)

func _on_clip_finished(clip_name: String) -> void:
	if alive and clip_name in ["attack01", "attack02", "attack03", "attack04", "hurt", "healed"]:
		actor.play(_idle_clip_name())

func hit_rect() -> Rect2:
	return Rect2(-14, -26, 28, 28)

func _draw() -> void:
	if not alive:
		return
	var pips: Array[Color] = statuses.badge_colors()
	if not pips.is_empty():
		var px0 := -int((pips.size() * 4 - 1) / 2)
		for pi: int in pips.size():
			draw_rect(Rect2(px0 + pi * 4, -38, 3, 3), pips[pi])
	var hp_ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	var mp_ratio := clampf(float(mp) / float(maxi(1, max_mp)), 0.0, 1.0)
	draw_rect(Rect2(-11, -33, 22, 6), Color(0.10, 0.11, 0.14, 0.92))
	if is_boss:
		draw_rect(Rect2(-12, -34, 24, 8), Color("ff6b81"), false, 1)
	elif is_elite:
		draw_rect(Rect2(-12, -34, 24, 8), Color("ffd866"), false, 1)
	draw_rect(Rect2(-10, -32, int(roundf(20.0 * hp_ratio)), 2), Color("d94f4f"))
	draw_rect(Rect2(-10, -29, int(roundf(20.0 * mp_ratio)), 1), Color("a878ff"))
