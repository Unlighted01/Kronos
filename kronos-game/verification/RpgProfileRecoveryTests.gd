extends SceneTree
const Repo = preload("res://core/SaveRepository.gd")
const Format = preload("res://core/StateFormat.gd")
const Lease = preload("res://core/ProfileLease.gd")
const Faults = preload("res://verification/PersistenceFaults.gd")
var root_path := ""
var total := 0
var failed := 0

func check(label: String, ok: bool) -> void:
	total += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + label)

func write(path: String, payload: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	assert(f != null)
	f.store_string(payload)
	f.close()

func _initialize() -> void:
	_run.call_deferred()

class InterruptedLease extends "res://core/ProfileLease.gd":
	func _publish(temp: String, _target: String, _new_token: String) -> Error:
		var f := FileAccess.open(temp, FileAccess.WRITE)
		if f != null:
			f.store_string("{")
			f.close()
		return ERR_FILE_CANT_WRITE

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--lease-child" in args:
		_child(args)
		return
	root_path = preload("res://verification/TestFixture.gd").isolated_root()
	if root_path.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(root_path)
	var state := Format.fresh(1000)
	var good := JSON.stringify({"schema_version": 10, "state": state})
	var pending := root_path.path_join("state.pending.json")
	write(pending, good)
	var repo := Faults.new(root_path)
	check("pending selected", repo.load_state(1000).get("source") == "state.pending.json")
	var digest := FileAccess.get_sha256(pending)
	state.rpg.resources.wood = 97
	repo.failure = "promote"
	check("failed promotion preserves pending", repo.save_state(state) != OK and FileAccess.get_sha256(pending) == digest)
	var lock := root_path.path_join("session.lock")
	DirAccess.make_dir_absolute(lock)
	var blocked := Lease.new()
	check("absent owner blocks automatic takeover", not blocked.acquire(root_path))
	var primary := root_path.path_join("state.json")
	write(primary, '{"schema_version":10}')
	check("missing state rejected", not repo._read(primary).get("ok", true))
	_test_envelopes()
	_test_recovery()
	_test_leases()
	_test_processes()
	print("RPG_PROFILERECOVERY_TESTS ", total - failed, "/", total)
	quit(1 if failed else 0)

func _test_envelopes() -> void:
	var dir := root_path.path_join("envelopes")
	DirAccess.make_dir_absolute(dir)
	var repo := Repo.new(dir)
	var primary := dir.path_join("state.json")
	var state := Format.fresh(1000)
	var samples := {
		"missing": '{"schema_version":10}', "root": "[]", "malformed": "{",
		"oversized": "x".repeat(Repo.MAX_SAVE_BYTES + 1),
		"fractional": JSON.stringify({"schema_version": 10.75, "state": state}),
		"string schema": JSON.stringify({"schema_version": "10", "state": state}),
		"bad preferences": '{"schema_version":10,"state":{"preferences":[],"rpg":{}}}'
	}
	for bad: Variant in [null, [], "bad", false, 12]:
		samples[type_string(typeof(bad))] = JSON.stringify({"schema_version": 10, "state": bad})
	for label: String in samples:
		write(primary, samples[label])
		var before := FileAccess.get_sha256(primary)
		var result := repo.load_state(1000)
		check("protect " + label, not result.ok and repo.read_only and repo.save_state(state) == ERR_UNAUTHORIZED and FileAccess.get_sha256(primary) == before)
	state.rpg.erase("nodes")
	write(primary, JSON.stringify({"schema_version": 10, "state": state}))
	var filled := repo.load_state(1000)
	check("backfill validated", filled.ok and Format.valid(filled.state) and filled.state.rpg.nodes.size() == Format.NODE_KEYS.size())

func _test_recovery() -> void:
	var state := Format.fresh(1000)
	var good := JSON.stringify({"schema_version": 10, "state": state})
	var names := ["state.json", "state.previous.json", "state.pending.json"]
	for name: String in names:
		var dir := root_path.path_join(name + "-case")
		DirAccess.make_dir_absolute(dir)
		var repo := Faults.new(dir)
		var path := dir.path_join(name)
		var primary := dir.path_join("state.json")
		write(primary, "broken")
		write(path, good)
		var before := FileAccess.get_sha256(path)
		var loaded := repo.load_state(1000)
		check("select " + name, loaded.ok and loaded.source == ("primary" if name == "state.json" else name))
		loaded.state.rpg.resources.wood = 97
		for fault: String in ["write", "promote", "unavailable"]:
			repo.failure = fault
			check(name + " survives " + fault, repo.save_state(loaded.state) != OK and FileAccess.get_sha256(path) == before and Repo.new(dir).load_state(1000).state.rpg.resources.wood != 97)
		repo.failure = ""
		check("retry " + name, repo.save_state(loaded.state) == OK and Repo.new(dir).load_state(1000).state.rpg.resources.wood == 97)
		var hashes := {}
		for n: String in names:
			var file := dir.path_join(n)
			write(file, '{"schema_version":11}' if n == name else good)
			hashes[file] = FileAccess.get_sha256(file)
		var protected := repo.load_state(1000)
		var intact: bool = not protected.ok and protected.error == "newer_schema" and repo.save_state(state) == ERR_UNAUTHORIZED
		for file: String in hashes:
			intact = intact and hashes[file] == FileAccess.get_sha256(file)
		check("future schema preserved in " + name, intact)
		write(primary, "broken")
		write(dir.path_join("state.previous.json"), good)
		write(dir.path_join("state.pending.json"), good)
		check("previous precedes pending " + name, repo.load_state(1000).source == "state.previous.json")

func _test_leases() -> void:
	var dir := root_path.path_join("lease")
	var lock := dir.path_join("session.lock")
	var owner := lock.path_join("owner.json")
	var failed_owner := InterruptedLease.new()
	check("interrupted publication cleans up", not failed_owner.acquire(dir) and not DirAccess.dir_exists_absolute(lock))
	DirAccess.make_dir_absolute(lock)
	var first := Lease.new()
	for text: String in ["{", "[]", '{"pid":1.5}', '{"pid":0}', '{"pid":789,"token":null}']:
		write(owner, text)
		check("ambiguous lock protected " + text, not first.acquire(dir) and first.incomplete and FileAccess.get_file_as_string(owner) == text)
	check("offline quarantine", DirAccess.rename_absolute(lock, lock + ".quarantined") == OK and first.acquire(dir))
	var original := FileAccess.get_file_as_string(owner)
	var repo := Repo.new(dir)
	repo.lease = first
	check("token owner can save", repo.save_state(Format.fresh(1000)) == OK)
	var before := FileAccess.get_sha256(dir.path_join("state.json"))
	# Simulate replacement by another lease in the same process without removing it.
	var replacement := JSON.stringify({"pid": OS.get_process_id(), "token": "a".repeat(32)})
	write(owner, replacement)
	check("stale writer refused", repo.save_state(Format.fresh(2000)) == ERR_UNAUTHORIZED and FileAccess.get_sha256(dir.path_join("state.json")) == before)
	first.release()
	check("stale release preserves replacement", FileAccess.get_file_as_string(owner) == replacement)
	write(owner, original)
	check("live PID blocks duplicate", not Lease.new().acquire(dir))

func _child(args: PackedStringArray) -> void:
	var dir := args[-1].replace("\\", "/").simplify_path()
	var temp := OS.get_environment("TEMP").replace("\\", "/").simplify_path()
	if dir.get_file() != "processes" or dir.get_base_dir().get_base_dir() != temp or not dir.get_base_dir().get_file().begins_with("kronos-test-"):
		quit(2)
		return
	var lease := Lease.new()
	var acquired := lease.acquire(dir)
	var repo := Repo.new(dir)
	repo.lease = lease
	var loaded := repo.load_state(1000)
	var result := repo.save_state(Format.fresh(2000))
	if "--abandon" in args:
		# Exit without release to leave a real, verifiably dead process ID.
		quit(0 if acquired and loaded.ok and result == OK else 1)
	else:
		lease.release()
		quit(0 if not acquired and repo.read_only and result == ERR_UNAUTHORIZED else 1)

func _test_processes() -> void:
	var dir := root_path.path_join("processes")
	var lease := Lease.new()
	var repo := Repo.new(dir)
	repo.lease = lease
	check("first process writes", lease.acquire(dir) and repo.save_state(Format.fresh(1000)) == OK)
	var owner := dir.path_join("session.lock/owner.json")
	var before := FileAccess.get_sha256(owner)
	check("unbound repository cannot bypass lease", Repo.new(dir).save_state(Format.fresh(3000)) == ERR_UNAUTHORIZED)
	var args := ["--headless", "--log-file", root_path.path_join("contender.log"), "--script", "res://verification/RpgProfileRecoveryTests.gd", "--", "--lease-child", dir]
	# Exercise the independent PID check even after the publication grace period.
	OS.delay_msec(Lease.PUBLICATION_GRACE_SECONDS * 1000)
	var output := []
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	check("second process denied while owner lives", code == 0 and before == FileAccess.get_sha256(owner) and lease.owns(dir) and repo.load_state(1000).state.last_seen_unix == 1000)
	lease.release()
	args.insert(args.size() - 1, "--abandon")
	args[2] = root_path.path_join("abandon.log")
	code = OS.execute(OS.get_executable_path(), args, output, true)
	check("dead process left published lease", code == 0 and FileAccess.file_exists(owner))
	check("recent publication protected", not lease.acquire(dir) and FileAccess.file_exists(owner))
	OS.delay_msec(Lease.PUBLICATION_GRACE_SECONDS * 1000)
	check("dead owner reclaimed", lease.acquire(dir) and lease.owns(dir) and repo.load_state(1000).state.last_seen_unix == 2000)
	lease.release()
	check("clean release", not DirAccess.dir_exists_absolute(dir.path_join("session.lock")))
