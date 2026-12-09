extends Node2D
## 1280x144 side-scrolling auto-move RPG strip (M3-D Phase D1):
## Tightened 6-plot Camp layout (plot_0..plot_5), individual 3-hero active party with independent HP/targeting,
## readable backline specials (Blood Bolt & Hellfire Shockwave), party-wipe defeat rule,
## building-click management signals, dungeon-cycle nodes, and Hero Follow / Free / Combat Camera.
const Balance = preload("res://rpg/RpgBalance.gd")
const Combat = preload("res://rpg/CombatResolver.gd")
const Format = preload("res://core/StateFormat.gd")
const ExpCatalog = preload("res://rpg/ExpeditionCatalog.gd")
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
const MAX_POPUPS := 14
const MAX_SPARKS := 24
const MAX_VFX := 18
const MAX_PROJECTILES := 32
const HERO_CLASSES := ["paladin", "ranger", "mage", "civilian"]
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
var _dungeon_queue: Array[String] = []
var _dungeon_hp_mult := 1.0
var _dungeon_atk_mult := 1.0
var _dungeon_gold_mult := 1.0
var _dungeon_spawn_interval := 2.2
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
	if manifest.has("equipment"):
		_equip_tex = catalog.acquire("rpg_equipment") as Texture2D
	_sync_layers_texture()
	_build_props()
	_build_party()
	_sync_party_stats()
	brain.forge_impact.connect(_on_forge_impact)
	camera_x = _desired_camera_x()
	_world_layer.position.x = -roundf(camera_x)
	_backdrop_layer.queue_redraw()

func _register_assets() -> void:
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
		["encounter_beacon", "signpost", ExpCatalog.EXPEDITION_BEACON_X, REAR_Y - 1.0, 2, 0, false],
		["oak_1", "oak", 240.0, REAR_Y, 1, 0, false],
		["stone_deposit_1", "stone_deposit", 350.0, REAR_Y, 1, 0, false],
		["oak_2", "oak", 450.0, REAR_Y, 1, 0, false],
		["stone_deposit_2", "stone_deposit", 550.0, REAR_Y, 1, 0, false],
		["mine_entrance", "mine_entrance", 1190.0, REAR_Y, 1, 0, false]
	]
	for item: Array in spec_list:
		var node := Prop.new()
		node.position = Vector2(float(item[2]), float(item[3]))
		node.z_index = int(item[4])
		node.visible = bool(item[6])
		node.setup(str(item[1]), props_tex, manifest.props, int(item[5]), reduced_motion)
		_world_layer.add_child(node)
		props[str(item[0])] = node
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
	var offsets := [0.0, -24.0, -46.0]
	var z_order := [6, 5, 4]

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
		var equipped_w := str(c.get("equipment", {}).get("weapon", ""))
		var vis_weapon := equipped_w if (not equipped_w.is_empty() and equip_items.has(equipped_w)) else Balance.default_weapon_for_class(unit.class_id)
		var vis_offhand := Balance.default_offhand_for_class(unit.class_id)
		if unit.actor != null and unit.actor.is_paperdoll_6layer():
			var pd := _hero_paperdoll_layers(c, unit.class_id, vis_weapon)
			unit.set_paperdoll_loadout(
				str(pd.back), str(pd.armor), str(pd.head), str(pd.weapon), str(pd.offhand),
				vis_weapon, vis_offhand
			)
		else:
			unit.set_visual_equipment(_equip_tex, equip_meta, vis_weapon, vis_offhand)

func _hero_paperdoll_layers(c: Dictionary, class_id: String, logical_weapon: String) -> Dictionary:
	var ft := int(c.get("forge_tier", 0))
	var tier := 3 if ft >= 4 else (2 if ft >= 2 else 1)
	if class_id == "civilian":
		return {"back": "", "armor": "", "head": "", "weapon": "", "offhand": ""}
	if class_id == "paladin":
		var back := "" if tier == 1 else ("crimson_cape" if tier == 2 else "royal_mantle")
		var offh := "sunshield" if tier == 1 else ("radiant_kite" if tier == 2 else "aegis_tower")
		var weap := "iron_mace"
		if logical_weapon == "sunforged_mace":
			weap = "runehammer" if ft >= 4 else "sunblade"
		elif ft >= 5:
			weap = "runehammer"
		elif ft >= 2:
			weap = "sunblade"
		return {"back": back, "armor": "paladin_t%d" % tier, "head": "paladin_t%d" % tier, "weapon": weap, "offhand": offh}
	if class_id == "ranger":
		var back := "oak_quiver" if tier == 1 else ("leaf_cloak" if tier == 2 else "shadow_mantle")
		var weap := "oak_bow"
		if logical_weapon == "whisperwood_bow":
			weap = "void_bow" if ft >= 4 else "elven_bow"
		elif ft >= 5:
			weap = "void_bow"
		elif ft >= 2:
			weap = "elven_bow"
		return {"back": back, "armor": "ranger_t%d" % tier, "head": "ranger_t%d" % tier, "weapon": weap, "offhand": ""}
	# Mage
	var m_back := "" if tier == 1 else ("arcane_stole" if tier == 2 else "sage_cloak")
	var m_offh := "floating_tome" if tier >= 3 else ""
	var m_weap := "sapphire_staff"
	if logical_weapon == "azure_focus_staff":
		m_weap = "astral_staff" if ft >= 4 else "star_staff"
	elif ft >= 5:
		m_weap = "astral_staff"
	elif ft >= 2:
		m_weap = "star_staff"
	return {"back": m_back, "armor": "mage_t%d" % tier, "head": "mage_t%d" % tier, "weapon": m_weap, "offhand": m_offh}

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
	return living + _dungeon_queue.size()

func is_transitioning() -> bool:
	return not _transition_kind.is_empty()

func request_depart_expedition(region_id := "", stage_index := -1, objective := "", instant := false) -> bool:
	var rid: String = state.selected_region_id() if region_id.is_empty() else region_id
	if not state.can_enter_expedition(rid) or is_transitioning():
		return false
	_pending_region_id = rid
	_pending_stage_index = stage_index if stage_index >= 1 else state.selected_stage_index()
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
	brain.clear_priority()
	brain.clear_safe_tasks()
	_sync_building_props()
	_reposition_party_formation(ExpCatalog.EXPEDITION_SPAWN_X, false)
	_sync_party_stats()
	_transition_flash = 0.0 if reduced_motion else 0.42
	camera_x = _desired_camera_x()
	_world_layer.position.x = -roundf(camera_x)
	var rspec := ExpCatalog.region_spec(str(res.region_id))
	_spawn_vfx("sparkle_burst", Vector2(ExpCatalog.EXPEDITION_RETURN_X, REAR_Y - 26.0), false, Color("7be8ff"))
	_add_popup(Vector2(ExpCatalog.EXPEDITION_SPAWN_X, FORE_Y - 40.0), str(rspec.label), rspec.accent)
	world_switched.emit("expedition")
	world_changed.emit()
	return true

func request_return_to_town(instant := false) -> Dictionary:
	if not state.is_in_expedition() or is_transitioning():
		return {"ok": false}
	var was_combat: bool = state.is_dungeon_phase()
	_clear_enemies()
	projectiles.clear()
	_dungeon_queue.clear()
	brain.clear_priority()
	brain.clear_safe_tasks()
	if instant or reduced_motion or was_combat:
		return _complete_return_to_town(false)
	_transition_kind = "return"
	_transition_timer = 0.0
	_spawn_vfx("sparkle_burst", Vector2(ExpCatalog.EXPEDITION_RETURN_X, REAR_Y - 26.0), false, Color("8cf0a4"))
	_add_popup(Vector2(ExpCatalog.EXPEDITION_RETURN_X, REAR_Y - 46.0), "RETURNING...", Color("8cf0a4"))
	world_changed.emit()
	return {"ok": true, "pending": true}

func _complete_return_to_town(is_wipe := false) -> Dictionary:
	_transition_kind = ""
	_transition_timer = 0.0
	var res: Dictionary = state.return_to_town(is_wipe)
	if not res.get("ok", false):
		return res
	_clear_enemies()
	projectiles.clear()
	_dungeon_queue.clear()
	brain.clear_priority()
	brain.clear_safe_tasks()
	_sync_building_props()
	var arrive_x := float(state.data.get("lead_x", ExpCatalog.TOWN_PORTAL_STAND_X))
	_reposition_party_formation(arrive_x, true)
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
		var off := 0.0 if i == 0 else (24.0 * dir if i == 1 else 46.0 * dir)
		u.position.x = clampf(base_x + off, 24.0, WORLD_WIDTH - 40.0)
		if u.actor != null:
			u.actor.set_facing(facing_left)
			if u.alive:
				u.actor.play("idle", true)

func start_dungeon_raid() -> bool:
	if not state.is_safe_phase() or not state.any_active_alive() or is_transitioning():
		return false
	var spec: Dictionary = state.start_dungeon()
	if not spec.get("ok", false):
		return false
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
	_spawn_timer = 0.0
	_enemy_spawn_serial = 0
	if camera_mode != "combat":
		_saved_cam_mode = camera_mode
		_saved_cam_target = camera_target
	camera_mode = "combat"
	brain.clear_priority()
	brain.clear_task()
	_sync_party_stats()
	_add_popup(hero.position + Vector2(0, -34), "RAID %s: %s!" % [str(spec.tag), str(spec.label)], Color("ff9f68"))
	_spawn_next_from_queue(ExpCatalog.MONSTER_SPAWN_X)
	_spawn_timer = _dungeon_spawn_interval
	world_changed.emit()
	return true

func abort_dungeon_raid() -> bool:
	if not state.abort_dungeon():
		return false
	_clear_enemies()
	_dungeon_queue.clear()
	projectiles.clear()
	for u: Hero in party_members():
		u.cancel_action()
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
	var kind: String = _dungeon_queue.pop_front()
	var spec: Dictionary = Balance.scaled_enemy_spec(kind, _dungeon_hp_mult, _dungeon_atk_mult, _dungeon_gold_mult)
	var actor_id: String = str(spec.get("actor", kind))
	var tex := catalog.acquire(_actor_sheet_key(actor_id)) as Texture2D
	var unit := Enemy.new()
	unit.position = Vector2(at_x, FORE_Y)
	unit.z_index = 4
	unit.setup(kind, spec, manifest.actors[actor_id], tex)
	if unit.actor != null:
		unit.actor.set_reduced_motion(reduced_motion)
	var mob_weapon := Balance.enemy_weapon_for_spawn(kind, _enemy_spawn_serial)
	_enemy_spawn_serial += 1
	unit.set_visual_equipment(_equip_tex, manifest.get("equipment", {}), mob_weapon, "")
	unit.strike_hero.connect(_on_enemy_strike)
	unit.special_triggered.connect(_on_enemy_special)
	unit.died.connect(_on_enemy_died)
	_world_layer.add_child(unit)
	enemies.append(unit)
	if props.has("monster_portal") and props["monster_portal"].visible:
		props["monster_portal"].pulse_hit()
		_spawn_vfx("sparkle_burst", Vector2(ExpCatalog.MONSTER_PORTAL_X, REAR_Y - 26.0), false, Color("ff5c7c"))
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
	for u: Hero in party_members():
		u.set_reduced_motion(value)
	for e: Node2D in enemies:
		if is_instance_valid(e) and e.actor != null:
			e.actor.set_reduced_motion(value)
	if reduced_motion:
		sparks.clear()
		vfx_fx.clear()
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

func trigger_forge_sequence(cycles := 2) -> void:
	if int(state.data.smithy_stage) >= 1:
		brain.queue_forge(cycles)

func reset_world() -> void:
	_clear_enemies()
	_dungeon_queue.clear()
	_dungeon_clear_id = 0
	_enemy_spawn_serial = 0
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
	_sync_party_stats()
	restore_camera_from_raid()
	camera_x = _desired_camera_x()
	_world_layer.position.x = -roundf(camera_x)
	_fx_layer.queue_redraw()
	world_changed.emit()

func _process(delta: float) -> void:
	step_simulation(delta)

func step_simulation(delta: float) -> void:
	ticks += 1
	if not reduced_motion:
		_cloud_drift = fposmod(_cloud_drift + delta * 3.5, WORLD_WIDTH)
	if _transition_flash > 0.0:
		_transition_flash = maxf(0.0, _transition_flash - delta)
	var party := party_members()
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
	else:
		brain.step_party(delta, party, state, props, enemies, reduced_motion)
	if is_instance_valid(hero):
		state.set_lead_x(hero.position.x)

	for enemy: Node2D in enemies:
		if is_instance_valid(enemy):
			enemy.step_ai(delta, party)

	_step_spawner(delta)
	_step_projectiles(delta)
	_step_sparks(delta)
	_step_vfx(delta)
	_step_popups(delta)

	var desired_cam := _desired_camera_x()
	if camera_mode == "free" or reduced_motion:
		camera_x = desired_cam
	else:
		camera_x = lerpf(camera_x, desired_cam, minf(1.0, delta * 6.0))
	_world_layer.position.x = -roundf(camera_x)
	_backdrop_layer.queue_redraw()
	_shadow_layer.queue_redraw()
	_fx_layer.queue_redraw()
	world_changed.emit()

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
			_complete_return_to_town(false)

func _step_spawner(delta: float) -> void:
	if not state.is_dungeon_phase() or _dungeon_queue.is_empty():
		return
	var living := 0
	for e: Node2D in enemies:
		if is_instance_valid(e) and e.alive:
			living += 1
	if living < 2:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_next_from_queue(ExpCatalog.MONSTER_SPAWN_X - float(living) * 14.0)
			_spawn_timer = _dungeon_spawn_interval

func _append_projectile(proj: Dictionary) -> void:
	projectiles.append(proj)
	while projectiles.size() > MAX_PROJECTILES:
		projectiles.pop_front()

func _step_projectiles(delta: float) -> void:
	var party := party_members()
	for i: int in range(projectiles.size() - 1, -1, -1):
		var proj: Dictionary = projectiles[i]
		var spd := float(proj.get("speed", 210.0))
		proj.x = float(proj.x) + float(proj.dir) * spd * delta
		proj.life = float(proj.life) - delta
		var hit := false
		if str(proj.get("team", "hero")) == "enemy":
			var target_cid := str(proj.get("target_cid", ""))
			for u: Hero in party:
				if not u.alive:
					continue
				if not target_cid.is_empty() and u.char_id != target_cid:
					continue
				if absf(u.position.x - float(proj.x)) <= 12.0:
					_apply_damage_to_hero(u, int(proj.damage), float(proj.dir), str(proj.get("damage_type", "physical")), false)
					hit = true
					break
		else:
			for enemy: Node2D in enemies:
				if is_instance_valid(enemy) and enemy.alive and absf(enemy.position.x - float(proj.x)) <= 14.0:
					var dtype := str(proj.get("damage_type", "physical"))
					var hit_res: Dictionary = Combat.resolve_hit({
						"raw_override": float(proj.get("raw_post_crit", float(proj.damage))),
						"defender_stats": enemy.stats,
						"damage_type": dtype,
						"armor_pen": float(proj.get("armor_pen", 0.0)),
						"magic_pen": float(proj.get("magic_pen", 0.0)),
						"can_crit": false
					})
					var dealt: int = enemy.apply_resolved_damage(int(hit_res.final_damage), float(proj.dir))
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

func _on_unit_strike(clip_name: String, facing_dir: float, unit: Hero) -> void:
	if not is_instance_valid(unit) or not unit.alive:
		return
	var ctx := unit.action_context()
	var cid := unit.char_id

	# 1. Ranged combat attacks (STRICT: only ranged roles; Paladin melee-only never shoots!)
	if ctx.begins_with("ranged") or clip_name == "attack03":
		if not unit.is_ranged_role():
			return
		var roll: Dictionary = state.roll_character_attack(cid, -1, 1.0)
		var is_magic := str(roll.damage_type) == "magic"
		_append_projectile({
			"team": "hero",
			"x": unit.position.x + facing_dir * 10.0,
			"y": FORE_Y - 12.0,
			"dir": facing_dir,
			"speed": 210.0,
			"damage": int(roll.damage),
			"raw_post_crit": float(roll.get("raw_post_crit", float(roll.damage))),
			"damage_type": str(roll.damage_type),
			"armor_pen": float(roll.get("armor_pen", 0.0)),
			"magic_pen": float(roll.get("magic_pen", 0.0)),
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

	# 4. SAFE Resource harvesting (economy-safe: Industrious lowers hits_required to 2, NEVER increases node yield caps!)
	if ctx.begins_with("gather:"):
		var prop_key := ctx.trim_prefix("gather:")
		var prop: Node2D = props.get(prop_key)
		if prop != null and prop.is_harvestable() and state.is_node_harvestable(prop_key):
			var req_hits := int(state.character_stats(cid).get("gather_hits", Balance.NODE_MAX_HITS))
			if prop.strike_harvest(req_hits):
				var hres: Dictionary = state.harvest_node(prop_key)
				_sync_resource_nodes()
				if hres.get("ok", false):
					var res := str(hres.resource)
					var tag := "+1 %s CARGO" % res.to_upper() if str(hres.get("dest", "")) == "cargo" else "+1 %s" % res.to_upper()
					_add_popup(prop.position + Vector2(0, -34), tag, Color("c4e68a") if res == "wood" else Color("d5dce4"))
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
		var coeff := Combat.paladin_melee_coeff(clip_name)
		var hit_res: Dictionary = state.resolve_character_hit(cid, target.stats, coeff)
		var dealt: int = target.apply_resolved_damage(int(hit_res.final_damage), facing_dir)
		var is_crit := bool(hit_res.crit)
		if is_crit or clip_name == "attack02":
			_spawn_vfx("crit_impact", target.position + Vector2(0, -14), false, Color("ffe89e"))
		else:
			_spawn_vfx("hit_slash", target.position + Vector2(0, -14), facing_dir < 0.0, Color("ffe89e"))
		_add_popup(target.position + Vector2(0, -28), ("CRIT -%d" if is_crit else "-%d") % dealt, Color("ff9f43") if is_crit else Color("fff0bc"))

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

func _apply_damage_to_hero(unit: Hero, raw_damage: int, knock_dir: float, damage_type := "physical", heavy_vfx := false) -> void:
	if not is_instance_valid(unit) or not unit.alive:
		return
	var dealt: int = state.damage_character(unit.char_id, raw_damage, damage_type)
	var new_hp := int(state.character(unit.char_id).get("hp", 0))
	unit.take_hit(knock_dir, new_hp)
	_spawn_vfx("crit_impact" if heavy_vfx else "hit_slash", unit.position + Vector2(0, -14), knock_dir < 0.0, Color("c896ff") if damage_type == "magic" else Color("ff8078"))
	_add_popup(unit.position + Vector2(0, -30), "-%d" % dealt, Color("d4a4ff") if damage_type == "magic" else Color("ff786e"))
	if new_hp <= 0:
		_add_popup(unit.position + Vector2(0, -40), "%s DOWN!" % str(state.character(unit.char_id).get("name", "HERO")), Color("ff9f68"))

func _on_enemy_strike(enemy: Node2D, target: Node2D, raw_damage: int, knock_dir: float) -> void:
	if not is_instance_valid(enemy):
		return
	var hit_unit: Hero = target as Hero
	if hit_unit == null or not is_instance_valid(hit_unit) or not hit_unit.alive:
		return
	if absf(enemy.position.x - hit_unit.position.x) > float(enemy.stats.reach) + 12.0:
		return
	_apply_damage_to_hero(hit_unit, raw_damage, knock_dir, "physical", enemy.kind == "demon_boss")

func _on_enemy_special(enemy: Node2D, special_kind: String, target: Node2D, raw_damage: int) -> void:
	if not is_instance_valid(enemy) or not enemy.alive:
		return
	if special_kind == "blood_bolt" and target is Hero and is_instance_valid(target) and target.alive:
		var dir := -1.0 if target.position.x < enemy.position.x else 1.0
		var bolt_dmg := maxi(1, int(roundf(float(raw_damage) * Combat.BLOOD_BOLT_COEFF)))
		_append_projectile({
			"team": "enemy",
			"target_cid": str(target.char_id),
			"x": enemy.position.x + dir * 10.0,
			"y": FORE_Y - 14.0,
			"dir": dir,
			"speed": 175.0,
			"damage": bolt_dmg,
			"damage_type": "physical",
			"kind": "blood_bolt",
			"life": 1.15
		})
	elif special_kind == "hellfire_wave":
		var wave_dmg := maxi(1, int(roundf(float(raw_damage) * Combat.HELLFIRE_WAVE_COEFF)))
		_spawn_vfx("lightning_strike", enemy.position + Vector2(-28, 0), false, Color("ff8068"))
		for u: Hero in party_members():
			if u.alive and absf(u.position.x - enemy.position.x) <= 135.0:
				var dir := -1.0 if u.position.x <= enemy.position.x else 1.0
				_apply_damage_to_hero(u, wave_dmg, dir, "magic", true)

func _on_enemy_died(enemy: Node2D) -> void:
	if not is_instance_valid(enemy):
		return
	_spawn_vfx("death_puff", enemy.position + Vector2(0, -12), false, Color("ff9e9e") if enemy.kind in ["blood_monster", "demon", "demon_boss"] else Color.WHITE)
	var result: Dictionary = state.award_kill(enemy.kind, _dungeon_gold_mult)
	if result.get("ok", false):
		_add_popup(enemy.position + Vector2(0, -24), "+%dG" % int(result.gold), Color("ffd866"))
		for lid_v: Variant in result.get("leveled_ids", []):
			var u := _find_unit_by_id(str(lid_v))
			if u != null:
				u.sync_from_character(state.character(u.char_id), state.character_stats(u.char_id))
				_spawn_vfx("heal_aura", u.position, false, Color("ffe580"))
				_add_popup(u.position + Vector2(0, -40), "LV %d!" % int(state.character(u.char_id).get("level", 1)), Color("8cf0a4"))
	enemies.erase(enemy)
	enemy.queue_free()

	if state.is_dungeon_phase() and _dungeon_queue.is_empty():
		var still_alive := false
		for e: Node2D in enemies:
			if is_instance_valid(e) and e.alive:
				still_alive = true
				break
		if not still_alive:
			var clear_res: Dictionary = state.complete_dungeon(_dungeon_clear_id)
			if clear_res.get("ok", false):
				_sync_resource_nodes()
				_sync_building_props()
				_sync_party_stats()
				restore_camera_from_raid()
				_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 42.0), "CLEAR! +%dG" % int(clear_res.gold), Color("8cf0a4"))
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
				if unlocked_st > 0:
					_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 28.0), "UNLOCK %s!" % Balance.stage_tag(unlocked_st), Color("ffe28a"))
				elif state.is_in_expedition() and pend_c > 0:
					_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 28.0), "BANKED %d CLR" % pend_c, Color("7be8ff"))
				elif completed.is_empty():
					_add_popup(Vector2(_frontmost_living_x(), FORE_Y - 28.0), "SAFE PHASE", Color("a8d8ff"))

func _on_hero_death_finished(_unit: Node2D) -> void:
	# M3-D/E Wipe Rule: raid ends in defeat ONLY when ALL active heroes are incapacitated!
	if _any_unit_alive():
		return
	if state.is_in_expedition():
		_complete_return_to_town(true)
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
	var wrap_town: bool = state != null and state.is_in_town()
	if view_mode == "scene":
		_draw_layer_band("sky", 0.0, wrap_town, sky_t)
		_draw_layer_band("clouds", _cloud_drift, true, sky_t)
		_draw_layer_band("mountains", 0.0, wrap_town, mtn_t)
		_draw_layer_band("spruces", 0.0, wrap_town, fol_t)
	_draw_layer_band("ground", 0.0, wrap_town, gnd_t)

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

	for proj: Dictionary in projectiles:
		var pkind := str(proj.get("kind", "arrow"))
		var px := roundf(float(proj.x))
		var py := roundf(float(proj.y))
		var tail := -float(proj.dir) * 4.0
		if pkind == "arcane":
			_fx_layer.draw_rect(Rect2(px + tail - 1.0, py - 1.0, 2, 2), Color("6878c4"))
			_fx_layer.draw_rect(Rect2(px - 3.0, py - 3.0, 6, 6), Color(0.24, 0.89, 1.0, 0.45))
			_fx_layer.draw_rect(Rect2(px - 2.0, py - 2.0, 4, 4), Color("3de3ff"))
			_fx_layer.draw_rect(Rect2(px - 1.0, py - 1.0, 2, 2), Color("ffffff"))
		elif pkind == "blood_bolt":
			_fx_layer.draw_rect(Rect2(px + tail - 1.0, py - 1.0, 2, 2), Color("6e1824"))
			_fx_layer.draw_rect(Rect2(px - 3.0, py - 2.0, 6, 4), Color(0.92, 0.22, 0.28, 0.6))
			_fx_layer.draw_rect(Rect2(px - 2.0, py - 1.0, 4, 2), Color("ff4858"))
			_fx_layer.draw_rect(Rect2(px - 1.0, py - 1.0, 2, 1), Color("ffd0c8"))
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
