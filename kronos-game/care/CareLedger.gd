extends RefCounted
## Durable authority. Animation tokens never mutate inventory/rewards by themselves.
const FOODS := ["berry", "porridge", "water"]
const ACTIONS := ["feed", "bed", "ball"]
const PHASES := ["approach", "reserve", "anticipate", "act"]
var data: Dictionary
var writer: Callable
var read_only := false
var last_error := ""

func _init(initial: Dictionary = {}, persist: Callable = Callable()) -> void:
	data = fresh() if initial.is_empty() else initial.duplicate(true)
	writer = persist

static func fresh() -> Dictionary:
	return {"version": 1, "next_food": 1, "next_action": 1, "bowl": {}, "active": {}, "receipts": [], "consumed": 0, "trust": 0, "needs": {"hunger": 45.0, "thirst": 45.0, "energy": 65.0, "fun": 55.0}, "clock": 0.0, "cooldowns": {"bed": 0.0, "ball": 0.0}, "room": {"pet": [60.0, 170.0], "ball": [425.0, 145.0], "roaming": true}}

static func integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value)) and float(value) >= low and float(value) <= high

static func valid(value: Dictionary) -> bool:
	if value.get("version") != 1 or not integer(value.get("next_food"), 1, 1000000000) or not integer(value.get("next_action"), 1, 1000000000): return false
	if not integer(value.get("consumed"), 0, 1000000000) or not integer(value.get("trust"), 0, 1000): return false
	if not value.get("needs") is Dictionary or not value.get("active") is Dictionary or not value.get("bowl") is Dictionary or not value.get("receipts") is Array or not value.get("cooldowns") is Dictionary or not value.get("room") is Dictionary: return false
	for key: String in ["hunger", "thirst", "energy", "fun"]:
		var number: Variant = value.needs.get(key)
		if not (number is int or number is float) or not is_finite(float(number)) or float(number) < 0 or float(number) > 100: return false
	if not (value.get("clock") is float or value.get("clock") is int) or not is_finite(float(value.clock)) or float(value.clock) < 0 or float(value.clock) > 1.0e12: return false
	for key: String in ["bed", "ball"]:
		var stamp: Variant = value.cooldowns.get(key)
		if not (stamp is int or stamp is float) or not is_finite(float(stamp)) or float(stamp) < 0 or float(stamp) > float(value.clock) + 60: return false
	if value.receipts.size() > 32: return false
	var seen: Dictionary = {}
	for token: Variant in value.receipts:
		if not token is String or token.length() > 48 or seen.has(token): return false
		seen[token] = true
	var bowl: Dictionary = value.bowl
	if not bowl.is_empty():
		if not integer(bowl.get("id"), 1, int(value.next_food) - 1) or bowl.get("kind") not in FOODS or not integer(bowl.get("remaining"), 0, 3): return false
	var active: Dictionary = value.active
	if not active.is_empty():
		if not integer(active.get("id"), 1, int(value.next_action) - 1) or active.get("kind") not in ACTIONS or active.get("phase") not in PHASES: return false
		if active.kind == "feed" and (bowl.is_empty() or active.get("food_id") != bowl.id or int(bowl.remaining) <= 0): return false
	for key: String in ["pet", "ball"]:
		var point: Variant = value.room.get(key)
		if not point is Array or point.size() != 2: return false
		for coordinate: Variant in point:
			if not (coordinate is float or coordinate is int) or not is_finite(float(coordinate)) or absf(float(coordinate)) > 1000: return false
	return value.room.get("roaming") is bool

func _commit(candidate: Dictionary) -> bool:
	if read_only or not valid(candidate):
		last_error = "Progress is protected; this action cannot be saved."
		return false
	if writer.is_valid() and not writer.call(candidate):
		last_error = "Could not save this action. The food and progress have been kept."
		return false
	data = candidate
	last_error = ""
	return true

func prepare(kind: String) -> bool:
	if kind not in FOODS or (not data.bowl.is_empty() and int(data.bowl.remaining) > 0):
		last_error = "There is already a portion in the bowl."
		return false
	var next := data.duplicate(true)
	next.bowl = {"id": int(next.next_food), "kind": kind, "remaining": 3}
	next.next_food = int(next.next_food) + 1
	return _commit(next)

func can_eat() -> bool:
	if data.bowl.is_empty() or int(data.bowl.remaining) <= 0: return false
	var need := "thirst" if data.bowl.kind == "water" else "hunger"
	return float(data.needs[need]) >= 15

func begin(kind: String) -> int:
	if kind not in ACTIONS or not data.active.is_empty(): return 0
	if kind == "feed" and not can_eat():
		last_error = "Not hungry or thirsty yet. Saving this portion for later."
		return 0
	if kind in ["bed", "ball"] and float(data.clock) < float(data.cooldowns[kind]): return 0
	var next := data.duplicate(true)
	var id := int(next.next_action)
	next.next_action = id + 1
	next.active = {"id": id, "kind": kind, "phase": "approach"}
	if kind == "feed": next.active.food_id = next.bowl.id
	return id if _commit(next) else 0

func phase(id: int, value: String) -> bool:
	if data.active.is_empty() or int(data.active.id) != id or value not in PHASES: return false
	var old: String = data.active.phase
	if not ((old == "approach" and value == "reserve") or (old == "reserve" and value == "anticipate") or (old == "anticipate" and value == "act")): return false
	var next := data.duplicate(true)
	next.active.phase = value
	return _commit(next)

func bite(id: int, food_id: int, expected: int) -> bool:
	if data.active.is_empty() or int(data.active.id) != id or data.active.kind != "feed" or data.active.phase != "act" or data.bowl.is_empty(): return false
	if int(data.bowl.id) != food_id or int(data.bowl.remaining) != expected or expected <= 0: return false
	var token := "%d:%d" % [food_id, expected]
	if token in data.receipts: return false
	var next := data.duplicate(true)
	next.bowl.remaining = expected - 1
	next.receipts.append(token)
	if next.receipts.size() > 32: next.receipts.pop_front()
	var need := "thirst" if next.bowl.kind == "water" else "hunger"
	next.needs[need] = maxf(0, float(next.needs[need]) - (12.0 if next.bowl.kind == "porridge" else 9.0))
	if expected == 1:
		next.consumed = int(next.consumed) + 1
		next.trust = mini(1000, int(next.trust) + (3 if next.bowl.kind == "berry" else 2 if next.bowl.kind == "porridge" else 1))
		next.active = {}
	return _commit(next)

func finish(id: int) -> bool:
	if data.active.is_empty() or int(data.active.id) != id or data.active.kind == "feed" or data.active.phase != "act": return false
	var next := data.duplicate(true)
	var kind: String = next.active.kind
	next.cooldowns[kind] = float(next.clock) + (60.0 if kind == "bed" else 25.0)
	next.needs["energy" if kind == "bed" else "fun"] = minf(100, float(next.needs["energy" if kind == "bed" else "fun"]) + 20)
	next.trust = mini(1000, int(next.trust) + 1)
	next.active = {}
	return _commit(next)

func cancel() -> bool:
	if data.active.is_empty(): return true
	var next := data.duplicate(true)
	next.active = {}
	return _commit(next)

func advance(seconds: float, sleeping := false) -> void:
	var elapsed := clampf(seconds, 0, 28800)
	data.clock = minf(1.0e12, float(data.clock) + elapsed)
	data.needs.hunger = minf(100, float(data.needs.hunger) + elapsed * 0.10)
	data.needs.thirst = minf(100, float(data.needs.thirst) + elapsed * 0.10)
	data.needs.energy = clampf(float(data.needs.energy) + elapsed * (0.8 if sleeping else -0.025), 0, 100)
	data.needs.fun = maxf(0, float(data.needs.fun) - elapsed * 0.08)

func offline(seconds: float) -> void:
	var elapsed := clampf(seconds, 0, 28800)
	data.clock = minf(1.0e12, float(data.clock) + elapsed)
	data.needs.hunger = minf(100, float(data.needs.hunger) + minf(15, elapsed * 0.01))
	data.needs.thirst = minf(100, float(data.needs.thirst) + minf(15, elapsed * 0.01))
	data.needs.energy = minf(100, float(data.needs.energy) + minf(20, elapsed * 0.01))

func room_snapshot(snapshot: Dictionary) -> void:
	data.room = {"pet": snapshot.pet.duplicate(), "ball": snapshot.ball.duplicate(), "roaming": true}
