extends RefCounted
const Format = preload("res://core/StateFormat.gd")
const MAX_SAVE_BYTES := 1024 * 1024
var directory: String
var read_only := false
var rollback_source := ""
const Lease = preload("res://core/ProfileLease.gd")
var lease: Lease

func _init(root: String = "user://kronos-rpg") -> void:
	directory = ProjectSettings.globalize_path(root)

func _path(name: String) -> String:
	return directory.path_join(name)

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "missing"}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "unreadable"}
	if file.get_length() > MAX_SAVE_BYTES:
		return {"ok": false, "error": "oversized"}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK or not parser.data is Dictionary:
		return {"ok": false, "error": "corrupt"}
	var data: Dictionary = parser.data
	var version: Variant = data.get("schema_version")
	if not (version is float or version is int) or not is_finite(float(version)) or version < 1 or floor(float(version)) != version:
		return {"ok": false, "error": "schema"}
	if version > Format.VERSION:
		return {"ok": false, "error": "newer_schema"}
	var from_v9 := int(version) == 9
	var invalid := {"ok": false, "error": "migration_review" if from_v9 else "invalid_state"}
	if not data.get("state") is Dictionary:
		return invalid
	var state: Dictionary = data.state
	if from_v9 and (not state.get("rpg") is Dictionary or not Format._is_int(state.rpg.get("version"), 9, 9)):
		return invalid
	match int(version):
		1: state = Format.migrate_v1(state)
		2: state = Format.migrate_v2(state)
		3: state = Format.migrate_v3(state)
		4: state = Format.migrate_v4(state)
		5: state = Format.migrate_v5(state)
		6: state = Format.migrate_v6(state)
		7: state = Format.migrate_v7(state)
		8: state = Format.migrate_v8(state)
		9: state = Format.migrate_v9(state)
		Format.VERSION: Format.backfill_nodes_inplace(state)
		_: return invalid
	if not Format.valid(state):
		return invalid
	if version < 9:
		return {"ok": true, "state": state, "migrated": true}
	var loaded: Dictionary = state.duplicate(true)
	# Keep an unresolved defeat intact until the normal return transaction commits.
	if loaded.rpg.world.active_world == "expedition":
		var survivor := false
		for cid in loaded.rpg.active_party:
			var hero: Dictionary = loaded.rpg.characters[cid]
			if int(hero.hp) > 0 and not bool(hero.status.get("incapacitated", false)):
				survivor = true
				break
		if not survivor:
			return {"ok": true, "state": loaded, "rollback": path if from_v9 else ""}
		if loaded.rpg.get("outbreak") is Dictionary:
			loaded.rpg.outbreak.active = false
	loaded.rpg.phase = "safe"
	if loaded.rpg.get("world") is Dictionary:
		var aw := str(loaded.rpg.world.get("active_world", "town"))
		loaded.rpg.world.substate = "expedition_explore" if aw == "expedition" else "town_safe"
	if loaded.rpg.get("projects") is Dictionary:
		for pid: Variant in loaded.rpg.projects:
			if loaded.rpg.projects[pid] is Dictionary:
				loaded.rpg.projects[pid].raid_eligible = false
	if loaded.rpg.get("characters") is Dictionary:
		for cid: Variant in loaded.rpg.characters:
			var ch: Variant = loaded.rpg.characters[cid]
			if ch is Dictionary and ch.get("status") is Dictionary:
				ch.status.training_raid_eligible = false
	if loaded.rpg.get("buildings") is Dictionary:
		for bid_v: Variant in loaded.rpg.buildings:
			var b: Variant = loaded.rpg.buildings[bid_v]
			if b is Dictionary and b.get("service") is Dictionary and b.service.has("raid_eligible"):
				b.service.raid_eligible = false
	return {"ok": true, "state": loaded, "rollback": path if from_v9 else ""}

func load_state(now: int) -> Dictionary:
	read_only = lease != null and not lease.owns(directory)
	rollback_source = ""
	var chosen := {}
	var all_missing := true
	# Keep recovery priority, but do not rotate over an unsupported backup.
	for name: String in ["state.json", "state.previous.json", "state.pending.json"]:
		var candidate := _read(_path(name))
		if candidate.get("error") == "missing":
			continue
		all_missing = false
		if candidate.get("error") in ["newer_schema", "migration_review", "unreadable"]:
			read_only = true
			return {"ok": false, "error": candidate.error, "state": Format.fresh(now)}
		if candidate.ok and chosen.is_empty():
			rollback_source = candidate.get("rollback", "")
			chosen = {"ok": true, "state": candidate.state, "source": "primary" if name == "state.json" else name}
	if not chosen.is_empty():
		return chosen
	if all_missing:
		return {"ok": true, "state": Format.fresh(now), "source": "fresh"}
	read_only = true
	return {"ok": false, "error": "recovery_required", "state": Format.fresh(now)}

func save_state(state: Dictionary) -> Error:
	if read_only:
		return ERR_UNAUTHORIZED
	if lease != null:
		if not lease.owns(directory):
			read_only = true
			return ERR_UNAUTHORIZED
		return _save_owned(state)
	# Standalone tools also need an exclusive writer, even if they skip load_state.
	var temporary := Lease.new()
	if not temporary.acquire(directory):
		return ERR_UNAUTHORIZED
	var current := load_state(0)
	var result := _save_owned(state) if current.ok else ERR_UNAUTHORIZED
	temporary.release()
	return result

func _save_owned(state: Dictionary) -> Error:
	if not Format.valid(state):
		return ERR_INVALID_DATA
	var err := _prepare_directory()
	if err != OK:
		return err
	if not rollback_source.is_empty():
		var backup := _path("state.v9.rollback.json")
		if not FileAccess.file_exists(backup):
			var staging := _path("state.v9.rollback.pending")
			err = DirAccess.copy_absolute(rollback_source, staging)
			if err != OK or FileAccess.get_sha256(staging) != FileAccess.get_sha256(rollback_source):
				return ERR_FILE_CANT_WRITE
			err = _replace(staging, backup)
			if err != OK:
				return err
		if FileAccess.get_sha256(backup) != FileAccess.get_sha256(rollback_source):
			return ERR_FILE_CORRUPT
		rollback_source = ""
	# A previous crash may have left the only good snapshot at state.pending.json.
	# Never open a recovery candidate for writing.
	var pending := _path("state.staging.json")
	err = _write_staged(pending, JSON.stringify({"schema_version": Format.VERSION, "state": state}))
	if err != OK:
		return err
	if not _read(pending).ok:
		return ERR_FILE_CORRUPT
	var primary := _read(_path("state.json"))
	if primary.get("error") in ["newer_schema", "migration_review", "unreadable"]:
		read_only = true
		return ERR_UNAUTHORIZED
	if primary.ok:
		err = DirAccess.copy_absolute(_path("state.json"), _path("state.previous.pending.json"))
		if err != OK:
			return err
		err = _replace(_path("state.previous.pending.json"), _path("state.previous.json"))
		if err != OK:
			return err
	# Keep first-save crash recovery while leaving an existing pending copy intact.
	if not FileAccess.file_exists(_path("state.pending.json")):
		err = _replace(pending, _path("state.pending.json"))
		if err != OK:
			return err
		pending = _path("state.pending.json")
	return _replace(pending, _path("state.json"))

func _prepare_directory() -> Error:
	return DirAccess.make_dir_recursive_absolute(directory)

func _write_staged(path: String, payload: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(payload)
	file.flush()
	var err := file.get_error()
	file.close()
	return err

func _replace(source: String, target: String) -> Error:
	return DirAccess.rename_absolute(source, target)
