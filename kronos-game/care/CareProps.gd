extends Node2D
var ledger: RefCounted
var catalog: RefCounted
var texture: Texture2D
var frames: Dictionary
var page_size := Vector2.ONE
var hover := ""
var preview_remaining := -1
var show_home := true
const BED := Vector2(60, 170)
const BOWL := Vector2(180, 170)

func _ready() -> void:
	catalog.register("care_props", "res://content/care/props.png")
	texture = catalog.acquire("care_props") as Texture2D
	var file := FileAccess.open("res://content/care/props.json", FileAccess.READ)
	var manifest: Dictionary = JSON.parse_string(file.get_as_text())
	file.close()
	frames = manifest.frames
	page_size = Vector2(float(manifest.page_size[0]), float(manifest.page_size[1]))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 1

func source_rect(name_value: String) -> Rect2:
	var raw: Array = frames[name_value]
	var ratio := texture.get_size() / page_size
	return Rect2(Vector2(float(raw[0]), float(raw[1])) * ratio, Vector2(float(raw[2]), float(raw[3])) * ratio)

func atlas(name_value: String) -> AtlasTexture:
	var result := AtlasTexture.new()
	result.atlas = texture
	result.region = source_rect(name_value)
	return result

func hit(point: Vector2) -> String:
	if not show_home: return ""
	if Rect2(22, 125, 76, 45).has_point(point): return "bed"
	if Rect2(164, 143, 34, 27).has_point(point): return "feed"
	return ""

func set_hover(value: String) -> void:
	if hover != value:
		hover = value
		queue_redraw()

func refresh(remaining := -1) -> void:
	preview_remaining = remaining
	queue_redraw()

func _draw_sprite(name_value: String, bottom: Vector2, width: float) -> void:
	var src := source_rect(name_value)
	var size_value := Vector2(width, width * src.size.y / src.size.x)
	draw_texture_rect_region(texture, Rect2(bottom - Vector2(width * 0.5, size_value.y), size_value), src)

func _draw() -> void:
	if texture == null: return
	if not show_home: return
	_draw_sprite("bed", BED, 72)
	var bowl: Dictionary = ledger.data.bowl
	var remaining := int(bowl.get("remaining", 0)) if preview_remaining < 0 else preview_remaining
	if bowl.is_empty() or remaining <= 0:
		_draw_sprite("empty", BOWL, 28)
	elif bowl.kind == "water":
		_draw_sprite("cup" + str(clampi(remaining, 1, 3)), BOWL, 18)
	elif bowl.kind == "porridge":
		_draw_sprite("porridge" + str(clampi(remaining, 1, 3)), BOWL, 28)
	else:
		_draw_sprite("empty", BOWL, 28)
		_draw_sprite("berry" + str(clampi(remaining, 1, 3)), BOWL - Vector2(0, 9), 12)
	if not hover.is_empty():
		var point := BED - Vector2(0, 46) if hover == "bed" else BOWL - Vector2(0, 30)
		draw_colored_polygon(PackedVector2Array([point + Vector2(-3, -3), point + Vector2(3, -3), point + Vector2(0, 1)]), Color("52633d"))
