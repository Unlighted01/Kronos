extends SceneTree
const Actor = preload("res://pet/ShibaActor.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
const Animations = preload("res://pet/ShibaAnimations.gd")
var checks: Array = []
var events: Array = []
var cancelled: Array = []

func check(label: String, passed: bool) -> void:
	checks.append({"name": label, "passed": passed})
	if not passed:
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var catalog := Catalog.new()
	var actor := Actor.new()
	actor.setup(catalog)
	root.add_child(actor)
	actor.set_playback(1, true)
	actor.animation_event.connect(func(event_name: String, id: int): events.append([event_name, id]))
	actor.animation_cancelled.connect(func(name_value: String, id: int): cancelled.append([name_value, id]))
	var frames: Dictionary = actor._frames
	check("37 explicitly mapped poses", frames.size() == 37)
	for clip_name: String in Animations.clips():
		var valid := Animations.duration(clip_name) > 0
		for step: Array in Animations.CLIPS[clip_name]:
			valid = valid and frames.has(step[0]) and float(step[1]) >= 0.1
		check("valid clip " + clip_name, valid)
	for frame: Dictionary in frames.values():
		var rect: Array = frame.rect
		var dimensions: Array = frame.page_size
		check("bounded frame " + frame.id, float(rect[0]) >= 0 and float(rect[1]) >= 0 and float(rect[0]) + float(rect[2]) <= float(dimensions[0]) and float(rect[1]) + float(rect[3]) <= float(dimensions[1]))
	check("sleep is low horizontal silhouette", float(frames.sleep_0_1.size[1]) < 40 and float(frames.sleep_0_1.size[0]) > 65)
	var bytes := 0
	var pages: Array = []
	for page: String in ["motion", "expression", "sleep"]:
		var texture := catalog.acquire("shiba_" + page) as Texture2D
		check("bounded texture " + page, texture != null and texture.get_width() <= 1024 and texture.get_height() <= 1024)
		bytes += texture.get_width() * texture.get_height() * 4
		pages.append({"page": page, "width": texture.get_width(), "height": texture.get_height(), "rgba8_bytes": texture.get_width() * texture.get_height() * 4})
	check("three pages under 10 MiB base RGBA8", bytes <= 10 * 1024 * 1024)
	for clip_name: String in Animations.clips():
		actor.play(clip_name)
		for step: int in Animations.CLIPS[clip_name].size():
			actor.frame_index = step
			actor._apply_frame()
			actor.set_facing(false)
			var right := actor.socket_position("face")
			actor.set_facing(true)
			var left := actor.socket_position("face")
			check("mirrored face " + clip_name + str(step), is_equal_approx(right.x, -left.x) and is_equal_approx(right.y, left.y))
			check("attachment tracks pose " + clip_name + str(step), actor.attachments.face.position.is_equal_approx(left))
	actor.play("eat")
	var eat_id := actor.action_id
	events.clear()
	actor._advance()
	check("one bite cue at bite pose", events == [["bite", eat_id]])
	actor.play("idle")
	actor._advance()
	check("cancel removes pending swallow", events == [["bite", eat_id]] and cancelled.any(func(item: Array): return item[1] == eat_id))
	actor.play("eat")
	eat_id = actor.action_id
	events.clear()
	for index: int in 3:
		actor._advance()
	check("bite and swallow share action token", events == [["bite", eat_id], ["swallow", eat_id]])
	var cancels_before := cancelled.size()
	actor._advance()
	check("completed action is not cancelled", cancelled.size() == cancels_before and actor.clip == "idle")
	actor.set_facing(false)
	actor.play("turn")
	actor._advance()
	actor._advance()
	check("turn flips only at authored event", actor.facing_left)
	actor.play("sleep")
	actor._advance()
	actor._advance()
	actor._advance()
	check("sleep loop excludes entry pose", actor.frame_index == 1)
	actor.play("walk")
	var frozen := actor.frame_index
	await create_timer(0.25).timeout
	check("paused playback stays on pose", actor.frame_index == frozen)
	var duplicate := Actor.new()
	duplicate.setup(catalog)
	root.add_child(duplicate)
	check("texture shared between actors", actor._texture == duplicate._texture)
	duplicate.queue_free()
	actor.queue_free()
	await process_frame
	catalog.release_all()
	check("cache releases all textures", catalog.cached_count() == 0)
	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	var output := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--test-output="):
			output = arg.substr(14)
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		file.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failures.size(), "failed": failures.size(), "textures": pages, "rgba8_total_bytes": bytes}, "\t"))
		file.close()
	quit(0 if failures.is_empty() else 1)
