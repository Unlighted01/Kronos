extends RefCounted
const SIZE := Vector2i(480, 180)
const SOLIDS := [Rect2(0, 170, 480, 20), Rect2(-16, -32, 16, 232), Rect2(480, -32, 16, 232), Rect2(-16, -8, 512, 20), Rect2(190, 154, 45, 16), Rect2(235, 138, 50, 32), Rect2(320, 92, 85, 12)]
const ANCHORS := [Vector2(60, 170), Vector2(155, 170), Vector2(210, 154), Vector2(260, 138), Vector2(355, 92), Vector2(425, 170)]
const EDGES := {0: [1], 1: [0, 2], 2: [1, 3], 3: [2, 4], 4: [5], 5: [3]}
const LAUNCH_X := {"1:2": 164.0, "2:3": 211.0, "3:4": 278.0, "5:3": 303.0}

static func route(start: int, finish: int) -> Array[int]:
	if not EDGES.has(start) or not EDGES.has(finish):
		return []
	var queue: Array[int] = [start]
	var parents := {start: -1}
	while not queue.is_empty():
		var node: int = queue.pop_front()
		if node == finish:
			var result: Array[int] = []
			var current := finish
			while current != start:
				result.push_front(current)
				current = parents[current]
			return result
		for neighbor: int in EDGES[node]:
			if not parents.has(neighbor):
				parents[neighbor] = node
				queue.append(neighbor)
	return []

static func nearest(point: Vector2) -> int:
	var best := 0
	var distance := INF
	for index: int in ANCHORS.size():
		var value := point.distance_squared_to(ANCHORS[index])
		if value < distance:
			distance = value
			best = index
	return best
