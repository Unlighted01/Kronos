extends Node2D
const Actor = preload("res://pet/ShibaActor.gd")
var actor: Actor
var catalog: RefCounted
var motion_only := false
var _preview_index := 0

func _ready() -> void:
	actor = Actor.new()
	actor.setup(catalog, motion_only)
	add_child(actor)
	var preview := Timer.new()
	preview.wait_time = 8.0
	preview.timeout.connect(_preview_next)
	add_child(preview)
	preview.start()
	queue_redraw()

func _preview_next() -> void:
	# Small authored showcase sequence; movement/AI arrives in Phase 3.
	var sequence := ["idle", "sit", "idle", "blink"] if motion_only else ["idle", "sit", "play_bow", "happy", "sleep", "wake"]
	_preview_index = (_preview_index + 1) % sequence.size()
	actor.play(sequence[_preview_index])

func react() -> void:
	if actor != null:
		actor.play("blink" if motion_only else "pet")

func _draw() -> void:
	draw_line(Vector2(-64, 1), Vector2(64, 1), Color("b3ad91"), 1)
