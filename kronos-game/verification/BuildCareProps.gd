extends SceneTree
func _initialize() -> void:
	var image := Image.load_from_file("res://content/care/props.png")
	var names := ["bed", "empty", "porridge3", "porridge2", "porridge1", "water3", "water2", "water1", "berry3", "berry2", "berry1", "crumb", "cup3", "cup2", "cup1", "ball"]
	var frames := {}
	for index: int in 16:
		var cell := Rect2i((index % 4) * image.get_width() / 4, (index / 4) * image.get_height() / 4, image.get_width() / 4, image.get_height() / 4)
		var r := largest_component(image, cell)
		frames[names[index]] = [r.position.x, r.position.y, r.size.x, r.size.y]
	var file := FileAccess.open("res://content/care/props.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"page_size": [image.get_width(), image.get_height()], "frames": frames}, "\t"))
	file.close()
	quit()

func largest_component(image: Image, cell: Rect2i) -> Rect2i:
	var visited := PackedByteArray()
	visited.resize(cell.size.x * cell.size.y)
	var largest := 0
	var best := Rect2i()
	for y: int in cell.size.y:
		for x: int in cell.size.x:
			var index := y * cell.size.x + x
			if visited[index] or image.get_pixelv(cell.position + Vector2i(x, y)).a < 0.45:
				continue
			var queue: Array[Vector2i] = [Vector2i(x, y)]
			visited[index] = 1
			var cursor := 0
			var low := Vector2i(x, y)
			var high := low
			while cursor < queue.size():
				var point := queue[cursor]
				cursor += 1
				low = low.min(point)
				high = high.max(point)
				for delta: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var next := point + delta
					if next.x < 0 or next.y < 0 or next.x >= cell.size.x or next.y >= cell.size.y:
						continue
					var target := next.y * cell.size.x + next.x
					if visited[target] or image.get_pixelv(cell.position + next).a < 0.45:
						continue
					visited[target] = 1
					queue.append(next)
			if cursor > largest:
				largest = cursor
				best = Rect2i(cell.position + low, high - low + Vector2i.ONE)
	assert(largest > 200, "Empty/invalid sprite cell")
	assert(best.position.x > cell.position.x and best.end.x < cell.end.x, "Sprite touches slicing boundary; author an explicit region")
	return best.grow(1).intersection(cell)
