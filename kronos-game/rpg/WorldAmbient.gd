extends RefCounted
## Lightweight zero-texture ambient life & dynamic weather controller for WorldStrip.
## Handles subtle random critters, sky birds, drifting leaves/spores/embers, rain & thunderstorms.

const WEATHER_MODES := ["auto", "clear", "breezy", "rain", "thunder"]
const AUTO_WX_ORDER := ["clear", "breezy", "rain", "thunder"]

const MAX_BIRDS := 5
const MAX_MOTES := 18
const MAX_RAIN := 32
const MAX_SPLASHES := 12
const MAX_CRITTERS := 2

var weather_mode := "auto"
var active_weather := "clear"
var _auto_idx := 0
var _auto_timer := 0.0
var _auto_duration := 75.0
var _flash_alpha := 0.0
var _bolt_life := 0.0
var _bolt_pts := PackedVector2Array()
var _critter_cd := 6.5

var birds: Array[Dictionary] = []
var motes: Array[Dictionary] = []
var raindrops: Array[Dictionary] = []
var splashes: Array[Dictionary] = []
var critters: Array[Dictionary] = []

var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()
	_seed_birds()

func _seed_birds() -> void:
	birds.clear()
	var presets := [
		{"x": 42.0, "y": 27.0, "vx": 12.0, "phase": 0.0},
		{"x": 51.0, "y": 24.0, "vx": 12.6, "phase": 1.4},
		{"x": 225.0, "y": 35.0, "vx": -9.5, "phase": 0.7},
	]
	for p: Dictionary in presets:
		if birds.size() < MAX_BIRDS:
			birds.append(p)

func cycle_weather_mode() -> String:
	var idx := WEATHER_MODES.find(weather_mode)
	var next_idx := (idx + 1) % WEATHER_MODES.size()
	weather_mode = WEATHER_MODES[next_idx]
	if weather_mode == "auto":
		active_weather = AUTO_WX_ORDER[_auto_idx]
	else:
		active_weather = weather_mode
	_flash_alpha = 0.0
	_bolt_life = 0.0
	if active_weather == "thunder":
		_trigger_lightning(false)
	return weather_mode

func weather_label() -> String:
	match weather_mode:
		"clear": return "CLEAR"
		"breezy": return "BREEZY"
		"rain": return "RAIN"
		"thunder": return "STORM"
		_: return "AUTO"

func sky_tint_multiplier() -> Color:
	if active_weather == "thunder":
		return Color(0.58, 0.62, 0.74, 1.0)
	if active_weather == "rain":
		return Color(0.76, 0.81, 0.89, 1.0)
	return Color.WHITE

func _trigger_lightning(reduced_motion: bool) -> void:
	if reduced_motion:
		return
	_flash_alpha = 0.42
	_bolt_life = 0.16
	var pts := PackedVector2Array()
	var bx := _rng.randf_range(44.0, 276.0)
	var cy := 8.0
	pts.append(Vector2(bx, cy))
	while cy < 76.0:
		cy = minf(82.0, cy + _rng.randf_range(10.0, 18.0))
		bx += _rng.randf_range(-9.0, 9.0)
		pts.append(Vector2(bx, cy))
	_bolt_pts = pts

func _spawn_critter(is_town: bool, region_id: String) -> void:
	if critters.size() >= MAX_CRITTERS:
		return
	var from_left := _rng.randf() < 0.5
	var sx := -10.0 if from_left else 326.0
	var dir := 1.0 if from_left else -1.0
	var kind := "pigeon"
	if is_town:
		var r := _rng.randf()
		kind = "pigeon" if r < 0.45 else ("cat" if r < 0.80 else "squirrel")
	else:
		if region_id == "demon_wastes":
			kind = "beetle"
		else:
			kind = "rabbit" if _rng.randf() < 0.65 else "rat"
	var spd := 18.0
	if kind == "pigeon":
		spd = 13.5
	elif kind == "rabbit":
		spd = 25.0
	elif kind == "squirrel":
		spd = 23.0
	elif kind == "rat":
		spd = 21.0
	elif kind == "beetle":
		spd = 12.0
	critters.append({
		"kind": kind,
		"x": sx,
		"y": 119.0,
		"vx": dir * spd,
		"vy": 0.0,
		"fly_y": 0.0,
		"dir": dir,
		"age": 0.0,
		"scared": false,
	})

func step(delta: float, is_town: bool, region_id: String, hero_screen_xs: Array[float], reduced_motion: bool) -> void:
	if reduced_motion:
		_flash_alpha = 0.0
		_bolt_life = 0.0
		raindrops.clear()
		splashes.clear()
		return

	if weather_mode == "auto":
		_auto_timer += delta
		if _auto_timer >= _auto_duration:
			_auto_timer = 0.0
			_auto_duration = _rng.randf_range(65.0, 110.0)
			_auto_idx = (_auto_idx + 1) % AUTO_WX_ORDER.size()
			active_weather = AUTO_WX_ORDER[_auto_idx]
			if active_weather == "thunder":
				_trigger_lightning(false)

	# Flapping birds in sky
	for b: Dictionary in birds:
		b.x = float(b.x) + float(b.vx) * delta
		b.phase = float(b.phase) + delta * 7.0
		if float(b.x) > 336.0:
			b.x = -16.0
		elif float(b.x) < -16.0:
			b.x = 336.0

	# Drifting leaves / dust / spores / ash embers
	var is_wastes := (not is_town) and region_id == "demon_wastes"
	var target_motes := 16 if active_weather == "breezy" else (12 if is_wastes else 6)
	target_motes = mini(target_motes, MAX_MOTES)
	while motes.size() < target_motes:
		motes.append({
			"x": _rng.randf_range(0.0, 320.0),
			"y": _rng.randf_range(16.0, 108.0),
			"vx": (-24.0 if active_weather == "breezy" else -9.0) - _rng.randf_range(0.0, 9.0),
			"vy": (-10.0 - _rng.randf_range(0.0, 7.0)) if is_wastes else (8.0 + _rng.randf_range(0.0, 7.0)),
			"phase": _rng.randf_range(0.0, 6.28),
		})
	while motes.size() > target_motes:
		motes.pop_back()
	for m: Dictionary in motes:
		m.x = float(m.x) + float(m.vx) * delta
		m.y = float(m.y) + float(m.vy) * delta
		m.phase = float(m.phase) + delta * 4.0
		if float(m.x) < -6.0:
			m.x = 326.0
		if float(m.y) > 122.0:
			m.y = _rng.randf_range(14.0, 48.0)
			m.x = _rng.randf_range(40.0, 320.0)
		elif float(m.y) < 10.0:
			m.y = 116.0
			m.x = _rng.randf_range(0.0, 320.0)

	# Rain & puddle splashes
	var target_rain := MAX_RAIN if active_weather == "thunder" else (18 if active_weather == "rain" else 0)
	var rain_spd := 205.0 if active_weather == "thunder" else 150.0
	while raindrops.size() < target_rain:
		raindrops.append({
			"x": _rng.randf_range(0.0, 340.0),
			"y": _rng.randf_range(0.0, 118.0),
			"spd": rain_spd,
		})
	while raindrops.size() > target_rain:
		raindrops.pop_back()
	for r: Dictionary in raindrops:
		var spd := float(r.spd)
		r.x = float(r.x) - spd * 0.25 * delta
		r.y = float(r.y) + spd * delta
		if float(r.y) >= 119.0:
			if splashes.size() < MAX_SPLASHES and _rng.randf() < 0.35:
				splashes.append({"x": float(r.x), "age": 0.0})
			r.y = -4.0 - _rng.randf_range(0.0, 18.0)
			r.x = _rng.randf_range(0.0, 340.0)
	for i: int in range(splashes.size() - 1, -1, -1):
		var sp: Dictionary = splashes[i]
		sp.age = float(sp.age) + delta
		if float(sp.age) >= 0.22:
			splashes.remove_at(i)

	# Lightning bolts & flash
	if active_weather == "thunder" and _bolt_life <= 0.0 and _rng.randf() < delta * 0.28:
		_trigger_lightning(false)
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.4)
	if _bolt_life > 0.0:
		_bolt_life = maxf(0.0, _bolt_life - delta)

	# Subtle random critters crossing ground path
	_critter_cd -= delta
	if _critter_cd <= 0.0:
		if critters.size() < MAX_CRITTERS:
			_spawn_critter(is_town, region_id)
		_critter_cd = _rng.randf_range(7.0, 15.0)

	for i: int in range(critters.size() - 1, -1, -1):
		var c: Dictionary = critters[i]
		c.age = float(c.age) + delta
		if str(c.kind) == "pigeon" and not bool(c.scared):
			var cx := float(c.x)
			for hx: float in hero_screen_xs:
				if absf(cx - hx) < 28.0:
					c.scared = true
					c.vy = -42.0
					c.vx = float(c.dir) * 38.0
					break
		if bool(c.scared):
			c.x = float(c.x) + float(c.vx) * delta
			c.fly_y = float(c.fly_y) + float(c.vy) * delta
			c.vy = float(c.vy) - 18.0 * delta
			if float(c.fly_y) < -95.0 or float(c.x) < -20.0 or float(c.x) > 340.0:
				critters.remove_at(i)
		else:
			c.x = float(c.x) + float(c.vx) * delta
			if float(c.x) < -18.0 or float(c.x) > 338.0:
				critters.remove_at(i)

func draw_sky_fx(canvas: CanvasItem, view_mode: String) -> void:
	if view_mode != "scene":
		return
	if _flash_alpha > 0.0:
		canvas.draw_rect(Rect2(0, 0, 320, 109), Color(0.84, 0.92, 1.0, _flash_alpha))
	if _bolt_life > 0.0 and _bolt_pts.size() >= 2:
		canvas.draw_polyline(_bolt_pts, Color.WHITE, 1.0)
	var bird_col := Color("2b3846")
	for b: Dictionary in birds:
		var wing := -1.0 if int(floorf(float(b.phase))) % 2 == 0 else 1.0
		var bx := roundf(float(b.x))
		var by := roundf(float(b.y))
		canvas.draw_rect(Rect2(bx, by, 1, 1), bird_col)
		canvas.draw_rect(Rect2(bx - 1.0, by + wing, 1, 1), bird_col)
		canvas.draw_rect(Rect2(bx + 1.0, by + wing, 1, 1), bird_col)

func draw_ground_fx(canvas: CanvasItem, view_mode: String, is_town: bool, region_id: String) -> void:
	if view_mode == "clear":
		return
	# 1. Subtle critters on the ground line (y = 119)
	for c: Dictionary in critters:
		_draw_critter(canvas, c)

	# 2. Drifting leaves / dust / spores / embers
	for m: Dictionary in motes:
		var my := roundf(float(m.y))
		if view_mode != "scene" and my < 104.0:
			continue
		var mx := roundf(float(m.x) + sin(float(m.phase)) * 2.0)
		var col := Color("cf7e42") if int(floorf(float(m.phase))) % 2 == 0 else Color("e6a856")
		if not is_town and region_id == "demon_wastes":
			col = Color("ff9e52") if int(my) % 2 == 0 else Color("ffd875")
		elif not is_town and region_id == "blood_caverns":
			col = Color("df6e88")
		elif not is_town and region_id == "orc_highlands":
			col = Color("c8aa7a")
		canvas.draw_rect(Rect2(mx, my, 1, 1), col)

	# 3. Rain streaks & puddle splashes
	if not raindrops.is_empty():
		var rain_col := Color(0.65, 0.80, 0.91, 0.68)
		for r: Dictionary in raindrops:
			var ry := roundf(float(r.y))
			if view_mode != "scene" and ry < 102.0:
				continue
			var rx := roundf(float(r.x))
			canvas.draw_line(Vector2(rx, ry), Vector2(rx - 2.0, ry + 4.0), rain_col, 1.0)
		var splash_col := Color(0.76, 0.88, 0.96, 0.80)
		for s: Dictionary in splashes:
			canvas.draw_rect(Rect2(roundf(float(s.x)) - 1.0, 119.0, 3.0, 1.0), splash_col)

func _draw_critter(canvas: CanvasItem, c: Dictionary) -> void:
	var kind := str(c.kind)
	var hop := roundf(absf(sin(float(c.age) * 9.0)) * 2.0) if (kind == "rabbit" or kind == "squirrel") else 0.0
	var x := roundf(float(c.x))
	var y := roundf(float(c.y) + float(c.fly_y)) - hop
	var f := int(floorf(float(c.age) * 7.0)) % 2
	var dir := float(c.dir)
	if kind == "pigeon":
		var flap := int(floorf(float(c.age) * 16.0)) % 2 if bool(c.scared) else 0
		canvas.draw_rect(Rect2(x, y - 2, 3, 2), Color("8d9aa4"))
		canvas.draw_rect(Rect2(x + (2.0 if dir > 0.0 else 0.0), y - 3, 1, 1), Color("5f6e78"))
		canvas.draw_rect(Rect2(x + (3.0 if dir > 0.0 else -1.0), y - 2, 1, 1), Color("e0b058"))
		if bool(c.scared) and flap == 0:
			canvas.draw_rect(Rect2(x, y - 4, 2, 2), Color("bcc8d0"))
		elif not bool(c.scared):
			canvas.draw_rect(Rect2(x + (1.0 if f == 1 else 0.0), y, 1, 1), Color("483a3a"))
	elif kind == "cat":
		canvas.draw_rect(Rect2(x - 1, y - 2, 4, 2), Color("d89c5e"))
		canvas.draw_rect(Rect2(x + (2.0 if dir > 0.0 else -1.0), y - 3, 2, 2), Color("e6b474"))
		canvas.draw_rect(Rect2(x + (-2.0 if dir > 0.0 else 3.0), y - (4.0 if f == 1 else 3.0), 1, 2), Color("b87a42"))
		canvas.draw_rect(Rect2(x + (0.0 if f == 1 else -1.0), y, 1, 1), Color("8c562c"))
		canvas.draw_rect(Rect2(x + (2.0 if f == 1 else 1.0), y, 1, 1), Color("8c562c"))
	elif kind == "squirrel":
		canvas.draw_rect(Rect2(x, y - 2, 3, 2), Color("b5693d"))
		canvas.draw_rect(Rect2(x + (-1.0 if dir > 0.0 else 3.0), y - 4, 2, 3), Color("cf7e4a"))
	elif kind == "rabbit":
		canvas.draw_rect(Rect2(x, y - 2, 3, 2), Color("dfd3c0"))
		canvas.draw_rect(Rect2(x + (2.0 if dir > 0.0 else 0.0), y - 4, 1, 2), Color("c0b09c"))
		canvas.draw_rect(Rect2(x + (-1.0 if dir > 0.0 else 3.0), y - 1, 1, 1), Color.WHITE)
	elif kind == "beetle":
		canvas.draw_rect(Rect2(x, y - 2, 3, 2), Color("ff7844"))
		canvas.draw_rect(Rect2(x + 1, y - 2, 1, 1), Color("ffe07d"))
	else:
		canvas.draw_rect(Rect2(x, y - 1, 3, 1), Color("7a6f6c"))
		canvas.draw_rect(Rect2(x + (-2.0 if dir > 0.0 else 3.0), y - 1, 2, 1), Color("a67c78"))
