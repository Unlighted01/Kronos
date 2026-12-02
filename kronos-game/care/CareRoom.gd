extends "res://room/TestRoom.gd"
const Props = preload("res://care/CareProps.gd")
const Director = preload("res://care/CareDirector.gd")
const GardenDirector = preload("res://exploration/GardenDirector.gd")
const GardenLayout = preload("res://exploration/FlatGardenLayout.gd")
const HomeLayout = preload("res://exploration/FlatHomeLayout.gd")
const Art = preload("res://exploration/RoomArt.gd")
signal doorway_requested
var ledger: RefCounted
var room_id := "room_home"
var room_seed: Dictionary = {}
var art: Art
var interact_guard: Callable
var props: Props
var director: Director

func _draw() -> void:
	# Desktop companions share an invisible ground; no terrain or platforms draw.
	pass

func _ready() -> void:
	layout = GardenLayout if room_id == "room_garden" else HomeLayout
	initial_state = ledger.data.room.duplicate(true) if room_seed.is_empty() else room_seed.duplicate(true)
	initial_state.roaming = true
	super._ready()
	crate.queue_free()
	crate = null
	pet.z_index = 5
	ball.z_index = 6
	props = Props.new()
	props.catalog = catalog
	props.ledger = ledger
	props.show_home = room_id == "room_home"
	add_child(props)
	ball.show_placeholder = false
	ball.queue_redraw()
	var sprite := Sprite2D.new()
	sprite.texture = props.atlas("ball")
	sprite.scale = Vector2.ONE * (18.0 / sprite.texture.get_width())
	ball.add_child(sprite)
	art = Art.new()
	art.catalog = catalog
	art.room_id = room_id
	add_child(art)
	director = Director.new() if room_id == "room_home" else GardenDirector.new()
	director.room = self
	director.ledger = ledger
	add_child(director)

func snapshot() -> Dictionary:
	return {"pet": [pet.position.x, pet.position.y], "ball": [ball.position.x, ball.position.y], "roaming": true, "ball_id": room_id + "_ball"}

func pointer_down(point: Vector2) -> void:
	if art.hit(point) and point.distance_to(ball.position) >= 16:
		doorway_requested.emit()
		return
	if interact_guard.is_valid() and not interact_guard.call(): return
	if point.distance_to(ball.position) < 16:
		if director.kind == "ball": director.cancel()
		held = ball
		ball.begin_drag(ball.position)
		return
	if art.plant_hit(point):
		director.cancel()
		pet.react()
		art.nudge_plant()
		return
	var target := props.hit(point)
	if target == "bed" and director.phase == "sleeping": director.wake()
	elif not target.is_empty(): director.request(target)
	elif point.distance_to(pet.position - Vector2(0, 30)) < 35:
		director.cancel()
		pet.react()
	else:
		director.cancel()
		pet.go_to(layout.nearest(point))

func pointer_move(point: Vector2) -> void:
	super.pointer_move(point)
	props.set_hover(props.hit(point))
	var hover := art.hit(point)
	if art.highlighted != hover:
		art.highlighted = hover
		art.queue_redraw()

func reset_room() -> void:
	director.suspend()
	pet.position = layout.ANCHORS[0]
	pet.reset_physics_interpolation()
	pet.velocity = Vector2.ZERO
	pet.current_anchor = 0
	ball.reset_to(Vector2(425, 145))
