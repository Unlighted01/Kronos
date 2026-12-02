extends SceneTree
const Care = preload("res://care/CareLedger.gd")
const Format = preload("res://core/StateFormat.gd")
const Repo = preload("res://core/SaveRepository.gd")
var checks: Array = []

func check(label: String, valid_value: bool) -> void:
	checks.append({"name": label, "passed": valid_value})
	if not valid_value: push_error(label)

func _initialize() -> void:
	run.call_deferred()

func act(model: RefCounted, kind: String) -> int:
	var id: int = model.begin(kind)
	if id > 0:
		model.phase(id, "reserve")
		model.phase(id, "anticipate")
		model.phase(id, "act")
	return id

func run() -> void:
	var output := ""
	var root_path := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--test-root="): root_path = arg.substr(12)
		if arg.begins_with("--test-output="): output = arg.substr(14)
	if root_path.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(root_path)
	var repo := Repo.new(root_path.path_join("care"))
	var holder := {"state": Format.fresh(1000), "fail": false}
	var persist := func(candidate: Dictionary) -> bool:
		if holder.fail: return false
		var next: Dictionary = holder.state.duplicate(true)
		next.care = candidate
		if repo.save_state(next) != OK: return false
		holder.state = next
		return true
	var model := Care.new(holder.state.care, persist)
	check("fresh care validates", Care.valid(model.data))
	check("serve berry", model.prepare("berry"))
	var food := int(model.data.bowl.id)
	check("duplicate serve does not replace food", not model.prepare("water") and int(model.data.bowl.id) == food)
	var id := model.begin("feed")
	check("one reservation at a time", id > 0 and model.begin("bed") == 0)
	check("cannot skip reservation phase", not model.phase(id, "act"))
	check("cannot consume while approaching", not model.bite(id, food, 3))
	model.phase(id, "reserve")
	model.phase(id, "anticipate")
	model.phase(id, "act")
	check("first swallow persists one portion", model.bite(id, food, 3) and int(repo.load_state(1000).state.care.bowl.remaining) == 2)
	check("duplicate swallow rejected", not model.bite(id, food, 3) and int(model.data.bowl.remaining) == 2)
	check("partial meal has no whole-meal reward", int(model.data.consumed) == 0 and int(model.data.trust) == 0)
	var loaded: Dictionary = repo.load_state(1000).state
	model = Care.new(loaded.care, persist)
	check("restart recovers partial food", model.cancel() and int(model.data.bowl.remaining) == 2)
	var resumed := act(model, "feed")
	check("restart allocates a new action identity", resumed > id)
	check("old action cannot consume remaining food", not model.bite(id, food, 2))
	check("remaining swallows complete once", model.bite(resumed, food, 2) and model.bite(resumed, food, 1))
	check("one meal and one favorite reward", int(model.data.consumed) == 1 and int(model.data.trust) == 3)
	check("completed meal cannot replay", not model.bite(resumed, food, 1))
	check("new food gets unique identity", model.prepare("porridge") and int(model.data.bowl.id) > food)
	model.data.needs.hunger = 0
	check("full pet refuses without consuming", model.begin("feed") == 0 and int(model.data.bowl.remaining) == 3 and int(model.data.consumed) == 1)
	model.data.needs.hunger = 100
	id = act(model, "feed")
	var next_food := int(model.data.bowl.id)
	holder.fail = true
	var before := model.data.duplicate(true)
	check("failed save rolls back consumption", not model.bite(id, next_food, 3) and model.data == before)
	holder.fail = false
	check("retry after write failure consumes once", model.bite(id, next_food, 3) and not model.bite(id, next_food, 3))
	model.cancel()
	check("cancelled action cannot finish", not model.bite(id, next_food, 2))
	var trust_before := int(model.data.trust)
	id = act(model, "bed")
	check("completed nap rewards once", model.finish(id) and not model.finish(id) and int(model.data.trust) == trust_before + 1)
	check("nap cooldown blocks reward spam", model.begin("bed") == 0)
	var consumed := int(model.data.consumed)
	trust_before = int(model.data.trust)
	model.offline(1000000)
	check("offline catch-up gives no food or trust", int(model.data.consumed) == consumed and int(model.data.trust) == trust_before and float(model.data.needs.hunger) <= 100)
	var bounded := Care.new()
	for meal: int in 360:
		bounded.data.needs.hunger = 100
		bounded.prepare("berry")
		id = act(bounded, "feed")
		for part: int in [3, 2, 1]: bounded.bite(id, int(bounded.data.bowl.id), part)
	check("receipt history remains bounded", bounded.data.receipts.size() == 32 and int(bounded.data.consumed) == 360)
	check("trust capped and state validates", int(bounded.data.trust) == 1000 and Care.valid(bounded.data))
	var bad := bounded.data.duplicate(true)
	bad.bowl.remaining = -1
	check("invalid food stages rejected", not Care.valid(bad))
	bad = bounded.data.duplicate(true)
	bad.needs.hunger = NAN
	check("nonfinite needs rejected", not Care.valid(bad))
	var migration := Repo.new(root_path.path_join("v1"))
	DirAccess.make_dir_recursive_absolute(migration.directory)
	var old := Format.fresh(1000)
	old.erase("care")
	old.preferences.pinned = true
	var old_text := JSON.stringify({"schema_version": 1, "state": old})
	var file := FileAccess.open(migration.directory.path_join("state.json"), FileAccess.WRITE)
	file.store_string(old_text)
	file.close()
	var migrated: Dictionary = migration.load_state(1000).state
	check("schema 1 migration preserves preferences", migrated.preferences.pinned and Care.valid(migrated.care))
	check("migration saves current schema", migration.save_state(migrated) == OK and JSON.parse_string(FileAccess.get_file_as_string(migration.directory.path_join("state.json"))).schema_version == Format.VERSION)
	check("migration retains original valid backup", FileAccess.get_file_as_string(migration.directory.path_join("state.previous.json")) == old_text)
	var failures := checks.filter(func(item: Dictionary): return not item.passed)
	if not output.is_empty():
		file = FileAccess.open(output, FileAccess.WRITE)
		file.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - failures.size(), "failed": failures.size()}, "\t"))
		file.close()
	quit(0 if failures.is_empty() else 1)
