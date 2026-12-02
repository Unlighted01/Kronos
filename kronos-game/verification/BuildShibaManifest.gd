extends SceneTree
## Authoring-only alpha analysis; source PNGs are never rewritten.
func _initialize() -> void:
	var frames: Array = []
	for page: String in ["motion", "expression", "sleep"]:
		var image := Image.load_from_file("res://content/shiba/%s.png" % page)
		var rows := 1 if page == "sleep" else 4
		for row: int in rows:
			var columns := 5 if page == "expression" and row == 3 else 4
			for col: int in columns:
				var cell := Rect2i(col * image.get_width() / columns, row * image.get_height() / rows, image.get_width() / columns, image.get_height() / rows)
				var nominal_pivot_x := cell.position.x + cell.size.x * 0.5
				if page == "expression" and row == 3:
					var boundaries := [0, 267, 515, 751, 995, image.get_width()]
					cell = Rect2i(boundaries[col], cell.position.y, boundaries[col + 1] - boundaries[col], cell.size.y)
				var bounds := largest_component(image, cell)
				var factor := 0.14 if page == "sleep" else 0.25
				var pivot := Vector2(nominal_pivot_x, bounds.end.y)
				var offset := (Vector2(bounds.position) - pivot) * factor
				var size := Vector2(bounds.size) * factor
				var head := Vector2(offset.x + size.x * 0.76, offset.y + size.y * 0.23)
				var face := Vector2(offset.x + size.x * 0.91, offset.y + size.y * 0.34)
				if page == "sleep":
					head = Vector2(offset.x + size.x * 0.76, offset.y + size.y * 0.6)
					face = Vector2(offset.x + size.x * 0.94, offset.y + size.y * 0.76)
				var frame := {"id": "%s_%d_%d" % [page, row, col], "page": page, "rect": [bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y], "page_size": [image.get_width(), image.get_height()], "offset": [offset.x, offset.y], "size": [size.x, size.y], "sockets": {"head": [head.x, head.y], "face": [face.x, face.y], "neck": [head.x - 3, head.y + 13], "body": [offset.x + size.x * 0.47, offset.y + size.y * 0.58]}}
				frames.append(frame)
	# Authored attachment coordinates follow the actual head pose, not cell centers.
	for frame: Dictionary in frames:
		var offset := Vector2(float(frame.offset[0]), float(frame.offset[1]))
		var size := Vector2(float(frame.size[0]), float(frame.size[1]))
		var points := {"head": Vector2(0.74, 0.13), "face": Vector2(0.94, 0.40), "neck": Vector2(0.64, 0.46), "body": Vector2(0.43, 0.64)}
		if frame.page == "sleep":
			points = {"head": Vector2(0.75, 0.23), "face": Vector2(0.94, 0.78), "neck": Vector2(0.62, 0.70), "body": Vector2(0.42, 0.63)}
		elif frame.id in ["motion_3_0", "motion_3_3"]:
			points.head = Vector2(0.76, 0.25)
			points.face = Vector2(0.96, 0.59)
			points.neck = Vector2(0.65, 0.65)
		elif frame.id == "expression_1_2":
			points.head = Vector2(0.68, 0.14)
			points.face = Vector2(0.82, 0.70)
			points.neck = Vector2(0.57, 0.62)
		elif frame.id == "expression_1_3":
			points.face = Vector2(0.89, 0.53)
			points.neck = Vector2(0.56, 0.58)
		elif frame.id in ["expression_2_0", "expression_2_1"]:
			points.face = Vector2(0.95, 0.30)
		for socket_name: String in points:
			var p: Vector2 = offset + size * points[socket_name]
			frame.sockets[socket_name] = [p.x, p.y]
		frame.contacts = [[offset.x + size.x * 0.25, 0.0], [offset.x + size.x * 0.75, 0.0]]
	var file := FileAccess.open("res://content/shiba/frames.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "frames": frames}, "\t"))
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
