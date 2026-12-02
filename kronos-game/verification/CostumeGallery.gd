extends SceneTree
const Actor = preload("res://pet/ShibaActor.gd")
const Outfit = preload("res://costumes/CostumeSet.gd")
const Wardrobe = preload("res://costumes/Wardrobe.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
var output := ""
var only := "combined"

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i.ONE
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.unfocusable = true
	root.borderless = true
	root.transparent = true
	root.transparent_bg = true
	root.mode = Window.MODE_WINDOWED
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--gallery-output="): output = arg.substr(17)
		if arg.begins_with("--gallery-item="): only = arg.substr(15)
	DirAccess.make_dir_recursive_absolute(output)
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/shiba/frames.json"))
	var catalog := Catalog.new()
	for item: String in ["cap", "bandana", "vest", "combined"]:
		if item != only: continue
		var view := SubViewport.new()
		view.size = Vector2i(1064, 864)
		view.world_2d = World2D.new()
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var ground := ColorRect.new()
		ground.color = Color("f3eddc")
		ground.size = Vector2(1064, 864)
		view.add_child(ground)
		var index := 0
		for frame: Dictionary in source.frames:
			for left: bool in [false, true]:
				var actor := Actor.new()
				actor.setup(catalog)
				actor.position = Vector2((index % 10) * 100 + 82, (index / 10) * 100 + 110)
				view.add_child(actor)
				actor._frame = frame
				actor._texture = catalog.acquire("shiba_" + str(frame.page))
				actor.set_playback(1, true)
				actor.set_facing(left)
				actor.queue_redraw()
				var model := Wardrobe.new()
				for id: String in Wardrobe.ITEMS:
					if id == item or item == "combined": model.equip(Wardrobe.ITEMS[id].slot, id)
				var outfit := Outfit.new()
				outfit.actor = actor
				outfit.catalog = catalog
				outfit.wardrobe = model
				view.add_child(outfit)
				var label := Label.new()
				label.text = str(frame.id).replace("expression", "expr") + (" L" if left else " R")
				label.position = Vector2((index % 10) * 100 + 34, (index / 10) * 100 + 114)
				label.add_theme_font_size_override("font_size", 10)
				label.add_theme_color_override("font_color", Color("3f392e"))
				view.add_child(label)
				index += 1
		await process_frame
		await process_frame
		await process_frame
		RenderingServer.force_draw(false)
		view.get_texture().get_image().save_png(output.path_join(item + "-matrix.png"))
		view.queue_free()
		await process_frame
	quit()
