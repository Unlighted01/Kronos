extends RefCounted
const IDS := ["room_home", "room_garden"]
const NAMES := {"room_home": "Home", "room_garden": "Moss Garden"}
var data: Dictionary
var writer: Callable
var read_only := false
var error := ""
signal arrived(room_id: String, token: int)
signal changed

func _init(initial: Dictionary = {}, persist: Callable = Callable()) -> void:
	data = fresh() if initial.is_empty() else initial.duplicate(true)
	writer = persist

static func room_seed(id: String) -> Dictionary:
	return {"pet": [425.0, 170.0] if id == "room_home" else [55.0, 170.0], "ball": [375.0, 150.0] if id == "room_home" else [375.0, 150.0], "roaming": true, "ball_id": id + "_ball"}

static func fresh() -> Dictionary:
	var home := room_seed("room_home")
	home.pet = [60.0, 170.0]
	return {"current": "room_home", "states": {"room_home": home, "room_garden": room_seed("room_garden")}, "discovered": {"room_home": true, "room_garden": false}, "next_trip": 1, "pending": {}, "cooldown": 60.0, "trips": 0}

static func number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= 0 and float(value) <= 1.0e12

static func valid(value: Dictionary) -> bool:
	if value.get("current") not in IDS or not value.get("states") is Dictionary or not value.get("discovered") is Dictionary or not value.get("pending") is Dictionary: return false
	if value.states.size() != 2 or value.discovered.size() != 2: return false
	for id: String in IDS:
		if not value.states.get(id) is Dictionary or not value.discovered.get(id) is bool: return false
		var state: Dictionary = value.states[id]
		if state.get("ball_id") != id + "_ball" or state.get("roaming") != true: return false
		for key: String in ["pet", "ball"]:
			var point: Variant = state.get(key)
			if not point is Array or point.size() != 2: return false
			for coordinate: Variant in point:
				if not (coordinate is float or coordinate is int) or not is_finite(float(coordinate)) or absf(float(coordinate)) > 1000: return false
	if not value.discovered.room_home or not value.discovered[value.current]: return false
	for key: String in ["next_trip", "trips", "cooldown"]:
		if not number(value.get(key)): return false
	if float(value.next_trip) < 1 or float(value.next_trip) != floor(float(value.next_trip)) or float(value.trips) != floor(float(value.trips)): return false
	var pending: Dictionary = value.pending
	if not pending.is_empty():
		if pending.get("from") != value.current or pending.get("to") not in IDS or pending.to == value.current: return false
		if pending.get("phase") not in ["approach", "offline"] or pending.get("after") not in ["", "feed", "bed"]: return false
		if not number(pending.get("id")) or float(pending.id) != floor(float(pending.id)) or int(pending.id) >= int(value.next_trip) or int(pending.id) < 1 or not number(pending.get("due")): return false
	return true

func commit(candidate: Dictionary) -> bool:
	if read_only or not valid(candidate) or (writer.is_valid() and not writer.call(candidate)):
		error = "Could not save this journey. Staying in the current room."
		changed.emit()
		return false
	data = candidate
	error = ""
	changed.emit()
	return true

func snapshot(id: String, state: Dictionary) -> void:
	if id not in IDS: return
	data.states[id] = {"pet": state.pet.duplicate(), "ball": state.ball.duplicate(), "roaming": true, "ball_id": id + "_ball"}

func request(destination: String, clock: float, after := "") -> bool:
	if destination not in IDS or destination == data.current or after not in ["", "feed", "bed"]: return false
	if not data.pending.is_empty() and data.pending.to == destination: return true
	var next := data.duplicate(true)
	next.pending = {"id": int(next.next_trip), "from": next.current, "to": destination, "phase": "approach", "due": clock + 12, "after": after}
	next.next_trip = int(next.next_trip) + 1
	return commit(next)

func cancel(clock := -1.0) -> bool:
	if data.pending.is_empty(): return true
	var next := data.duplicate(true)
	next.pending = {}
	if clock >= 0: next.cooldown = maxf(float(next.cooldown), clock + 15)
	return commit(next)

func suspend(clock: float) -> bool:
	if data.pending.is_empty(): return true
	var next := data.duplicate(true)
	next.pending.phase = "offline"
	next.pending.due = clock + 12
	return commit(next)

func complete(token: int, clock: float, notify := true) -> bool:
	if data.pending.is_empty() or int(data.pending.id) != token: return false
	var next := data.duplicate(true)
	var destination: String = next.pending.to
	next.current = destination
	next.states[destination].pet = room_seed(destination).pet
	next.discovered[destination] = true
	next.pending = {}
	next.cooldown = clock + 60
	next.trips = int(next.trips) + 1
	if not commit(next): return false
	if notify: arrived.emit(destination, token)
	return true

func reconcile(clock: float) -> bool:
	if data.pending.is_empty() or data.pending.phase != "offline": return false
	if clock >= float(data.pending.due): return complete(int(data.pending.id), clock, false)
	var next := data.duplicate(true)
	next.pending.phase = "approach"
	return commit(next)

