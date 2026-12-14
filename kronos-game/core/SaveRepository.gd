extends RefCounted
const Format = preload("res://core/StateFormat.gd")
const MAX_SAVE_BYTES := 1024 * 1024
var directory: String
var read_only := false
var rollback_source := ""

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
	if not (data.get("schema_version") is float or data.get("schema_version") is int):
		return {"ok": false, "error": "schema"}
	if int(data.schema_version) == 1:
		if not data.get("state") is Dictionary:
			return {"ok": false, "error": "invalid_state"}
		var migrated_v1: Dictionary = Format.migrate_v1(data.state)
		if migrated_v1.is_empty():
			return {"ok": false, "error": "invalid_state"}
		return {"ok": true, "state": migrated_v1, "migrated": true}
	if int(data.schema_version) == 2:
		if not data.get("state") is Dictionary:
			return {"ok": false, "error": "invalid_state"}
		var migrated_v2: Dictionary = Format.migrate_v2(data.state)
		if migrated_v2.is_empty():
			return {"ok": false, "error": "invalid_state"}
		return {"ok": true, "state": migrated_v2, "migrated": true}
	if int(data.schema_version) == 3:
		if not data.get("state") is Dictionary:
			return {"ok": false, "error": "invalid_state"}
		var migrated_v3: Dictionary = Format.migrate_v3(data.state)
		if migrated_v3.is_empty():
			return {"ok": false, "error": "invalid_state"}
		return {"ok": true, "state": migrated_v3, "migrated": true}
	if int(data.schema_version) == 4:
		if not data.get("state") is Dictionary:
			return {"ok": false, "error": "invalid_state"}
		var migrated_v4: Dictionary = Format.migrate_v4(data.state)
		if migrated_v4.is_empty():
			return {"ok": false, "error": "invalid_state"}
		return {"ok": true, "state": migrated_v4, "migrated": true}
	if int(data.schema_version) == 5:
		if not data.get("state") is Dictionary:
			return {"ok": false, "error": "invalid_state"}
		var migrated_v5: Dictionary = Format.migrate_v5(data.state)
		if migrated_v5.is_empty():
			return {"ok": false, "error": "invalid_state"}
		return {"ok": true, "state": migrated_v5, "migrated": true}
	if int(data.schema_version) == 6:
		if not data.get("state") is Dictionary:
			return {"ok": false, "error": "invalid_state"}
		var migrated_v6: Dictionary = Format.migrate_v6(data.state)
		if migrated_v6.is_empty():
			return {"ok": false, "error": "invalid_state"}
		return {"ok": true, "state": migrated_v6, "migrated": true}
	if int(data.schema_version) == 7:
		if not data.get("state") is Dictionary:
			return {"ok": false, "error": "invalid_state"}
		var migrated_v7: Dictionary = Format.migrate_v7(data.state)
		if migrated_v7.is_empty():
			return {"ok": false, "error": "invalid_state"}
		return {"ok": true, "state": migrated_v7, "migrated": true}
	if int(data.schema_version) == 8:
		if not data.get("state") is Dictionary:
			return {"ok": false, "error": "invalid_state"}
		var migrated_v8: Dictionary = Format.migrate_v8(data.state)
		if migrated_v8.is_empty():
			return {"ok": false, "error": "invalid_state"}
		return {"ok": true, "state": migrated_v8, "migrated": true}
	var from_v9 := int(data.schema_version) == 9
	if from_v9:
		if not data.get("state") is Dictionary or not data.state.get("rpg") is Dictionary or int(data.state.rpg.get("version", 0)) != 9:
			return {"ok": false, "error": "migration_review"}
		var converted := Format.migrate_v9(data.state)
		if converted.is_empty():
			return {"ok": false, "error": "migration_review"}
		data.state = converted
		data.schema_version = Format.VERSION
	if int(data.schema_version) != Format.VERSION:
		return {"ok": false, "error": "newer_schema" if float(data.schema_version) > Format.VERSION else "schema"}
	if not data.get("state") is Dictionary or not Format.valid(data.state):
		return {"ok": false, "error": "invalid_state"}
	var loaded: Dictionary = data.state.duplicate(true)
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
	read_only = false
	var primary := _read(_path("state.json"))
	if primary.ok:
		rollback_source = primary.get("rollback", "")
		return {"ok": true, "state": primary.state, "source": "primary"}
	if primary.error in ["newer_schema", "migration_review"]:
		read_only = true
		return {"ok": false, "error": "newer_schema", "state": Format.fresh(now)}
	for name: String in ["state.previous.json", "state.pending.json"]:
		var candidate := _read(_path(name))
		if candidate.ok:
			rollback_source = candidate.get("rollback", "")
			return {"ok": true, "state": candidate.state, "source": name}
		if candidate.error in ["newer_schema", "migration_review"]:
			read_only = true
			return {"ok": false, "error": "newer_schema", "state": Format.fresh(now)}
	if primary.error == "missing" and not FileAccess.file_exists(_path("state.previous.json")) and not FileAccess.file_exists(_path("state.pending.json")):
		return {"ok": true, "state": Format.fresh(now), "source": "fresh"}
	read_only = true
	return {"ok": false, "error": "recovery_required", "state": Format.fresh(now)}

func save_state(state: Dictionary) -> Error:
	if read_only:
		return ERR_UNAUTHORIZED
	if not Format.valid(state):
		return ERR_INVALID_DATA
	var err := DirAccess.make_dir_recursive_absolute(directory)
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
	var pending := _path("state.pending.json")
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"schema_version": Format.VERSION, "state": state}))
	file.flush()
	err = file.get_error()
	file.close()
	if err != OK:
		return err
	if not _read(pending).ok:
		return ERR_FILE_CORRUPT
	if _read(_path("state.json")).ok:
		err = DirAccess.copy_absolute(_path("state.json"), _path("state.previous.pending.json"))
		if err != OK:
			return err
		err = _replace(_path("state.previous.pending.json"), _path("state.previous.json"))
		if err != OK:
			return err
	return _replace(pending, _path("state.json"))

func _replace(source: String, target: String) -> Error:
	return DirAccess.rename_absolute(source, target)
