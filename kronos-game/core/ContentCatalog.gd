extends RefCounted
## No preload registry: only requested resources enter a bounded cache.
const CACHE_LIMIT := 8
var _paths: Dictionary = {}
var _cache: Dictionary = {}
var _recent: Array[String] = []

func register(id: String, path: String) -> bool:
	var canonical := path.simplify_path()
	if id.is_empty() or id.length() > 128 or not canonical.begins_with("res://content/") or _paths.has(id):
		return false
	_paths[id] = canonical
	return true

func acquire(id: String) -> Resource:
	if not _paths.has(id):
		return null
	if not _cache.has(id):
		if not ResourceLoader.exists(_paths[id]):
			return null
		var resource := ResourceLoader.load(_paths[id], "", ResourceLoader.CACHE_MODE_REUSE)
		if resource == null:
			return null
		_cache[id] = resource
	_recent.erase(id)
	_recent.append(id)
	while _recent.size() > CACHE_LIMIT:
		_cache.erase(_recent.pop_front())
	return _cache[id]

func release_all() -> void:
	_cache.clear()
	_recent.clear()

func release(id: String) -> void:
	_cache.erase(id)
	_recent.erase(id)

func cached_count() -> int:
	return _cache.size()
