extends SceneTree
const Actor = preload("res://pet/ShibaActor.gd")
const Catalog = preload("res://core/ContentCatalog.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(960, 690)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := Control.new()
	viewport.add_child(canvas)
	var paper := ColorRect.new()
	paper.color = Color("f3eddc")
	paper.size = Vector2(960, 690)
	canvas.add_child(paper)
	var heading := Label.new()
	heading.text = "Kronos · Shiba pose study"
	heading.position = Vector2(22, 16)
	heading.add_theme_color_override("font_color", Color("3f392e"))
	heading.add_theme_font_size_override("font_size", 24)
	canvas.add_child(heading)
	var catalog := Catalog.new()
	var source := Actor.new()
	source.setup(catalog)
	var index := 0
	for frame: Dictionary in source._frames.values():
		var origin := Vector2(60 + (index % 8) * 120, 140 + (index / 8) * 122)
		var actor := Actor.new()
		actor.setup(catalog)
		actor.position = origin
		canvas.add_child(actor)
		actor.set_playback(1, true)
		actor._frame = frame
		actor._texture = catalog.acquire("shiba_" + str(frame.page)) as Texture2D
		actor.queue_redraw()
		var label := Label.new()
		label.text = frame.id
		label.position = origin + Vector2(-48, 8)
		label.add_theme_color_override("font_color", Color("3f392e"))
		label.add_theme_font_size_override("font_size", 11)
		canvas.add_child(label)
		index += 1
	source.free()
	var note := Label.new()
	note.text = "37 mapped poses · native logical scale · ground-aligned regions · three bounded atlas pages"
	note.position = Vector2(22, 652)
	note.add_theme_color_override("font_color", Color("3f392e"))
	note.add_theme_font_size_override("font_size", 14)
	canvas.add_child(note)
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-output="):
			viewport.get_texture().get_image().save_png(arg.substr(17))
	quit()
