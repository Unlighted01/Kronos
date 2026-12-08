extends Node2D
## Ground-aligned 100x100 sprite sheet animator with hit-frame signals and hurt recoil.
signal hit_frame_reached(clip_name: String)
signal clip_finished(clip_name: String)

var actor_id := "soldier"
var spec: Dictionary = {}
var sprite: Sprite2D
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
		add_child(sprite)
	sprite.texture = texture
	_align_sprite()
	play("idle", true)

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

func _process(delta: float) -> void:
	if spec.is_empty() or sprite == null:
		return
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		sprite.modulate = Color(1.7, 0.85, 0.85) if _flash > 0.0 else Color.WHITE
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
