extends SceneTree
## Run externally with --main-pack and a fresh TEMP profile. No production autoload.
var app: Node
var output: FileAccess
var quick := "--pilot" in OS.get_cmdline_user_args()

func _initialize() -> void:
	_run.call_deferred()

func _record(row: Dictionary) -> void:
	row.ms = Time.get_ticks_msec()
	row.memory = OS.get_static_memory_usage()
	output.store_line(JSON.stringify(row))
	output.flush()

func _sample(mode: String, scale: int, rep: int) -> void:
	var strip: Node = app.presentation.world
	await create_timer(0.5).timeout
	var stable := true
	var gaps: Array[int] = []
	var process_times: Array[float] = []
	var start := Time.get_ticks_usec()
	var last := start
	var over := 0
	var ticks: int = strip.ticks
	while last - start < (1000000 if quick else 60000000):
		if app.presentation == null or app.presentation.world != strip:
			quit(1)
			return
		stable = stable and app.shell.companion.size.x == 320+40*scale and app.presentation.panel_open == (mode == "inventory")
		if mode == "inventory":
			stable = stable and app.presentation.panel.char_tab == 1 and app.presentation.panel.active_screen == "character"
		elif mode == "boss":
			stable = stable and strip.enemies.size() == 5 and app.rpg.is_dungeon_phase()
		if mode == "pan":
			strip.pan_camera(4.0 if int((last-start)/2000000) % 2 == 0 else -4.0)
		if mode == "boss":
			for u in strip.party_members():
				app.rpg.character(u.char_id).hp = u.max_hp
				u.hp = u.max_hp
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		gaps.append(now-last)
		over += int(now-last > 50000)
		last = now
		process_times.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000.0)
	gaps.sort()
	process_times.sort()
	var n := gaps.size()
	var ix := ceili(n*0.95)-1
	_record({"mode":mode,"stable":stable,"scale":scale,"rep":rep,"frames":n,"ticks":strip.ticks-ticks,
		"elapsed":(last-start)/1000000.0,"median_ms":gaps[n/2]/1000.0,"p95_ms":gaps[ix]/1000.0,
		"worst_ms":gaps.back()/1000.0,"over50":over,"process_p95_ms":process_times[ix],
		"enemies":strip.enemies.size(),"panel":app.presentation.panel_open,"width":app.shell.companion.size.x})

func _run() -> void:
	var profile := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--profile-root="):
			if profile != "":
				quit(1)
				return
			profile = arg.trim_prefix("--profile-root=").replace("\\","/").simplify_path()
	var temp := OS.get_environment("TEMP").replace("\\","/").simplify_path()
	if profile.get_base_dir() != temp or not profile.get_file().begins_with("kronos-test-") or DirAccess.dir_exists_absolute(profile) or DisplayServer.get_name() == "headless":
		quit(1)
		return
	output = FileAccess.open(profile+".jsonl", FileAccess.WRITE)
	_record({"mode":"start","pid":OS.get_process_id()})
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await RenderingServer.frame_post_draw
	_record({"mode":"first_draw"})
	await create_timer(1).timeout
	var mode_filter := ""
	var skip := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			mode_filter = arg.trim_prefix("--scenario=")
		if arg.begins_with("--skip="):
			skip = int(arg.trim_prefix("--skip="))
	if not mode_filter in ["","town","pan","inventory","boss"] or skip < 0 or skip > 8:
		quit(1)
		return
	for i in (10 if mode_filter.is_empty() else 0):
		var start := Time.get_ticks_usec()
		if not app._save_checkpoint():
			quit(1)
			return
		_record({"mode":"save","us":Time.get_ticks_usec()-start})
	for i in ((1 if quick else 10) if mode_filter.is_empty() else 0):
		app.shell.companion.close_requested.emit()
		await create_timer(2.0 if quick or i != 0 else 60.0,true).timeout
		_record({"mode":"hidden","paused":paused,"released":app.presentation == null,"fps":Engine.max_fps})
		app.shell.tray_menu.id_pressed.emit(0)
		await create_timer(0.7).timeout
		_record({"mode":"restored","visible":app.shell.companion.visible})
	app.shell.companion.title = "Kronos Performance Test"
	app.shell.set_pinned(false)
	var usable := DisplayServer.screen_get_usable_rect()
	app.shell.companion.position = usable.position + Vector2i(maxi(0,usable.size.x-455),16)
	var strip: Node = app.presentation.world
	strip.set_camera_free(false)
	for mode in ["town","pan","inventory","boss"]:
		if not mode_filter.is_empty() and mode_filter != mode:
			continue
		if mode == "inventory":
			app.presentation.open_management_screen("character","founder_paladin")
			app.presentation.panel.char_tab = 1
		if mode == "boss":
			if app.presentation.panel_open:
				app._action("escape")
			if not strip.request_depart_expedition("goblin_forest",1,"hunt",true) or not strip.start_dungeon_raid():
				quit(1)
				return
			strip.combat_timed_mode = false
			strip._dungeon_queue.clear()
			strip._clear_enemies()
			for i in 5:
				strip._spawn_enemy_unit("demon_boss" if i == 0 else "goblin",false,i == 0,strip.hero.position.x+60+i*12,100000.0,0.01)
			strip.enemies[0].hp = strip.enemies[0].max_hp / 2
		for rep in (1 if quick else 3):
			for scale in [1,2,3]:
				if rep*3 + scale <= skip:
					continue
				app.shell.tray_menu.id_pressed.emit(9+scale)
				await _sample(mode,scale,rep)
				if "--single" in OS.get_cmdline_user_args():
					_record({"mode":"done"})
					app.lease.release()
					quit()
					return
	_record({"mode":"done"})
	app.lease.release()
	quit()
