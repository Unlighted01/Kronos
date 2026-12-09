extends Node2D
## Ground-aligned 100x100 sprite sheet animator with hit-frame signals, hurt recoil,
## and modular paper-doll weapon/offhand layers tracked via per-frame sockets.
signal hit_frame_reached(clip_name: String)
signal clip_finished(clip_name: String)

var actor_id := "soldier"
var spec: Dictionary = {}
var sprite: Sprite2D
var weapon_sprite: Sprite2D
var offhand_sprite: Sprite2D
var equip_meta: Dictionary = {}
var weapon_id := ""
var offhand_id := ""
var clip := "idle"
var frame_index := 0
var facing_left := false
var _accum := 0.0
var _hit_fired := false
var _finished := false
var _flash := 0.0
var _recoil := 0.0

func setup(id: String, actor_spec: Dictionary, texture: Texture2D) -> void:
	actor_id = id
	spec = actor_spec
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.centered = false
		sprite.region_enabled = true
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.z_index = 0
		add_child(sprite)
	if offhand_sprite == null:
		offhand_sprite = Sprite2D.new()
		offhand_sprite.centered = false
		offhand_sprite.region_enabled = true
		offhand_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		offhand_sprite.z_index = 1
		offhand_sprite.visible = false
		add_child(offhand_sprite)
	if weapon_sprite == null:
		weapon_sprite = Sprite2D.new()
		weapon_sprite.centered = false
		weapon_sprite.region_enabled = true
		weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		weapon_sprite.z_index = 1
		weapon_sprite.visible = false
		add_child(weapon_sprite)
	sprite.texture = texture
	_align_sprite()
	play("idle", true)

func set_equipment(equip_tex: Texture2D, equipment_manifest: Dictionary, new_weapon_id: String, new_offhand_id := "") -> void:
	equip_meta = equipment_manifest
	weapon_id = new_weapon_id
	offhand_id = new_offhand_id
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
	sprite.flip_h = facing_left
	var base_x := -(cell_w - center_x) if facing_left else -center_x
	sprite.position = Vector2(roundf(base_x + _recoil), -foot_y)
	_sync_equipment_layers()

func _sync_equipment_layers() -> void:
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

func play(name: String, force := false) -> bool:
	var clips: Dictionary = spec.get("clips", {})
	if not clips.has(name):
		return false
	if clip == name and not force and not _finished:
		return true
	clip = name
	frame_index = 0
	_accum = 0.0
	_hit_fired = false
	_finished = false
	_apply_region()
	return true

func is_clip_finished() -> bool:
	return _finished

func flash_hurt(knock_dir: float) -> void:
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
	sprite.region_rect = Rect2(frame_index * w, int(info.row) * h, w, h)
	_sync_equipment_layers()

func _process(delta: float) -> void:
	if spec.is_empty() or sprite == null:
		return
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		var mod := Color(1.7, 0.85, 0.85) if _flash > 0.0 else Color.WHITE
		sprite.modulate = mod
		if weapon_sprite != null:
			weapon_sprite.modulate = mod
		if offhand_sprite != null:
			offhand_sprite.modulate = mod
	if absf(_recoil) > 0.05:
		_recoil = move_toward(_recoil, 0.0, delta * 28.0)
		_align_sprite()
	var clips: Dictionary = spec.get("clips", {})
	if not clips.has(clip) or _finished:
		return
	var info: Dictionary = clips[clip]
	var fps := maxf(1.0, float(info.fps))
	var frames := maxi(1, int(info.frames))
	var step := 1.0 / fps
	_accum += delta
	while _accum >= step:
		_accum -= step
		var hit_frame := int(info.get("hit_frame", -1))
		if hit_frame >= 0 and not _hit_fired and frame_index == hit_frame:
			_hit_fired = true
			hit_frame_reached.emit(clip)
		if frame_index + 1 < frames:
			frame_index += 1
			_apply_region()
			if hit_frame >= 0 and not _hit_fired and frame_index == hit_frame:
				_hit_fired = true
				hit_frame_reached.emit(clip)
		elif bool(info.loop):
			frame_index = 0
			_apply_region()
		else:
			_finished = true
			clip_finished.emit(clip)
			break
