extends RefCounted

static func isolated_root() -> String:
	var root := ""
	var profile := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test-root="):
			if not root.is_empty():
				return ""
			root = arg.trim_prefix("--test-root=").replace("\\", "/").simplify_path()
		if arg.begins_with("--profile-root="):
			if not profile.is_empty():
				return ""
			profile = arg.trim_prefix("--profile-root=").replace("\\", "/").simplify_path()
	var temp := OS.get_environment("TEMP").replace("\\", "/").simplify_path()
	if temp.is_empty() or not root.is_absolute_path() or not root.to_lower().begins_with(temp.to_lower() + "/kronos-test-"):
		return ""
	if root.get_base_dir().to_lower() != temp.to_lower():
		return ""
	if profile != root.path_join("profile") or DirAccess.dir_exists_absolute(root):
		return ""
	return root
