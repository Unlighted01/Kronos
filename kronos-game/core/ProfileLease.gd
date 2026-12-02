extends RefCounted
## Atomic directory creation prevents two processes from writing one profile.
var _directory := ""
var _owned := false

func acquire(profile: String) -> bool:
	_directory = ProjectSettings.globalize_path(profile).path_join("session.lock")
	if DirAccess.make_dir_recursive_absolute(_directory.get_base_dir()) != OK:
		return false
	if DirAccess.dir_exists_absolute(_directory):
		var file := FileAccess.open(_directory.path_join("owner.json"), FileAccess.READ)
		if file == null:
			return false
		var owner: Variant = JSON.parse_string(file.get_as_text())
		file.close()
		if not owner is Dictionary or not owner.get("pid") is float and not owner.get("pid") is int:
			return false
		if int(owner.pid) <= 0 or OS.is_process_running(int(owner.pid)):
			return false
		if DirAccess.remove_absolute(_directory.path_join("owner.json")) != OK or DirAccess.remove_absolute(_directory) != OK:
			return false
	if DirAccess.make_dir_absolute(_directory) != OK:
		return false
	var file := FileAccess.open(_directory.path_join("owner.json"), FileAccess.WRITE)
	if file == null:
		DirAccess.remove_absolute(_directory)
		return false
	file.store_string(JSON.stringify({"pid": OS.get_process_id()}))
	file.flush()
	var result := file.get_error()
	file.close()
	_owned = result == OK
	return _owned

func release() -> void:
	if _owned:
		DirAccess.remove_absolute(_directory.path_join("owner.json"))
		DirAccess.remove_absolute(_directory)
		_owned = false
