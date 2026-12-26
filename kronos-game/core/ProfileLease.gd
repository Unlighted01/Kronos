extends RefCounted
## The lock directory reserves the profile while its owner record is published.
const PUBLICATION_GRACE_SECONDS := 3
var _directory := ""
var _token := ""
var incomplete := false

func _owner() -> Dictionary:
	var f := FileAccess.open(_directory.path_join("owner.json"), FileAccess.READ)
	if f == null or f.get_length() > 4096:
		return {}
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	var record: Dictionary = json.data
	var pid: Variant = record.get("pid")
	if not (pid is float or pid is int) or not is_finite(float(pid)) or pid < 1 or pid > 4294967295 or floor(float(pid)) != pid:
		return {}
	# Older builds published only the PID.
	if record.has("token"):
		var token: Variant = record.token
		if not token is String or token.length() != 32 or not token.is_valid_hex_number():
			return {}
	elif record.size() != 1:
		return {}
	return record

func owns(profile: String) -> bool:
	if _token.is_empty() or ProjectSettings.globalize_path(profile).path_join("session.lock") != _directory:
		return false
	var record := _owner()
	return record.get("token") == _token and int(record.pid) == OS.get_process_id()

func _confirmed_dead(pid: int) -> bool:
	if pid == OS.get_process_id() or OS.is_process_running(pid):
		return false
	# On Windows Godot can miss live PIDs outside its own child-process table.
	# Require a successful independent process listing containing this instance.
	if OS.get_name() != "Windows":
		return false
	var system_root := OS.get_environment("SystemRoot")
	if not system_root.is_absolute_path():
		return false
	var output := []
	var tool := system_root.path_join("System32/tasklist.exe")
	if OS.execute(tool, ["/FO", "CSV", "/NH"], output, true) != 0 or output.is_empty():
		return false
	var saw_self := false
	for line in str(output[0]).split("\n", false):
		var row := line.strip_edges()
		if row.is_empty():
			continue
		var fields := row.split('","', true, 2)
		if fields.size() != 3 or not fields[1].is_valid_int():
			return false
		var listed := int(fields[1])
		if listed == pid:
			return false
		if listed == OS.get_process_id():
			saw_self = true
	return saw_self

func _reclaim() -> bool:
	var owner := _owner()
	if owner.is_empty():
		incomplete = true
		return false
	var modified := FileAccess.get_modified_time(_directory.path_join("owner.json"))
	if modified == 0 or Time.get_unix_time_from_system() - modified < PUBLICATION_GRACE_SECONDS:
		return false
	if not _confirmed_dead(int(owner.pid)):
		return false
	# Serialize contenders and check again in case another process already took over.
	var claim := _directory.path_join("reclaim")
	if DirAccess.make_dir_absolute(claim) != OK:
		incomplete = true
		return false
	var removed := false
	if _owner() == owner and _confirmed_dead(int(owner.pid)):
		removed = DirAccess.remove_absolute(_directory.path_join("owner.json")) == OK
	DirAccess.remove_absolute(claim)
	return removed and DirAccess.remove_absolute(_directory) == OK

func _publish(temp: String, target: String, token: String) -> Error:
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify({"pid": OS.get_process_id(), "token": token}))
	f.flush()
	var err := f.get_error()
	f.close()
	if err != OK:
		return err
	return DirAccess.rename_absolute(temp, target)

func acquire(profile: String) -> bool:
	if not _token.is_empty():
		return false
	incomplete = false
	_directory = ProjectSettings.globalize_path(profile).path_join("session.lock")
	if DirAccess.make_dir_recursive_absolute(_directory.get_base_dir()) != OK:
		return false
	if DirAccess.dir_exists_absolute(_directory) and not _reclaim():
		return false
	if DirAccess.make_dir_absolute(_directory) != OK:
		return false
	var token := Crypto.new().generate_random_bytes(16).hex_encode()
	var temp := _directory.path_join("owner.pending")
	if token.length() != 32 or _publish(temp, _directory.path_join("owner.json"), token) != OK:
		if FileAccess.file_exists(temp):
			DirAccess.remove_absolute(temp)
		DirAccess.remove_absolute(_directory)
		return false
	_token = token
	return true

func release() -> void:
	if owns(_directory.get_base_dir()):
		if DirAccess.remove_absolute(_directory.path_join("owner.json")) == OK:
			DirAccess.remove_absolute(_directory)
	_token = ""
