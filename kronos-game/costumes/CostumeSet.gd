extends Node
const Wardrobe = preload("res://costumes/Wardrobe.gd")
var actor: Node2D
var wardrobe: RefCounted
var catalog: RefCounted
var manifest: Dictionary
var layers: Dictionary = {}
const FIT := {"expression_1_0": {"head": Vector2(4, 23), "neck": Vector2(4, 10)}, "expression_2_3": {"head": Vector2(3, 23), "neck": Vector2(3, 10)}, "sleep_0_3": {"head": Vector2(5, 17)}}

class Piece extends Node2D:
	var texture: Texture2D
	var source: Rect2
	var destination: Rect2
	func _draw() -> void:
		if texture != null: draw_texture_rect_region(texture, destination, source)

func _ready() -> void:
	manifest = JSON.parse_string(FileAccess.get_file_as_string("res://content/costumes/frames.json"))
	for id: String in Wardrobe.ITEMS:
		catalog.register("costume_" + id, "res://content/costumes/" + id + ".png")
	for slot: String in Wardrobe.SLOTS:
		var layer := Piece.new()
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		actor.attach(layer, slot)
		layers[slot] = layer
	wardrobe.changed.connect(refresh)
	actor.pose_changed.connect(refresh)
	refresh()

static func pose(frame: Dictionary) -> int:
	var id: String = frame.id
	if id in ["sleep_0_0", "sleep_0_1", "sleep_0_2", "expression_0_3", "motion_3_3"]: return 2
	if id.begins_with("motion_2_") or (id.begins_with("expression_") and id not in ["expression_1_0", "expression_2_3", "expression_3_0", "expression_3_1", "expression_3_2", "expression_3_3"]): return 1
	return 0

static func placement(slot: String, variant: int) -> Rect2:
	if slot == "head": return Rect2(-12, -12 if variant == 2 else -14, 24, 10 if variant == 2 else 14)
	if slot == "neck": return Rect2(-7, -1, 16, 8 if variant == 2 else 11)
	return [Rect2(-16, -16, 32, 23), Rect2(-12, -20, 24, 29), Rect2(-17, -12, 34, 18)][variant]

func refresh() -> void:
	var frame: Dictionary = actor.frame_data()
	if frame.is_empty(): return
	var variant := pose(frame)
	var equipment: Dictionary = wardrobe.visible_equipment()
	for slot: String in layers:
		var layer: Piece = layers[slot]
		var id: String = equipment[slot]
		layer.visible = id != ""
		if id.is_empty():
			layer.texture = null
			RenderingServer.canvas_item_clear(layer.get_canvas_item())
			continue
		layer.texture = catalog.acquire("costume_" + id) as Texture2D
		var page: Dictionary = manifest[id]
		var raw: Array = page.frames[variant]
		var ratio := layer.texture.get_size() / Vector2(float(page.size[0]), float(page.size[1]))
		layer.source = Rect2(Vector2(float(raw[0]), float(raw[1])) * ratio, Vector2(float(raw[2]), float(raw[3])) * ratio)
		layer.destination = placement(slot, variant)
		layer.position = FIT.get(str(frame.id), {}).get(slot, Vector2.ZERO)
		layer.queue_redraw()
	for id: String in Wardrobe.ITEMS:
		if id not in equipment.values(): catalog.release("costume_" + id)

func _exit_tree() -> void:
	for layer: Piece in layers.values():
		if is_instance_valid(layer): layer.queue_free()
