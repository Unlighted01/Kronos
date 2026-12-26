extends "res://core/SaveRepository.gd"
## Only verification scripts instantiate this repository.
var failure := ""

func _replace(source: String, target: String) -> Error:
	if failure == "promote" and target.ends_with("/state.json"):
		return ERR_FILE_CANT_WRITE
	return super._replace(source, target)

func _write_staged(path: String, payload: String) -> Error:
	if failure == "write":
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string(payload.left(8))
			file.close()
		return ERR_FILE_CANT_WRITE
	return super._write_staged(path, payload)

func _prepare_directory() -> Error:
	if failure == "unavailable":
		return ERR_CANT_CREATE
	return super._prepare_directory()
