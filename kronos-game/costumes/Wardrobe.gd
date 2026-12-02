extends RefCounted
const SLOTS := ["head", "neck", "body"]
const ITEMS := {"cap": {"slot": "head", "name": "Woodland cap"}, "bandana": {"slot": "neck", "name": "Berry bandana"}, "vest": {"slot": "body", "name": "Moss quilt vest"}}
signal changed
var data: Dictionary
var writer: Callable
var read_only := false
var error := ""
var preview: Dictionary = {}

func _init(initial: Dictionary = {}, persist: Callable = Callable()) -> void:
	data = fresh() if initial.is_empty() else initial.duplicate(true)
	writer = persist

static func fresh() -> Dictionary:
	return {"owned": {"cap": 1, "bandana": 1, "vest": 1}, "equipped": {"head": "", "neck": "", "body": ""}}

static func valid(value: Dictionary) -> bool:
	if not value.get("owned") is Dictionary or not value.get("equipped") is Dictionary: return false
	if value.owned.size() != ITEMS.size() or value.equipped.size() != SLOTS.size(): return false
	for id: String in ITEMS:
		var count: Variant = value.owned.get(id)
		if not (count is float or count is int) or not is_finite(float(count)) or float(count) != floor(float(count)) or float(count) < 0 or float(count) > 99: return false
	for slot: String in SLOTS:
		var id: Variant = value.equipped.get(slot)
		if not id is String: return false
		if id != "" and (not ITEMS.has(id) or ITEMS[id].slot != slot or int(value.owned[id]) < 1): return false
	return true

func begin_preview(slot: String, id: String) -> bool:
	if slot not in SLOTS or (id != "" and (not ITEMS.has(id) or ITEMS[id].slot != slot or int(data.owned[id]) < 1)): return false
	preview = data.equipped.duplicate()
	preview[slot] = id
	error = ""
	changed.emit()
	return true

func cancel_preview() -> void:
	preview.clear()
	changed.emit()

func visible_equipment() -> Dictionary:
	return data.equipped if preview.is_empty() else preview

func equip(slot: String, id: String) -> bool:
	if not begin_preview(slot, id): return false
	var candidate := data.duplicate(true)
	candidate.equipped = preview.duplicate()
	if read_only or not valid(candidate) or (writer.is_valid() and not writer.call(candidate)):
		error = "Could not save this outfit. Your equipped pieces are unchanged."
		cancel_preview()
		return false
	data = candidate
	preview.clear()
	error = ""
	changed.emit()
	return true
