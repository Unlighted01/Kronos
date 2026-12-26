extends Node2D
## 1280x144 side-scrolling auto-move RPG strip (M3-D Phase D1):
## Tightened 6-plot Camp layout (plot_0..plot_5), individual 3-hero active party with independent HP/targeting,
## readable backline specials (Blood Bolt & Hellfire Shockwave), party-wipe defeat rule,
## building-click management signals, dungeon-cycle nodes, and Hero Follow / Free / Combat Camera.
const Balance = preload("res://rpg/RpgBalance.gd")
const Combat = preload("res://rpg/CombatResolver.gd")
const Format = preload("res://core/StateFormat.gd")
const ExpCatalog = preload("res://rpg/ExpeditionCatalog.gd")
const Equip = preload("res://rpg/EquipmentCatalog.gd")
const Loot = preload("res://rpg/LootCatalog.gd")
const Prop = preload("res://rpg/WorldProp.gd")
const Hero = preload("res://rpg/HeroUnit.gd")
const Enemy = preload("res://rpg/EnemyUnit.gd")
const Brain = preload("res://rpg/HeroBrain.gd")
const Ambient = preload("res://rpg/WorldAmbient.gd")
const Type = preload("res://ui/PixelType.gd")

const WORLD_WIDTH := Balance.WORLD_WIDTH
const VIEW_WIDTH := 320.0
const VIEW_HEIGHT := 144.0
const REAR_Y := 116.0
const FORE_Y := 120.0
const MAX_POPUPS := 14
const MAX_SPARKS := 24
const MAX_VFX := 18
const MAX_PROJECTILES := 32
const HERO_CLASSES := ["paladin", "ranger", "mage", "assassin", "dragoon", "civilian"]
const FORGE_ARC_DEG := [-56.0, -72.0, -86.0, -94.0, -96.0, -60.0, -32.0, -30.0, -36.0, -44.0, -50.0, -54.0, -55.0, -55.0, -54.0, -54.0, -55.0, -56.0]

signal world_changed
signal camera_pref_changed(cam_mode: String, cam_target: String)
signal building_clicked(building_key: String, instance_id: String, plot_id: String)
signal empty_plot_clicked(plot_id: String)
signal hero_clicked(char_id: String)
signal portal_clicked
signal world_switched(world_id: String)

var catalog: RefCounted
var state: RefCounted
var manifest: Dictionary = {}
var view_mode := "ground"
var reduced_motion := false
var camera_mode := "follow"
var camera_target := "founder_paladin"
var _saved_cam_mode := "follow"
var _saved_cam_target := "founder_paladin"
var camera_x := 0.0
var ticks := 0

var props: Dictionary = {}
var plot_props: Dictionary = {}        # plot_id -> Prop (multi-instance building nodes)
var plot_prop_types: Dictionary = {}   # plot_id -> building_type currently instantiated
var dummy_props: Dictionary = {}       # plot_id -> Prop (per-Barracks training dummy)
var decor_props: Array[Node2D] = []
var hovered_empty_plot := ""
var hero: Hero
var companions: Array[Hero] = []
var brain := Brain.new()
var ambient := Ambient.new()
var enemies: Array[Node2D] = []
var projectiles: Array[Dictionary] = []
var popups: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var vfx_fx: Array[Dictionary] = []

var _arrow_tex: Texture2D
var _vfx_tex: Texture2D
var _equip_tex: Texture2D
var _layers_tex: Texture2D
var _cloud_drift := 0.0
var _spawn_timer := 0.0
var _enemy_spawn_serial := 0
var _dungeon_clear_id := 0
var _return_id := -1
var _breach_pending := false
var restart_checkpoint := false
var _pending_enemy: Node2D
var _dungeon_queue: Array[String] = []
var _dungeon_hp_mult := 1.0
var _dungeon_atk_mult := 1.0
var _dungeon_gold_mult := 1.0
var _dungeon_spawn_interval := 2.2
var _dungeon_max_concurrent := 2
var _dungeon_elite_slots: Array = []
var _dungeon_is_boss_stage := false
var _dungeon_is_outbreak := false
var _dungeon_boss_name := ""
var _spawned_count := 0
var farm_active := false
var farm_timer := 0.0
var farm_duration := 60.0
var _node_regrowth: Dictionary = {}
var combat_timed_mode := false
var combat_duration := 45.0
var combat_elapsed := 0.0
var combat_phase := 1
var combat_portal_sealed := false
var combat_boss_spawned := false
var combat_kills := 0
var _combat_spawn_start := 2.5
var _combat_spawn_end := 1.5
var _combat_core_kind := "goblin"
var _combat_sub_kind := "goblin"
var _combat_boss_kind := "goblin"
var _combat_elite_times: Array[float] = []
var _combat_allow_pairs := false
var _combat_spawns_boss := false
var _transition_kind := "" # "" | "depart" | "return"
var _transition_timer := 0.0
var _transition_flash := 0.0
var _pending_region_id := ""
var _pending_stage_index := 1
var _pending_objective := ""
var _world_layer: Node2D
var _shadow_layer: Node2D
var _fx_layer: Node2D
var _backdrop_layer: Node2D
var _ambient_fg_layer: Node2D
var _mp_regen_accum: Dictionary = {}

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

	_ambient_fg_layer = Node2D.new()
	_ambient_fg_layer.z_index = 25
	_ambient_fg_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ambient_fg_layer.draw.connect(_draw_ambient_fg)
	add_child(_ambient_fg_layer)

	_arrow_tex = catalog.acquire("rpg_arrow") as Texture2D
	if manifest.has("vfx"):
		_vfx_tex = catalog.acquire("rpg_vfx") as Texture2D
	if manifest.has("equipment"):
		_equip_tex = catalog.acquire("rpg_equipment") as Texture2D
	_sync_layers_texture()
	_build_props()
	_build_party()
	for u: Hero in party_members():
		u.clear_combat_effects()
	_sync_party_stats()
	brain.forge_impact.connect(_on_forge_impact)
	camera_x = _desired_camera_x()
	_world_layer.position.x = -roundf(camera_x)
	_backdrop_layer.queue_redraw()

func _register_assets() -> void:
	if manifest.has("hero_cells"):
		for cls in HERO_CLASSES:
			manifest.actors[cls].hero_cells = manifest.hero_cells
	catalog.register("rpg_props", str(manifest.props.texture))
	catalog.register("rpg_world_layers", str(manifest.world_layers.texture))
	catalog.register("rpg_icons", str(manifest.icons.texture))
	catalog.register("rpg_arrow", str(manifest.arrow.texture))
	if manifest.has("vfx"):
		catalog.register("rpg_vfx", str(manifest.vfx.texture))
	if manifest.has("equipment"):
		catalog.register("rpg_equipment", str(manifest.equipment.texture))
	var registered_sheets: Dictionary = {}
	for actor_id: String in manifest.actors:
		var tpath := str(manifest.actors[actor_id].texture)
		var sheet_key := _actor_sheet_key(actor_id)
		if not registered_sheets.has(sheet_key):
			catalog.register(sheet_key, tpath)
			registered_sheets[sheet_key] = true

func _actor_sheet_key(actor_id: String) -> String:
	if actor_id in HERO_CLASSES:
		return "rpg_heroes"
	return "rpg_mobs"

func _sync_layers_texture() -> void:
	if view_mode == "clear":
		_layers_tex = null
		catalog.release("rpg_world_layers")
	else:
		_layers_tex = catalog.acquire("rpg_world_layers") as Texture2D

func _active_world_width() -> float:
	if state != null and state.is_in_town():
		return ExpCatalog.TOWN_WIDTH
	return ExpCatalog.EXPEDITION_WIDTH

func _build_props() -> void:
	var props_tex := catalog.acquire("rpg_props") as Texture2D
	# Spacious 1600px Town HQ boundary fences (x=8, 1476) + east meadow signpost (x=1448)
	for fx: float in [8.0, 1476.0]:
		var fence := Prop.new()
		fence.position = Vector2(fx, REAR_Y - 1.0)
		fence.z_index = 1
		fence.setup("fence", props_tex, manifest.props, 0, reduced_motion)
		_world_layer.add_child(fence)
		decor_props.append(fence)

	var sign_node := Prop.new()
	sign_node.position = Vector2(1448.0, REAR_Y - 1.0)
	sign_node.z_index = 1
	sign_node.setup("signpost", props_tex, manifest.props, 0, reduced_motion)
	_world_layer.add_child(sign_node)
	decor_props.append(sign_node)

	var spec_list := [
		["cottage", "cottage", 64.0, REAR_Y, 1, int(state.data.cottage_stage), true],
		["smithy", "smithy", 204.0, REAR_Y, 1, int(state.data.smithy_stage), false],
		["weapon_rack", "weapon_rack", 170.0, REAR_Y, 1, 0, false],
		["anvil", "anvil", 232.0, FORE_Y, 3, 0, false],
		["barrel", "barrel", 246.0, FORE_Y, 3, 0, false],
		["town_hall", "town_hall", 352.0, REAR_Y, 1, int(state.data.town_hall_stage), false],
		["notice_board", "notice_board", 390.0, REAR_Y, 1, 0, false],
		["campfire", "campfire", 1360.0, FORE_Y, 3, 0, true],
		["barracks", "barracks", 500.0, REAR_Y, 1, int(state.data.barracks_stage), false],
		["training_dummy", "training_dummy", 534.0, FORE_Y, 3, 0, false],
		["medical_camp", "medical_camp", 648.0, REAR_Y, 1, int(state.data.medical_camp_stage), false],
		["herb_cauldron", "herb_cauldron", 680.0, FORE_Y, 3, 0, false],
		["tavern", "tavern", 796.0, REAR_Y, 1, int(state.data.tavern_stage), false],
		["expedition_portal", "expedition_portal", ExpCatalog.TOWN_PORTAL_X, REAR_Y, 2, 0, true],
		["return_portal", "return_portal", ExpCatalog.EXPEDITION_RETURN_X, REAR_Y, 2, 0, false],
		["monster_portal", "monster_portal", ExpCatalog.MONSTER_PORTAL_X, REAR_Y, 2, 0, false],
		["encounter_beacon", "signpost", ExpCatalog.EXPEDITION_BEACON_X, REAR_Y - 1.0, 2, 0, false]
	]
	for item: Array in spec_list:
		var node := Prop.new()
		node.position = Vector2(float(item[2]), float(item[3]))
		node.z_index = int(item[4])
		node.visible = bool(item[6])
		node.setup(str(item[1]), props_tex, manifest.props, int(item[5]), reduced_motion)
		_world_layer.add_child(node)
		props[str(item[0])] = node
	for nkey_v: Variant in ExpCatalog.EXPEDITION_NODE_SPECS:
		var nkey := str(nkey_v)
		var nspec: Dictionary = ExpCatalog.EXPEDITION_NODE_SPECS[nkey]
		var nprop := Prop.new()
		nprop.position = Vector2(float(nspec.x), REAR_Y)
		nprop.z_index = 1
		nprop.visible = false
		nprop.setup(str(nspec.kind), props_tex, manifest.props, 0, reduced_motion)
		_world_layer.add_child(nprop)
		props[nkey] = nprop
	_sync_building_props()
	_sync_resource_nodes()

func _sync_resource_nodes() -> void:
	var in_exp: bool = state.is_in_expedition()
	for nkey: String in Format.NODE_KEYS:
		if props.has(nkey):
			props[nkey].visible = in_exp
			props[nkey].sync_node_state(state.node_data(nkey))

func _sync_building_props() -> void:
	var in_town: bool = state.is_in_town()
	for dec: Node2D in decor_props:
		dec.visible = in_town
	if props.has("campfire"):
		props["campfire"].visible = in_town
	if props.has("expedition_portal"):
		props["expedition_portal"].visible = in_town
	if props.has("return_portal"):
		props["return_portal"].visible = not in_town
	if props.has("monster_portal"):
		props["monster_portal"].visible = not in_town
	if props.has("encounter_beacon"):
		props["encounter_beacon"].visible = not in_town
	if props.has("mine_entrance"):
		props["mine_entrance"].visible = false
	if in_town:
		catalog.release("rpg_mobs")

	# Multi-instance building prop synchronization across all 9 Town plots (plot_0..plot_8)
	var props_tex := catalog.acquire("rpg_props") as Texture2D
	var first_of_type: Dictionary = {}
	var active_dummy_plots: Dictionary = {}

	# Hide legacy singleton building nodes when replaced by plot_props (primary instances alias into props[bkey])
	for bkey_clean: String in ["cottage", "smithy", "town_hall", "barracks", "medical_camp", "tavern"]:
		if props.has(bkey_clean):
			props[bkey_clean].visible = false

	for pid: String in Format.PLOT_KEYS:
		var inst: Dictionary = state.building_on_plot(pid)
		var proj: Dictionary = state.data.projects.get(pid, {})
		var bkey := str(inst.get("type", "")) if not inst.is_empty() else str(proj.get("building", ""))
		var st := int(inst.get("stage", 0)) if not inst.is_empty() else 0
		var show_plot := in_town and not bkey.is_empty()
		if not show_plot:
			if plot_props.has(pid) and is_instance_valid(plot_props[pid]):
				plot_props[pid].visible = false
			continue
		var px := float(Balance.PLOT_SPECS.get(pid, {}).get("x", 204.0))
		var node: Node2D = null
		if not first_of_type.has(bkey) and props.has(bkey):
			# Reuse primary singleton prop for the 1st instance of each building type (100% test compatibility!)
			node = props[bkey]
			first_of_type[bkey] = pid
			if plot_props.has(pid) and plot_props[pid] != node and is_instance_valid(plot_props[pid]):
				plot_props[pid].visible = false
			plot_props[pid] = node
			plot_prop_types[pid] = bkey
		else:
			if plot_props.has(pid) and is_instance_valid(plot_props[pid]) and str(plot_prop_types.get(pid, "")) == bkey and plot_props[pid] != props.get(bkey):
				node = plot_props[pid]
			else:
				if plot_props.has(pid) and is_instance_valid(plot_props[pid]) and plot_props[pid] != props.get(bkey):
					plot_props[pid].queue_free()
				var created := Prop.new()
				created.z_index = 1
				created.setup(bkey, props_tex, manifest.props, st, reduced_motion)
				_world_layer.add_child(created)
				node = created
				plot_props[pid] = node
				plot_prop_types[pid] = bkey
		node.position = Vector2(px, REAR_Y)
		node.set_stage(st)
		node.visible = true

		if bkey == "smithy":
			var built := st >= 1
			if props.has("anvil"):
				props["anvil"].position.x = px + 36.0
				props["anvil"].visible = built
			if props.has("barrel"):
				props["barrel"].position.x = px + 52.0
				props["barrel"].visible = built
			if props.has("weapon_rack"):
				props["weapon_rack"].position.x = px - 54.0
				props["weapon_rack"].visible = built
			node.set_active_state(built and brain.is_forging_active())
		elif bkey == "town_hall":
			if props.has("notice_board"):
				props["notice_board"].position.x = px + 58.0
				props["notice_board"].visible = st >= 1
			node.set_active_state(st >= 1 and not state.data.projects.is_empty())
		elif bkey == "barracks":
			var has_trainee := not str(inst.get("service", {}).get("trainee_id", "")).is_empty()
			node.set_active_state(st >= 1 and has_trainee)
			if st >= 1:
				active_dummy_plots[pid] = px + 56.0
				if first_of_type.get("barracks", "") == pid and props.has("training_dummy"):
					props["training_dummy"].position.x = px + 56.0
					props["training_dummy"].visible = true
				else:
					var dprop: Node2D = dummy_props.get(pid)
					if dprop == null or not is_instance_valid(dprop):
						dprop = Prop.new()
						dprop.z_index = 3
						dprop.setup("training_dummy", props_tex, manifest.props, 0, reduced_motion)
						_world_layer.add_child(dprop)
						dummy_props[pid] = dprop
					dprop.position = Vector2(px + 56.0, FORE_Y)
					dprop.visible = true
		elif bkey == "medical_camp":
			if props.has("herb_cauldron"):
				props["herb_cauldron"].position.x = px + 46.0
				props["herb_cauldron"].visible = st >= 1
			node.set_active_state(st >= 1 and not state.med_bed_ids().is_empty())
		elif bkey == "tavern":
			node.set_active_state(st >= 1 and state.tavern_visitors().size() > 0)

	# Hide unused extra training dummies & stations
	if not active_dummy_plots.has(first_of_type.get("barracks", "")) and props.has("training_dummy"):
		props["training_dummy"].visible = false
	for dpid: String in dummy_props.keys():
		if is_instance_valid(dummy_props[dpid]):
			dummy_props[dpid].visible = in_town and active_dummy_plots.has(dpid) and dpid != str(first_of_type.get("barracks", ""))

	if props.has("smithy") and not props["smithy"].visible:
		for key: String in ["anvil", "barrel", "weapon_rack"]:
			if props.has(key):
				props[key].visible = false
	if props.has("town_hall") and not props["town_hall"].visible and props.has("notice_board"):
		props["notice_board"].visible = false
	if props.has("medical_camp") and not props["medical_camp"].visible and props.has("herb_cauldron"):
		props["herb_cauldron"].visible = false
	_sync_resource_nodes()
	if _shadow_layer != null:
		_shadow_layer.queue_redraw()
	if _backdrop_layer != null:
		_backdrop_layer.queue_redraw()

func _build_party() -> void:
	if is_instance_valid(hero):
		hero.queue_free()
		hero = null
	for comp: Hero in companions:
		if is_instance_valid(comp):
			comp.queue_free()
	companions.clear()

	var heroes_tex := catalog.acquire("rpg_heroes") as Texture2D
	var lead_x := clampf(float(state.data.get("lead_x", 160.0)), 32.0, _active_world_width() - 40.0)
	var ids: Array[String] = state.active_party_ids()
	var offsets := [0.0, -22.0, -42.0, -62.0]
	var z_order := [7, 6, 5, 4]

	for i: int in ids.size():
		var cid := ids[i]
		var c: Dictionary = state.character(cid)
		var cls_id := str(c.get("class_id", "paladin"))
		var actor_key := cls_id if manifest.actors.has(cls_id) else "paladin"
		var cls_spec: Dictionary = Balance.CLASS_SPECS.get(cls_id, Balance.CLASS_SPECS["paladin"])
		var unit := Hero.new()
		var off := float(offsets[i]) if i < offsets.size() else -float(i) * 22.0
		unit.position = Vector2(clampf(lead_x + off, 24.0, _active_world_width() - 40.0), FORE_Y)
		unit.z_index = int(z_order[i]) if i < z_order.size() else 4
		unit.setup(manifest.actors[actor_key], heroes_tex, int(c.hp), int(c.max_hp), cls_id, str(cls_spec.combat_role), true, cid)
		unit.set_reduced_motion(reduced_motion)
		unit.strike_triggered.connect(_on_unit_strike.bind(unit))
		unit.death_finished.connect(_on_hero_death_finished)
		_world_layer.add_child(unit)
		if i == 0:
			hero = unit
		else:
			companions.append(unit)

func _sync_party_stats() -> void:
	var equip_meta: Dictionary = manifest.get("equipment", {})
	var equip_items: Dictionary = equip_meta.get("items", {})
	for unit: Hero in party_members():
		var c: Dictionary = state.character(unit.char_id)
		var st: Dictionary = state.character_stats(unit.char_id)
		unit.sync_from_character(c, st)
		var equipped_w_tid: String = state.equipped_item_template_id(unit.char_id, "weapon")
		var vis_weapon := equipped_w_tid if (not equipped_w_tid.is_empty() and equip_items.has(equipped_w_tid)) else Balance.default_weapon_for_class(unit.class_id)
		var vis_offhand := Balance.default_offhand_for_class(unit.class_id)
		if unit.actor != null and unit.actor.is_paperdoll_6layer():
			var pd := Equip.paperdoll_layers(c, state.data)
			unit.set_paperdoll_loadout(
				str(pd.back), str(pd.armor), str(pd.head), str(pd.weapon), str(pd.offhand),
				vis_weapon, vis_offhand,
				str(pd.get("boots", "")), str(pd.get("gloves", "")), str(pd.get("set_fx", ""))
			)
		else:
			unit.set_visual_equipment(_equip_tex, equip_meta, vis_weapon, vis_offhand)

func _hero_paperdoll_layers(c: Dictionary, _class_id: String, _logical_weapon: String) -> Dictionary:
	return Equip.paperdoll_layers(c, state.data if state != null else {})

func refresh_buildings() -> void:
	_sync_building_props()
	_sync_party_stats()
	if _fx_layer != null:
		_fx_layer.queue_redraw()
	world_changed.emit()

func refresh_equipment() -> void:
	_sync_party_stats()
	world_changed.emit()

func rebuild_party() -> void:
	brain.clear_safe_tasks()
	_build_party()
	for u: Hero in party_members():
		u.clear_combat_effects()
	_sync_party_stats()
	camera_target = _normalize_cam_target(camera_target)
	if not (camera_target in state.active_party_ids()):
		camera_target = state.lead_character_id()
	if _fx_layer != null:
		_fx_layer.queue_redraw()
	world_changed.emit()

func _normalize_cam_target(target: String) -> String:
	var legacy := {"paladin": "founder_paladin", "ranger": "founder_ranger", "mage": "founder_mage"}
	if legacy.has(target) and state.data.characters.has(legacy[target]):
		return str(legacy[target])
	if state.data.characters.has(target):
		return target
	return state.lead_character_id()

func apply_camera_preference(mode: String, target: String) -> void:
	camera_mode = mode if mode in ["follow", "free"] else "follow"
	camera_target = _normalize_cam_target(target)
	_saved_cam_mode = camera_mode
	_saved_cam_target = camera_target
	if is_instance_valid(hero) and _world_layer != null:
		camera_x = _desired_camera_x()
		_world_layer.position.x = -roundf(camera_x)

func set_camera_follow(target_id: String, emit_pref := true) -> void:
	var norm := _normalize_cam_target(target_id)
	camera_target = norm
	_saved_cam_mode = "follow"
	_saved_cam_target = norm
	if not state.is_dungeon_phase():
		camera_mode = "follow"
	if emit_pref:
		camera_pref_changed.emit(_saved_cam_mode, _saved_cam_target)
	world_changed.emit()

func set_camera_free(emit_pref := true) -> void:
	_saved_cam_mode = "free"
	if not state.is_dungeon_phase():
		camera_mode = "free"
	if emit_pref:
		camera_pref_changed.emit(_saved_cam_mode, _saved_cam_target)
	world_changed.emit()

func pan_camera(delta_x: float) -> void:
	if camera_mode == "combat" or state.is_dungeon_phase():
		return
	if camera_mode != "free":
		camera_mode = "free"
		_saved_cam_mode = "free"
		camera_pref_changed.emit(_saved_cam_mode, _saved_cam_target)
	camera_x = clampf(camera_x + delta_x, 0.0, _active_world_width() - VIEW_WIDTH)
	if _world_layer != null:
		_world_layer.position.x = -roundf(camera_x)
	if _backdrop_layer != null:
		_backdrop_layer.queue_redraw()
	world_changed.emit()

func restore_camera_from_raid() -> void:
	camera_mode = _saved_cam_mode if _saved_cam_mode in ["follow", "free"] else "follow"
	camera_target = _normalize_cam_target(_saved_cam_target)
	world_changed.emit()

func _camera_target_unit() -> Hero:
	for u: Hero in party_members():
		if u.char_id == camera_target:
			return u
	return hero

func _frontmost_living_x() -> float:
	var found := false
	var best_x := 160.0
	for u: Hero in party_members():
		if u.alive:
			if not found or u.position.x > best_x:
				best_x = u.position.x
				found = true
	return best_x if found else (hero.position.x if is_instance_valid(hero) else 160.0)

func _desired_camera_x() -> float:
	var max_cam := maxf(0.0, _active_world_width() - VIEW_WIDTH)
	if not is_instance_valid(hero):
		return clampf(camera_x, 0.0, max_cam)
	if camera_mode == "combat":
		return clampf(_frontmost_living_x() - 124.0, 0.0, max_cam)
	if camera_mode == "free":
		return clampf(camera_x, 0.0, max_cam)
	var unit := _camera_target_unit()
	return clampf(unit.position.x - VIEW_WIDTH * 0.45, 0.0, max_cam)

func party_members() -> Array[Hero]:
	var all: Array[Hero] = []
	if is_instance_valid(hero):
		all.append(hero)
	for comp: Hero in companions:
		if is_instance_valid(comp):
			all.append(comp)
	return all

func _find_unit_by_id(cid: String) -> Hero:
	for u: Hero in party_members():
		if u.char_id == cid:
			return u
	return null

func _any_unit_alive() -> bool:
	for u: Hero in party_members():
		if u.alive:
			return true
	return false

func dungeon_remaining_count() -> int:
	var living := 0
	for e: Node2D in enemies:
		if is_instance_valid(e) and e.alive:
			living += 1
	return living if combat_timed_mode else (living + _dungeon_queue.size())

func is_farm_timer_active() -> bool:
	return farm_active and state != null and state.is_in_expedition() and state.is_safe_phase()

func farm_remaining_seconds() -> float:
	return maxf(0.0, farm_timer) if is_farm_timer_active() else 0.0

func is_timed_combat_active() -> bool:
	return combat_timed_mode and state != null and state.is_dungeon_phase()

func combat_remaining_seconds() -> float:
	return maxf(0.0, combat_duration - combat_elapsed) if is_timed_combat_active() else 0.0

func is_transitioning() -> bool:
	return not _transition_kind.is_empty()

func request_depart_expedition(region_id := "", stage_index := -1, objective := "", instant := false) -> bool:
	var rid: String = state.selected_region_id() if region_id.is_empty() else region_id
	if not state.can_enter_expedition(rid, stage_index) or is_transitioning():
		return false
	_pending_region_id = rid
	_pending_stage_index = state.departure_stage(rid, stage_index)
	_pending_objective = objective if not objective.is_empty() else state.expedition_objective()
	brain.clear_priority()
	brain.clear_safe_tasks()
	brain.forge_cycles_left = 0
	if instant or reduced_motion:
		return _complete_depart_expedition()
	_transition_kind = "depart"
	_transition_timer = 0.0
	_spawn_vfx("sparkle_burst", Vector2(ExpCatalog.TOWN_PORTAL_X, REAR_Y - 26.0), false, Color("7be8ff"))
	_add_popup(Vector2(ExpCatalog.TOWN_PORTAL_X, REAR_Y - 46.0), "PORTAL OPEN!", Color("7be8ff"))
	world_changed.emit()
	return true

func _complete_depart_expedition() -> bool:
	_transition_kind = ""
	_transition_timer = 0.0
	var res: Dictionary = state.enter_expedition(_pending_region_id, _pending_stage_index, _pending_objective)
	if not res.get("ok", false):
		return false
	_clear_enemies()
	projectiles.clear()
	_dungeon_queue.clear()
	_node_regrowth.clear()
	state.refill_all_nodes()
	combat_timed_mode = false
	combat_portal_sealed = false
	combat_boss_spawned = false
	combat_kills = 0
	var dspec: Dictionary = ExpCatalog.stage_spec(str(res.region_id), int(res.stage_index), int(state.data.selected_dungeon), state.is_outbreak_ready())
	farm_duration = float(dspec.get("farm_duration", 60.0))
	farm_timer = farm_duration
	farm_active = true
	brain.clear_priority()
	brain.clear_safe_tasks()
	_sync_building_props()
	_sync_resource_nodes()
	brain.coordinator.trigger_immediate_recheck()
	_reposition_party_formation(ExpCatalog.EXPEDITION_SPAWN_X, false)
	_sync_party_stats()
	_transition_flash = 0.0 if reduced_motion else 0.42
	camera_x = _desired_camera_x()
	_world_layer.position.x = -roundf(camera_x)
	var rspec := ExpCatalog.region_spec(str(res.region_id))
	_spawn_vfx("sparkle_burst", Vector2(ExpCatalog.EXPEDITION_RETURN_X, REAR_Y - 26.0), false, Color("7be8ff"))
	_add_popup(Vector2(ExpCatalog.EXPEDITION_SPAWN_X, FORE_Y - 40.0), "%s · FARM %dS!" % [str(rspec.label), int(roundf(farm_duration))], rspec.accent)
	world_switched.emit("expedition")
	world_changed.emit()
	return true

func _retry_prompt() -> void:
	_add_popup(Vector2(camera_x + VIEW_WIDTH * 0.5, 44), "SAVE FAILED - R RETRY", Color("ff8068"))
	_fx_layer.queue_redraw()
	world_changed.emit()

func show_restart_checkpoint() -> void:
	restart_checkpoint = true
	_add_popup(Vector2(camera_x + VIEW_WIDTH * 0.5, 44), "EXPEDITION PAUSED - R FIGHT / RETURN", Color("ffd866"))
	_fx_layer.queue_redraw()

func retry_settlement() -> bool:
	match state.pending_outcome():
		"return": _complete_return_to_town()
		"abort": abort_dungeon_raid()
		"clear":
			_dungeon_clear_id = state.encounter_id()
			_finalize_dungeon_clear()
		"kill":
			var result: Dictionary = state.retry_kill()
			if result.ok and is_instance_valid(_pending_enemy):
				_finish_kill(_pending_enemy, result)
				_pending_enemy = null
			elif not result.ok:
				_retry_prompt()
		_:
			if _breach_pending:
				start_dungeon_raid(state.is_outbreak_ready())
			elif state.wipe_due():
				_complete_return_to_town()
			else:
				return false
	return true

func request_return_to_town(instant := false, expected_id := -1) -> Dictionary:
	if not state.is_in_expedition() or is_transitioning() or (expected_id >= 0 and expected_id != state.encounter_id()):
		return {"ok": false}
	if state.pending_outcome() not in ["", "return"]:
		return {"ok": false}
	_return_id = state.encounter_id()
	if restart_checkpoint or instant or reduced_motion or state.is_dungeon_phase() or state.wipe_due() or state.pending_outcome() == "return":
		return _complete_return_to_town()
	_transition_kind = "return"
	_transition_timer = 0.0
	_spawn_vfx("sparkle_burst", Vector2(ExpCatalog.EXPEDITION_RETURN_X, REAR_Y - 26.0), false, Color("8cf0a4"))
	_add_popup(Vector2(ExpCatalog.EXPEDITION_RETURN_X, REAR_Y - 46.0), "RETURNING...", Color("8cf0a4"))
	world_changed.emit()
	return {"ok": true, "pending": true}

func _complete_return_to_town() -> Dictionary:
	var expected: int = _return_id if _transition_kind == "return" else state.encounter_id()
	_transition_kind = ""
	_transition_timer = 0.0
	var res: Dictionary = state.return_to_town(false, expected)
	if not res.get("ok", false):
		_retry_prompt()
		return res
	var is_wipe := bool(res.is_wipe)
	_dungeon_is_outbreak = false
	_breach_pending = false
	restart_checkpoint = false
	for unit: Hero in party_members():
		unit.cancel_action()
	_clear_enemies()
	projectiles.clear()
	_dungeon_queue.clear()
	_node_regrowth.clear()
	farm_active = false
	farm_timer = 0.0
	combat_timed_mode = false
	combat_portal_sealed = false
	combat_boss_spawned = false
	brain.clear_priority()
	brain.clear_safe_tasks()
	_sync_building_props()
	var arrive_x := float(state.data.get("lead_x", ExpCatalog.TOWN_PORTAL_STAND_X))
	_reposition_party_formation(arrive_x, true)
	for u: Hero in party_members():
		u.clear_combat_effects()
	_sync_party_stats()
	restore_camera_from_raid()
	_transition_flash = 0.0 if reduced_motion else 0.42
	camera_x = _desired_camera_x()
	_world_layer.position.x = -roundf(camera_x)
	var tr: Dictionary = res.get("transferred", {})
	var tw := int(tr.get("wood", 0))
	var ts := int(tr.get("stone", 0))
	if is_wipe:
		_add_popup(Vector2(arrive_x, FORE_Y - 42.0), "EVACUATED! +%dW +%dS" % [tw, ts], Color("ff9f68"))
	elif tw > 0 or ts > 0:
		_add_popup(Vector2(arrive_x, FORE_Y - 42.0), "STORED +%dW +%dS" % [tw, ts], Color("8cf0a4"))
	else:
		_add_popup(Vector2(arrive_x, FORE_Y - 42.0), "TOWN HQ", Color("a8d8ff"))
	_spawn_vfx("sparkle_burst", Vector2(arrive_x, FORE_Y - 20.0), false, Color("8cf0a4"))
	for bkey_v: Variant in res.get("completed_buildings", []):
		var bkey := str(bkey_v)
		var title := str(Balance.BUILDING_META.get(bkey, {}).get("label", bkey.to_upper()))
		if props.has(bkey):
			_spawn_vfx("heal_aura" if bkey == "medical_camp" else "sparkle_burst", props[bkey].position + Vector2(0, -24), false, Color("8cf0a4") if bkey == "medical_camp" else Color("ffe28a"))
			_add_popup(props[bkey].position + Vector2(0, -48), "%s BUILT!" % title, Color("ffe28a"))
		if bkey == "smithy":
			brain.queue_forge(2)
	for gid_v: Variant in res.get("graduated_ids", []):
		var gc: Dictionary = state.character(str(gid_v))
		var gcls := str(Balance.CLASS_SPECS.get(str(gc.get("class_id", "paladin")), {}).get("short", "HERO"))
		if props.has("barracks") and props["barracks"].visible:
			_spawn_vfx("sparkle_burst", props["barracks"].position + Vector2(0, -24), false, Color("8ce8ff"))
			_add_popup(props["barracks"].position + Vector2(0, -48), "%s %s!" % [str(gc.get("name", "HERO")).left(6), gcls], Color("8ce8ff"))
	for vis_v: Variant in res.get("arrived_visitors", []):
		if vis_v is Dictionary and props.has("tavern") and props["tavern"].visible:
			_spawn_vfx("sparkle_burst", props["tavern"].position + Vector2(0, -24), false, Color("ffd866"))
			_add_popup(props["tavern"].position + Vector2(0, -48), "VISITOR %s!" % str(vis_v.get("name", "")).left(6), Color("ffd866"))
	world_switched.emit("town")
	world_changed.emit()
	return res

func _reposition_party_formation(base_x: float, facing_left := false) -> void:
	var party := party_members()
	var dir := 1.0 if facing_left else -1.0
	for i: int in party.size():
		var u := party[i]
		var off := float(i) * 20.0 * dir
		u.position.x = clampf(base_x + off, 24.0, WORLD_WIDTH - 40.0)
		if u.actor != null:
			u.actor.set_facing(facing_left)
			if u.alive:
				u.actor.play("idle", true)

func start_dungeon_raid(force_outbreak := false) -> bool:
	if not state.pending_outcome().is_empty() or not state.is_safe_phase() or not state.any_active_alive() or is_transitioning():
		return false
	var spec: Dictionary = state.start_dungeon(force_outbreak or (_breach_pending and state.is_outbreak_ready()))
	if not spec.get("ok", false):
		return false
	_breach_pending = false
	restart_checkpoint = false
	_mp_regen_accum.clear()
	farm_active = false
	farm_timer = 0.0
	_node_regrowth.clear()
	_clear_enemies()
	projectiles.clear()
	_dungeon_queue.clear()
	for kind_v: Variant in spec.roster:
		_dungeon_queue.append(str(kind_v))
	_dungeon_clear_id = int(spec.clear_id)
	_dungeon_hp_mult = float(spec.hp_mult)
	_dungeon_atk_mult = float(spec.atk_mult)
	_dungeon_gold_mult = float(spec.get("gold_mult", 1.0))
	_dungeon_spawn_interval = float(spec.get("spawn_interval", 2.2))
	_dungeon_max_concurrent = int(spec.get("max_concurrent", 2))
	_dungeon_elite_slots = spec.get("elite_slots", []).duplicate()
	_dungeon_is_boss_stage = bool(spec.get("is_boss_stage", false))
	_dungeon_is_outbreak = bool(spec.get("is_outbreak", false))
	_dungeon_boss_name = str(spec.get("boss_name", "BOSS"))
	_spawned_count = 0
	_spawn_timer = 0.0
	_enemy_spawn_serial = 0
	combat_timed_mode = bool(spec.get("timed_mode", false))
	combat_duration = float(spec.get("combat_duration", 45.0))
	combat_elapsed = 0.0
	combat_phase = 1
	combat_portal_sealed = false
	combat_boss_spawned = false
	combat_kills = 0
	_combat_spawn_start = float(spec.get("spawn_start", 2.5))
	_combat_spawn_end = float(spec.get("spawn_end", 1.5))
	_combat_core_kind = str(spec.get("core_kind", "goblin"))
	_combat_sub_kind = str(spec.get("sub_kind", _combat_core_kind))
	_combat_boss_kind = str(spec.get("boss_kind", _combat_core_kind))
	_combat_allow_pairs = bool(spec.get("allow_pairs", false))
	_combat_spawns_boss = bool(spec.get("spawns_boss_at_end", false))
	_combat_elite_times.clear()
	for et_v: Variant in spec.get("elite_times", []):
		_combat_elite_times.append(float(et_v))
	if camera_mode != "combat":
		_saved_cam_mode = camera_mode
		_saved_cam_target = camera_target
	camera_mode = "combat"
	brain.clear_priority()
	brain.clear_task()
	_sync_party_stats()
	var guard_id: String = state.substitute_guard()
	for member in party_members():
		member.begin_raid()
		member.holds_line = member.char_id == guard_id
		_apply_skill_guard(member, true)
	var raid_msg := "OUTBREAK SURGE!" if _dungeon_is_outbreak else ("RAID %s: %s!" % [str(spec.tag), str(spec.label)])
	_add_popup(hero.position + Vector2(0, -34), raid_msg, Color("ff5277") if _dungeon_is_outbreak else Color("ff9f68"))
	if combat_timed_mode:
		_spawn_enemy_unit(_combat_core_kind, false, false, ExpCatalog.MONSTER_SPAWN_X, 1.0, 1.0)
		if _combat_allow_pairs:
			_spawn_enemy_unit(_combat_core_kind, false, false, ExpCatalog.MONSTER_SPAWN_X - 18.0, 1.0, 1.0)
		_spawn_timer = _combat_spawn_start * 0.55
	else:
		_spawn_next_from_queue(ExpCatalog.MONSTER_SPAWN_X)
		_spawn_timer = _dungeon_spawn_interval
	world_changed.emit()
	return true

func abort_dungeon_raid(expected_id := -1) -> bool:
	if not state.is_dungeon_phase() or (expected_id >= 0 and expected_id != state.encounter_id()):
		return false
	if state.wipe_due():
		return bool(_complete_return_to_town().ok)
	if state.pending_outcome() not in ["", "abort"]:
		return false
	if not state.abort_dungeon(state.encounter_id()):
		_retry_prompt()
		return false
	_clear_enemies()
	_dungeon_queue.clear()
	_dungeon_is_outbreak = false
	farm_active = false
	farm_timer = 0.0
	combat_timed_mode = false
	combat_portal_sealed = false
	combat_boss_spawned = false
	projectiles.clear()
	for u: Hero in party_members():
		u.cancel_action()
		u.clear_combat_effects()
	brain.clear_priority()
	brain.clear_safe_tasks()
	_sync_party_stats()
	restore_camera_from_raid()
	_add_popup(hero.position + Vector2(0, -34), "RAID ABORTED", Color("f0d8a8"))
	world_changed.emit()
	return true

func _spawn_next_from_queue(at_x := ExpCatalog.MONSTER_SPAWN_X) -> void:
	if _dungeon_queue.is_empty():
		return
	var wave_idx := _spawned_count
	var kind: String = _dungeon_queue.pop_front()
	var is_boss_unit := _dungeon_is_boss_stage and _dungeon_queue.is_empty()
	var is_elite_unit := (not is_boss_unit) and (wave_idx in _dungeon_elite_slots)
	_spawn_enemy_unit(kind, is_elite_unit, is_boss_unit, at_x, 1.0, 1.0)

func _spawn_enemy_unit(kind: String, is_elite_unit: bool, is_boss_unit: bool, at_x := ExpCatalog.MONSTER_SPAWN_X, hp_scale_extra := 1.0, atk_scale_extra := 1.0) -> void:
	_spawned_count += 1
	var spec: Dictionary = Balance.scaled_enemy_spec(kind, _dungeon_hp_mult * hp_scale_extra, _dungeon_atk_mult * atk_scale_extra, _dungeon_gold_mult)
	if is_boss_unit:
		spec["is_boss"] = true
		if kind != "demon_boss":
			spec["max_hp"] = maxi(1, int(roundf(float(spec.max_hp) * 2.15)))
			spec["atk"] = maxi(1, int(roundf(float(spec.atk) * 1.25)))
			spec["scale"] = maxf(float(spec.get("scale", 1.0)), 1.22)
			spec["tint"] = Color(1.24, 0.80, 0.82, 1.0)
	elif is_elite_unit:
		spec["is_elite"] = true
		spec["max_hp"] = maxi(1, int(roundf(float(spec.max_hp) * 1.50)))
		spec["atk"] = maxi(1, int(roundf(float(spec.atk) * 1.15)))
		spec["scale"] = maxf(float(spec.get("scale", 1.0)), 1.12)
		spec["tint"] = Color(1.22, 0.96, 0.72, 1.0)
	var weapon := Balance.enemy_weapon_for_spawn(kind, _enemy_spawn_serial)
	var unit := _attach_enemy(kind, spec, at_x, weapon, "", _enemy_spawn_serial)
	_enemy_spawn_serial += 1
	if props.has("monster_portal") and props["monster_portal"].visible:
		props["monster_portal"].pulse_hit()
		_spawn_vfx("sparkle_burst", Vector2(ExpCatalog.MONSTER_PORTAL_X, REAR_Y - 26.0), false, Color("ff5c7c"))
	if is_boss_unit or kind == "demon_boss":
		_spawn_vfx("lightning_strike", unit.position, false, Color("ff9e7d"))
		_add_popup(unit.position + Vector2(0, -40), "BOSS: %s!" % _dungeon_boss_name, Color("ff6b81"))
	elif is_elite_unit:
		_add_popup(unit.position + Vector2(0, -36), "ELITE " + unit.next_tactic(), Color("ffd866"))

# Restoration attaches a saved unit without spending another spawn or playing entry effects.
func _attach_enemy(kind: String, spec: Dictionary, at_x: float, weapon: String, offhand: String, serial: int) -> Node2D:
	var actor_id: String = str(spec.get("actor", kind))
	var tex := catalog.acquire(_actor_sheet_key(actor_id)) as Texture2D
	var unit := Enemy.new()
	unit.position = Vector2(at_x, FORE_Y)
	unit.z_index = 4
	unit.set_meta("spawn_serial", serial)
	unit.setup(kind, spec, manifest.actors[actor_id], tex)
	if unit.actor != null:
		unit.actor.set_reduced_motion(reduced_motion)
	unit.set_visual_equipment(_equip_tex, manifest.get("equipment", {}), weapon, offhand)
	unit.strike_hero.connect(_on_enemy_strike)
	unit.special_triggered.connect(_on_enemy_special)
	unit.died.connect(_on_enemy_died)
	_world_layer.add_child(unit)
	enemies.append(unit)
	return unit

func _clear_enemies() -> void:
	for enemy: Node2D in enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	enemies.clear()

func set_view_mode(mode: String) -> void:
	view_mode = mode
	_sync_layers_texture()
	_backdrop_layer.queue_redraw()
	_ambient_fg_layer.queue_redraw()

func cycle_weather_mode() -> String:
	var mode := ambient.cycle_weather_mode()
	_backdrop_layer.queue_redraw()
	_ambient_fg_layer.queue_redraw()
	world_changed.emit()
	return mode

func weather_mode_label() -> String:
	return ambient.weather_label()

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	for u: Hero in party_members():
		u.set_reduced_motion(value)
	for e: Node2D in enemies:
		if is_instance_valid(e) and e.actor != null:
			e.actor.set_reduced_motion(value)
	if reduced_motion:
		sparks.clear()
		vfx_fx.clear()
		ambient.step(0.0, state != null and state.is_in_town(), state.selected_region_id() if state != null else "goblin_forest", [], true)
	for key: String in props:
		props[key].set_reduced_motion(value)
	for pid: String in plot_props:
		if is_instance_valid(plot_props[pid]):
			plot_props[pid].set_reduced_motion(value)
	for dpid: String in dummy_props:
		if is_instance_valid(dummy_props[dpid]):
			dummy_props[dpid].set_reduced_motion(value)
	for dec: Node2D in decor_props:
		dec.set_reduced_motion(value)
	_backdrop_layer.queue_redraw()
	_fx_layer.queue_redraw()
	_ambient_fg_layer.queue_redraw()

func trigger_forge_sequence(cycles := 2) -> void:
	if int(state.data.smithy_stage) >= 1:
		brain.queue_forge(cycles)

func reset_world() -> void:
	_breach_pending = false
	restart_checkpoint = false
	_clear_enemies()
	_dungeon_queue.clear()
	_dungeon_clear_id = 0
	_enemy_spawn_serial = 0
	_node_regrowth.clear()
	farm_active = false
	farm_timer = 0.0
	combat_timed_mode = false
	combat_portal_sealed = false
	combat_boss_spawned = false
	combat_kills = 0
	projectiles.clear()
	popups.clear()
	sparks.clear()
	vfx_fx.clear()
	brain.clear_priority()
	brain.clear_task()
	brain.forge_cycles_left = 0
	_sync_building_props()
	_sync_resource_nodes()
	_build_party()
	for u: Hero in party_members():
		u.clear_combat_effects()
	_sync_party_stats()
	restore_camera_from_raid()
	camera_x = _desired_camera_x()
	_world_layer.position.x = -roundf(camera_x)
	_fx_layer.queue_redraw()
	world_changed.emit()

func _process(delta: float) -> void:
	step_simulation(delta)

func step_simulation(delta: float) -> void:
	if restart_checkpoint or not state.pending_outcome().is_empty() or _breach_pending:
		return
	if state.wipe_due():
		_complete_return_to_town()
		return
	ticks += 1
	if not reduced_motion:
		_cloud_drift = fposmod(_cloud_drift + delta * 3.5, WORLD_WIDTH)
	if _transition_flash > 0.0:
		_transition_flash = maxf(0.0, _transition_flash - delta)
	var party := party_members()
	# Advance effects already present before this frame's attacks land.
	_step_statuses(delta, party)
	if state.wipe_due():
		return
	for unit: Hero in party:
		unit.tick_timers(delta)
	if state.is_in_town():
		if props.has("smithy") and props["smithy"].visible:
			props["smithy"].set_active_state(int(state.data.smithy_stage) >= 1 and brain.is_forging_active())
		if props.has("town_hall") and props["town_hall"].visible:
			props["town_hall"].set_active_state(int(state.data.town_hall_stage) >= 1 and not state.data.projects.is_empty())
		if props.has("barracks") and props["barracks"].visible:
			props["barracks"].set_active_state(int(state.data.barracks_stage) >= 1 and not state.training_character_ids().is_empty())
		if props.has("medical_camp") and props["medical_camp"].visible:
			props["medical_camp"].set_active_state(int(state.data.medical_camp_stage) >= 1 and not state.med_bed_ids().is_empty())
		if props.has("tavern") and props["tavern"].visible:
			props["tavern"].set_active_state(int(state.data.tavern_stage) >= 1 and state.tavern_visitors().size() > 0)
	if is_transitioning():
		_step_portal_transition(delta, party)
		if not state.pending_outcome().is_empty():
			return
	else:
		brain.step_party(delta, party, state, props, enemies, reduced_motion)
		if state.is_in_expedition() and state.is_safe_phase():
			_step_node_regrowth(delta)
			if farm_active:
				farm_timer = maxf(0.0, farm_timer - delta)
				if farm_timer <= 0.0:
					_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 40.0), "RIFT BREACH!", Color("ff8068"))
					if not start_dungeon_raid(state.is_outbreak_ready()):
						_breach_pending = true
						_retry_prompt()
						return
	_step_mana_regen(delta, party)
	_step_auto_potions(party)
	if is_instance_valid(hero):
		state.set_lead_x(hero.position.x)

	for enemy: Node2D in enemies.duplicate():
		if is_instance_valid(enemy):
			if enemy.alive and ((enemy.is_elite and enemy.tactic_index == 0) or (enemy.is_boss and enemy.tactic_index < 2)):
				_step_tactic(enemy, party, delta)
			enemy.step_ai(delta, party)
			if not state.pending_outcome().is_empty():
				return
	if state.wipe_due():
		return

	_step_spawner(delta)
	_step_projectiles(delta)
	# Resolve the entire damage tick before awarding victory. A tie is a wipe.
	if state.wipe_due():
		return
	if state.is_dungeon_phase() and enemies.is_empty() and (combat_portal_sealed if combat_timed_mode else _dungeon_queue.is_empty()):
		_finalize_dungeon_clear()
	_step_sparks(delta)
	_step_vfx(delta)
	_step_popups(delta)

	var hero_screen_xs: Array[float] = []
	for u: Hero in party:
		if is_instance_valid(u) and u.alive:
			hero_screen_xs.append(u.position.x - camera_x)
	ambient.step(delta, state.is_in_town(), state.selected_region_id(), hero_screen_xs, reduced_motion)

	var desired_cam := _desired_camera_x()
	if camera_mode == "free" or reduced_motion:
		camera_x = desired_cam
	else:
		camera_x = lerpf(camera_x, desired_cam, minf(1.0, delta * 6.0))
	_world_layer.position.x = -roundf(camera_x)
	_backdrop_layer.queue_redraw()
	_shadow_layer.queue_redraw()
	_fx_layer.queue_redraw()
	_ambient_fg_layer.queue_redraw()
	world_changed.emit()

func _step_mana_regen(delta: float, party: Array[Hero]) -> void:
	var in_dungeon := bool(state.is_dungeon_phase())
	for unit: Hero in party:
		if not is_instance_valid(unit) or not unit.alive:
			continue
		var cid := unit.char_id
		var c: Dictionary = state.character(cid)
		if c.is_empty():
			continue
		var max_mp := maxi(1, int(c.get("max_mp", 80)))
		if int(c.get("mp", 0)) >= max_mp:
			_mp_regen_accum[cid] = 0.0
			continue
		var rate := Balance.TOWN_MP_REGEN_BASE if not in_dungeon else float(state.character_stats(cid).get("mp_regen_combat", 1.0))
		var acc := float(_mp_regen_accum.get(cid, 0.0)) + rate * delta
		var whole := floori(acc + 1.0e-8)
		if whole > 0:
			acc = maxf(0.0, acc - whole)
			state.gain_mana(cid, whole)
			var updated: Dictionary = state.character(cid)
			unit.sync_mp(int(updated.get("mp", 0)), maxi(1, int(updated.get("max_mp", max_mp))))
		_mp_regen_accum[cid] = 0.0 if unit.mp >= max_mp else acc

func _step_statuses(delta: float, party: Array[Hero]) -> void:
	for u: Hero in party:
		if not is_instance_valid(u) or not u.alive:
			continue
		var before_cnt := int(u.statuses.count())
		var ticks: Array[Dictionary] = u.statuses.step(delta)
		for tick: Dictionary in ticks:
			if not u.alive:
				break
			if u.shield_hp > 0 and tick.at > u.shield_timer + StatusSystem.TIME_EPSILON:
				u.advance_shield(tick.at)
			_apply_damage_to_hero(u, tick.damage, 0.0, tick.damage_type, false, tick.id, {}, 0.0, false, tick)
		u.advance_shield(delta)
		if int(u.statuses.count()) != before_cnt or not ticks.is_empty():
			u.queue_redraw()
	for enemy: Node2D in enemies:
		if not is_instance_valid(enemy) or not enemy.alive:
			continue
		var prev_cnt := int(enemy.statuses.count())
		var ticks: Array[Dictionary] = enemy.statuses.step(delta)
		for tick: Dictionary in ticks:
			if not enemy.alive:
				break
			var dtype := str(tick.get("damage_type", "true"))
			var dot_res: Dictionary = Combat.resolve_hit({
				"raw_override": float(tick.get("damage", 1)),
				"defender_stats": enemy.stats,
				"damage_type": dtype,
				"can_crit": false,
				"flat_shred": tick.flat_shred,
				"dmg_taken_mult": tick.dmg_taken_mult
			})
			var dealt := int(enemy.apply_resolved_damage(int(dot_res.final_damage), 0.0, false))
			if dealt > 0:
				var sid := str(tick.get("id", "bleed"))
				_add_popup(enemy.position + Vector2(0, -24), "-%d" % dealt, Color("ff9f43") if sid == "burn" else Color("ff6b81"))
		if int(enemy.statuses.count()) != prev_cnt or not ticks.is_empty():
			enemy.queue_redraw()

func _step_auto_potions(party: Array[Hero]) -> void:
	if not state.is_dungeon_phase():
		return
	for u: Hero in party:
		if not is_instance_valid(u) or not u.alive or u.incapacitated:
			continue
		if u.hp_pot_cd <= 0.0 and float(u.hp) <= float(maxi(1, u.max_hp)) * Balance.HP_POTION_TRIGGER:
			if state.potion_count("hp_potion") > 0 and state.consume_potion("hp_potion"):
				var heal_amt := maxi(Balance.HP_POTION_FLAT, int(roundf(float(u.max_hp) * Balance.HP_POTION_PCT)))
				var gained := int(state.heal_character(u.char_id, heal_amt))
				u.hp_pot_cd = Balance.HP_POTION_CD
				u.sync_from_character(state.character(u.char_id), state.character_stats(u.char_id))
				u.play_healed()
				_spawn_vfx("heal_aura", u.position, false, Color("8cf0a4"))
				_add_popup(u.position + Vector2(0, -34), "+%d HP POT" % maxi(1, gained), Color("8cf0a4"))
		if u.mp_pot_cd <= 0.0:
			var gained_mp := int(state.use_combat_mp_potion(u.char_id))
			if gained_mp > 0:
				u.mp_pot_cd = Balance.MP_POTION_CD
				var mc: Dictionary = state.character(u.char_id)
				u.sync_mp(int(mc.get("mp", 0)), maxi(1, int(mc.get("max_mp", u.max_mp))))
				_spawn_vfx("sparkle_burst", u.position + Vector2(0, -14), false, Color("46d8ff"))
				_add_popup(u.position + Vector2(0, -34), "+%d MP POT" % maxi(1, gained_mp), Color("46d8ff"))

func _step_portal_transition(delta: float, party: Array[Hero]) -> void:
	_transition_timer += delta
	brain.mode = "PORTAL"
	var target_x := ExpCatalog.TOWN_PORTAL_STAND_X if _transition_kind == "depart" else (ExpCatalog.EXPEDITION_RETURN_X + 16.0)
	var all_arrived := true
	for i: int in party.size():
		var u := party[i]
		if not is_instance_valid(u) or not u.alive:
			continue
		var spread := float(i) * (-14.0 if _transition_kind == "depart" else 14.0)
		if not u.move_toward_x(clampf(target_x + spread, 28.0, WORLD_WIDTH - 40.0), delta, 10.0, 96.0):
			all_arrived = false
	if (all_arrived and _transition_timer >= 0.35) or _transition_timer >= 1.8:
		if _transition_kind == "depart":
			_complete_depart_expedition()
		elif _transition_kind == "return":
			_complete_return_to_town()

func _step_node_regrowth(delta: float) -> void:
	for nkey: String in Format.NODE_KEYS:
		var nd: Dictionary = state.node_data(nkey)
		if int(nd.get("remaining", 0)) > 0:
			if _node_regrowth.has(nkey):
				_node_regrowth.erase(nkey)
			continue
		var dur := float(Balance.NODE_SPECS.get(nkey, {}).get("respawn_sec", 14.0))
		if not _node_regrowth.has(nkey):
			_node_regrowth[nkey] = dur
		var left := maxf(0.0, float(_node_regrowth[nkey]) - delta)
		_node_regrowth[nkey] = left
		if props.has(nkey):
			props[nkey].set_regrowth_ratio(1.0 - (left / maxf(0.1, dur)))
		if left <= 0.0:
			_node_regrowth.erase(nkey)
			if state.refill_node(nkey):
				_sync_resource_nodes()
				brain.coordinator.trigger_immediate_recheck()
				if props.has(nkey):
					_spawn_vfx("sparkle_burst", props[nkey].position + Vector2(0, -14), false, Color("8cf0a4"))

func _step_spawner(delta: float) -> void:
	if not state.is_dungeon_phase():
		return
	var living := 0
	for e: Node2D in enemies:
		if is_instance_valid(e) and e.alive:
			living += 1
	if not combat_timed_mode:
		if _dungeon_queue.is_empty():
			return
		if living < _dungeon_max_concurrent:
			_spawn_timer -= delta
			if _spawn_timer <= 0.0:
				_spawn_next_from_queue(ExpCatalog.MONSTER_SPAWN_X - float(living) * 14.0)
				_spawn_timer = _dungeon_spawn_interval
		return

	if not combat_portal_sealed:
		combat_elapsed = minf(combat_duration, combat_elapsed + delta)
		var prog := clampf(combat_elapsed / maxf(1.0, combat_duration), 0.0, 1.0)
		var new_phase := 1 if prog < 0.33 else (2 if prog < 0.66 else 3)
		if new_phase != combat_phase:
			combat_phase = new_phase
			if combat_phase == 2:
				_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 40.0), "PRESSURE UP!", Color("ffd866"))
			elif combat_phase == 3:
				_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 40.0), "HORDE SURGE!", Color("ff6b81"))
		var hp_esc := 1.00 if combat_phase == 1 else (1.08 if combat_phase == 2 else 1.16)
		var atk_esc := 1.00 if combat_phase == 1 else (1.06 if combat_phase == 2 else 1.12)
		while living < _dungeon_max_concurrent and not _combat_elite_times.is_empty() and combat_elapsed >= _combat_elite_times[0]:
			_combat_elite_times.pop_front()
			_spawn_enemy_unit(_combat_core_kind, true, false, ExpCatalog.MONSTER_SPAWN_X, hp_esc, atk_esc)
			living += 1
		if combat_elapsed >= combat_duration:
			# Keep overdue elites queued. Reserve two openings for the boss
			# and its escort before sealing, including after tray restoration.
			if not _combat_elite_times.is_empty() or (_combat_spawns_boss and living + 2 > _dungeon_max_concurrent):
				return
			combat_portal_sealed = true
			if _combat_spawns_boss and not combat_boss_spawned:
				combat_boss_spawned = true
				_spawn_enemy_unit(_combat_boss_kind, false, true, ExpCatalog.MONSTER_SPAWN_X, 1.0, 1.0)
				_spawn_enemy_unit(_combat_core_kind, false, false, ExpCatalog.MONSTER_SPAWN_X - 20.0, 1.0, 1.0)
			else:
				_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 40.0), "RIFT SEALED!", Color("8ce8ff"))
			return
		_spawn_timer -= delta
		if _spawn_timer <= 0.0 and living < _dungeon_max_concurrent:
			var spawn_kind := _combat_sub_kind if (_combat_sub_kind != _combat_core_kind and (_spawned_count % 4 == 1)) else _combat_core_kind
			var x_off := float(living % 3) * 10.0
			_spawn_enemy_unit(spawn_kind, false, false, ExpCatalog.MONSTER_SPAWN_X - x_off, hp_esc, atk_esc)
			living += 1
			var pair_proc := _combat_allow_pairs and ((combat_phase == 2 and (_spawned_count % 3 == 0)) or (combat_phase == 3 and (_spawned_count % 2 == 0)))
			if pair_proc and living < _dungeon_max_concurrent:
				_spawn_enemy_unit(_combat_core_kind, false, false, ExpCatalog.MONSTER_SPAWN_X - 18.0, hp_esc, atk_esc)
				living += 1
			_spawn_timer = lerpf(_combat_spawn_start, _combat_spawn_end, prog)

func _append_projectile(proj: Dictionary) -> void:
	projectiles.append(proj)
	while projectiles.size() > MAX_PROJECTILES:
		projectiles.pop_front()

func _step_projectiles(delta: float) -> void:
	var party := party_members()
	for i: int in range(projectiles.size() - 1, -1, -1):
		var proj: Dictionary = projectiles[i]
		var vx := float(proj.get("vx", float(proj.dir) * float(proj.get("speed", 210.0))))
		var vy := float(proj.get("vy", 0.0))
		var grav := float(proj.get("gravity", 0.0))
		if proj.has("homing_y"):
			var des_vy := clampf((float(proj.homing_y) - float(proj.y)) * 5.0, -140.0, 140.0)
			vy = move_toward(vy, des_vy, 360.0 * delta)
		vy += grav * delta
		proj.vy = vy
		proj.x = float(proj.x) + vx * delta
		proj.y = float(proj.y) + vy * delta
		proj.age = float(proj.get("age", 0.0)) + delta
		proj.life = float(proj.life) - delta
		var hit := false
		if bool(proj.get("visual_only", false)):
			var tx_v := float(proj.get("target_x", float(proj.x) + float(proj.dir) * 200.0))
			if absf(float(proj.x) - tx_v) <= 10.0:
				_spawn_vfx("sparkle_burst", Vector2(float(proj.x), float(proj.y)), false, Color("c896ff"))
				hit = true
		elif str(proj.get("team", "hero")) == "enemy":
			var target_cid := str(proj.get("target_cid", ""))
			for u: Hero in party:
				if not u.alive:
					continue
				if not target_cid.is_empty() and u.char_id != target_cid:
					continue
				if absf(u.position.x - float(proj.x)) <= 12.0:
					var pkind_e := str(proj.get("kind", ""))
					var is_wave_e := pkind_e == "sanguine_wave"
					_apply_damage_to_hero(u, int(proj.damage), float(proj.dir), str(proj.get("damage_type", "physical")), is_wave_e, pkind_e, proj.get("attacker_stats", {}), 10.0 if is_wave_e else 6.0, is_wave_e)
					if u.alive and pkind_e in ["blood_bolt", "sanguine_wave"]:
						u.statuses.apply("weaken", 3.5, 0.15, pkind_e)
						u.queue_redraw()
					hit = true
					break
		else:
			for enemy: Node2D in enemies:
				if is_instance_valid(enemy) and enemy.alive and absf(enemy.position.x - float(proj.x)) <= 14.0:
					var dtype := str(proj.get("damage_type", "physical"))
					var shred_amt: float = float(proj.get("flat_shred", 0.0)) + float(enemy.statuses.shred_for(dtype))
					var hit_res: Dictionary = Combat.resolve_impact({
						"defender_stats": enemy.stats,
						"flat_shred": shred_amt,
						"damage_dealt_mult": float(proj.get("damage_dealt_mult", 1.0)),
						"dmg_taken_mult": enemy.statuses.direct_multiplier(),
						"armor_pen": float(proj.get("armor_pen", 0.0)),
						"magic_pen": float(proj.get("magic_pen", 0.0)),
						"attacker_signatures": proj.get("signatures", []),
						"defender_hp_ratio": float(enemy.hp) / float(maxi(1, enemy.max_hp))
					}, proj)
					var is_crit := bool(proj.get("crit", false))
					var is_fin := bool(proj.get("finisher", false))
					var is_reduced := bool(hit_res.get("reduced", false))
					var dealt: int = enemy.apply_resolved_damage(int(hit_res.final_damage), float(proj.dir), is_crit or is_fin)
					var pkind := str(proj.get("kind", "arrow"))
					var src_cid := str(proj.get("source_cid", ""))
					if enemy.alive:
						if pkind == "arcane":
							enemy.statuses.apply("mres_shred", 4.0, 10.0, src_cid)
							enemy.queue_redraw()
						if str(proj.get("apply_status", "")) == "marked":
							enemy.statuses.apply("marked", 5.0, 0.15, src_cid)
							enemy.queue_redraw()
					if not src_cid.is_empty():
						state.grant_combat_hit_mana(src_cid, is_crit, is_fin, bool(proj.get("is_skill", false)))
						var src_u := _find_unit_by_id(src_cid)
						if src_u != null:
							var sc: Dictionary = state.character(src_cid)
							src_u.sync_mp(int(sc.get("mp", 0)), maxi(1, int(sc.get("max_mp", 80))))
					if pkind == "arcane":
						_spawn_vfx("lightning_strike", enemy.position, false, Color("c896ff") if is_fin else Color("89e8ff"))
						if is_fin:
							_spawn_vfx("crit_impact", enemy.position + Vector2(0, -14), false, Color("c896ff"))
					elif is_fin or is_crit:
						_spawn_vfx("crit_impact", enemy.position + Vector2(0, -14), false, Color("ffe89e") if is_fin else Color("b8f0a8"))
					else:
						_spawn_vfx("hit_slash", enemy.position + Vector2(0, -14), float(proj.dir) < 0.0, Color("b8f0a8"))
					var tag_txt := ("CRIT -%d!" if is_crit else ("FIN -%d!" if is_fin else ("v-%d" if is_reduced else "-%d"))) % dealt
					var pop_col := Color("ffd866") if is_fin else (Color("ff9f43") if is_crit else (Color("9cb4d0") if is_reduced else (Color("89e8ff") if pkind == "arcane" else Color("ffe28a"))))
					_add_popup(enemy.position + Vector2(0, -28), tag_txt, pop_col)
					hit = true
					break
		var hit_floor := (not bool(proj.get("floor_crawl", false))) and float(proj.y) > FORE_Y + 2.0
		if hit or hit_floor or float(proj.life) <= 0.0 or float(proj.x) < 0.0 or float(proj.x) > WORLD_WIDTH:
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
	vfx_fx.append({"id": vfx_id, "x": pos.x, "y": pos.y, "age": 0.0, "fps": float(spec.fps), "frames": int(spec.frames), "flip_h": flip_h, "tint": tint})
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

func _nearest_live_enemy_in_dir(from_x: float, dir: float) -> Node2D:
	var best_ahead: Node2D = null
	var best_ahead_d := 1e9
	var best_any: Node2D = null
	var best_any_d := 1e9
	for enemy: Node2D in enemies:
		if not is_instance_valid(enemy) or not enemy.alive:
			continue
		var dx := enemy.position.x - from_x
		var ad := absf(dx)
		if ad < best_any_d:
			best_any_d = ad
			best_any = enemy
		if (dx * dir) >= -8.0 and ad < best_ahead_d:
			best_ahead_d = ad
			best_ahead = enemy
	return best_ahead if best_ahead != null else best_any

func _on_unit_strike(clip_name: String, facing_dir: float, unit: Hero) -> void:
	if not state.pending_outcome().is_empty() or _breach_pending or state.wipe_due():
		return
	if not is_instance_valid(unit) or not unit.alive:
		return
	var ctx := unit.action_context()
	var cid := unit.char_id

	# 0. Signature skills pay at the strike frame
	if ctx == "skill":
		_execute_signature_skill(unit, facing_dir)
		return

	# 1. Ranged combat attacks (STRICT: only ranged roles; Paladin/Assassin melee-only never shoot!)
	if ctx.begins_with("ranged"):
		if not unit.is_ranged_role():
			return
		var r_coeff := Combat.hero_combo_coeff(unit.class_id, clip_name)
		var r_extra := {
			"bonus_crit_chance": Combat.FINISHER_CRIT_BONUS if clip_name == "attack04" else 0.0,
			"apply_variance": true
		}
		var roll: Dictionary = state.roll_character_attack(cid, -1, r_coeff, "", r_extra)
		var is_magic := str(roll.damage_type) == "magic"
		var target := _nearest_live_enemy_in_dir(unit.position.x, facing_dir)
		var tx := target.position.x if target != null else (unit.position.x + facing_dir * 130.0)
		var ty := FORE_Y - 12.0
		var base_proj := {
			"team": "hero",
			"source_cid": cid,
			"dir": facing_dir,
			"damage": int(roll.damage),
			"raw_post_crit": float(roll.get("raw_post_crit", float(roll.damage))),
			"raw_pre_crit": roll.raw_pre_crit, "crit_multiplier": roll.crit_multiplier,
			"effective_crit_chance": roll.effective_crit_chance,
			"damage_type": str(roll.damage_type),
			"armor_pen": float(roll.get("armor_pen", 0.0)),
			"magic_pen": float(roll.get("magic_pen", 0.0)),
			"signatures": roll.get("signatures", []),
			"crit": bool(roll.crit),
			"finisher": clip_name == "attack04",
			"damage_dealt_mult": unit.statuses.damage_dealt_mult(),
			"apply_status": "marked" if (unit.class_id == "ranger" and clip_name == "attack04") else "",
			"kind": "arcane" if is_magic else "arrow",
			"age": 0.0,
			"life": 1.10,
		}
		if unit.class_id == "ranger":
			if clip_name == "attack01":
				# Option 1 Ballistic Mortar Arc: arcs smoothly over frontline and plunges onto target!
				var mx := unit.position.x + facing_dir * 10.0
				var my := FORE_Y - 19.0
				var dx := maxf(32.0, absf(tx - mx))
				var ft := clampf(dx / 175.0, 0.28, 0.72)
				var grav := 290.0
				var p1 := base_proj.duplicate()
				p1["proj_id"] = "rng_h1_sky"
				p1["x"] = mx
				p1["y"] = my
				p1["vx"] = facing_dir * (dx / ft)
				p1["vy"] = ((ty - my) - 0.5 * grav * ft * ft) / ft
				p1["gravity"] = grav
				p1["rotate"] = true
				_append_projectile(p1)
			elif clip_name == "attack02":
				var mx := unit.position.x + facing_dir * 4.0
				var my := FORE_Y - 18.0
				var vel := Vector2(tx - mx, (FORE_Y - 11.0) - my).normalized() * 265.0
				var p2 := base_proj.duplicate()
				p2["proj_id"] = "rng_h2_vault"
				p2["x"] = mx
				p2["y"] = my
				p2["vx"] = vel.x
				p2["vy"] = vel.y
				p2["rotate"] = true
				_append_projectile(p2)
			elif clip_name == "attack03":
				var p3 := base_proj.duplicate()
				p3["proj_id"] = "rng_h3_slide"
				p3["x"] = unit.position.x + facing_dir * 14.0
				p3["y"] = FORE_Y - 8.0
				p3["vx"] = facing_dir * 280.0
				p3["vy"] = 0.0
				p3["rotate"] = false
				_append_projectile(p3)
			else:
				var mx := unit.position.x + facing_dir * 8.0
				var my := FORE_Y - 21.0
				var base_ang := atan2(ty - my, tx - mx)
				var lead := base_proj.duplicate()
				lead["proj_id"] = "rng_h4_volley"
				lead["x"] = mx
				lead["y"] = my
				lead["vx"] = cos(base_ang) * 265.0
				lead["vy"] = sin(base_ang) * 265.0
				lead["rotate"] = true
				_append_projectile(lead)
				for off: float in [-0.14, -0.07, 0.07, 0.14]:
					var fa := base_ang + off
					var fv := base_proj.duplicate()
					fv["proj_id"] = "rng_h4_volley"
					fv["x"] = mx
					fv["y"] = my
					fv["vx"] = cos(fa) * 265.0
					fv["vy"] = sin(fa) * 265.0
					fv["rotate"] = true
					fv["visual_only"] = true
					fv["homing_y"] = ty
					fv["target_x"] = tx
					_append_projectile(fv)
		else:
			if clip_name == "attack01":
				var p1 := base_proj.duplicate()
				p1["proj_id"] = "mag_h1_helix"
				p1["x"] = unit.position.x + facing_dir * 12.0
				p1["y"] = FORE_Y - 11.0
				p1["vx"] = facing_dir * 240.0
				p1["vy"] = 0.0
				_append_projectile(p1)
			elif clip_name == "attack02":
				var p2 := base_proj.duplicate()
				p2["proj_id"] = "mag_h2_disc"
				p2["x"] = unit.position.x + facing_dir * 13.0
				p2["y"] = FORE_Y - 12.0
				p2["vx"] = facing_dir * 255.0
				p2["vy"] = 0.0
				_append_projectile(p2)
			elif clip_name == "attack03":
				var p3 := base_proj.duplicate()
				p3["proj_id"] = "mag_h3_leyline"
				p3["x"] = unit.position.x + facing_dir * 11.0
				p3["y"] = FORE_Y - 4.0
				p3["vx"] = facing_dir * 225.0
				p3["vy"] = 0.0
				p3["floor_crawl"] = true
				_append_projectile(p3)
			else:
				var mx := unit.position.x + facing_dir * 10.0
				var my := FORE_Y - 24.0
				var vel := Vector2(tx - mx, ty - my).normalized() * 215.0
				var p4 := base_proj.duplicate()
				p4["proj_id"] = "mag_h4_comet"
				p4["x"] = mx
				p4["y"] = my
				p4["vx"] = vel.x
				p4["vy"] = vel.y
				p4["rotate"] = true
				_append_projectile(p4)
		return

	# 2. SAFE Training Dummy practice
	if ctx == "train:dummy":
		if props.has("training_dummy"):
			props["training_dummy"].trigger_flash(0.35)
			props["training_dummy"].pulse_hit()
			_spawn_vfx("hit_slash", props["training_dummy"].position + Vector2(0, -14), facing_dir < 0.0, Color("ffe580"))
		return

	# 3. SAFE Building groundbreaking (coordinated ownership via PartyCoordinator, keyed by char_id & plot_id)
	if ctx.begins_with("build:"):
		var plot_id := ctx.trim_prefix("build:")
		var bkey := str(state.data.projects.get(plot_id, {}).get("building", ""))
		if not bkey.is_empty() and props.has(bkey):
			props[bkey].pulse_hit()
		var req_swings := int(state.character_stats(cid).get("build_swings", 3))
		if brain.coordinator.on_build_swing(cid, plot_id, req_swings):
			_finish_groundbreak(plot_id)
		return

	# 4. SAFE Resource harvesting (class gathering perks + Mine Shafts + live regrowth!)
	if ctx.begins_with("gather:"):
		var prop_key := ctx.trim_prefix("gather:")
		var prop: Node2D = props.get(prop_key)
		if prop != null and prop.is_harvestable() and state.is_node_harvestable(prop_key):
			var req_hits := int(state.gather_hits_for(cid, prop_key))
			var strike_vfx_col := Color("a8e69a") if prop_key.begins_with("oak") else Color("ffd866")
			_spawn_vfx("sparkle_burst", prop.position + Vector2(0, -18), false, strike_vfx_col)
			if prop.strike_harvest(req_hits):
				var hres: Dictionary = state.harvest_node(prop_key, cid)
				_sync_resource_nodes()
				if hres.get("ok", false):
					var res := str(hres.resource)
					var qty := int(hres.get("qty", 1))
					var tag := "+%d %s" % [qty, res.to_upper()]
					_add_popup(prop.position + Vector2(0, -34), tag, Color("c4e68a") if res == "wood" else Color("d5dce4"))
					var b_gold := int(hres.get("bonus_gold", 0))
					var b_mat := str(hres.get("bonus_mat", ""))
					var pop_y := -45
					if b_gold > 0:
						_add_popup(prop.position + Vector2(0, pop_y), "+%dG" % b_gold, Color("ffd866"))
						pop_y -= 10
					if not b_mat.is_empty():
						var mcol: Color = Loot.material_spec(b_mat).get("color", Color("8cf0a4"))
						_add_popup(prop.position + Vector2(0, pop_y), "+1 %s" % Loot.format_mat_short(b_mat), mcol)
				elif str(hres.get("reason", "")) == "cargo_full":
					_add_popup(prop.position + Vector2(0, -34), "CARGO FULL!", Color("ff9f68"))
				brain.coordinator.on_gather_completed(cid, prop_key)
		return

	# 5. Melee Dungeon combat (STRICT: only melee role!)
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
		var is_asn := unit.is_assassin_role()
		var coeff := Combat.hero_combo_coeff(unit.class_id, clip_name)
		var hit_extra := _direct_hit_context(unit, target)
		hit_extra["bonus_crit_chance"] = Combat.FINISHER_CRIT_BONUS if clip_name == "attack04" else 0.0
		hit_extra["apply_variance"] = true
		var hit_res: Dictionary = state.resolve_character_hit(cid, target.stats, coeff, -1, "", hit_extra)
		var is_crit := bool(hit_res.crit)
		var is_fin := clip_name == "attack04"
		var is_reduced := bool(hit_res.get("reduced", false))
		var dealt: int = target.apply_resolved_damage(int(hit_res.final_damage), facing_dir, is_crit or is_fin)
		if target.alive:
			if unit.class_id == "paladin" and is_fin:
				target.statuses.apply("armor_shred", 5.0, 15.0, cid)
				target.queue_redraw()
			elif is_asn:
				var b_pot := maxi(3, int(roundf(float(state.character_stats(cid).get("patk", 12)) * 0.14)))
				target.statuses.apply("bleed", 4.0, float(b_pot), cid)
				target.queue_redraw()
		state.grant_combat_hit_mana(cid, is_crit, is_fin)
		var c_post: Dictionary = state.character(cid)
		unit.sync_mp(int(c_post.get("mp", 0)), maxi(1, int(c_post.get("max_mp", 80))))
		var slash_col := Color("ff6b81") if is_asn else Color("ffe89e")
		if is_crit or is_fin or clip_name == "attack02":
			_spawn_vfx("crit_impact", target.position + Vector2(0, -14), false, Color("d88cff") if is_asn else Color("ffe89e"))
		else:
			_spawn_vfx("hit_slash", target.position + Vector2(0, -14), facing_dir < 0.0, slash_col)
		var pop_txt := ("FIN CRIT -%d!" if (is_fin and is_crit) else ("FIN -%d!" if is_fin else ("CRIT -%d" if is_crit else ("v-%d" if is_reduced else "-%d")))) % dealt
		var pop_col := Color("ffd866") if is_fin else (Color("ff9f43") if is_crit else (Color("9cb4d0") if is_reduced else Color("fff0bc")))
		_add_popup(target.position + Vector2(0, -28), pop_txt, pop_col)

func _direct_hit_context(unit: Hero, target: Node2D, extra_shred := 0.0, magic := false, bonus_crit := 0.0) -> Dictionary:
	return {
		"defender_hp_ratio": float(target.hp) / float(maxi(1, target.max_hp)),
		"flat_shred": extra_shred + (target.statuses.mres_shred() if magic else target.statuses.armor_shred()),
		"damage_dealt_mult": unit.statuses.damage_dealt_mult(),
		"dmg_taken_mult": target.statuses.direct_multiplier(),
		"bonus_crit_chance": bonus_crit
	}

# Divers and the designated guard need protection before their first cast.
func _apply_skill_guard(unit: Hero, opening := false) -> void:
	if not unit.alive or unit.incapacitated:
		return
	var fraction := Balance.Abilities.shield_fraction(unit.class_id, unit.holds_line, opening)
	if fraction <= 0.0:
		return
	unit.apply_shield(roundi(unit.max_hp * fraction), 25.0 if opening else 5.0)

func _heal_weakest(fraction: float) -> void:
	var low_ally: Hero = null
	var low_ratio := 999.0
	for u: Hero in party_members():
		if u.alive and not u.incapacitated:
			var r := float(u.hp) / float(maxi(1, u.max_hp))
			if r < low_ratio:
				low_ratio = r
				low_ally = u
	if low_ally != null:
		var heal_amt := maxi(6, int(roundf(float(low_ally.max_hp) * fraction)))
		var gained := int(state.heal_character(low_ally.char_id, heal_amt))
		if gained > 0:
			var ac: Dictionary = state.character(low_ally.char_id)
			low_ally.sync_from_character(ac, state.character_stats(low_ally.char_id))
			low_ally.play_healed()
			_spawn_vfx("heal_aura", low_ally.position, false, Color("8cf0a4"))
			_add_popup(low_ally.position + Vector2(0, -32), "+%d" % gained, Color("8cf0a4"))

func _execute_signature_skill(unit: Hero, facing_dir: float) -> void:
	if not is_instance_valid(unit) or not unit.alive or unit.incapacitated:
		return
	var cid := unit.char_id
	var c: Dictionary = state.character(cid)
	if c.is_empty() or c.class_id != unit.class_id or not state.can_cast_skill(cid):
		return
	var skill := Balance.Abilities.active(unit.class_id)
	if skill.is_empty() or not has_method(skill.handler):
		return
	# Recheck at impact. A moving or defeated target can leave the lane empty.
	if skill.has("tip_power") and _pierce_targets(unit, facing_dir, skill).is_empty():
		return
	# Validate dispatch before payment. Only a paid strike can run cast passives.
	if not state.consume_mana(cid, int(skill.cost)):
		return
	unit.sync_mp(int(c.mp), int(c.max_mp))
	_apply_skill_guard(unit)
	if unit.holds_line:
		_heal_weakest(Balance.Abilities.GUARD_HEAL)
	call(skill.handler, unit, facing_dir, skill)
	_apply_partner_support(unit)
	_charge_followup(unit)

# Exactly one opportunity per paid cast. No mana, damage, or extra cast triggers.
func _apply_partner_support(unit: Hero) -> bool:
	if not unit.alive or unit.incapacitated or not state.is_dungeon_phase():
		return false
	var cid: String = state.support_partner(unit.char_id)
	if cid.is_empty():
		return false
	var ally := _find_unit_by_id(cid)
	if not is_instance_valid(ally) or not ally.alive or ally.incapacitated or ally.hp <= 0:
		return false
	var rule: Dictionary = Balance.Abilities.SUPPORT.get(unit.class_id, {})
	if rule.is_empty():
		return false
	match rule.effect:
		"shield":
			var amount := maxi(1, roundi(ally.max_hp * float(rule.rate)))
			if amount < ally.shield_hp or (amount == ally.shield_hp and ally.shield_timer >= rule.time):
				return false
			ally.apply_shield(amount, rule.time)
		"cleanse":
			var cleared := false
			for effect in ["slow", "marked", "armor_shred", "mres_shred"]:
				if ally.statuses.remove_effect(effect):
					cleared = true
					break
			if not cleared:
				return false
		_:
			if not ally.statuses.apply(rule.effect, rule.time, rule.rate, unit.char_id):
				return false
	ally.queue_redraw()
	return true

# Count paid strikes, never projectile impacts, periodic ticks or passive effects.
# A missing target holds one ready use until the next paid strike.
func _charge_followup(unit: Hero) -> void:
	var rule := Balance.Abilities.passive(unit.class_id, "followup")
	if rule.is_empty() or not unit.alive or unit.incapacitated:
		return
	var limit := Balance.Abilities.FOLLOWUP_CASTS
	unit.followup_charge = mini(limit, unit.followup_charge + 1)
	unit.queue_redraw()
	if unit.followup_charge < limit:
		return
	var recipient: Node2D = null
	if rule.has("cleanse"):
		recipient = _purify_ally(rule.cleanse)
	else:
		recipient = _afflict_nearest(unit, rule)
	if recipient != null:
		unit.followup_charge = 0
		if rule.has("buff"):
			var ally: Hero = recipient as Hero if rule.has("cleanse") else unit
			ally.statuses.apply(rule.buff, rule.buff_time, rule.buff_rate, unit.char_id)
			ally.queue_redraw()
		recipient.queue_redraw()
		_add_popup(recipient.position + Vector2(0, -49), rule.name, Color("ffd866"))

func _purify_ally(priority: Array) -> Hero:
	var target: Hero = null
	var lowest := 2.0
	for ally: Hero in party_members():
		if not ally.alive or ally.incapacitated or ally.hp <= 0:
			continue
		var ratio := float(ally.hp) / maxi(1, ally.max_hp)
		if ratio >= lowest:
			continue
		for id: String in priority:
			if ally.statuses.has(id):
				target = ally
				lowest = ratio
				break
	if target != null:
		for id: String in priority:
			if target.statuses.remove_effect(id):
				break
	return target

func _afflict_nearest(unit: Hero, rule: Dictionary) -> Node2D:
	var target: Node2D = null
	var nearest := INF
	var required: String = rule.get("requires", "")
	for foe: Node2D in enemies:
		if not is_instance_valid(foe) or not foe.alive:
			continue
		var distance := absf(foe.position.x - unit.position.x)
		if distance > rule.range or distance >= nearest:
			continue
		if not required.is_empty() and not foe.statuses.has(required):
			continue
		if required == "bleed" and not foe.statuses.only_bleed_from(unit.char_id):
			continue
		nearest = distance
		target = foe
	if target != null:
		var amount: float = rule.marked if rule.has("marked") and target.statuses.has("marked") else rule.amount
		var changed: bool = target.statuses.apply(rule.status, rule.duration, amount, unit.char_id)
		if rule.has("reaction") and target.statuses.has("burn"):
			changed = target.statuses.apply(rule.reaction, rule.shock_time, rule.shock_rate, unit.char_id) or changed
		# No charge or popup for an application completely masked by a stronger layer.
		if not changed:
			return null
	return target

# Resolve a single forward thrust, nearest first. Never cross the caster.
func _pierce_targets(unit: Hero, facing_dir: float, skill: Dictionary) -> Array[Node2D]:
	var targets: Array[Node2D] = []
	var origin := unit.position.x
	for foe: Node2D in enemies:
		if not is_instance_valid(foe) or not foe.alive:
			continue
		var distance := (foe.position.x - origin) * facing_dir
		if distance >= 0.0 and distance <= skill.radius:
			targets.append(foe)
	targets.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return absf(a.position.x - origin) < absf(b.position.x - origin))
	return targets

func _cast_piercer(unit: Hero, facing_dir: float, skill: Dictionary) -> void:
	var targets := _pierce_targets(unit, facing_dir, skill)
	for i in mini(targets.size(), int(skill.targets)):
		var foe := targets[i]
		var hit: Dictionary = state.resolve_character_hit(unit.char_id, foe.stats, skill.tip_power if i == 0 else skill.power, -1, "", _direct_hit_context(unit, foe))
		var dealt := int(foe.apply_resolved_damage(int(hit.final_damage), facing_dir, true))
		_spawn_vfx("crit_impact", foe.position + Vector2(0,-14), false, Color("86dcff"))
		_add_popup(foe.position + Vector2(0,-28), "PIERCE -%d" % dealt, Color("86dcff"))

func _cast_aegis(unit: Hero, facing_dir: float, skill: Dictionary) -> void:
	var cid := unit.char_id
	var sh := maxi(8, int(roundf(float(unit.max_hp) * float(skill.shield))))
	unit.apply_shield(sh, 5.0)
	_add_popup(unit.position + Vector2(0, -38), "AEGIS +%d SHD!" % sh, Color("b8f0ff"))
	_heal_weakest(skill.heal)
	for enemy: Node2D in enemies:
		if is_instance_valid(enemy) and enemy.alive and absf(enemy.position.x - unit.position.x) <= skill.radius:
			var res: Dictionary = state.resolve_character_hit(cid, enemy.stats, skill.power, -1, "", _direct_hit_context(unit, enemy, 15.0))
			var dealt := int(enemy.apply_resolved_damage(int(res.final_damage), facing_dir, true))
			if enemy.alive:
				enemy.statuses.apply("armor_shred", 6.0, 18.0, cid)
				enemy.queue_redraw()
			_spawn_vfx("crit_impact", enemy.position + Vector2(0, -14), false, Color("ffe89e"))
			_add_popup(enemy.position + Vector2(0, -28), "AEGIS -%d!" % dealt, Color("ffd866"))

func _cast_rain(unit: Hero, facing_dir: float, skill: Dictionary) -> void:
	var cid := unit.char_id
	_add_popup(unit.position + Vector2(0, -38), "PIERCING RAIN!", Color("9ee69a"))
	var target := _nearest_live_enemy_in_dir(unit.position.x, facing_dir)
	var tx := target.position.x if target != null else (unit.position.x + facing_dir * 130.0)
	var roll: Dictionary = state.roll_character_attack(cid, -1, skill.power, "", {"bonus_crit_chance": skill.crit})
	for k: int in range(-1, 2):
		var mx := unit.position.x + facing_dir * 10.0
		var my := FORE_Y - 16.0 + float(k) * 3.0
		var vel := Vector2((tx + float(k) * 14.0) - mx, (FORE_Y - 12.0) - my).normalized() * 275.0
		_append_projectile({
			"team": "hero", "source_cid": cid, "dir": facing_dir,
			"damage": int(roll.damage), "raw_post_crit": float(roll.get("raw_post_crit", float(roll.damage))),
			"raw_pre_crit": roll.raw_pre_crit, "crit_multiplier": roll.crit_multiplier,
			"effective_crit_chance": roll.effective_crit_chance,
			"damage_type": "physical",
			"armor_pen": float(roll.get("armor_pen", 0.0)) + float(skill.penetration),
			"magic_pen": 0.0, "signatures": roll.get("signatures", []),
			"damage_dealt_mult": unit.statuses.damage_dealt_mult(),
			"apply_status": "marked", "is_skill": true,
			"crit": bool(roll.crit), "finisher": true, "kind": "arrow", "proj_id": "rng_h4_volley",
			"x": mx, "y": my, "vx": vel.x, "vy": vel.y, "rotate": true, "age": 0.0, "life": 1.15
		})

func _cast_tempest(unit: Hero, facing_dir: float, skill: Dictionary) -> void:
	var cid := unit.char_id
	_add_popup(unit.position + Vector2(0, -38), "ASTRAL TEMPEST!", Color("8ce8ff"))
	var target := _nearest_live_enemy_in_dir(unit.position.x, facing_dir)
	var cx := target.position.x if target != null else (unit.position.x + facing_dir * 95.0)
	_spawn_vfx("lightning_strike", Vector2(cx, FORE_Y), false, Color("c896ff"))
	var burn_pot := maxi(3, int(roundf(float(state.character_stats(cid).get("mpow", 14)) * float(skill.burn_scale))))
	for enemy: Node2D in enemies:
		if is_instance_valid(enemy) and enemy.alive and absf(enemy.position.x - cx) <= skill.radius:
			var res: Dictionary = state.resolve_character_hit(cid, enemy.stats, skill.power, -1, "magic", _direct_hit_context(unit, enemy, 18.0, true))
			var dealt := int(enemy.apply_resolved_damage(int(res.final_damage), facing_dir, true))
			if enemy.alive:
				enemy.statuses.apply("slow", 4.0, 0.25, cid)
				enemy.statuses.apply("burn", 4.0, float(burn_pot), cid)
				enemy.queue_redraw()
			_spawn_vfx("crit_impact", enemy.position + Vector2(0, -14), false, Color("8ce8ff"))
			_add_popup(enemy.position + Vector2(0, -28), "METEOR -%d!" % dealt, Color("8ce8ff"))

func _cast_execution(unit: Hero, facing_dir: float, skill: Dictionary) -> void:
	var cid := unit.char_id
	var tgt := _nearest_live_enemy_in_dir(unit.position.x, facing_dir)
	var low_hp := 9999999
	for enemy: Node2D in enemies:
		if is_instance_valid(enemy) and enemy.alive and absf(enemy.position.x - unit.position.x) <= skill.radius:
			if int(enemy.hp) < low_hp:
				low_hp = int(enemy.hp)
				tgt = enemy
	if tgt != null and is_instance_valid(tgt) and tgt.alive:
		unit.position.x = clampf(tgt.position.x - 16.0 * facing_dir, Balance.COMBAT_LEFT_X, Balance.COMBAT_RIGHT_X)
		unit.face_x(tgt.position.x)
		_add_popup(unit.position + Vector2(0, -38), "CRIMSON EXEC!", Color("ff6b81"))
		var overlap: bool = tgt.statuses.has_other_bleed(cid)
		var res: Dictionary = state.resolve_character_hit(cid, tgt.stats, skill.overlap_power if overlap else skill.power, -1, "physical", _direct_hit_context(unit, tgt, 10.0, false, 0.0 if overlap else skill.crit))
		var dealt := int(tgt.apply_resolved_damage(int(res.final_damage), facing_dir, true))
		if tgt.alive:
			var exec_bleed := maxi(5, int(roundf(float(state.character_stats(cid).get("patk", 14)) * float(skill.bleed_scale))))
			tgt.statuses.apply("bleed", 5.0, float(exec_bleed), cid)
			tgt.queue_redraw()
		_spawn_vfx("crit_impact", tgt.position + Vector2(0, -14), false, Color("ff6b81"))
		_add_popup(tgt.position + Vector2(0, -28), "EXEC -%d!" % dealt, Color("ff6b81"))

func _finish_groundbreak(plot_id: String) -> void:
	var proj: Dictionary = state.data.projects.get(plot_id, {})
	var bkey := str(proj.get("building", ""))
	var req := int(proj.get("clears_required", 1))
	brain.coordinator.on_build_finished(plot_id)
	if state.break_ground(plot_id):
		_sync_building_props()
		var title := str(Balance.BUILDING_META.get(bkey, {}).get("label", bkey.to_upper()))
		var px := float(Balance.PLOT_SPECS.get(plot_id, {}).get("x", 158.0))
		_add_popup(Vector2(px, REAR_Y - 42.0), "%s 0/%d RAID!" % [title, req], Color("ffe28a"))
		_spawn_vfx("sparkle_burst", Vector2(px, REAR_Y - 22.0), false, Color("ffe28a"))
		world_changed.emit()

# The sole melee defender covers the entire line. Count roster slots, not
# survivors, so losing a second Assassin cannot improve mitigation mid-fight.
func _guard_multiplier(unit: Hero) -> float:
	# Brace uses pre-hit HP. Never retroactively reduce the threshold-crossing hit.
	var brace := unit.hp > 0 and unit.hp * 2 <= unit.max_hp
	return _guard_base(unit) * (0.85 if brace else 1.0)

func _guard_base(unit: Hero) -> float:
	if unit.is_ranged_role():
		# Three ranged heroes lack the fourth damage source against hard elites.
		# Use roster size so losing a member never increases mitigation.
		var trio: bool = state.active_party_ids().size() == 3
		# Mage casts fewer shields while holding the line and wears cloth.
		if unit.class_id == "mage":
			return 0.32 if trio else 0.37
		return 0.48 if trio else 0.53
	for cid in state.active_party_ids():
		if unit.class_id == "assassin" and cid != unit.char_id and state.character(cid).class_id == "assassin":
			return 0.58
	return 0.50

func _apply_damage_to_hero(unit: Hero, raw_damage: int, knock_dir: float, damage_type := "physical", heavy_vfx := false, attack_tag := "", attacker_stats: Dictionary = {}, push_px := 5.0, heavy_hit := false, tick: Dictionary = {}) -> void:
	if not state.pending_outcome().is_empty() or _breach_pending or state.wipe_due():
		return
	if not is_instance_valid(unit) or not unit.alive:
		return
	var dmg_ctx := {
		"attack_tag": attack_tag,
		"attacker_stats": attacker_stats,
		"can_crit": (not attacker_stats.is_empty()) and attack_tag != "hellfire_wave",
		"is_enemy_attack": true,
		"dmg_taken_mult": tick.get("dmg_taken_mult", unit.statuses.direct_multiplier()),
		"flat_shred": tick.get("flat_shred", unit.statuses.shred_for(damage_type)),
		"periodic": not tick.is_empty(),
		"defender_shield": unit.shield_hp
	}
	if attack_tag == "hellfire_wave" and tick.is_empty():
		dmg_ctx.dmg_taken_mult *= unit.statuses.fire_multiplier()
	if unit.holds_line and tick.is_empty():
		dmg_ctx.dmg_taken_mult *= _guard_multiplier(unit)
		dmg_ctx.holds_line = true
	var res: Dictionary = state.damage_character_detailed(unit.char_id, raw_damage, damage_type, dmg_ctx)
	var dealt := int(res.final_damage)
	var absorbed := int(res.get("shield_absorbed", 0))
	unit.shield_hp = int(res.get("remaining_shield", 0))
	if unit.shield_hp <= 0:
		unit.shield_timer = 0.0
	var uc: Dictionary = state.character(unit.char_id)
	var new_hp := int(uc.get("hp", 0))
	unit.sync_mp(int(uc.get("mp", 0)), maxi(1, int(uc.get("max_mp", 80))))
	unit.take_hit(knock_dir, new_hp, push_px, heavy_hit or heavy_vfx or bool(res.crit))
	_spawn_vfx("crit_impact" if (heavy_vfx or bool(res.crit)) else "hit_slash", unit.position + Vector2(0, -14), knock_dir < 0.0, Color("c896ff") if damage_type == "magic" else Color("ff8078"))
	if absorbed > 0 and dealt <= 0:
		_add_popup(unit.position + Vector2(0, -30), "BLOCKED!", Color("b8f0ff"))
	elif bool(res.crit):
		_add_popup(unit.position + Vector2(0, -30), "CRIT -%d!" % dealt, Color("ff5252"))
	else:
		_add_popup(unit.position + Vector2(0, -30), "-%d" % dealt, Color("d4a4ff") if damage_type == "magic" else Color("ff786e"))
	if new_hp <= 0:
		_add_popup(unit.position + Vector2(0, -40), "%s DOWN!" % str(uc.get("name", "HERO")), Color("ff9f68"))

# A warning locks one hero. Never retarget on expiry or pay out two phases in a burst.
func _step_tactic(enemy: Enemy, party: Array, delta: float) -> void:
	if not enemy.alive or not state.is_dungeon_phase() or not state.pending_outcome().is_empty() or state.wipe_due():
		return
	enemy.tactic_delay = maxf(0.0, enemy.tactic_delay - delta)
	if enemy.tactic_delay > StatusSystem.TIME_EPSILON:
		return
	enemy.tactic_delay = 0.0
	if enemy.tactic_target.is_empty() and not enemy.tactic_due():
		return
	var move := enemy.next_tactic()
	if move.is_empty():
		return
	if enemy.tactic_target.is_empty():
		var front := move in ["BANNER", "RALLY", "CRUSH", "SUNDER", "BREAK"]
		var pick: Node2D = enemy._pick_nearest_living(party, Enemy.TACTIC_REACH) if front else enemy._pick_farthest_living(party)
		if pick == null or absf(pick.position.x - enemy.position.x) > Enemy.TACTIC_REACH:
			return
		enemy.tactic_target = pick.char_id
		enemy.tactic_delay = 1.2 if enemy.is_boss else 0.8
		_add_popup(pick.position + Vector2(0, -48), move + "!", Color("ffb869"))
		popups.back().life = enemy.tactic_delay
		return
	var target := _find_unit_by_id(enemy.tactic_target)
	enemy.tactic_target = ""
	enemy.tactic_delay = 2.0
	enemy.tactic_index += 1
	if target == null or not target.alive or target.incapacitated or absf(target.position.x - enemy.position.x) > Enemy.TACTIC_REACH:
		return
	_resolve_tactic(enemy, target, move)

func _resolve_tactic(enemy: Enemy, target: Hero, move: String) -> void:
	match move:
		"SCOUT", "HUNT":
			target.statuses.apply("marked", 3.0, 0.10 if move == "HUNT" else 0.06, move)
		"BANNER", "RALLY":
			# Brace nearby allies, including the caster. No stacking and no DoT protection.
			for ally: Node2D in enemies:
				if is_instance_valid(ally) and ally.alive and absf(ally.position.x - enemy.position.x) <= 90.0:
					ally.statuses.apply("brace", 3.0, 0.12 if move == "RALLY" else 0.08, move)
					ally.queue_redraw()
		"HEX", "CURSE":
			target.statuses.apply("weaken", 3.0, 0.18 if move == "CURSE" else 0.12, move)
		"AMBUSH":
			target.statuses.apply("slow", 3.0, 0.18, move)
		"CRUSH":
			target.statuses.apply("armor_shred", 4.0, 12.0, move)
		"SUNDER", "BREAK", "DRAIN":
			# Remove a fraction of current shield only. An unshielded target never loses HP.
			var fraction := 0.35 if move == "SUNDER" else 0.50
			var lost := ceili(target.shield_hp * fraction)
			target.shield_hp -= lost
			if target.shield_hp == 0:
				target.shield_timer = 0.0
			if move == "DRAIN":
				target.statuses.apply("slow", 3.0, 0.15, move)
			elif move == "BREAK":
				target.statuses.apply("mres_shred", 4.0, 12.0, move)
		"INFERNO":
			target.statuses.apply("burn", 3.0, maxf(2.0, roundf(float(enemy.stats.atk) * 0.12)), move)
	target.queue_redraw()

func _on_enemy_strike(enemy: Node2D, target: Node2D, raw_damage: int, knock_dir: float) -> void:
	if not is_instance_valid(enemy) or not enemy.alive or enemy not in enemies or not state.is_dungeon_phase() or not state.pending_outcome().is_empty() or state.wipe_due():
		return
	var hit_unit: Hero = target as Hero
	if hit_unit == null or not is_instance_valid(hit_unit) or not hit_unit.alive:
		return
	if absf(enemy.position.x - hit_unit.position.x) > float(enemy.stats.reach) + 22.0:
		return
	var adj_raw := maxi(1, int(roundf(float(raw_damage) * enemy.statuses.damage_dealt_mult())))
	var is_fin := str(enemy.last_attack_clip) == "attack04"
	var push_px: float = enemy.strike_pushback_px() if enemy.has_method("strike_pushback_px") else (11.0 if is_fin else 5.0)
	_apply_damage_to_hero(hit_unit, adj_raw, knock_dir, "physical", enemy.kind == "demon_boss" or is_fin, "", enemy.stats, push_px, is_fin)
	if hit_unit.alive and enemy.kind == "goblin" and is_fin:
		hit_unit.statuses.apply("marked", 2.0, 0.05, "goblin")
		hit_unit.queue_redraw()
	if hit_unit.alive and enemy.kind == "orc" and str(enemy.last_attack_clip) == "attack03":
		hit_unit.statuses.apply("weaken", 3.5, 0.15, "orc_crush")
		hit_unit.queue_redraw()

func _on_enemy_special(enemy: Node2D, special_kind: String, target: Node2D, raw_damage: int) -> void:
	if not is_instance_valid(enemy) or enemy not in enemies or not state.is_dungeon_phase() or not state.pending_outcome().is_empty() or state.wipe_due():
		return
	if not enemy.alive:
		return
	if special_kind == "blood_bolt" and target is Hero and is_instance_valid(target) and target.alive:
		var dir := -1.0 if target.position.x < enemy.position.x else 1.0
		var bolt_dmg := maxi(1, int(roundf(float(raw_damage) * Combat.BLOOD_BOLT_COEFF * enemy.statuses.damage_dealt_mult())))
		_append_projectile({
			"team": "enemy",
			"target_cid": str(target.char_id),
			"x": enemy.position.x + dir * 10.0,
			"y": FORE_Y - 14.0,
			"dir": dir,
			"speed": 175.0,
			"damage": bolt_dmg,
			"damage_type": "physical",
			"attacker_stats": enemy.stats.duplicate(),
			"kind": "blood_bolt",
			"proj_id": "blood_bolt",
			"life": 1.15
		})
	elif special_kind == "sanguine_wave" and target is Hero and is_instance_valid(target) and target.alive:
		var dir := -1.0 if target.position.x < enemy.position.x else 1.0
		var wave_dmg := maxi(1, int(roundf(float(raw_damage) * Combat.BLOOD_BOLT_COEFF * 1.15 * enemy.statuses.damage_dealt_mult())))
		_append_projectile({
			"team": "enemy",
			"target_cid": str(target.char_id),
			"x": enemy.position.x + dir * 12.0,
			"y": FORE_Y - 15.0,
			"dir": dir,
			"speed": 195.0,
			"damage": wave_dmg,
			"damage_type": "magic",
			"attacker_stats": enemy.stats.duplicate(),
			"kind": "sanguine_wave",
			"proj_id": "sanguine_wave",
			"life": 1.10
		})
	elif special_kind == "hellfire_wave" or special_kind == "cataclysm_orb":
		var mult := Combat.HELLFIRE_WAVE_COEFF * (1.10 if special_kind == "cataclysm_orb" else 1.0)
		var wave_dmg := maxi(1, int(roundf(float(raw_damage) * mult * enemy.statuses.damage_dealt_mult())))
		_spawn_vfx("lightning_strike", enemy.position + Vector2(-28, 0), false, Color("ff8068"))
		var wave_dir := -1.0 if (enemy.actor == null or enemy.actor.facing_left) else 1.0
		_append_projectile({
			"team": "enemy",
			"visual_only": true,
			"x": enemy.position.x + wave_dir * 14.0,
			"y": FORE_Y - (18.0 if special_kind == "cataclysm_orb" else 10.0),
			"dir": wave_dir,
			"speed": 145.0 if special_kind == "cataclysm_orb" else 165.0,
			"damage": 0,
			"kind": special_kind,
			"proj_id": special_kind,
			"life": 0.85 if special_kind == "cataclysm_orb" else 0.75
		})
		var burn_pot := maxi(2, int(roundf(float(raw_damage) * 0.12)))
		for u: Hero in party_members():
			if u.alive and absf(u.position.x - enemy.position.x) <= 135.0:
				var dir := -1.0 if u.position.x <= enemy.position.x else 1.0
				_apply_damage_to_hero(u, wave_dmg, dir, "magic", true, "hellfire_wave", enemy.stats, 10.0, true)
				if u.alive:
					u.statuses.apply("burn", 3.0, float(burn_pot), enemy.kind)
					u.queue_redraw()

func _on_enemy_died(enemy: Node2D) -> void:
	if not is_instance_valid(enemy) or enemy not in enemies or not state.is_dungeon_phase() or not state.pending_outcome().is_empty() or state.wipe_due():
		return
	var result: Dictionary = state.award_kill(enemy.kind, _dungeon_gold_mult, bool(enemy.is_elite), bool(enemy.is_boss))
	if not result.ok:
		_pending_enemy = enemy
		_retry_prompt()
		return
	_finish_kill(enemy, result)

# One pool per kill. Rotate the odd point without another random roll.
func _share_kill_mana() -> void:
	for id: String in Balance.Abilities.PASSIVES.kill:
		_pay_kill_pool(id, Balance.Abilities.PASSIVES.kill[id])

func _pay_kill_pool(id: String, spec: Dictionary) -> void:
	var ready: Array[Hero] = []
	for u: Hero in party_members():
		if not is_instance_valid(u) or not u.alive or u.incapacitated or u.kill_mana_cd > 0.0:
			continue
		var c: Dictionary = state.character(u.char_id)
		if c.is_empty() or c.class_id != u.class_id or c.hp <= 0 or c.status.incapacitated or c.mp >= c.max_mp:
			continue
		if Balance.Abilities.LOADOUTS.get(u.class_id, {}).get("kill", "") == id:
			ready.append(u)
	if ready.is_empty():
		return
	var pool := int(spec.pool)
	for i in ready.size():
		var u := ready[(combat_kills + i) % ready.size()]
		var share := ceili(float(pool) / (ready.size() - i))
		var gained := int(state.gain_mana(u.char_id, share))
		if gained > 0:
			pool -= gained
			u.kill_mana_cd = float(spec.cooldown)
			var c: Dictionary = state.character(u.char_id)
			u.sync_mp(int(c.mp), int(c.max_mp))

func _finish_kill(enemy: Node2D, result: Dictionary) -> void:
	combat_kills += 1
	_share_kill_mana()
	_spawn_vfx("death_puff", enemy.position + Vector2(0, -12), false, Color("ff9e9e") if enemy.kind in ["blood_monster", "demon", "demon_boss"] else Color.WHITE)
	_add_popup(enemy.position + Vector2(0, -24), "+%dG" % int(result.gold), Color("ffd866"))
	var drop_dict: Dictionary = result.get("drops", {})
	var drop_off := 0
	for dmid_v: Variant in drop_dict:
		var dmid := str(dmid_v)
		var mcol: Color = Loot.material_spec(dmid).get("color", Color("a8e69a"))
		_add_popup(enemy.position + Vector2(0, -34 - drop_off * 9), "+%d %s" % [int(drop_dict[dmid_v]), Loot.format_mat_short(dmid)], mcol)
		drop_off += 1
	for lid_v: Variant in result.get("leveled_ids", []):
		var u := _find_unit_by_id(str(lid_v))
		if u != null:
			u.sync_from_character(state.character(u.char_id), state.character_stats(u.char_id))
			u.play_healed()
			_spawn_vfx("heal_aura", u.position, false, Color("ffe580"))
			_add_popup(u.position + Vector2(0, -40), "LV %d!" % int(state.character(u.char_id).get("level", 1)), Color("8cf0a4"))
	enemies.erase(enemy)
	enemy.queue_free()

func _finalize_dungeon_clear() -> void:
	if state.encounter_id() != _dungeon_clear_id or not state.is_dungeon_phase() or state.wipe_due():
		return
	var clear_res: Dictionary = state.complete_dungeon(_dungeon_clear_id)
	if not clear_res.get("ok", false):
		_retry_prompt()
		return
	projectiles.clear()
	for unit in party_members():
		unit.clear_combat_effects()
	farm_active = false
	farm_timer = 0.0
	combat_timed_mode = false
	combat_portal_sealed = false
	combat_boss_spawned = false
	_node_regrowth.clear()
	_sync_resource_nodes()
	_sync_building_props()
	_sync_party_stats()
	_dungeon_is_outbreak = false
	restore_camera_from_raid()
	_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 42.0), "CLEAR! +%dG" % int(clear_res.gold), Color("8cf0a4"))
	var clr_drops: Dictionary = clear_res.get("drops", {})
	var cd_off := 0
	for cd_v: Variant in clr_drops:
		var cd_id := str(cd_v)
		var cd_col: Color = Loot.material_spec(cd_id).get("color", Color("ffd866"))
		_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 52.0 - float(cd_off) * 9.0), "+%d %s" % [int(clr_drops[cd_v]), Loot.format_mat_short(cd_id)], cd_col)
		cd_off += 1
	if state.is_outbreak_ready() and not bool(clear_res.get("was_outbreak", false)):
		_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 64.0), "OUTBREAK READY!", Color("ff5277"))
	for lid_v: Variant in clear_res.get("leveled_ids", []):
		var u := _find_unit_by_id(str(lid_v))
		if u != null:
			_spawn_vfx("heal_aura", u.position, false, Color("ffe580"))
			_add_popup(u.position + Vector2(0, -40), "LV %d!" % int(state.character(u.char_id).get("level", 1)), Color("8cf0a4"))
	var completed: Array = clear_res.get("completed_buildings", [])
	for bkey_v: Variant in completed:
		var bkey := str(bkey_v)
		var title := str(Balance.BUILDING_META.get(bkey, {}).get("label", bkey.to_upper()))
		if props.has(bkey):
			_spawn_vfx("heal_aura" if bkey == "medical_camp" else "sparkle_burst", props[bkey].position + Vector2(0, -24), false, Color("8cf0a4") if bkey == "medical_camp" else Color("ffe28a"))
			_add_popup(props[bkey].position + Vector2(0, -48), "%s BUILT!" % title, Color("ffe28a"))
		if bkey == "smithy":
			brain.queue_forge(2)
	for gid_v: Variant in clear_res.get("graduated_ids", []):
		var gc: Dictionary = state.character(str(gid_v))
		var gcls := str(Balance.CLASS_SPECS.get(str(gc.get("class_id", "paladin")), {}).get("short", "HERO"))
		if props.has("barracks") and props["barracks"].visible:
			_spawn_vfx("sparkle_burst", props["barracks"].position + Vector2(0, -24), false, Color("8ce8ff"))
			_add_popup(props["barracks"].position + Vector2(0, -48), "%s %s!" % [str(gc.get("name", "HERO")).left(6), gcls], Color("8ce8ff"))
	var arrived: Dictionary = clear_res.get("arrived_visitor", {})
	if not arrived.is_empty() and props.has("tavern") and props["tavern"].visible:
		_spawn_vfx("sparkle_burst", props["tavern"].position + Vector2(0, -24), false, Color("ffd866"))
		_add_popup(props["tavern"].position + Vector2(0, -48), "VISITOR %s!" % str(arrived.get("name", "")).left(6), Color("ffd866"))
	var unlocked_st := int(clear_res.get("unlocked_stage", 0))
	var pend_c := int(clear_res.get("pending_return_clears", 0))
	var campaign_unlock := str(clear_res.get("campaign_unlock", ""))
	if not campaign_unlock.is_empty():
		_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 28.0), "UNLOCK %s!" % campaign_unlock, Color("ffe28a"))
	elif unlocked_st > 0:
		_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 28.0), "UNLOCK %s!" % Balance.stage_tag(unlocked_st), Color("ffe28a"))
	elif state.is_in_expedition() and pend_c > 0:
		_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 28.0), "BANKED %d CLR" % pend_c, Color("7be8ff"))
	elif completed.is_empty():
		_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 28.0), "SAFE PHASE", Color("a8d8ff"))

func _on_hero_death_finished(_unit: Node2D) -> void:
	if not state.pending_outcome().is_empty() or _unit not in party_members():
		return
	if state.is_in_expedition():
		if state.wipe_due():
			_complete_return_to_town()
		return
	if not state.is_dungeon_phase() or _any_unit_alive():
		return
	_clear_enemies()
	projectiles.clear()
	_dungeon_queue.clear()
	state.respawn_party_after_wipe()
	var base_x := float(state.data.get("lead_x", 136.0))
	var party := party_members()
	for i: int in party.size():
		var u := party[i]
		var c: Dictionary = state.character(u.char_id)
		var off := 0.0 if i == 0 else (-24.0 if i == 1 else -46.0)
		u.revive(clampf(base_x + off, 24.0, WORLD_WIDTH - 40.0), int(c.hp), int(c.max_hp), false)
	brain.clear_priority()
	brain.clear_safe_tasks()
	restore_camera_from_raid()
	_add_popup(Vector2(base_x, FORE_Y - 34.0), "PARTY RECOVERY", Color("a8d8ff"))

func empty_plot_hit_rect(plot_id: String) -> Rect2:
	var px := float(Balance.PLOT_SPECS.get(plot_id, {}).get("x", 0.0))
	return Rect2(px - 26.0, REAR_Y - 22.0, 52.0, 26.0)

func update_hover(screen_point: Vector2, allow_hover: bool) -> void:
	for pid: String in plot_props:
		var bprop: Node2D = plot_props[pid]
		if is_instance_valid(bprop) and bprop.visible:
			bprop.set_hover_pointer(screen_point, allow_hover)
	var next_empty := ""
	if allow_hover and state != null and state.is_in_town():
		var world_pt := screen_point + Vector2(camera_x, 0.0)
		for pid: String in state.guild_plot_keys():
			if state.plot_building(pid).is_empty() and not state.data.projects.has(pid):
				if empty_plot_hit_rect(pid).has_point(world_pt):
					next_empty = pid
					break
	if next_empty != hovered_empty_plot:
		hovered_empty_plot = next_empty
		if _shadow_layer != null:
			_shadow_layer.queue_redraw()

func click_world(screen_point: Vector2) -> bool:
	var world_pt := screen_point + Vector2(camera_x, 0.0)
	for enemy: Node2D in enemies:
		if is_instance_valid(enemy) and enemy.alive:
			if enemy.hit_rect().has_point(world_pt - enemy.position):
				brain.set_priority("enemy", enemy)
				_add_popup(enemy.position + Vector2(0, -32), "TARGET!", Color("ff9f68"))
				return true
	# Portals & Beacon
	for pkey: String in ["expedition_portal", "return_portal", "encounter_beacon", "mine_entrance"]:
		var pprop: Node2D = props.get(pkey)
		if pprop != null and pprop.visible and pprop.hit_rect().has_point(world_pt - pprop.position):
			if pkey == "expedition_portal":
				portal_clicked.emit()
				return true
			if pkey == "return_portal":
				request_return_to_town()
				return true
			if state.is_safe_phase():
				start_dungeon_raid()
			else:
				_add_popup(pprop.position + Vector2(0, -42), "STAGE ACTIVE", Color("ff9f68"))
			return true
	# Clicking directly on an active hero opens their Character Management + Preview (C + CP)!
	for u: Hero in party_members():
		if is_instance_valid(u) and u.hit_rect().has_point(world_pt - u.position):
			hero_clicked.emit(u.char_id)
			return true
	# Town interactive stations, multi-instance buildings & clickable empty plot stakes
	if state.is_in_town():
		var anvil_prop: Node2D = props.get("anvil")
		if anvil_prop != null and anvil_prop.visible and int(state.data.smithy_stage) >= 1 and anvil_prop.hit_rect().has_point(world_pt - anvil_prop.position):
			brain.queue_forge(2)
			_add_popup(anvil_prop.position + Vector2(0, -28), "FORGE!", Color("ffd866"))
			return true
		for pid: String in Format.PLOT_KEYS:
			var bprop: Node2D = plot_props.get(pid)
			if bprop != null and is_instance_valid(bprop) and bprop.visible and bprop.hit_rect().has_point(world_pt - bprop.position):
				return _handle_plot_building_click(pid, bprop)
		for pid: String in state.guild_plot_keys():
			if state.plot_building(pid).is_empty() and not state.data.projects.has(pid):
				if empty_plot_hit_rect(pid).has_point(world_pt):
					empty_plot_clicked.emit(pid)
					return true
		return false
	# Expedition resource nodes
	for nkey: String in Format.NODE_KEYS:
		var prop: Node2D = props.get(nkey)
		if prop != null and prop.visible and prop.hit_rect().has_point(world_pt - prop.position):
			if not prop.is_harvestable():
				if _node_regrowth.has(nkey):
					_add_popup(prop.position + Vector2(0, -36), "REGROW %ds" % int(ceilf(float(_node_regrowth[nkey]))), Color("8cf0a4"))
				else:
					var n: Dictionary = state.node_data(nkey)
					var left_c := maxi(1, int(n.get("replenish_clears", 1)) - int(n.get("clears_since_depleted", 0)))
					_add_popup(prop.position + Vector2(0, -36), "CLEAR %d RAID" % left_c, Color("f0d8a8"))
				return true
			brain.request_safe_priority(nkey, props, state, party_members())
			_add_popup(prop.position + Vector2(0, -36), "GATHER", Color("c4e68a"))
			return true
	return false

func _handle_plot_building_click(pid: String, prop: Node2D) -> bool:
	var inst: Dictionary = state.building_on_plot(pid)
	var proj: Dictionary = state.data.projects.get(pid, {})
	var bkey := str(inst.get("type", "")) if not inst.is_empty() else str(proj.get("building", ""))
	var bid := str(inst.get("id", ""))
	var stage := int(inst.get("stage", 0)) if not inst.is_empty() else 0
	# Completed buildings (or founding Cottage #1 on plot_0) open their dedicated instance service UI!
	if stage >= 1 or (pid == "plot_0" and bkey == "cottage"):
		building_clicked.emit(bkey, bid, pid)
		return true
	if not proj.is_empty():
		if str(proj.status) == "under_construction":
			_add_popup(prop.position + Vector2(0, -44), "BUILD %d/%d" % [int(proj.clears_done), int(proj.clears_required)], Color("ffe28a"))
		elif state.can_break_ground(pid):
			brain.request_safe_priority(pid, props, state, party_members())
			_add_popup(prop.position + Vector2(0, -44), "BREAK GROUND", Color("c4e68a"))
		else:
			var c: Dictionary = state.cost_for_plot_build(pid, bkey)
			_add_popup(prop.position + Vector2(0, -44), "NEED %dW %dS" % [int(c.get("wood", 0)), int(c.get("stone", 0))], Color("f0d8a8"))
		return true
	return false

func _draw_layer_band(layer_name: String, extra_scroll := 0.0, wrap := false, tint := Color.WHITE) -> void:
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
		_backdrop_layer.draw_texture_rect_region(_layers_tex, Rect2(-roundf(offset), dy, w, h), src, tint)
		if w - offset < VIEW_WIDTH:
			_backdrop_layer.draw_texture_rect_region(_layers_tex, Rect2(roundf(w - offset), dy, w, h), src, tint)
	else:
		var clamped := clampf(scroll, 0.0, maxf(0.0, w - VIEW_WIDTH))
		_backdrop_layer.draw_texture_rect_region(_layers_tex, Rect2(-roundf(clamped), dy, w, h), src, tint)

func _draw_backdrop() -> void:
	if _layers_tex == null or view_mode == "clear":
		return
	var sky_t := Color.WHITE
	var mtn_t := Color.WHITE
	var fol_t := Color.WHITE
	var gnd_t := Color.WHITE
	if state != null and state.is_in_expedition():
		var rspec := ExpCatalog.region_spec(state.selected_region_id())
		sky_t = rspec.get("sky_tint", Color.WHITE)
		mtn_t = rspec.get("mountain_tint", Color.WHITE)
		fol_t = rspec.get("foliage_tint", Color.WHITE)
		gnd_t = rspec.get("ground_tint", Color.WHITE)
	var wx_t := ambient.sky_tint_multiplier()
	if _dungeon_is_outbreak and state != null and state.is_dungeon_phase():
		wx_t *= Color(1.12, 0.68, 0.74, 1.0)
	sky_t *= wx_t
	mtn_t *= wx_t
	fol_t *= wx_t
	gnd_t *= wx_t
	var wrap_town: bool = state != null and state.is_in_town()
	if view_mode == "scene":
		_draw_layer_band("sky", 0.0, wrap_town, sky_t)
		_draw_layer_band("clouds", _cloud_drift, true, sky_t)
		_draw_layer_band("mountains", 0.0, wrap_town, mtn_t)
		if wrap_town and manifest.world_layers.layers.has("town_skyline"):
			_draw_layer_band("town_skyline", 0.0, true, mtn_t)
		_draw_layer_band("spruces", 0.0, wrap_town, fol_t)
	var ground_key := "ground_town" if (wrap_town and manifest.world_layers.layers.has("ground_town")) else "ground"
	_draw_layer_band(ground_key, 0.0, wrap_town, gnd_t)
	ambient.draw_sky_fx(_backdrop_layer, view_mode)
	if wrap_town and int(state.data.campaign.get("festival_theme", 0)) > 0:
		_draw_festival(state.data.campaign)

# Static pixel decorations share the town backdrop redraw and scroll in world space.
func _draw_festival(campaign: Dictionary) -> void:
	var theme := int(campaign.festival_theme)
	var fabric: Color = [Color.BLACK, Color("e85c46"), Color("22bdbf"), Color("c685fa"), Color("6dc955"), Color("ff9264"), Color("89cfff"), Color("7749b5")][theme]
	var accent: Color = fabric.darkened(0.3) if theme <= 3 else [Color("ffe076"), Color("e54887"), Color("edfaff"), Color("ffbf40")][theme-4]
	var edge := Color("382738")
	var gold := Color("ffd385")
	var trim := int(campaign.get("festival_trim", 0))
	var count := int(campaign.festivals)
	var step := int(floorf(camera_x / 80.0))
	for i in range(step, step + 5):
		var x := i * 80 - roundi(camera_x)
		for j in 10:
			var y := 26 + mini(j, 9-j)
			_backdrop_layer.draw_rect(Rect2(x+j*8,y,8,1), edge)
			if j in [1,3,6,8]:
				var px := x+j*8
				_backdrop_layer.draw_rect(Rect2(px,y,7,7), edge)
				_backdrop_layer.draw_rect(Rect2(px+1,y+1,5,5), fabric if j in [3,6] else accent)
				_backdrop_layer.draw_rect(Rect2(px+2,y+6,3,2), edge)
				_backdrop_layer.draw_rect(Rect2(px+2,y+5,3,2), fabric)
				if trim >= 1:
					_backdrop_layer.draw_rect(Rect2(px+1,y+1,5,1), gold)
				if trim >= 2:
					_backdrop_layer.draw_rect(Rect2(px+3,y+3,1,2), Color.WHITE)
		var cx := x+40
		_backdrop_layer.draw_rect(Rect2(cx-4,30,9,10), edge)
		_backdrop_layer.draw_rect(Rect2(cx-3,31,7,7), gold)
		_backdrop_layer.draw_rect(Rect2(cx-2,32,5,5), fabric.darkened(0.4))
		# A new constellation on each sponsorship, with a gold fringe at rank three.
		for dot in 5:
			if (count & (1 << dot)) != 0:
				var pos: Vector2 = [Vector2.ZERO,Vector2(-2,-2),Vector2(2,2),Vector2(-2,2),Vector2(2,-2)][dot]
				_backdrop_layer.draw_rect(Rect2(Vector2(cx,34)+pos,Vector2.ONE),Color.WHITE)
		if trim == 3:
			for dx in [-2,0,2]:
				_backdrop_layer.draw_rect(Rect2(cx+dx,39,1,3 if dx else 5),gold)

func _draw_ambient_fg() -> void:
	var is_town: bool = state == null or state.is_in_town()
	var reg_id: String = str(state.selected_region_id()) if state != null else "goblin_forest"
	ambient.draw_ground_fx(_ambient_fg_layer, view_mode, is_town, reg_id)

func _draw_building_shadows() -> void:
	var shd := Color(0.11, 0.14, 0.16, 0.42)
	var soft := Color(0.11, 0.14, 0.16, 0.22)
	var building_spans := {
		"cottage": [-36.0, 74.0],
		"smithy": [-35.0, 72.0],
		"town_hall": [-47.0, 96.0],
		"barracks": [-43.0, 88.0],
		"medical_camp": [-38.0, 76.0],
		"tavern": [-42.0, 84.0],
		"expedition_portal": [-31.0, 62.0],
		"return_portal": [-31.0, 62.0],
		"monster_portal": [-31.0, 62.0],
		"mine_entrance": [-41.0, 82.0]
	}
	for pid: String in plot_props:
		var node: Node2D = plot_props[pid]
		var bkey := str(plot_prop_types.get(pid, ""))
		if node != null and is_instance_valid(node) and node.visible and building_spans.has(bkey):
			var span: Array = building_spans[bkey]
			var bx := node.position.x + float(span[0])
			var bw := float(span[1])
			_shadow_layer.draw_rect(Rect2(bx, REAR_Y - 1.0, bw, 3.0), shd)
			_shadow_layer.draw_rect(Rect2(bx - 2.0, REAR_Y, bw + 4.0, 2.0), soft)
	for key: String in ["expedition_portal", "return_portal", "monster_portal", "mine_entrance"]:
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
	for dpid: String in dummy_props:
		var dst: Node2D = dummy_props[dpid]
		if dst != null and is_instance_valid(dst) and dst.visible:
			_shadow_layer.draw_rect(Rect2(dst.position.x - 9.0, FORE_Y - 1.0, 18.0, 2.0), shd)
	# Clickable plot stakes on unclaimed Town plots (Town HQ ONLY!)
	if state.is_in_town():
		for pid: String in state.guild_plot_keys():
			if state.plot_building(pid).is_empty() and not state.data.projects.has(pid):
				var px := float(Balance.PLOT_SPECS[pid].x)
				var is_hov := pid == hovered_empty_plot
				_shadow_layer.draw_rect(Rect2(px - 22.0, REAR_Y - 2.0, 44.0, 3.0), Color(0.36, 0.32, 0.20, 0.65) if is_hov else Color(0.28, 0.24, 0.18, 0.42))
				_shadow_layer.draw_rect(Rect2(px - 21.0, REAR_Y - 8.0, 2.0, 7.0), Color("d8a45c") if is_hov else Color("8c6844"))
				_shadow_layer.draw_rect(Rect2(px + 19.0, REAR_Y - 8.0, 2.0, 7.0), Color("d8a45c") if is_hov else Color("8c6844"))
				var tag := "BUILD %s" % str(Balance.PLOT_SPECS[pid].label) if is_hov else str(Balance.PLOT_SPECS[pid].label)
				Type.text(_shadow_layer, tag, Vector2(px - float(Type.width(tag)) * 0.5, REAR_Y - 13.0), Color("ffe89e") if is_hov else Color(0.86, 0.78, 0.62, 0.78), 1)

func _draw_fx() -> void:
	var shadow := Color(0.11, 0.14, 0.16, 0.45)
	for u: Hero in party_members():
		_fx_layer.draw_rect(Rect2(u.position.x - 6, FORE_Y - 1, 12, 2), shadow)
	for enemy: Node2D in enemies:
		if is_instance_valid(enemy) and enemy.alive:
			var shift := 3.0 if enemy.actor.facing_left else -3.0
			_fx_layer.draw_rect(Rect2(enemy.position.x - 7 + shift, FORE_Y - 1, 14, 2), shadow)

	if brain.is_forging_active() and is_instance_valid(hero) and absf(hero.position.x - brain.anvil_stand_x(props)) <= 3.5:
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

	var arrow_meta: Dictionary = manifest.get("arrow", {})
	var proj_rows: Dictionary = arrow_meta.get("rows", {})
	var proj_sz: Array = arrow_meta.get("size", [24, 24])
	var pw := float(proj_sz[0])
	var ph := float(proj_sz[1])
	var pfps := float(arrow_meta.get("fps", 16.0))
	var pfcount := maxi(1, int(arrow_meta.get("frames", 4)))
	for proj: Dictionary in projectiles:
		var pkind := str(proj.get("kind", "arrow"))
		var px := roundf(float(proj.x))
		var py := roundf(float(proj.y))
		var default_pid := pkind if pkind in ["blood_bolt", "sanguine_wave", "hellfire_wave", "cataclysm_orb"] else ("mag_h1_helix" if pkind == "arcane" else "rng_h1_sky")
		var pid := str(proj.get("proj_id", default_pid))
		if _arrow_tex != null and proj_rows.has(pid):
			var prow := int(proj_rows[pid])
			var f_idx := int(floorf(float(proj.get("age", 0.0)) * pfps)) % pfcount
			var src := Rect2(float(f_idx) * pw, float(prow) * ph, pw, ph)
			var dst := Rect2(-pw * 0.5, -ph * 0.5, pw, ph)
			var vx := float(proj.get("vx", float(proj.dir) * 210.0))
			var vy := float(proj.get("vy", 0.0))
			if bool(proj.get("rotate", false)):
				_fx_layer.draw_set_transform(Vector2(px, py), atan2(vy, vx), Vector2.ONE)
			elif float(proj.dir) < 0.0:
				_fx_layer.draw_set_transform(Vector2(px, py), 0.0, Vector2(-1.0, 1.0))
			else:
				_fx_layer.draw_set_transform(Vector2(px, py), 0.0, Vector2.ONE)
			_fx_layer.draw_texture_rect_region(_arrow_tex, dst, src)
			_fx_layer.draw_set_transform(Vector2.ZERO)
		elif _arrow_tex != null:
			var pos := Vector2(px - pw * 0.5, py - ph * 0.5)
			if float(proj.dir) < 0.0:
				_fx_layer.draw_set_transform(Vector2(px, py), 0.0, Vector2(-1, 1))
				_fx_layer.draw_texture(_arrow_tex, Vector2(-pw * 0.5, -ph * 0.5))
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

	if state.is_in_town():
		for pid: String in state.data.projects:
			var p: Dictionary = state.data.projects[pid]
			var px := float(Balance.PLOT_SPECS.get(pid, {}).get("x", 204.0))
			var badge := "%d/%d" % [int(p.clears_done), int(p.clears_required)] if str(p.status) == "under_construction" else "SITE"
			var bw := float(Type.width(badge)) + 6.0
			var bx := roundf(px - bw * 0.5)
			var by := REAR_Y - 40.0
			_fx_layer.draw_rect(Rect2(bx, by, bw, 10.0), Color(0.10, 0.13, 0.17, 0.86))
			_fx_layer.draw_rect(Rect2(bx, by, bw, 10.0), Color("e6b05c") if str(p.status) == "under_construction" else Color("8eb07c"), false, 1.0)
			Type.text(_fx_layer, badge, Vector2(bx + 3.0, by + 2.0), Color("ffe89e") if str(p.status) == "under_construction" else Color("c4e68a"), 1)

		# Tavern visitor / FULL badge above Tavern roof
		if int(state.data.tavern_stage) >= 1 and props.has("tavern") and props["tavern"].visible:
			var vcount: int = state.tavern_visitors().size()
			var is_full: bool = state.is_tavern_full()
			if vcount > 0:
				var tbadge := "FULL" if is_full else ("%d VIS" % vcount)
				var tbw := float(Type.width(tbadge)) + 6.0
				var tbx := roundf(props["tavern"].position.x - tbw * 0.5)
				var tby := REAR_Y - 88.0
				_fx_layer.draw_rect(Rect2(tbx, tby, tbw, 10.0), Color(0.14, 0.12, 0.10, 0.90))
				_fx_layer.draw_rect(Rect2(tbx, tby, tbw, 10.0), Color("ffb05c") if is_full else Color("ffd866"), false, 1.0)
				Type.text(_fx_layer, tbadge, Vector2(tbx + 3.0, tby + 2.0), Color("ffd080") if is_full else Color("fff0bc"), 1)

		# Expedition Portal roof badge in Town HQ
		if props.has("expedition_portal") and props["expedition_portal"].visible:
			var pbadge := "PORTAL"
			var pbw := float(Type.width(pbadge)) + 6.0
			var pbx := roundf(props["expedition_portal"].position.x - pbw * 0.5)
			var pby := REAR_Y - 84.0
			_fx_layer.draw_rect(Rect2(pbx, pby, pbw, 10.0), Color(0.08, 0.14, 0.20, 0.90))
			_fx_layer.draw_rect(Rect2(pbx, pby, pbw, 10.0), Color("58c8f0"), false, 1.0)
			Type.text(_fx_layer, pbadge, Vector2(pbx + 3.0, pby + 2.0), Color("9ef0ff"), 1)
	else:
		# Expedition Return Portal & Encounter Beacon labels
		if props.has("return_portal") and props["return_portal"].visible:
			var rbadge := "TOWN"
			var rbw := float(Type.width(rbadge)) + 6.0
			var rbx := roundf(props["return_portal"].position.x - rbw * 0.5)
			var rby := REAR_Y - 84.0
			_fx_layer.draw_rect(Rect2(rbx, rby, rbw, 10.0), Color(0.08, 0.16, 0.12, 0.90))
			_fx_layer.draw_rect(Rect2(rbx, rby, rbw, 10.0), Color("79c88a"), false, 1.0)
			Type.text(_fx_layer, rbadge, Vector2(rbx + 3.0, rby + 2.0), Color("b8f4c4"), 1)
		if props.has("monster_portal") and props["monster_portal"].visible:
			var mbadge := "RIFT"
			var mbw := float(Type.width(mbadge)) + 6.0
			var mbx := roundf(props["monster_portal"].position.x - mbw * 0.5)
			var mby := REAR_Y - 84.0
			_fx_layer.draw_rect(Rect2(mbx, mby, mbw, 10.0), Color(0.18, 0.07, 0.11, 0.90))
			_fx_layer.draw_rect(Rect2(mbx, mby, mbw, 10.0), Color("ff5c7c"), false, 1.0)
			Type.text(_fx_layer, mbadge, Vector2(mbx + 3.0, mby + 2.0), Color("ffb8c8"), 1)
		if props.has("encounter_beacon") and props["encounter_beacon"].visible and state.is_safe_phase():
			var bbadge := "STAGE"
			var bbw := float(Type.width(bbadge)) + 6.0
			var bbx := roundf(props["encounter_beacon"].position.x - bbw * 0.5)
			var bby := REAR_Y - 30.0
			_fx_layer.draw_rect(Rect2(bbx, bby, bbw, 10.0), Color(0.18, 0.11, 0.10, 0.90))
			_fx_layer.draw_rect(Rect2(bbx, bby, bbw, 10.0), Color("e07b42"), false, 1.0)
			Type.text(_fx_layer, bbadge, Vector2(bbx + 3.0, bby + 2.0), Color("ffe0a0"), 1)

	for pop: Dictionary in popups:
		var text := str(pop.text)
		var tw := float(Type.width(text))
		Type.text(_fx_layer, text, Vector2(roundf(float(pop.x) - tw * 0.5), roundf(float(pop.y))), pop.color, 1, Color(0.08, 0.09, 0.11, 0.9))

	if _transition_flash > 0.0 and not reduced_motion:
		var alpha := clampf(_transition_flash / 0.42, 0.0, 1.0) * 0.35
		_fx_layer.draw_rect(Rect2(camera_x, 0.0, VIEW_WIDTH, VIEW_HEIGHT), Color(0.75, 0.95, 1.0, alpha))
