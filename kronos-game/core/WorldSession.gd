extends RefCounted
const Format = preload("res://core/StateFormat.gd")
var state: Dictionary
var _last_ticks := -1

func _init(initial: Dictionary, now_wall: int, now_ticks: int) -> void:
	assert(Format.valid(initial))
	state = initial.duplicate(true)
	var offline := clampf(float(now_wall - int(state.last_seen_unix)), 0.0, Format.MAX_CATCHUP_SECONDS)
	state.elapsed_world_seconds += offline
	state.last_seen_unix = maxi(int(state.last_seen_unix), now_wall)
	_last_ticks = now_ticks

func checkpoint(now_wall: int, now_ticks: int) -> Dictionary:
	# Monotonic elapsed time during one run; wall-clock changes cannot multiply catch-up.
	var elapsed := clampf(float(now_ticks - _last_ticks) / 1000.0, 0.0, Format.MAX_CATCHUP_SECONDS)
	state.elapsed_world_seconds += elapsed
	_last_ticks = maxi(_last_ticks, now_ticks)
	state.last_seen_unix = maxi(int(state.last_seen_unix), now_wall)
	return state.duplicate(true)
