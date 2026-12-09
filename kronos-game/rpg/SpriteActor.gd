extends Node2D
## Ground-aligned sprite sheet animator with hit-frame signals, hurt recoil,
## supporting BOTH:
##  1. Legacy 100x100 socket paper-doll mode (mobs: weapon/offhand tracked via per-frame sockets)
##  2. Sculpted 64x56 6-layer paper-doll mode (heroes: back -> base -> armor -> head -> weapon -> offhand
##     composited from the single heroes.png atlas with zero extra ContentCatalog slots).
signal hit_frame_reached(clip_name: String)
signal clip_finished(clip_name: String)

var actor_id := "soldier"
var spec: Dictionary = {}
var _is_paperdoll6 := false
var sprite: Sprite2D
var back_sprite: Sprite2D
var armor_sprite: Sprite2D
var head_sprite: Sprite2D
var weapon_sprite: Sprite2D
var offhand_sprite: Sprite2D
var equip_meta: Dictionary = {}
var weapon_id := ""
var offhand_id := ""
var _pd_rows := {"back": -1, "armor": -1, "head": -1, "weapon": -1, "offhand": -1}
var clip := "idle"
var frame_index := 0
var facing_left := false
var playback_speed := 1.0
var reduced_motion := false
var _accum := 0.0
var _hit_fired := false
var _finished := false
var _flash := 0.0
var _recoil := 0.0

func _make_layer(z_ord: int, start_visible := false) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.region_enabled = true
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.z_index = z_ord
	s.visible = start_visible
	add_child(s)
	return s

func setup(id: String, actor_spec: Dictionary, texture: Texture2D) -> void:
	actor_id = id
	spec = actor_spec
	_is_paperdoll6 = str(spec.get("mode", "")) == "paperdoll_6layer"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if back_sprite == null:
		back_sprite = _make_layer(-1, false)
	if sprite == null:
		sprite = _make_layer(0, true)
	if armor_sprite == null:
		armor_sprite = _make_layer(1, false)
	if head_sprite == null:
		head_sprite = _make_layer(2, false)
	if weapon_sprite == null:
		weapon_sprite = _make_layer(3 if _is_paperdoll6 else 1, false)
	if offhand_sprite == null:
		offhand_sprite = _make_layer(4 if _is_paperdoll6 else 1, false)
	weapon_sprite.z_index = 3 if _is_paperdoll6 else 1
	offhand_sprite.z_index = 4 if _is_paperdoll6 else 1
	sprite.texture = texture
	if _is_paperdoll6:
		back_sprite.texture = texture
		armor_sprite.texture = texture
		head_sprite.texture = texture
		weapon_sprite.texture = texture
		offhand_sprite.texture = texture
	else:
		back_sprite.visible = false
		armor_sprite.visible = false
		head_sprite.visible = false
	_align_sprite()
	play("idle", true)

func is_paperdoll_6layer() -> bool:
	return _is_paperdoll6

func set_paperdoll_loadout(back_key: String, armor_key: String, head_key: String, weapon_key: String, offhand_key: String, logical_weapon_id: String, logical_offhand_id := "") -> void:
	weapon_id = logical_weapon_id
	offhand_id = logical_offhand_id
	if not _is_paperdoll6:
		return
	var rows: Dictionary = spec.get("rows", {})
	_pd_rows["back"] = int(rows.get("back:" + back_key, -1)) if not back_key.is_empty() else -1
	_pd_rows["armor"] = int(rows.get("armor:" + armor_key, -1)) if not armor_key.is_empty() else -1
	_pd_rows["head"] = int(rows.get("head:" + head_key, -1)) if not head_key.is_empty() else -1
	_pd_rows["weapon"] = int(rows.get("weapon:" + weapon_key, -1)) if not weapon_key.is_empty() else -1
	_pd_rows["offhand"] = int(rows.get("offhand:" + offhand_key, -1)) if not offhand_key.is_empty() else -1
	_apply_region()

func set_equipment(equip_tex: Texture2D, equipment_manifest: Dictionary, new_weapon_id: String, new_offhand_id := "") -> void:
	equip_meta = equipment_manifest
	weapon_id = new_weapon_id
	offhand_id = new_offhand_id
	if _is_paperdoll6:
		return
	if weapon_sprite != null:
		weapon_sprite.texture = equip_tex
	if offhand_sprite != null:
		offhand_sprite.texture = equip_tex
	_sync_equipment_layers()

func get_weapon_id() -> String:
	return weapon_id

func get_offhand_id() -> String:
	return offhand_id

func set_facing(left: bool) -> void:
	if facing_left == left:
		return
	facing_left = left
	_align_sprite()

func _align_sprite() -> void:
	if sprite == null or spec.is_empty():
		return
	var cell: Array = spec.cell
	var cell_w := float(cell[0])
	var center_x := float(spec.center_x)
	var foot_y := float(spec.foot_y)
	var base_x := -(cell_w - center_x) if facing_left else -center_x
	var aligned_pos := Vector2(roundf(base_x + _recoil), -foot_y)
	sprite.flip_h = facing_left
	sprite.position = aligned_pos
	if _is_paperdoll6:
		for layer: Sprite2D in [back_sprite, armor_sprite, head_sprite, weapon_sprite, offhand_sprite]:
			if layer != null:
				layer.flip_h = facing_left
				layer.position = aligned_pos
	else:
		_sync_equipment_layers()

func _sync_equipment_layers() -> void:
	if _is_paperdoll6:
		return
	if weapon_sprite == null or offhand_sprite == null:
		return
	var clips: Dictionary = spec.get("clips", {})
	if not clips.has(clip):
		weapon_sprite.visible = false
		offhand_sprite.visible = false
		return
	var info: Dictionary = clips[clip]
	var sockets: Array = info.get("sockets", [])
	if frame_index < 0 or frame_index >= sockets.size():
		weapon_sprite.visible = false
		offhand_sprite.visible = false
		return
	var sock: Dictionary = sockets[frame_index]
	_apply_equip_layer(weapon_sprite, weapon_id, sock.get("w", []), "rest")
	_apply_equip_layer(offhand_sprite, offhand_id, sock.get("o", []), "idle")

func _apply_equip_layer(layer: Sprite2D, item_id: String, slot_sock: Array, fallback_pose: String) -> void:
	if item_id.is_empty() or layer.texture == null or slot_sock.size() < 3:
		layer.visible = false
		return
	var pose := str(slot_sock[0])
	if pose.is_empty():
		layer.visible = false
		return
	var items: Dictionary = equip_meta.get("items", {})
	if not items.has(item_id):
		layer.visible = false
		return
	var poses: Dictionary = items[item_id].get("poses", {})
	var pmeta: Dictionary = poses.get(pose, poses.get(fallback_pose, {}))
	if pmeta.is_empty():
		layer.visible = false
		return
	var r: Array = pmeta.get("rect", [0, 0, 0, 0])
	var a: Array = pmeta.get("anchor", [0, 0])
	var rw := float(r[2])
	var rh := float(r[3])
	if rw <= 0.0 or rh <= 0.0:
		layer.visible = false
		return
	var sx := float(slot_sock[1])
	var sy := float(slot_sock[2])
	var ax := float(a[0])
	var ay := float(a[1])
	layer.region_rect = Rect2(float(r[0]), float(r[1]), rw, rh)
	layer.flip_h = facing_left
	var px := (-sx - (rw - ax)) if facing_left else (sx - ax)
	layer.position = Vector2(roundf(px + _recoil), roundf(sy - ay))
	layer.visible = true

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	if reduced_motion:
		_flash = 0.0
		_recoil = 0.0
		_align_sprite()
		for layer: Sprite2D in [sprite, back_sprite, armor_sprite, head_sprite, weapon_sprite, offhand_sprite]:
			if layer != null:
				layer.modulate = Color.WHITE

func cancel_attack() -> void:
	if clip in ["attack01", "attack02", "attack03"]:
		_hit_fired = true
		_finished = true
		playback_speed = 1.0

func play(name: String, force := false, speed_scale := 1.0) -> bool:
	var clips: Dictionary = spec.get("clips", {})
	if not clips.has(name):
		return false
	var target_speed := clampf(speed_scale, 0.50, 3.0) if name in ["attack01", "attack02", "attack03"] else 1.0
	if clip == name and not force and not _finished:
		playback_speed = target_speed
		return true
	clip = name
	playback_speed = target_speed
	frame_index = 0
	_accum = 0.0
	_hit_fired = false
	_finished = false
	_apply_region()
	return true

func clip_base_duration(name: String) -> float:
	var clips: Dictionary = spec.get("clips", {})
	if not clips.has(name):
		return 0.50
	var info: Dictionary = clips[name]
	var fps := maxf(1.0, float(info.get("fps", 12.0)))
	var frames := maxi(1, int(info.get("frames", 1)))
	return float(frames) / fps

func clip_hit_ratio(name: String) -> float:
	var clips: Dictionary = spec.get("clips", {})
	if not clips.has(name):
		return 0.333
	var info: Dictionary = clips[name]
	var frames := maxi(1, int(info.get("frames", 6)))
	var hit_frame := int(info.get("hit_frame", 2))
	if hit_frame < 0:
		return 0.333
	return clampf(float(hit_frame) / float(frames), 0.10, 0.75)

func is_clip_finished() -> bool:
	return _finished

func flash_hurt(knock_dir: float) -> void:
	if reduced_motion:
		return
	_flash = 0.14
	_recoil = knock_dir * 4.0
	_align_sprite()

func _apply_region() -> void:
	if sprite == null or spec.is_empty():
		return
	var clips: Dictionary = spec.get("clips", {})
	if not clips.has(clip):
		return
	var info: Dictionary = clips[clip]
	var cell: Array = spec.cell
	var w := int(cell[0])
	var h := int(cell[1])
	if _is_paperdoll6:
		var col := int(info.get("col_start", 0)) + frame_index
		var base_row := int(spec.get("base_row", 0))
		sprite.region_rect = Rect2(col * w, base_row * h, w, h)
		_apply_pd_layer(back_sprite, int(_pd_rows["back"]), col, w, h)
		_apply_pd_layer(armor_sprite, int(_pd_rows["armor"]), col, w, h)
		_apply_pd_layer(head_sprite, int(_pd_rows["head"]), col, w, h)
		_apply_pd_layer(weapon_sprite, int(_pd_rows["weapon"]), col, w, h)
		_apply_pd_layer(offhand_sprite, int(_pd_rows["offhand"]), col, w, h)
		return
	sprite.region_rect = Rect2(frame_index * w, int(info.row) * h, w, h)
	_sync_equipment_layers()

func _apply_pd_layer(layer: Sprite2D, row_idx: int, col: int, w: int, h: int) -> void:
	if layer == null:
		return
	if row_idx < 0:
		layer.visible = false
		return
	layer.region_rect = Rect2(col * w, row_idx * h, w, h)
	layer.visible = true

func _process(delta: float) -> void:
	if spec.is_empty() or sprite == null:
		return
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		var mod := Color(1.7, 0.85, 0.85) if _flash > 0.0 else Color.WHITE
		for layer: Sprite2D in [sprite, back_sprite, armor_sprite, head_sprite, weapon_sprite, offhand_sprite]:
			if layer != null:
				layer.modulate = mod
	if absf(_recoil) > 0.05:
		_recoil = move_toward(_recoil, 0.0, delta * 28.0)
		_align_sprite()
	var clips: Dictionary = spec.get("clips", {})
	if not clips.has(clip) or _finished:
		return
	var active_clip := clip
	var info: Dictionary = clips[active_clip]
	var is_attack_clip := active_clip in ["attack01", "attack02", "attack03"]
	var speed_mult := playback_speed if is_attack_clip else 1.0
	var fps := maxf(1.0, float(info.fps) * speed_mult)
	var frames := maxi(1, int(info.frames))
	var step := 1.0 / fps
	_accum += delta
	while _accum >= step:
		_accum -= step
		if clip != active_clip or _finished:
			break
		var hit_frame := int(info.get("hit_frame", -1))
		if hit_frame >= 0 and not _hit_fired and frame_index == hit_frame:
			_hit_fired = true
			hit_frame_reached.emit(active_clip)
			if clip != active_clip or _finished:
				break
		if frame_index + 1 < frames:
			frame_index += 1
			# Reduced-motion preserves exact logical hit/finish timing (100% DPS parity)
			# while displaying calm key poses (start, hit_frame, end) for rapid attack clips.
			if not reduced_motion or not is_attack_clip or frame_index == hit_frame or frame_index == frames - 1:
				_apply_region()
			if hit_frame >= 0 and not _hit_fired and frame_index == hit_frame:
				_hit_fired = true
				hit_frame_reached.emit(active_clip)
				if clip != active_clip or _finished:
					break
		elif bool(info.loop):
			frame_index = 0
			_apply_region()
		else:
			_finished = true
			playback_speed = 1.0
			clip_finished.emit(active_clip)
			break
