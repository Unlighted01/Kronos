extends SceneTree
const Wardrobe = preload("res://costumes/Wardrobe.gd")
const Outfit = preload("res://costumes/CostumeSet.gd")
const Actor = preload("res://pet/ShibaActor.gd")
const Animations = preload("res://pet/ShibaAnimations.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
const Format = preload("res://core/StateFormat.gd")
const Repo = preload("res://core/SaveRepository.gd")
var checks: Array = []
var matrix: Array = []

func _initialize() -> void:
	run.call_deferred()

func check(label: String, passed: bool) -> void:
	checks.append({"name": label, "passed": passed})
	if not passed: push_error(label)

func run() -> void:
	var output := ""
	var profile := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--test-output="): output = arg.substr(14)
		if arg.begins_with("--test-root="): profile = arg.substr(12)
	var model := Wardrobe.new()
	check("three starter pieces owned, nothing forced on pet", Wardrobe.valid(model.data) and model.data.owned.size() == 3 and model.data.equipped.values() == ["", "", ""])
	check("wrong slot rejected", not model.equip("neck", "cap"))
	check("unknown item rejected", not model.equip("head", "unknown"))
	model.data.owned.cap = 0
	check("unowned item rejected", not model.begin_preview("head", "cap"))
	model.data.owned.cap = 1
	check("preview does not equip", model.begin_preview("head", "cap") and model.data.equipped.head == "" and model.visible_equipment().head == "cap")
	model.cancel_preview()
	check("cancel preview restores equipped state", model.visible_equipment().head == "")
	model.writer = func(_candidate: Dictionary): return false
	check("write failure keeps equipped state", not model.equip("head", "cap") and model.data.equipped.head == "" and model.preview.is_empty())
	model.writer = Callable()
	for id: String in Wardrobe.ITEMS: check("equip " + id, model.equip(Wardrobe.ITEMS[id].slot, id))
	check("slots independent and counts unchanged", model.data.equipped.values() == ["cap", "bandana", "vest"] and model.data.owned.values() == [1, 1, 1])
	var actor := Actor.new()
	var catalog := Catalog.new()
	actor.setup(catalog)
	root.add_child(actor)
	var outfit := Outfit.new()
	outfit.actor = actor
	outfit.wardrobe = model
	outfit.catalog = catalog
	root.add_child(outfit)
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var bytes := 0
	for id: String in Wardrobe.ITEMS:
		var texture := catalog.acquire("costume_" + id) as Texture2D
		bytes += texture.get_width() * texture.get_height() * 4
	check("three costume imports under 0.6 MiB RGBA8", bytes <= 0.6 * 1048576)
	for id: String in Wardrobe.ITEMS:
		var slot: String = Wardrobe.ITEMS[id].slot
		for clip: String in Animations.clips():
			for index: int in Animations.CLIPS[clip].size():
				actor.play(clip)
				actor.frame_index = index
				actor._apply_frame()
				actor.set_playback(1, true)
				for left: bool in [false, true]:
					actor.set_facing(left)
					var layer: Node2D = outfit.layers[slot]
					var anchor: Node2D = layer.get_parent()
					var socket: Array = actor.frame_data().sockets[slot]
					var expected := Vector2(float(socket[0]) * (-1 if left else 1), float(socket[1]) + actor._pose_lift())
					var valid_pose := anchor.position.distance_to(expected) < 0.001 and anchor.scale.x == (-1 if left else 1) and layer.visible and layer.texture != null
					check("%s %s %d %s" % [id, clip, index, str(left)], valid_pose)
					matrix.append({"item": id, "clip": clip, "frame": actor.frame_data().id, "left": left, "variant": Outfit.pose(actor.frame_data()), "socket_matches": valid_pose, "layer": anchor.z_index})
	for index: int in 100:
		model.begin_preview("head", "")
		model.cancel_preview()
	check("100 previews do not add nodes", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) == nodes)
	model.equip("head", "")
	model.equip("neck", "")
	model.equip("body", "")
	check("unused costume previews released from cache", catalog.cached_count() <= 3)
	var bad := Wardrobe.fresh()
	bad.equipped.neck = "vest"
	check("invalid saved slot rejected", not Wardrobe.valid(bad))
	bad = Wardrobe.fresh()
	bad.owned.vest = NAN
	check("invalid saved count rejected", not Wardrobe.valid(bad))
	if not profile.is_empty():
		DirAccess.make_dir_recursive_absolute(profile)
		var repo := Repo.new(profile)
		var state := Format.fresh(1000)
		state.wardrobe = model.data.duplicate(true)
		state.wardrobe.equipped.head = "cap"
		check("equipment survives disk reload", repo.save_state(state) == OK and repo.load_state(1000).state.wardrobe.equipped.head == "cap")
		var old := state.duplicate(true)
		old.erase("wardrobe")
		check("schema 2 migration preserves care and adds owned pieces", Format.migrate_v2(old).care == old.care and Wardrobe.valid(Format.migrate_v2(old).wardrobe))
	var failed := checks.filter(func(item: Dictionary): return not item.passed)
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "matrix": matrix, "passed": checks.size() - failed.size(), "failed": failed.size(), "costume_rgba8_bytes": bytes}, "\t"))
	file.close()
	quit(0 if failed.is_empty() else 1)
