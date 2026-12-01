@tool
extends Node2D
class_name CosmeticLayer

## Cosmetic Accessory Renderer for Kronos Pet Companion.
## Dynamically layers authentic pixel-art accessories (Hats, Face, Neck, Body)
## locked 1:1 to per-frame anatomical sockets (Option A - Frame Extracted Anchors).

# ==============================================================================
# 🎛️ REFERENCES & STATE
# ==============================================================================
@export var pet_renderer: PetRenderer

# Active equipped cosmetics: {"head": "cosmetic_crown", "face": "cosmetic_shades", "neck": "cosmetic_bow", "body": "cosmetic_jacket"}
var equipped_items: Dictionary = {}

var _my_pet_index: int = -1
var _sparkle_timer: float = 0.0
var _sparkle_frame: int = 0

const TEXTURE_DIR: String = "res://assets/sprites/items/cosmetics/"
const PetFrameAnchors = preload("res://data/PetFrameAnchors.gd")
static var _texture_cache: Dictionary = {}

# Slot layering order from deepest to highest
const SLOT_DRAW_ORDER: Array[String] = ["body", "neck", "face", "head"]

# ==============================================================================
# 🎒 ITEM CONFIGURATION (Slot, Pivot & Sparkle FX)
# ==============================================================================
const ITEM_CONFIG: Dictionary = {
	# Headwear (bottom-center anchor)
	"cosmetic_crown":         {"slot": "head", "pivot": Vector2(8, 13), "sparkle": true},
	"cosmetic_wizard":        {"slot": "head", "pivot": Vector2(8, 14), "sparkle": false},
	"cosmetic_beanie":        {"slot": "head", "pivot": Vector2(8, 14), "sparkle": false},
	"cosmetic_chef":          {"slot": "head", "pivot": Vector2(8, 14), "sparkle": false},
	"cosmetic_cap":           {"slot": "head", "pivot": Vector2(8, 14), "sparkle": false},
	"cosmetic_beret":         {"slot": "head", "pivot": Vector2(8, 13), "sparkle": false},
	"cosmetic_halo":          {"slot": "head", "pivot": Vector2(8, 10), "sparkle": true},
	"cosmetic_headphones":    {"slot": "head", "pivot": Vector2(8, 11), "sparkle": false},
	"cosmetic_laurel_wreath": {"slot": "head", "pivot": Vector2(8, 11), "sparkle": true},
	
	# Facewear (center eye anchor)
	"cosmetic_shades":        {"slot": "face", "pivot": Vector2(8, 8),  "sparkle": false},
	"cosmetic_glasses":       {"slot": "face", "pivot": Vector2(8, 8),  "sparkle": false},
	"cosmetic_monocle":       {"slot": "face", "pivot": Vector2(11, 8), "sparkle": false},
	"cosmetic_visor":         {"slot": "face", "pivot": Vector2(8, 8),  "sparkle": false},
	"cosmetic_blush":         {"slot": "face", "pivot": Vector2(8, 8),  "sparkle": false},
	
	# Neckwear (collar anchor)
	"cosmetic_bow":           {"slot": "neck", "pivot": Vector2(7, 8),  "sparkle": false},
	"cosmetic_scarf":         {"slot": "neck", "pivot": Vector2(8, 9),  "sparkle": false},
	"cosmetic_bell":          {"slot": "neck", "pivot": Vector2(8, 9),  "sparkle": false},
	
	# Bodywear (torso center anchor)
	"cosmetic_jacket":        {"slot": "body", "pivot": Vector2(8, 8),  "sparkle": false},
	"cosmetic_robe":          {"slot": "body", "pivot": Vector2(8, 8),  "sparkle": false},
	"cosmetic_cardigan":      {"slot": "body", "pivot": Vector2(8, 8),  "sparkle": false},
}

# ==============================================================================
# ⚙️ LIFECYCLE
# ==============================================================================
func _ready() -> void:
	if not Engine.is_editor_hint() and has_node("/root/EventBus"):
		var eb = get_node("/root/EventBus")
		eb.cosmetic_equipped.connect(_on_cosmetic_equipped)
		eb.cosmetic_unequipped.connect(_on_cosmetic_unequipped)
		
	if not pet_renderer:
		pet_renderer = get_parent().get_node_or_null("PetRenderer")

func _process(delta: float) -> void:
	_sparkle_timer += delta
	if _sparkle_timer >= 0.35:
		_sparkle_timer = 0.0
		_sparkle_frame = (_sparkle_frame + 1) % 4
	queue_redraw()

func sync_from_data(index: int, pet_data: Dictionary) -> void:
	_my_pet_index = index
	equipped_items.clear()
	var cosmetics = pet_data.get("equipped_cosmetics", {})
	for slot in cosmetics:
		equipped_items[slot] = cosmetics[slot]
	queue_redraw()

func _on_cosmetic_equipped(p_idx: int, slot: String, cosmetic_id: String) -> void:
	if p_idx == _my_pet_index:
		equipped_items[slot] = cosmetic_id
		queue_redraw()

func _on_cosmetic_unequipped(p_idx: int, slot: String) -> void:
	if p_idx == _my_pet_index:
		equipped_items.erase(slot)
		queue_redraw()

# ==============================================================================
# 🎨 SPRITE FETCHING & DRAWING
# ==============================================================================
func _get_cosmetic_texture(clean_id: String) -> Texture2D:
	if _texture_cache.has(clean_id):
		return _texture_cache[clean_id]
	var path: String = "%s%s.png" % [TEXTURE_DIR, clean_id]
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path) as Texture2D
		if tex:
			_texture_cache[clean_id] = tex
			return tex
	return null

func _get_frame_socket(species: String, state: PetRenderer.AnimState, frame: int, slot: String) -> Vector2:
	var anim_key: String = "idle"
	match state:
		PetRenderer.AnimState.WALK:
			anim_key = "walk"
		PetRenderer.AnimState.NAP, PetRenderer.AnimState.TUCKED_IN:
			anim_key = "nap"
		PetRenderer.AnimState.VICTORY, PetRenderer.AnimState.PETTED:
			anim_key = "victory"
		PetRenderer.AnimState.STUDY, PetRenderer.AnimState.FEEDING:
			anim_key = "eat"
		PetRenderer.AnimState.WARM_PAWS:
			anim_key = "warm_paws"
		PetRenderer.AnimState.WINDOW_GAZE:
			anim_key = "gaze"
		_:
			anim_key = "idle"

	var sp_data: Dictionary = PetFrameAnchors.DATA.get(species, {})
	var frame_list: Array = sp_data.get(anim_key, [])
	if frame_list.is_empty() and anim_key == "nap":
		frame_list = sp_data.get("loaf", [])
	if frame_list.is_empty():
		frame_list = sp_data.get("idle", [])
		
	if not frame_list.is_empty():
		var f_idx: int = frame % frame_list.size()
		var frame_dict: Dictionary = frame_list[f_idx]
		if frame_dict.has(slot):
			var arr: Array = frame_dict[slot]
			if arr.size() >= 2:
				return Vector2(float(arr[0]), float(arr[1]))
				
	# Fallback anchor if not found in database
	match slot:
		"head": return Vector2(0, -20)
		"face": return Vector2(0, -17)
		"neck": return Vector2(0, -11)
		"body": return Vector2(0, -7)
	return Vector2.ZERO

func _draw() -> void:
	if not pet_renderer or equipped_items.is_empty():
		return
		
	var state = pet_renderer.current_state
	var frame = pet_renderer.anim_frame
	var species: String = pet_renderer.species
	var facing_right: bool = pet_renderer.facing_right
	var flip: float = 1.0 if facing_right else -1.0
	
	var is_sleeping: bool = (state == PetRenderer.AnimState.NAP or state == PetRenderer.AnimState.TUCKED_IN)
	
	# Apply flip transform to match pet orientation
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(flip, 1.0))
	
	# Draw equipped items in layered sequence: body -> neck -> face -> head
	for slot in SLOT_DRAW_ORDER:
		if not equipped_items.has(slot):
			continue
			
		var item_id: String = equipped_items[slot]
		var clean_id: String = item_id.replace("cosmetic_", "")
		var cfg: Dictionary = ITEM_CONFIG.get(item_id, {})
		
		# Skip facial accessories when eyes are closed in sleep
		if is_sleeping and slot == "face":
			continue
			
		var tex: Texture2D = _get_cosmetic_texture(clean_id)
		if not tex:
			continue
			
		# Lookup exact per-frame socket anchor
		var socket_pos: Vector2 = _get_frame_socket(species, state, frame, slot)
		var pivot: Vector2 = cfg.get("pivot", Vector2(8, 8))
		var draw_pos: Vector2 = socket_pos - pivot
		
		# Draw pixel-perfect 16x16 wearable accessory sprite
		draw_texture(tex, draw_pos)
		
		# Sparkle glint on crown ruby, halo, and laurel wreath
		if cfg.get("sparkle", false) and not is_sleeping and _sparkle_frame == 0:
			draw_rect(Rect2(draw_pos + Vector2(7, 2), Vector2(2, 2)), Color(1.0, 1.0, 1.0, 0.9))
