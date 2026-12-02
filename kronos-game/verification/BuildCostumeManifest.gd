extends SceneTree
func _initialize() -> void:
	var pages: Dictionary = {}
	for item: String in ["cap", "bandana", "vest"]:
		var image := Image.load_from_file("res://content/costumes/" + item + ".png")
		var frames: Array = []
		for index: int in 3:
			var cell := Rect2i(index * image.get_width() / 3, 0, image.get_width() / 3, image.get_height())
			if item == "vest":
				var edges := [0, 820, 1470, image.get_width()]
				cell = Rect2i(edges[index], 0, edges[index + 1] - edges[index], image.get_height())
			var used := largest_component(image, cell)

			frames.append([used.position.x, used.position.y, used.size.x, used.size.y])
		pages[item] = {"size": [image.get_width(), image.get_height()], "frames": frames}
	var file := FileAccess.open("res://content/costumes/frames.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(pages, "\t"))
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

