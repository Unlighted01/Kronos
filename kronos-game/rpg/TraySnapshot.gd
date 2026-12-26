extends RefCounted
## Main keeps RpgState (including combat RNG and uncommitted settlement).
## Only plain values from the disposable scene graph cross a tray suspension.
const WORLD := [
	"view_mode", "reduced_motion", "camera_mode", "camera_target", "_saved_cam_mode",
	"_saved_cam_target", "camera_x", "ticks", "projectiles", "popups",
	"sparks", "vfx_fx", "_cloud_drift", "_spawn_timer", "_enemy_spawn_serial",
	"_dungeon_clear_id", "_return_id", "_breach_pending", "restart_checkpoint", "_dungeon_queue",
	"_dungeon_hp_mult", "_dungeon_atk_mult", "_dungeon_gold_mult", "_dungeon_spawn_interval", "_dungeon_max_concurrent",
	"_dungeon_elite_slots", "_dungeon_is_boss_stage", "_dungeon_is_outbreak", "_dungeon_boss_name", "_spawned_count",
	"farm_active", "farm_timer", "farm_duration", "_node_regrowth", "combat_timed_mode",
	"combat_duration", "combat_elapsed", "combat_phase", "combat_portal_sealed", "combat_boss_spawned",
	"combat_kills", "_combat_spawn_start", "_combat_spawn_end", "_combat_core_kind", "_combat_sub_kind",
	"_combat_boss_kind", "_combat_elite_times", "_combat_allow_pairs", "_combat_spawns_boss", "_transition_kind",
	"_transition_timer", "_transition_flash", "_pending_region_id", "_pending_stage_index", "_pending_objective",
	"_mp_regen_accum",
]
const HERO := [
	"position", "char_id", "class_id", "combat_role", "show_hp_bar",
	"walk_speed", "safe_walk_speed", "attack_speed_mult", "reduced_motion", "alive",
	"incapacitated", "hp", "max_hp", "mp", "max_mp",
	"holds_line", "shield_hp", "shield_timer", "hp_pot_cd", "mp_pot_cd", "_attack_cd",
	"_bow_cd", "_hurt_lock", "_stagger_icd", "_swing_lock_timer", "_pending_strike",
	"_pending_strike_timer", "_pending_strike_clip", "_death_timer", "_combo", "_work_combo", "_cooldown_credit", "kill_mana_cd", "followup_charge", "_action_context",
]
const ENEMY := [
	"position", "kind", "stats", "weapon_id", "offhand_id",
	"hp", "max_hp", "mp", "max_mp", "is_elite",
	"is_boss", "alive", "patrol_min", "patrol_max", "patrol_dir",
	"_attack_cd", "_hurt_lock", "_kb_icd", "_stagger_icd", "_swing_lock_timer",
	"_pending_strike", "_pending_strike_timer", "_death_timer", "_combo", "_attack_count",
	"_pending_special", "_pending_clip", "last_attack_clip",
	"tactic_index", "tactic_delay", "tactic_target",
]
const ACTOR := [
	"clip", "frame_index", "facing_left", "playback_speed", "reduced_motion",
	"_accum", "_hit_fired", "_finished", "_flash", "_recoil",
]
const PROP := [
	"stage", "reduced_motion", "hits_left", "max_hits", "hits_done",
	"remaining_yield", "max_yield", "clears_since_depleted", "replenish_clears", "respawn_timer",
	"respawn_duration", "regrowth_ratio", "_shake", "_spark", "_anim_time",
	"_anim_frame", "_flash_timer", "_base_offset", "active_state",
]
const BRAIN := [
	"mode", "priority_kind", "active_task", "build_swings", "forge_cycles_left",
	"forge_timer", "forge_cycle_idx", "_last_impact_cycle", "_heal_accums", "_resting_ids",
]
const COORDINATOR := [
	"hero_tasks", "node_reservations", "build_reservations", "_ambient_timer", "_train_cds",
	"_scout_dirs", "_task_switch_counts",
]
const AMBIENT := [
	"weather_mode", "active_weather", "_auto_idx", "_auto_timer", "_auto_duration",
	"_flash_alpha", "_bolt_life", "_bolt_pts", "_critter_cd", "birds",
	"motes", "raindrops", "splashes", "critters",
]

static func _read(source: Object, fields: Array) -> Dictionary:
	var values := {}
	for field in fields:
		values[field] = source.get(field)
	return values.duplicate(true)

static func _apply(target: Object, values: Dictionary) -> void:
	for field in values:
		target.set(field, values[field])

static func _unit(unit: Node2D, fields: Array) -> Dictionary:
	return {"values": _read(unit, fields), "actor": _read(unit.actor, ACTOR),
		"effects": unit.statuses.effects.duplicate(true)}

static func _restore_unit(unit: Node2D, record: Dictionary) -> void:
	_apply(unit, record.values)
	unit.statuses.effects = record.effects.duplicate(true)
	_apply(unit.actor, record.actor)
	unit.actor._align_sprite()
	unit.actor._apply_region()
	unit.queue_redraw()

static func _serial(strip: Node, enemy: Variant) -> int:
	if is_instance_valid(enemy) and enemy in strip.enemies:
		return int(enemy.get_meta("spawn_serial"))
	return -1

static func capture(strip: Node) -> Dictionary:
	var heroes := {}
	for hero in strip.party_members():
		heroes[hero.char_id] = _unit(hero, HERO)
	var enemies := []
	for enemy in strip.enemies:
		var record := _unit(enemy, ENEMY)
		record["serial"] = _serial(strip, enemy)
		record["target"] = enemy._pending_target.char_id if is_instance_valid(enemy._pending_target) else ""
		enemies.append(record)
	var props := {}
	for key in strip.props:
		props[key] = _read(strip.props[key], PROP)
	return {
		"world": _read(strip, WORLD), "heroes": heroes, "enemies": enemies, "props": props,
		"brain": _read(strip.brain, BRAIN), "coordinator": _read(strip.brain.coordinator, COORDINATOR),
		"priority": _serial(strip, strip.brain.priority_enemy), "pending": _serial(strip, strip._pending_enemy),
		"ambient": _read(strip.ambient, AMBIENT), "weather_rng": strip.ambient._rng.state
	}

static func restore(strip: Node, saved: Dictionary) -> void:
	_apply(strip, saved.world)
	_apply(strip.brain, saved.brain)
	_apply(strip.brain.coordinator, saved.coordinator)
	_apply(strip.ambient, saved.ambient)
	strip.ambient._rng.state = saved.weather_rng
	for key in saved.props:
		if strip.props.has(key):
			var prop: Node = strip.props[key]
			_apply(prop, saved.props[key])
			prop._apply_visual()
			prop.queue_redraw()
	for hero in strip.party_members():
		_restore_unit(hero, saved.heroes[hero.char_id])
	var by_serial := {}
	for record in saved.enemies:
		var v: Dictionary = record.values
		var enemy: Node2D = strip._attach_enemy(v.kind, v.stats, v.position.x, v.weapon_id, v.offhand_id, record.serial)
		_restore_unit(enemy, record)
		enemy._pending_target = strip._find_unit_by_id(record.target)
		by_serial[record.serial] = enemy
	strip.brain.priority_enemy = by_serial.get(saved.priority)
	strip._pending_enemy = by_serial.get(saved.pending)
	strip._world_layer.position.x = -roundf(strip.camera_x)
	strip._fx_layer.queue_redraw()
	strip.world_changed.emit()
