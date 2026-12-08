extends Node2D
## 1280x144 side-scrolling auto-move RPG strip with Safe/Dungeon two-phase loop,
## 4 bespoke 3/4 Camp buildings (Blacksmith, Town Hall, Barracks, Medical Camp) + Starter Cottage,
## GPU parallax/ground platform, hand-registered forging mallet & escalating Goblin->Demon raids.
const Balance = preload("res://rpg/RpgBalance.gd")
const Prop = preload("res://rpg/WorldProp.gd")
const Hero = preload("res://rpg/HeroUnit.gd")
const Enemy = preload("res://rpg/EnemyUnit.gd")
const Brain = preload("res://rpg/HeroBrain.gd")
const Type = preload("res://ui/PixelType.gd")

const WORLD_WIDTH := Balance.WORLD_WIDTH
const VIEW_WIDTH := 320.0
const VIEW_HEIGHT := 144.0
const REAR_Y := 116.0
const FORE_Y := 120.0
const MAX_POPUPS := 12
const MAX_SPARKS := 24
const MAX_VFX := 16
const HERO_ROSTER := ["paladin", "ranger", "mage"]
const ENEMY_ACTORS := ["goblin", "orc", "blood_monster", "demon"]
const FORGE_ARC_DEG := [-56.0, -72.0, -86.0, -94.0, -96.0, -60.0, -32.0, -30.0, -36.0, -44.0, -50.0, -54.0, -55.0, -55.0, -54.0, -54.0, -55.0, -56.0]

signal world_changed

var catalog: RefCounted
var state: RefCounted
var manifest: Dictionary = {}
var view_mode := "ground"
var reduced_motion := false
var hero_actor_id := "paladin"
var camera_x := 0.0
var ticks := 0

var props: Dictionary = {}
var decor_props: Array[Node2D] = []
var hero: Hero
var companions: Array[Hero] = []
var brain := Brain.new()
var enemies: Array[Node2D] = []
var projectiles: Array[Dictionary] = []
var popups: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var vfx_fx: Array[Dictionary] = []

var _arrow_tex: Texture2D
var _vfx_tex: Texture2D
var _layers_tex: Texture2D
var _cloud_drift := 0.0
var _spawn_timer := 0.0
var _dungeon_clear_id := 0
var _dungeon_queue: Array[String] = []
var _dungeon_hp_mult := 1.0
var _dungeon_atk_mult := 1.0
var _dungeon_gold_mult := 1.0
var _dungeon_spawn_interval := 2.2
var _world_layer: Node2D
var _shadow_layer: Node2D
var _fx_layer: Node2D
var _backdrop_layer: Node2D

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	manifest = JSON.parse_string(FileAccess.get_file_as_string("res://content/rpg/manifest.json"))
	_register_assets()

	_backdrop_layer = Node2D.new()
	_backdrop_layer.z_index = -20
	_backdrop_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_backdrop_layer.draw.connect(_draw_backdrop)
	add_child(_backdrop_layer)

	_world_layer = Node2D.new()
	_world_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_world_layer)

	_shadow_layer = Node2D.new()
	_shadow_layer.z_index = 0
	_shadow_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shadow_layer.draw.connect(_draw_building_shadows)
	_world_layer.add_child(_shadow_layer)

	_fx_layer = Node2D.new()
	_fx_layer.z_index = 20
	_fx_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fx_layer.draw.connect(_draw_fx)
	_world_layer.add_child(_fx_layer)

	_arrow_tex = catalog.acquire("rpg_arrow") as Texture2D
	if manifest.has("vfx"):
		_vfx_tex = catalog.acquire("rpg_vfx") as Texture2D
	_sync_layers_texture()
	_build_props()
	_build_hero()
	brain.forge_impact.connect(_on_forge_impact)
	# SAFE PHASE by default: zero monster spawns until player starts a Dungeon raid!
	camera_x = clampf(hero.position.x - VIEW_WIDTH * 0.45, 0.0, WORLD_WIDTH - VIEW_WIDTH)
	_world_layer.position.x = -roundf(camera_x)
	_backdrop_layer.queue_redraw()

func _register_assets() -> void:
	catalog.register("rpg_props", str(manifest.props.texture))
	catalog.register("rpg_world_layers", str(manifest.world_layers.texture))
	catalog.register("rpg_icons", str(manifest.icons.texture))
	catalog.register("rpg_arrow", str(manifest.arrow.texture))
	if manifest.has("vfx"):
		catalog.register("rpg_vfx", str(manifest.vfx.texture))
	var registered_sheets: Dictionary = {}
	for actor_id: String in manifest.actors:
		var tpath := str(manifest.actors[actor_id].texture)
		var sheet_key := _actor_sheet_key(actor_id)
		if not registered_sheets.has(sheet_key):
			catalog.register(sheet_key, tpath)
			registered_sheets[sheet_key] = true

func _actor_sheet_key(actor_id: String) -> String:
	if actor_id in HERO_ROSTER:
		return "rpg_heroes"
	return "rpg_mobs"

func _sync_layers_texture() -> void:
	if view_mode == "clear":
		_layers_tex = null
		catalog.release("rpg_world_layers")
	else:
		_layers_tex = catalog.acquire("rpg_world_layers") as Texture2D

func _build_props() -> void:
	var props_tex := catalog.acquire("rpg_props") as Texture2D
	for fx: float in [6.0, 618.0, 646.0]:
		var fence := Prop.new()
		fence.position = Vector2(fx, REAR_Y - 1.0)
		fence.z_index = 1
		fence.setup("fence", props_tex, manifest.props, 0, reduced_motion)
		_world_layer.add_child(fence)
		decor_props.append(fence)

	var sign_node := Prop.new()
	sign_node.position = Vector2(674.0, REAR_Y - 1.0)
	sign_node.z_index = 1
	sign_node.setup("signpost", props_tex, manifest.props, 0, reduced_motion)
	_world_layer.add_child(sign_node)
	decor_props.append(sign_node)

	var smithy_built := int(state.data.smithy_stage) >= 1
	var hall_built := int(state.data.town_hall_stage) >= 1
	var barracks_built := int(state.data.barracks_stage) >= 1
	var med_built := int(state.data.medical_camp_stage) >= 1
	var spec_list := [
		["cottage", "cottage", 56.0, REAR_Y, 1, int(state.data.cottage_stage), true],
		["smithy", "smithy", 158.0, REAR_Y, 1, int(state.data.smithy_stage), true],
		["weapon_rack", "weapon_rack", 220.0, REAR_Y, 1, 0, smithy_built],
		["anvil", "anvil", 205.0, FORE_Y, 3, 0, smithy_built],
		["barrel", "barrel", 228.0, FORE_Y, 3, 0, smithy_built],
		["town_hall", "town_hall", 296.0, REAR_Y, 1, int(state.data.town_hall_stage), true],
		["notice_board", "notice_board", 365.0, REAR_Y, 1, 0, hall_built],
		["campfire", "campfire", 376.0, FORE_Y, 3, 0, true],
		["barracks", "barracks", 438.0, REAR_Y, 1, int(state.data.barracks_stage), true],
		["training_dummy", "training_dummy", 496.0, FORE_Y, 3, 0, barracks_built],
		["medical_camp", "medical_camp", 556.0, REAR_Y, 1, int(state.data.medical_camp_stage), true],
		["herb_cauldron", "herb_cauldron", 610.0, FORE_Y, 3, 0, med_built],
		["oak_1", "oak", 735.0, REAR_Y, 1, 0, true],
		["stone_deposit", "stone_deposit", 835.0, REAR_Y, 1, 0, true],
		["oak_2", "oak", 925.0, REAR_Y, 1, 0, true],
		["mine_entrance", "mine_entrance", 1190.0, REAR_Y, 1, 0, true]
	]
	for item: Array in spec_list:
		var node := Prop.new()
		node.position = Vector2(float(item[2]), float(item[3]))
		node.z_index = int(item[4])
		node.visible = bool(item[6])
		node.setup(str(item[1]), props_tex, manifest.props, int(item[5]), reduced_motion)
		_world_layer.add_child(node)
		props[str(item[0])] = node

func _sync_building_props() -> void:
	var smithy_built := int(state.data.smithy_stage) >= 1
	var hall_built := int(state.data.town_hall_stage) >= 1
	var barracks_built := int(state.data.barracks_stage) >= 1
	var med_built := int(state.data.medical_camp_stage) >= 1
	if props.has("smithy"):
		props["smithy"].set_stage(int(state.data.smithy_stage))
	for key: String in ["anvil", "barrel", "weapon_rack"]:
		if props.has(key):
			props[key].visible = smithy_built
	if props.has("town_hall"):
		props["town_hall"].set_stage(int(state.data.town_hall_stage))
	if props.has("notice_board"):
		props["notice_board"].visible = hall_built
	if props.has("barracks"):
		props["barracks"].set_stage(int(state.data.barracks_stage))
	if props.has("training_dummy"):
		props["training_dummy"].visible = barracks_built
	if props.has("medical_camp"):
		props["medical_camp"].set_stage(int(state.data.medical_camp_stage))
	if props.has("herb_cauldron"):
		props["herb_cauldron"].visible = med_built
	if _shadow_layer != null:
		_shadow_layer.queue_redraw()

func _build_hero() -> void:
	var heroes_tex := catalog.acquire("rpg_heroes") as Texture2D
	var lead_x := clampf(float(state.data.hero.x), 32.0, WORLD_WIDTH - 40.0)
	hero = Hero.new()
	hero.position = Vector2(lead_x, FORE_Y)
	hero.z_index = 6
	hero.setup(manifest.actors["paladin"], heroes_tex, int(state.data.hero.hp), int(state.data.hero.max_hp), "paladin", "melee", true)
	hero.strike_triggered.connect(_on_unit_strike.bind(hero))
	hero.death_finished.connect(_on_hero_death_finished)
	_world_layer.add_child(hero)

	companions.clear()
	var comp_specs := [
		["ranger", "ranged_bow", -24.0, 5],
		["mage", "ranged_magic", -46.0, 4]
	]
	for item: Array in comp_specs:
		var cid := str(item[0])
		if not manifest.actors.has(cid):
			continue
		var comp := Hero.new()
		comp.position = Vector2(clampf(lead_x + float(item[2]), 24.0, WORLD_WIDTH - 40.0), FORE_Y)
		comp.z_index = int(item[3])
		comp.setup(manifest.actors[cid], heroes_tex, int(state.data.hero.hp), int(state.data.hero.max_hp), cid, str(item[1]), false)
		comp.strike_triggered.connect(_on_unit_strike.bind(comp))
		_world_layer.add_child(comp)
		companions.append(comp)

func party_members() -> Array[Hero]:
	var all: Array[Hero] = []
	if is_instance_valid(hero):
		all.append(hero)
	for comp: Hero in companions:
		if is_instance_valid(comp):
			all.append(comp)
	return all

func dungeon_remaining_count() -> int:
	var living := 0
	for e: Node2D in enemies:
		if is_instance_valid(e) and e.alive:
			living += 1
	return living + _dungeon_queue.size()

func start_dungeon_raid() -> bool:
	if not state.is_safe_phase() or not hero.alive:
		return false
	var spec: Dictionary = state.start_dungeon()
	if not spec.get("ok", false):
		return false
	_clear_enemies()
	_dungeon_queue.clear()
	for kind_v: Variant in spec.roster:
		_dungeon_queue.append(str(kind_v))
	_dungeon_clear_id = int(spec.clear_id)
	_dungeon_hp_mult = float(spec.hp_mult)
	_dungeon_atk_mult = float(spec.atk_mult)
	_dungeon_gold_mult = float(spec.get("gold_mult", 1.0))
	_dungeon_spawn_interval = float(spec.get("spawn_interval", 2.2))
	_spawn_timer = 0.0
	brain.clear_priority()
	brain.clear_task()
	_add_popup(hero.position + Vector2(0, -34), "RAID %s: %s!" % [str(spec.tag), str(spec.label)], Color("ff9f68"))
	_spawn_next_from_queue(1165.0)
	_spawn_timer = _dungeon_spawn_interval
	world_changed.emit()
	return true

func _spawn_next_from_queue(at_x := 1165.0) -> void:
	if _dungeon_queue.is_empty():
		return
	var kind: String = _dungeon_queue.pop_front()
	var spec: Dictionary = Balance.scaled_enemy_spec(kind, _dungeon_hp_mult, _dungeon_atk_mult, _dungeon_gold_mult)
	var actor_id: String = str(spec.get("actor", kind))
	var tex := catalog.acquire(_actor_sheet_key(actor_id)) as Texture2D
	var unit := Enemy.new()
	unit.position = Vector2(at_x, FORE_Y)
	unit.z_index = 4
	unit.setup(kind, spec, manifest.actors[actor_id], tex)
	unit.strike_hero.connect(_on_enemy_strike)
	unit.died.connect(_on_enemy_died)
	_world_layer.add_child(unit)
	enemies.append(unit)
	if kind == "demon_boss":
		_spawn_vfx("lightning_strike", unit.position, false, Color("ff9e7d"))

func _clear_enemies() -> void:
	for enemy: Node2D in enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	enemies.clear()

func set_view_mode(mode: String) -> void:
	view_mode = mode
	_sync_layers_texture()
	_backdrop_layer.queue_redraw()

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	if reduced_motion:
		sparks.clear()
		vfx_fx.clear()
	for key: String in props:
		props[key].set_reduced_motion(value)
	for dec: Node2D in decor_props:
		dec.set_reduced_motion(value)
	_backdrop_layer.queue_redraw()
	_fx_layer.queue_redraw()

func trigger_forge_sequence(cycles := 2) -> void:
	if int(state.data.smithy_stage) >= 1:
		brain.queue_forge(cycles)

func reset_world() -> void:
	_clear_enemies()
	_dungeon_queue.clear()
	_dungeon_clear_id = 0
	projectiles.clear()
	popups.clear()
	sparks.clear()
	vfx_fx.clear()
	brain.clear_priority()
	brain.clear_task()
	brain.forge_cycles_left = 0
	props["cottage"].set_stage(0)
	_sync_building_props()
	for key: String in ["oak_1", "oak_2", "stone_deposit"]:
		props[key].respawn_timer = 0.0
		props[key].hits_left = props[key].max_hits
		props[key].sprite.modulate = Color.WHITE
	hero.revive(float(state.data.hero.x), int(state.data.hero.hp), int(state.data.hero.max_hp))
	for i: int in companions.size():
		if is_instance_valid(companions[i]):
			var off := -24.0 if i == 0 else -46.0
			companions[i].revive(clampf(hero.position.x + off, 24.0, WORLD_WIDTH - 40.0), int(state.data.hero.hp), int(state.data.hero.max_hp))
	_fx_layer.queue_redraw()
	world_changed.emit()

func _process(delta: float) -> void:
	step_simulation(delta)

func step_simulation(delta: float) -> void:
	ticks += 1
	if not reduced_motion:
		_cloud_drift = fposmod(_cloud_drift + delta * 3.5, WORLD_WIDTH)
	hero.tick_timers(delta)
	for comp: Hero in companions:
		if is_instance_valid(comp):
			comp.tick_timers(delta)
	brain.step_party(delta, party_members(), state, props, enemies, reduced_motion)
	state.set_hero_x(hero.position.x)

	for enemy: Node2D in enemies:
		if is_instance_valid(enemy):
			enemy.step_ai(delta, hero.position.x, hero.alive)

	_step_spawner(delta)
	_step_projectiles(delta)
	_step_sparks(delta)
	_step_vfx(delta)
	_step_popups(delta)

	var desired_cam := clampf(hero.position.x - VIEW_WIDTH * 0.45, 0.0, WORLD_WIDTH - VIEW_WIDTH)
	camera_x = lerpf(camera_x, desired_cam, minf(1.0, delta * 6.0))
	_world_layer.position.x = -roundf(camera_x)
	_backdrop_layer.queue_redraw()
	_shadow_layer.queue_redraw()
	_fx_layer.queue_redraw()
	world_changed.emit()

func _step_spawner(delta: float) -> void:
	# SAFE PHASE rule: zero monsters ever spawn while phase == "safe"
	if not state.is_dungeon_phase():
		return
	if _dungeon_queue.is_empty():
		return
	var living := 0
	for e: Node2D in enemies:
		if is_instance_valid(e) and e.alive:
			living += 1
	if living < 2:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_next_from_queue(1165.0 - float(living) * 26.0)
			_spawn_timer = _dungeon_spawn_interval

func _step_projectiles(delta: float) -> void:
	for i: int in range(projectiles.size() - 1, -1, -1):
		var proj: Dictionary = projectiles[i]
		proj.x = float(proj.x) + float(proj.dir) * 210.0 * delta
		proj.life = float(proj.life) - delta
		var hit := false
		for enemy: Node2D in enemies:
			if is_instance_valid(enemy) and enemy.alive and absf(enemy.position.x - float(proj.x)) <= 14.0:
				var dealt: int = enemy.take_damage(int(proj.damage), float(proj.dir))
				var is_crit := bool(proj.get("crit", false))
				var pkind := str(proj.get("kind", "arrow"))
				if pkind == "arcane":
					_spawn_vfx("lightning_strike", enemy.position, false, Color("89e8ff"))
				else:
					_spawn_vfx("hit_slash", enemy.position + Vector2(0, -14), float(proj.dir) < 0.0, Color("b8f0a8"))
				_add_popup(enemy.position + Vector2(0, -28), ("-%d!" if is_crit else "-%d") % dealt, Color("89e8ff") if pkind == "arcane" else (Color("ff9f43") if is_crit else Color("ffe28a")))
				hit = true
				break
		if hit or float(proj.life) <= 0.0 or float(proj.x) < 0.0 or float(proj.x) > WORLD_WIDTH:
			projectiles.remove_at(i)

func _step_sparks(delta: float) -> void:
	for i: int in range(sparks.size() - 1, -1, -1):
		var sp: Dictionary = sparks[i]
		sp.vy = float(sp.vy) + 165.0 * delta
		sp.x = float(sp.x) + float(sp.vx) * delta
		sp.y = float(sp.y) + float(sp.vy) * delta
		sp.age = float(sp.age) + delta
		if float(sp.age) >= float(sp.life) or float(sp.y) >= FORE_Y:
			sparks.remove_at(i)

func _step_popups(delta: float) -> void:
	for i: int in range(popups.size() - 1, -1, -1):
		var pop: Dictionary = popups[i]
		pop.y = float(pop.y) - 18.0 * delta
		pop.life = float(pop.life) - delta
		if float(pop.life) <= 0.0:
			popups.remove_at(i)

func _step_vfx(delta: float) -> void:
	for i: int in range(vfx_fx.size() - 1, -1, -1):
		var fx: Dictionary = vfx_fx[i]
		fx.age = float(fx.age) + delta
		var frame := int(floorf(float(fx.age) * float(fx.fps)))
		if frame >= int(fx.frames):
			vfx_fx.remove_at(i)

func _spawn_vfx(vfx_id: String, pos: Vector2, flip_h := false, tint := Color.WHITE) -> void:
	if reduced_motion or _vfx_tex == null or not manifest.has("vfx"):
		return
	var items: Dictionary = manifest.vfx.get("items", {})
	if not items.has(vfx_id):
		return
	var spec: Dictionary = items[vfx_id]
	vfx_fx.append({
		"id": vfx_id,
		"x": pos.x,
		"y": pos.y,
		"age": 0.0,
		"fps": float(spec.fps),
		"frames": int(spec.frames),
		"flip_h": flip_h,
		"tint": tint
	})
	if vfx_fx.size() > MAX_VFX:
		vfx_fx.pop_front()

func _add_popup(pos: Vector2, label: String, color: Color) -> void:
	popups.append({"x": pos.x, "y": pos.y, "text": label, "color": color, "life": 0.95})
	if popups.size() > MAX_POPUPS:
		popups.pop_front()

func _on_forge_impact(at_world_x: float) -> void:
	if props.has("anvil"):
		props["anvil"].trigger_flash(0.22)
	if props.has("barrel"):
		props["barrel"].trigger_flash(0.28)
	if reduced_motion:
		return
	var velocities := [Vector2(-24, -44), Vector2(-9, -54), Vector2(8, -50), Vector2(24, -42), Vector2(34, -26), Vector2(-30, -24)]
	for vel: Vector2 in velocities:
		sparks.append({"x": at_world_x, "y": FORE_Y - 17.0, "vx": vel.x, "vy": vel.y, "age": 0.0, "life": 0.48})
		if sparks.size() > MAX_SPARKS:
			sparks.pop_front()
	_spawn_vfx("sparkle_burst", Vector2(at_world_x, FORE_Y - 16.0), false, Color("ffe28a"))

func _on_unit_strike(clip_name: String, facing_dir: float, unit: Hero) -> void:
	if not is_instance_valid(unit) or not unit.alive:
		return
	var ctx := unit.action_context()
	var hid := str(unit.actor.actor_id)

	# 1. Ranged combat attacks (STRICT: only ranged roles; Paladin melee-only never shoots!)
	if ctx.begins_with("ranged") or clip_name == "attack03":
		if not unit.is_ranged_role():
			return
		var is_magic := str(unit.combat_role) == "ranged_magic"
		var roll: Dictionary = state.roll_hero_damage(true)
		var scaled_dmg := maxi(1, int(roundf(float(roll.damage) * (0.50 if is_magic else 0.40))))
		projectiles.append({
			"x": unit.position.x + facing_dir * 10.0,
			"y": FORE_Y - 13.0,
			"dir": facing_dir,
			"damage": scaled_dmg,
			"crit": bool(roll.crit),
			"kind": "arcane" if is_magic else "arrow",
			"life": 0.90
		})
		return

	# 2. SAFE Training Dummy practice
	if ctx == "train:dummy":
		if props.has("training_dummy"):
			props["training_dummy"].trigger_flash(0.35)
			props["training_dummy"].pulse_hit()
			_spawn_vfx("hit_slash", props["training_dummy"].position + Vector2(0, -14), facing_dir < 0.0, Color("ffe580"))
		return

	# 3. SAFE Building construction (coordinated ownership via PartyCoordinator)
	if ctx.begins_with("build:"):
		var bkey := ctx.trim_prefix("build:")
		if props.has(bkey):
			props[bkey].pulse_hit()
		if brain.coordinator.on_build_swing(hid, bkey):
			_finish_building_construction(bkey)
		return

	# 4. SAFE Resource harvesting (any party hero owning the node reservation)
	if ctx.begins_with("gather:"):
		var prop_key := ctx.trim_prefix("gather:")
		var prop: Node2D = props.get(prop_key)
		if prop != null and prop.is_harvestable():
			if prop.strike_harvest():
				var res: String = prop.resource_type()
				state.add_resource(res, 1)
				_add_popup(prop.position + Vector2(0, -34), "+1 %s" % res.to_upper(), Color("c4e68a") if res == "wood" else Color("d5dce4"))
				brain.coordinator.on_gather_completed(hid, prop_key)
		return

	# 5. Melee Dungeon combat (STRICT: only melee role — Paladin!)
	if not unit.is_melee_role():
		return
	var target: Node2D = null
	var best_dist := 34.0
	for enemy: Node2D in enemies:
		if is_instance_valid(enemy) and enemy.alive:
			var d := absf(enemy.position.x - unit.position.x)
			if d <= best_dist:
				best_dist = d
				target = enemy
	if target != null:
		var roll: Dictionary = state.roll_hero_damage(false)
		var dmg := int(roll.damage) + (2 if clip_name == "attack02" else 0)
		var dealt: int = target.take_damage(dmg, facing_dir)
		var is_crit := bool(roll.crit)
		if is_crit or clip_name == "attack02":
			_spawn_vfx("crit_impact", target.position + Vector2(0, -14), false, Color("ffe89e"))
		else:
			_spawn_vfx("hit_slash", target.position + Vector2(0, -14), facing_dir < 0.0, Color("ffe89e"))
		_add_popup(target.position + Vector2(0, -28), ("CRIT -%d" if is_crit else "-%d") % dealt, Color("ff9f43") if is_crit else Color("fff0bc"))

func _finish_building_construction(bkey: String) -> void:
	brain.coordinator.on_build_finished(bkey)
	var built := false
	match bkey:
		"cottage":
			if state.advance_cottage():
				built = true
				var st := int(state.data.cottage_stage)
				props["cottage"].set_stage(st)
				hero.sync_hp(int(state.data.hero.hp), int(state.data.hero.max_hp))
				_add_popup(props["cottage"].position + Vector2(0, -48), "STAGE %d!" % st, Color("ffe28a"))
		"smithy":
			if state.advance_smithy():
				built = true
				_sync_building_props()
				_add_popup(props["smithy"].position + Vector2(0, -48), "SMITHY BUILT!", Color("ffe28a"))
				brain.queue_forge(2)
		"town_hall":
			if state.advance_town_hall():
				built = true
				_sync_building_props()
				_add_popup(props["town_hall"].position + Vector2(0, -56), "TOWN HALL!", Color("ffe28a"))
		"barracks":
			if state.advance_barracks():
				built = true
				_sync_building_props()
				_add_popup(props["barracks"].position + Vector2(0, -54), "BARRACKS! +ATK", Color("ff9f68"))
		"medical_camp":
			if state.advance_medical_camp():
				built = true
				_sync_building_props()
				hero.sync_hp(int(state.data.hero.hp), int(state.data.hero.max_hp))
				_add_popup(props["medical_camp"].position + Vector2(0, -48), "MED CAMP! +HP", Color("8cf0a4"))
	if built and props.has(bkey):
		_spawn_vfx("heal_aura" if bkey == "medical_camp" else "sparkle_burst", props[bkey].position + Vector2(0, -24), false, Color("8cf0a4") if bkey == "medical_camp" else Color("ffe28a"))

func _on_enemy_strike(enemy: Node2D, raw_damage: int, knock_dir: float) -> void:
	if not hero.alive or not is_instance_valid(enemy):
		return
	if absf(enemy.position.x - hero.position.x) > float(enemy.stats.reach) + 10.0:
		return
	var dealt: int = state.damage_hero(raw_damage)
	hero.take_hit(knock_dir, int(state.data.hero.hp))
	_spawn_vfx("crit_impact" if enemy.kind == "demon_boss" else "hit_slash", hero.position + Vector2(0, -14), knock_dir < 0.0, Color("ff8078"))
	_add_popup(hero.position + Vector2(0, -30), "-%d" % dealt, Color("ff786e"))

func _on_enemy_died(enemy: Node2D) -> void:
	if not is_instance_valid(enemy):
		return
	_spawn_vfx("death_puff", enemy.position + Vector2(0, -12), false, Color("ff9e9e") if enemy.kind in ["blood_monster", "demon", "demon_boss"] else Color.WHITE)
	var result: Dictionary = state.award_kill(enemy.kind, _dungeon_gold_mult)
	if result.get("ok", false):
		_add_popup(enemy.position + Vector2(0, -24), "+%dG" % int(result.gold), Color("ffd866"))
		if result.get("leveled", false):
			hero.sync_hp(int(state.data.hero.hp), int(state.data.hero.max_hp))
			_spawn_vfx("heal_aura", hero.position, false, Color("ffe580"))
			_add_popup(hero.position + Vector2(0, -40), "LV %d!" % int(state.data.hero.level), Color("8cf0a4"))
	enemies.erase(enemy)
	enemy.queue_free()

	# Check Dungeon Wave Clear -> Idempotent reward + auto-return to SAFE PHASE
	if state.is_dungeon_phase() and _dungeon_queue.is_empty():
		var still_alive := false
		for e: Node2D in enemies:
			if is_instance_valid(e) and e.alive:
				still_alive = true
				break
		if not still_alive:
			var clear_res: Dictionary = state.complete_dungeon(_dungeon_clear_id)
			if clear_res.get("ok", false):
				hero.sync_hp(int(state.data.hero.hp), int(state.data.hero.max_hp))
				_add_popup(hero.position + Vector2(0, -42), "CLEAR! +%dG" % int(clear_res.gold), Color("8cf0a4"))
				var unlocked_st := int(clear_res.get("unlocked_stage", 0))
				if unlocked_st > 0:
					_add_popup(hero.position + Vector2(0, -28), "UNLOCK %s!" % Balance.stage_tag(unlocked_st), Color("ffe28a"))
				else:
					_add_popup(hero.position + Vector2(0, -28), "SAFE PHASE", Color("a8d8ff"))

func _on_hero_death_finished() -> void:
	_clear_enemies()
	_dungeon_queue.clear()
	state.respawn_hero()
	hero.revive(float(state.data.hero.x), int(state.data.hero.hp), int(state.data.hero.max_hp))
	for i: int in companions.size():
		if is_instance_valid(companions[i]):
			var off := -24.0 if i == 0 else -46.0
			companions[i].revive(clampf(hero.position.x + off, 24.0, WORLD_WIDTH - 40.0), int(state.data.hero.hp), int(state.data.hero.max_hp))
	brain.clear_priority()
	brain.clear_safe_tasks()
	_add_popup(hero.position + Vector2(0, -34), "SAFE RECOVERY", Color("a8d8ff"))

func click_world(screen_point: Vector2) -> bool:
	var world_pt := screen_point + Vector2(camera_x, 0.0)
	for enemy: Node2D in enemies:
		if is_instance_valid(enemy) and enemy.alive:
			if enemy.hit_rect().has_point(world_pt - enemy.position):
				brain.set_priority("enemy", enemy)
				_add_popup(enemy.position + Vector2(0, -32), "TARGET!", Color("ff9f68"))
				return true
	var click_order := ["mine_entrance", "anvil", "smithy", "town_hall", "barracks", "medical_camp", "oak_1", "oak_2", "stone_deposit", "cottage"]
	for key: String in click_order:
		var prop: Node2D = props.get(key)
		if prop != null and prop.visible and prop.hit_rect().has_point(world_pt - prop.position):
			if key == "mine_entrance":
				if state.is_safe_phase():
					start_dungeon_raid()
				else:
					_add_popup(prop.position + Vector2(0, -42), "RAID ACTIVE", Color("ff9f68"))
				return true
			if key in ["anvil", "smithy"] and int(state.data.smithy_stage) >= 1:
				brain.queue_forge(2)
				_add_popup(props["anvil"].position + Vector2(0, -28), "FORGE!", Color("ffd866"))
				return true
			if key in ["smithy", "town_hall", "barracks", "medical_camp"]:
				return _handle_building_click(key, prop)
			if key == "cottage":
				if state.can_build_cottage():
					brain.request_safe_priority("cottage", props, state, party_members())
					_add_popup(prop.position + Vector2(0, -42), "BUILD", Color("c4e68a"))
				else:
					var cost: Dictionary = state.next_cottage_cost()
					var msg := "MAX STAGE" if cost.is_empty() else "NEED %dW %dS" % [int(cost.wood), int(cost.stone)]
					_add_popup(prop.position + Vector2(0, -42), msg, Color("f0d8a8"))
				return true
			if not prop.is_harvestable():
				return true
			brain.request_safe_priority(key, props, state, party_members())
			_add_popup(prop.position + Vector2(0, -36), "GATHER", Color("c4e68a"))
			return true
	return false

func _handle_building_click(key: String, prop: Node2D) -> bool:
	var cost: Dictionary = Balance.BUILDING_COSTS[key]
	if key == "smithy":
		if state.can_build_smithy():
			brain.request_safe_priority("smithy", props, state, party_members())
			_add_popup(prop.position + Vector2(0, -36), "BUILD SMITHY", Color("c4e68a"))
		else:
			_add_popup(prop.position + Vector2(0, -36), "NEED COTTAGE 1" if not state.smithy_unlocked() else "NEED %dW %dS" % [int(cost.wood), int(cost.stone)], Color("f0d8a8"))
		return true
	if key == "town_hall":
		if int(state.data.town_hall_stage) >= 1:
			_add_popup(prop.position + Vector2(0, -50), "HALL +25%G", Color("ffe28a"))
		elif state.can_build_town_hall():
			brain.request_safe_priority("town_hall", props, state, party_members())
			_add_popup(prop.position + Vector2(0, -46), "BUILD HALL", Color("c4e68a"))
		else:
			_add_popup(prop.position + Vector2(0, -46), "NEED SMITHY" if not state.town_hall_unlocked() else "NEED %dW %dS %dG" % [int(cost.wood), int(cost.stone), int(cost.gold)], Color("f0d8a8"))
		return true
	if key == "barracks":
		if int(state.data.barracks_stage) >= 1:
			_add_popup(prop.position + Vector2(0, -50), "+4ATK 15%CRIT", Color("ff9f68"))
		elif state.can_build_barracks():
			brain.request_safe_priority("barracks", props, state, party_members())
			_add_popup(prop.position + Vector2(0, -46), "BUILD BARRACKS", Color("c4e68a"))
		else:
			_add_popup(prop.position + Vector2(0, -46), "NEED HALL" if not state.barracks_unlocked() else "NEED %dW %dS %dG" % [int(cost.wood), int(cost.stone), int(cost.gold)], Color("f0d8a8"))
		return true
	if key == "medical_camp":
		if int(state.data.medical_camp_stage) >= 1:
			_add_popup(prop.position + Vector2(0, -46), "2.5X HEAL +30HP", Color("8cf0a4"))
		elif state.can_build_medical_camp():
			brain.request_safe_priority("medical_camp", props, state, party_members())
			_add_popup(prop.position + Vector2(0, -44), "BUILD MED", Color("c4e68a"))
		else:
			_add_popup(prop.position + Vector2(0, -44), "NEED HALL" if not state.medical_camp_unlocked() else "NEED %dW %dS %dG" % [int(cost.wood), int(cost.stone), int(cost.gold)], Color("f0d8a8"))
		return true
	return false

func _draw_layer_band(layer_name: String, extra_scroll := 0.0, wrap := false) -> void:
	if _layers_tex == null or not manifest.has("world_layers"):
		return
	var layers: Dictionary = manifest.world_layers.layers
	if not layers.has(layer_name):
		return
	var spec: Dictionary = layers[layer_name]
	var r: Array = spec.rect
	var w := float(r[2])
	var h := float(r[3])
	var dy := float(spec.y)
	var scroll := camera_x * float(spec.parallax) + extra_scroll
	var src := Rect2(r[0], r[1], w, h)
	if wrap:
		var offset := fposmod(scroll, w)
		_backdrop_layer.draw_texture_rect_region(_layers_tex, Rect2(-roundf(offset), dy, w, h), src)
		if w - offset < VIEW_WIDTH:
			_backdrop_layer.draw_texture_rect_region(_layers_tex, Rect2(roundf(w - offset), dy, w, h), src)
	else:
		var clamped := clampf(scroll, 0.0, maxf(0.0, w - VIEW_WIDTH))
		_backdrop_layer.draw_texture_rect_region(_layers_tex, Rect2(-roundf(clamped), dy, w, h), src)

func _draw_backdrop() -> void:
	if _layers_tex == null or view_mode == "clear":
		return
	if view_mode == "scene":
		_draw_layer_band("sky")
		_draw_layer_band("clouds", _cloud_drift, true)
		_draw_layer_band("mountains")
		_draw_layer_band("spruces")
	_draw_layer_band("ground")

func _draw_building_shadows() -> void:
	# Grounded ambient contact shadows beneath every building & camp station so nothing ever floats
	var shd := Color(0.11, 0.14, 0.16, 0.42)
	var soft := Color(0.11, 0.14, 0.16, 0.22)
	var building_spans := {
		"cottage": [-36.0, 74.0],
		"smithy": [-35.0, 72.0],
		"town_hall": [-47.0, 96.0],
		"barracks": [-43.0, 88.0],
		"medical_camp": [-38.0, 76.0],
		"mine_entrance": [-41.0, 82.0]
	}
	for key: String in building_spans:
		var node: Node2D = props.get(key)
		if node != null and node.visible:
			var span: Array = building_spans[key]
			var bx := node.position.x + float(span[0])
			var bw := float(span[1])
			_shadow_layer.draw_rect(Rect2(bx, REAR_Y - 1.0, bw, 3.0), shd)
			_shadow_layer.draw_rect(Rect2(bx - 2.0, REAR_Y, bw + 4.0, 2.0), soft)
	for station_key: String in ["anvil", "barrel", "campfire", "training_dummy", "herb_cauldron"]:
		var st: Node2D = props.get(station_key)
		if st != null and st.visible:
			_shadow_layer.draw_rect(Rect2(st.position.x - 9.0, FORE_Y - 1.0, 18.0, 2.0), shd)

func _draw_fx() -> void:
	var shadow := Color(0.11, 0.14, 0.16, 0.45)
	if is_instance_valid(hero):
		_fx_layer.draw_rect(Rect2(hero.position.x - 6, FORE_Y - 1, 12, 2), shadow)
	for comp: Hero in companions:
		if is_instance_valid(comp) and comp.alive:
			_fx_layer.draw_rect(Rect2(comp.position.x - 6, FORE_Y - 1, 12, 2), shadow)
	for enemy: Node2D in enemies:
		if is_instance_valid(enemy) and enemy.alive:
			var shift := 3.0 if enemy.actor.facing_left else -3.0
			_fx_layer.draw_rect(Rect2(enemy.position.x - 7 + shift, FORE_Y - 1, 14, 2), shadow)

	if brain.is_forging_active() and is_instance_valid(hero) and absf(hero.position.x - brain.ANVIL_STAND_X) <= 3.5:
		var cyc := clampi(brain.forge_cycle_idx, 0, FORGE_ARC_DEG.size() - 1)
		var lean := -1.0 if cyc in [2, 3, 4] else (1.0 if cyc in [6, 7] else 0.0)
		var hand := Vector2(hero.position.x + 6.0 + lean, FORE_Y - 11.0)
		var rad := deg_to_rad(FORGE_ARC_DEG[cyc])
		var head := Vector2(roundf(hand.x + cos(rad) * 11.5), roundf(hand.y + sin(rad) * 11.5))
		_fx_layer.draw_line(hand, head, Color("383039"), 3.0)
		_fx_layer.draw_line(hand, head, Color("d0a276"), 1.0)
		_fx_layer.draw_rect(Rect2(head.x - 3, head.y - 2, 6, 5), Color("383039"))
		_fx_layer.draw_rect(Rect2(head.x - 2, head.y - 1, 4, 3), Color("607581"))
		_fx_layer.draw_rect(Rect2(head.x - 2, head.y - 1, 4, 1), Color("c5d0d5"))

	for sp: Dictionary in sparks:
		var t := float(sp.age) / maxf(0.01, float(sp.life))
		var col := Color("fff3c4") if t < 0.28 else (Color("ffc95c") if t < 0.6 else (Color("e87a35") if t < 0.82 else Color("b83a2d")))
		_fx_layer.draw_rect(Rect2(roundf(float(sp.x)), roundf(float(sp.y)), 1, 1), col)

	for proj: Dictionary in projectiles:
		var pkind := str(proj.get("kind", "arrow"))
		if pkind == "arcane":
			var px := roundf(float(proj.x))
			var py := roundf(float(proj.y))
			var tail := -float(proj.dir) * 4.0
			_fx_layer.draw_rect(Rect2(px + tail - 1.0, py - 1.0, 2, 2), Color("6878c4"))
			_fx_layer.draw_rect(Rect2(px - 3.0, py - 3.0, 6, 6), Color(0.24, 0.89, 1.0, 0.45))
			_fx_layer.draw_rect(Rect2(px - 2.0, py - 2.0, 4, 4), Color("3de3ff"))
			_fx_layer.draw_rect(Rect2(px - 1.0, py - 1.0, 2, 2), Color("ffffff"))
		elif _arrow_tex != null:
			var pos := Vector2(float(proj.x) - 16.0, float(proj.y) - 16.0)
			if float(proj.dir) < 0.0:
				_fx_layer.draw_set_transform(Vector2(float(proj.x), float(proj.y)), 0.0, Vector2(-1, 1))
				_fx_layer.draw_texture(_arrow_tex, Vector2(-16, -16))
				_fx_layer.draw_set_transform(Vector2.ZERO)
			else:
				_fx_layer.draw_texture(_arrow_tex, pos)

	if _vfx_tex != null and manifest.has("vfx"):
		var vfx_items: Dictionary = manifest.vfx.get("items", {})
		for fx: Dictionary in vfx_fx:
			var spec: Dictionary = vfx_items.get(str(fx.id), {})
			if spec.is_empty():
				continue
			var f_idx := clampi(int(floorf(float(fx.age) * float(fx.fps))), 0, int(fx.frames) - 1)
			var cell: Array = spec.cell
			var cw := float(cell[0])
			var ch := float(cell[1])
			var anch: Array = spec.anchor
			var src := Rect2(float(f_idx) * cw, float(spec.y), cw, ch)
			var tint: Color = fx.get("tint", Color.WHITE)
			if bool(fx.get("flip_h", false)):
				_fx_layer.draw_set_transform(Vector2(roundf(float(fx.x)), roundf(float(fx.y))), 0.0, Vector2(-1, 1))
				_fx_layer.draw_texture_rect_region(_vfx_tex, Rect2(-float(anch[0]), -float(anch[1]), cw, ch), src, tint)
				_fx_layer.draw_set_transform(Vector2.ZERO)
			else:
				var dst := Rect2(roundf(float(fx.x) - float(anch[0])), roundf(float(fx.y) - float(anch[1])), cw, ch)
				_fx_layer.draw_texture_rect_region(_vfx_tex, dst, src, tint)

	for pop: Dictionary in popups:
		var text := str(pop.text)
		var tw := float(Type.width(text))
		Type.text(_fx_layer, text, Vector2(roundf(float(pop.x) - tw * 0.5), roundf(float(pop.y))), pop.color, 1, Color(0.08, 0.09, 0.11, 0.9))
