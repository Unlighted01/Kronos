extends SceneTree
const Format = preload("res://core/StateFormat.gd")
const Repo = preload("res://core/SaveRepository.gd")
const World = preload("res://core/WorldSession.gd")
const Catalog = preload("res://core/ContentCatalog.gd")
const Lease = preload("res://core/ProfileLease.gd")
const Shell = preload("res://desktop/DesktopShell.gd")
var checks: Array[Dictionary] = []
var test_root := ""

class FailedReplace extends "res://core/SaveRepository.gd":
	func _replace(source: String, target: String) -> Error:
		if target.ends_with("/state.json"):
			return ERR_FILE_CANT_WRITE
		return super._replace(source, target)

func _initialize() -> void:
	_run.call_deferred()

func check(name: String, passed: bool) -> void:
	checks.append({"name": name, "passed": passed})
	if not passed:
		push_error(name)

func write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert(file != null)
	file.store_string(text)
	file.close()

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--test-root="):
			test_root = arg.trim_prefix("--test-root=")
	if test_root.is_empty():
		push_error("An isolated --test-root is required")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(test_root)
	var repo := Repo.new(test_root.path_join("roundtrip"))
	check("fresh profile", repo.load_state(1000).source == "fresh")
	var state := Format.fresh(1000)
	check("first save", repo.save_state(state) == OK)
	state.elapsed_world_seconds = 10.0
	check("replace existing save", repo.save_state(state) == OK)
	check("roundtrip", repo.load_state(1000).state.elapsed_world_seconds == 10.0)
	write(repo.directory.path_join("state.json"), "{broken")
	var recovered := repo.load_state(1000)
	check("corrupt primary recovers last valid backup", recovered.ok and recovered.source == "state.previous.json" and recovered.state.elapsed_world_seconds == 0.0)
	check("recovered state can be persisted", repo.save_state(recovered.state) == OK)
	write(repo.directory.path_join("state.json"), JSON.stringify({"schema_version": 99, "state": state}))
	var before := FileAccess.get_file_as_string(repo.directory.path_join("state.json"))
	check("newer schema does not downgrade to backup", repo.load_state(1000).get("error") == "newer_schema")
	check("newer schema is read-only", repo.save_state(state) == ERR_UNAUTHORIZED and FileAccess.get_file_as_string(repo.directory.path_join("state.json")) == before)
	var corrupt := Repo.new(test_root.path_join("corrupt"))
	DirAccess.make_dir_recursive_absolute(corrupt.directory)
	write(corrupt.directory.path_join("state.json"), "bad")
	check("no valid backup requires recovery", corrupt.load_state(1000).get("error") == "recovery_required" and corrupt.read_only)
	var atomic := Repo.new(test_root.path_join("atomic"))
	check("atomic fixture", atomic.save_state(state) == OK)
	before = FileAccess.get_file_as_string(atomic.directory.path_join("state.json"))
	var failing := FailedReplace.new(atomic.directory)
	state.elapsed_world_seconds = 30.0
	check("failed final rename reports failure", failing.save_state(state) == ERR_FILE_CANT_WRITE)
	check("failed rename preserves primary", FileAccess.get_file_as_string(atomic.directory.path_join("state.json")) == before)
	var bad := state.duplicate(true)
	bad.elapsed_world_seconds = NAN
	check("nonfinite time rejected", atomic.save_state(bad) == ERR_INVALID_DATA)
	bad = state.duplicate(true)
	bad.pet.room_id = "missing_room"
	check("dangling room rejected", atomic.save_state(bad) == ERR_INVALID_DATA)
	bad = state.duplicate(true)
	bad.preferences.ui_scale = 99
	check("invalid scale rejected", not Format.valid(bad))
	var world := World.new(Format.fresh(1000), 1100, 0)
	check("offline interval applied once", world.state.elapsed_world_seconds == 100.0)
	var snapshot := world.checkpoint(1100, 0)
	var reload := World.new(snapshot, 1100, 0)
	check("reload does not reclaim elapsed interval", reload.state.elapsed_world_seconds == 100.0)
	reload.checkpoint(1101, 1000)
	reload.checkpoint(1101, 1000)
	check("same monotonic checkpoint not duplicated", reload.state.elapsed_world_seconds == 101.0)
	reload.checkpoint(999999, 2000)
	check("wall clock jump cannot multiply running time", reload.state.elapsed_world_seconds == 102.0)
	var capped := World.new(Format.fresh(1000), 1000000, 0)
	check("offline interval capped at eight hours", capped.state.elapsed_world_seconds == 28800.0)
	var backward := World.new(Format.fresh(1000), 900, 0)
	check("backwards clock does not reset durable watermark", backward.state.elapsed_world_seconds == 0.0 and backward.state.last_seen_unix == 1000)
	backward.checkpoint(900, 1000000000)
	check("long suspended interval capped", backward.state.elapsed_world_seconds == 28800.0)
	var catalog := Catalog.new()
	check("catalog rejects traversal", not catalog.register("bad", "res://content/../../legacy.gd"))
	check("catalog rejects foreign resource roots", not catalog.register("bad", "user://resource.tres"))
	var held: Array[Resource] = []
	for index: int in 12:
		var resource := Resource.new()
		var path := "res://content/test_%d.tres" % index
		resource.take_over_path(path)
		held.append(resource)
		catalog.register(str(index), path)
		check("lazy resource %d" % index, catalog.acquire(str(index)) == resource)
	check("cache stays bounded", catalog.cached_count() == Catalog.CACHE_LIMIT)
	catalog.release_all()
	check("inactive cache release", catalog.cached_count() == 0)
	check("negative-coordinate monitor clamping", Shell.bounded_position(Vector2i(-3000, 500), Vector2i(480, 240), Rect2i(-1920, 0, 1920, 1080)) == Vector2i(-1920, 500))
	check("removed monitor position recovers", Shell.bounded_position(Vector2i(5000, 5000), Vector2i(480, 240), Rect2i(0, 0, 1920, 1080)) == Vector2i(1440, 840))
	var first := Lease.new()
	var second := Lease.new()
	check("first profile lease", first.acquire(test_root.path_join("lease")))
	check("second process writer refused", not second.acquire(test_root.path_join("lease")))
	first.release()
	check("released lease reusable", second.acquire(test_root.path_join("lease")))
	second.release()
	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	write(test_root.path_join("results.json"), JSON.stringify({"checks": checks, "passed": checks.size() - failures.size(), "failed": failures.size()}, "\t"))
	print("CORE_TESTS ", checks.size() - failures.size(), "/", checks.size())
	quit(0 if failures.is_empty() else 1)
