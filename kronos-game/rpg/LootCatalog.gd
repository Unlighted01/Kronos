class_name LootCatalog
extends RefCounted
## Monster Hunter-style Material Catalog, Armor-Set Recipes & Drop Tables.

const MATERIALS := {
	# Region 1: Goblin Forest
	"goblin_fang": {
		"id": "goblin_fang", "name": "GOBLIN FANG", "short": "G.FANG",
		"category": "monster", "region": "goblin_forest", "rarity": "normal", "color": Color("9ee69a")
	},
	"scrap_hide": {
		"id": "scrap_hide", "name": "SCRAP HIDE", "short": "S.HIDE",
		"category": "monster", "region": "goblin_forest", "rarity": "normal", "color": Color("c4e68a")
	},
	"goblin_crown_shard": {
		"id": "goblin_crown_shard", "name": "GOBLIN KING CREST", "short": "G.CREST",
		"category": "boss", "region": "goblin_forest", "rarity": "epic", "color": Color("ffd866")
	},
	# Region 2: Orc Highlands
	"orc_tusk": {
		"id": "orc_tusk", "name": "ORC TUSK", "short": "O.TUSK",
		"category": "monster", "region": "orc_highlands", "rarity": "normal", "color": Color("f0b468")
	},
	"ironbark_plate": {
		"id": "ironbark_plate", "name": "IRONBARK PLATE", "short": "I.PLATE",
		"category": "monster", "region": "orc_highlands", "rarity": "rare", "color": Color("e6a468")
	},
	"warlord_horn": {
		"id": "warlord_horn", "name": "WARLORD HORN", "short": "W.HORN",
		"category": "boss", "region": "orc_highlands", "rarity": "epic", "color": Color("ffd866")
	},
	# Region 3: Blood Caverns
	"crimson_ichor": {
		"id": "crimson_ichor", "name": "CRIMSON ICHOR", "short": "ICHOR",
		"category": "monster", "region": "blood_caverns", "rarity": "rare", "color": Color("ff7a8a")
	},
	"sanguine_sinew": {
		"id": "sanguine_sinew", "name": "SANGUINE SINEW", "short": "SINEW",
		"category": "monster", "region": "blood_caverns", "rarity": "rare", "color": Color("ff6b81")
	},
	"blood_heart": {
		"id": "blood_heart", "name": "BLOOD OVERLORD HEART", "short": "B.HEART",
		"category": "boss", "region": "blood_caverns", "rarity": "epic", "color": Color("ff5277")
	},
	# Region 4: Demon Wastes
	"hellsteel_shard": {
		"id": "hellsteel_shard", "name": "HELLSTEEL SHARD", "short": "H.STEEL",
		"category": "monster", "region": "demon_wastes", "rarity": "rare", "color": Color("ff9f5a")
	},
	"demon_horn": {
		"id": "demon_horn", "name": "DEMON HORN", "short": "D.HORN",
		"category": "monster", "region": "demon_wastes", "rarity": "epic", "color": Color("ffa06e")
	},
	"overlord_core": {
		"id": "overlord_core", "name": "OVERLORD CORE", "short": "O.CORE",
		"category": "boss", "region": "demon_wastes", "rarity": "legendary", "color": Color("ffd866")
	},
	# Gear Salvage
	"cracked_hilt": {
		"id": "cracked_hilt", "name": "CRACKED HILT", "short": "HILT",
		"category": "salvage", "region": "", "rarity": "normal", "color": Color("d5dce4")
	},
	"dented_plate": {
		"id": "dented_plate", "name": "DENTED PLATE", "short": "PLATE",
		"category": "salvage", "region": "", "rarity": "normal", "color": Color("b8c6d4")
	},
	"tattered_cloth": {
		"id": "tattered_cloth", "name": "TATTERED CLOTH", "short": "CLOTH",
		"category": "salvage", "region": "", "rarity": "normal", "color": Color("a8d8ff")
	},
	"arcane_dust": {
		"id": "arcane_dust", "name": "ARCANE DUST", "short": "A.DUST",
		"category": "salvage", "region": "", "rarity": "rare", "color": Color("c896ff")
	},
	# Biome Gathering Nodes
	"wild_herb": {
		"id": "wild_herb", "name": "WILD HERB", "short": "HERB",
		"category": "biome", "region": "goblin_forest", "rarity": "normal", "color": Color("8cf0a4")
	},
	"iron_ore": {
		"id": "iron_ore", "name": "IRON ORE", "short": "IRON",
		"category": "biome", "region": "orc_highlands", "rarity": "normal", "color": Color("c4d0dc")
	},
	"blood_crystal": {
		"id": "blood_crystal", "name": "BLOOD CRYSTAL", "short": "B.CRYS",
		"category": "biome", "region": "blood_caverns", "rarity": "rare", "color": Color("ff789a")
	},
	"obsidian_ore": {
		"id": "obsidian_ore", "name": "OBSIDIAN ORE", "short": "OBSID",
		"category": "biome", "region": "demon_wastes", "rarity": "epic", "color": Color("b89cff")
	},
	# Outbreak Exclusive Drops
	"outbreak_essence": {
		"id": "outbreak_essence", "name": "OUTBREAK ESSENCE", "short": "ESSENCE",
		"category": "outbreak", "region": "", "rarity": "epic", "color": Color("ff66a8")
	},
	"boss_blueprint": {
		"id": "boss_blueprint", "name": "BOSS BLUEPRINT", "short": "BLUEPR",
		"category": "outbreak", "region": "", "rarity": "legendary", "color": Color("ffe27a")
	},
}

const MATERIAL_ORDER := [
	"goblin_fang", "scrap_hide", "goblin_crown_shard",
	"orc_tusk", "ironbark_plate", "warlord_horn",
	"crimson_ichor", "sanguine_sinew", "blood_heart",
	"hellsteel_shard", "demon_horn", "overlord_core",
	"cracked_hilt", "dented_plate", "tattered_cloth", "arcane_dust",
	"wild_herb", "iron_ore", "blood_crystal", "obsidian_ore",
	"outbreak_essence", "boss_blueprint"
]

const MONSTER_RECIPES := {
	"gale_halberd": {"class_id": "dragoon", "gold": 40, "mats": {"goblin_fang": 3, "scrap_hide": 2, "cracked_hilt": 1}},
	"solar_lance": {"class_id": "dragoon", "gold": 120, "mats": {"crimson_ichor": 3, "sanguine_sinew": 2, "blood_heart": 1, "cracked_hilt": 1}},
	"gale_plate": {"class_id": "dragoon", "gold": 90, "mats": {"orc_tusk": 3, "scrap_hide": 3, "dented_plate": 2}},
	"gale_helm": {"class_id": "dragoon", "gold": 65, "mats": {"orc_tusk": 2, "scrap_hide": 2, "tattered_cloth": 1}},
	"gale_grips": {"class_id": "dragoon", "gold": 60, "mats": {"orc_tusk": 2, "iron_ore": 1, "tattered_cloth": 1}},
	"gale_boots": {"class_id": "dragoon", "gold": 65, "mats": {"ironbark_plate": 2, "scrap_hide": 2, "dented_plate": 1}},
	"gale_pennon": {"class_id": "dragoon", "gold": 75, "mats": {"orc_tusk": 2, "warlord_horn": 1, "tattered_cloth": 2}},
	"solar_plate": {"class_id": "dragoon", "gold": 180, "mats": {"hellsteel_shard": 3, "demon_horn": 3, "overlord_core": 1, "tattered_cloth": 2}},
	"solar_helm": {"class_id": "dragoon", "gold": 140, "mats": {"hellsteel_shard": 2, "demon_horn": 2, "dented_plate": 1}},
	"solar_grips": {"class_id": "dragoon", "gold": 130, "mats": {"hellsteel_shard": 3, "sanguine_sinew": 2, "cracked_hilt": 1}},
	"solar_boots": {"class_id": "dragoon", "gold": 135, "mats": {"hellsteel_shard": 2, "obsidian_ore": 2, "dented_plate": 1}},
	"drake_mantle": {"class_id": "dragoon", "gold": 160, "mats": {"demon_horn": 2, "outbreak_essence": 1, "overlord_core": 1, "tattered_cloth": 2}},
	# === PALADIN ===
	"vanguard_warblade": {"class_id": "paladin", "gold": 40, "mats": {"goblin_fang": 3, "scrap_hide": 2, "cracked_hilt": 1}},
	"sunforged_mace": {"class_id": "paladin", "gold": 120, "mats": {"crimson_ichor": 3, "blood_crystal": 2, "blood_heart": 1, "cracked_hilt": 1}},
	"knights_plate_mail": {"class_id": "paladin", "gold": 90, "mats": {"orc_tusk": 3, "ironbark_plate": 3, "iron_ore": 2, "dented_plate": 2}},
	"knights_helm": {"class_id": "paladin", "gold": 65, "mats": {"orc_tusk": 2, "ironbark_plate": 2, "dented_plate": 1}},
	"knights_gauntlets": {"class_id": "paladin", "gold": 60, "mats": {"orc_tusk": 2, "iron_ore": 2, "dented_plate": 1}},
	"knights_greaves": {"class_id": "paladin", "gold": 65, "mats": {"ironbark_plate": 2, "iron_ore": 2, "dented_plate": 1}},
	"knights_banner_cape": {"class_id": "paladin", "gold": 75, "mats": {"orc_tusk": 2, "warlord_horn": 1, "tattered_cloth": 2}},
	"radiant_bastion_plate": {"class_id": "paladin", "gold": 180, "mats": {"hellsteel_shard": 4, "obsidian_ore": 2, "overlord_core": 1, "dented_plate": 2}},
	"bastion_crown": {"class_id": "paladin", "gold": 140, "mats": {"hellsteel_shard": 3, "demon_horn": 2, "obsidian_ore": 1}},
	"bastion_gauntlets": {"class_id": "paladin", "gold": 130, "mats": {"hellsteel_shard": 2, "demon_horn": 2, "dented_plate": 2}},
	"bastion_sabatons": {"class_id": "paladin", "gold": 135, "mats": {"hellsteel_shard": 2, "obsidian_ore": 2, "dented_plate": 2}},
	"royal_mantle_cape": {"class_id": "paladin", "gold": 160, "mats": {"demon_horn": 2, "outbreak_essence": 1, "overlord_core": 1, "tattered_cloth": 2}},

	# === RANGER ===
	"hunters_recurve": {"class_id": "ranger", "gold": 40, "mats": {"goblin_fang": 2, "scrap_hide": 3, "cracked_hilt": 1}},
	"whisperwood_bow": {"class_id": "ranger", "gold": 120, "mats": {"sanguine_sinew": 3, "blood_crystal": 2, "blood_heart": 1, "cracked_hilt": 1}},
	"woodland_brigandine": {"class_id": "ranger", "gold": 90, "mats": {"orc_tusk": 2, "ironbark_plate": 3, "scrap_hide": 3, "dented_plate": 1}},
	"woodland_hood": {"class_id": "ranger", "gold": 65, "mats": {"orc_tusk": 2, "scrap_hide": 2, "tattered_cloth": 1}},
	"woodland_bracers": {"class_id": "ranger", "gold": 60, "mats": {"orc_tusk": 2, "iron_ore": 1, "scrap_hide": 2}},
	"woodland_striders": {"class_id": "ranger", "gold": 65, "mats": {"ironbark_plate": 2, "scrap_hide": 2, "tattered_cloth": 1}},
	"leaf_cloak_cape": {"class_id": "ranger", "gold": 75, "mats": {"wild_herb": 2, "warlord_horn": 1, "tattered_cloth": 2}},
	"shadowstalker_coat": {"class_id": "ranger", "gold": 180, "mats": {"demon_horn": 3, "sanguine_sinew": 3, "overlord_core": 1, "dented_plate": 1}},
	"shadowstalker_mask": {"class_id": "ranger", "gold": 140, "mats": {"hellsteel_shard": 2, "demon_horn": 2, "tattered_cloth": 2}},
	"shadowstalker_gloves": {"class_id": "ranger", "gold": 130, "mats": {"sanguine_sinew": 3, "hellsteel_shard": 2, "dented_plate": 1}},
	"shadowstalker_boots": {"class_id": "ranger", "gold": 135, "mats": {"hellsteel_shard": 2, "obsidian_ore": 2, "tattered_cloth": 1}},
	"shadow_mantle_cape": {"class_id": "ranger", "gold": 160, "mats": {"demon_horn": 2, "outbreak_essence": 1, "overlord_core": 1, "tattered_cloth": 2}},

	# === MAGE ===
	"runic_ash_staff": {"class_id": "mage", "gold": 40, "mats": {"goblin_fang": 2, "wild_herb": 2, "arcane_dust": 1, "cracked_hilt": 1}},
	"azure_focus_staff": {"class_id": "mage", "gold": 120, "mats": {"crimson_ichor": 3, "blood_crystal": 3, "blood_heart": 1, "arcane_dust": 2}},
	"arcane_weave_vestment": {"class_id": "mage", "gold": 90, "mats": {"ironbark_plate": 2, "arcane_dust": 3, "tattered_cloth": 3}},
	"arcane_hat": {"class_id": "mage", "gold": 65, "mats": {"orc_tusk": 2, "arcane_dust": 2, "tattered_cloth": 2}},
	"arcane_cuffs": {"class_id": "mage", "gold": 60, "mats": {"iron_ore": 2, "arcane_dust": 2, "tattered_cloth": 1}},
	"arcane_slippers": {"class_id": "mage", "gold": 65, "mats": {"ironbark_plate": 2, "arcane_dust": 1, "tattered_cloth": 2}},
	"arcane_stole_cape": {"class_id": "mage", "gold": 75, "mats": {"arcane_dust": 3, "warlord_horn": 1, "tattered_cloth": 2}},
	"astral_sage_mantle": {"class_id": "mage", "gold": 180, "mats": {"demon_horn": 3, "blood_crystal": 3, "overlord_core": 1, "arcane_dust": 3}},
	"astral_diadem": {"class_id": "mage", "gold": 140, "mats": {"obsidian_ore": 2, "arcane_dust": 3, "demon_horn": 1}},
	"astral_gloves": {"class_id": "mage", "gold": 130, "mats": {"hellsteel_shard": 2, "arcane_dust": 2, "tattered_cloth": 2}},
	"astral_boots": {"class_id": "mage", "gold": 135, "mats": {"obsidian_ore": 2, "arcane_dust": 2, "tattered_cloth": 2}},
	"sage_cloak_cape": {"class_id": "mage", "gold": 160, "mats": {"arcane_dust": 3, "outbreak_essence": 1, "overlord_core": 1, "tattered_cloth": 2}},

	# === ASSASSIN ===
	"crimson_kris": {"class_id": "assassin", "gold": 40, "mats": {"goblin_fang": 3, "scrap_hide": 2, "cracked_hilt": 1}},
	"eclipse_fang": {"class_id": "assassin", "gold": 120, "mats": {"crimson_ichor": 3, "sanguine_sinew": 2, "blood_heart": 1, "cracked_hilt": 1}},
	"duskstalker_vest": {"class_id": "assassin", "gold": 90, "mats": {"orc_tusk": 3, "scrap_hide": 3, "dented_plate": 2}},
	"dusk_cowl": {"class_id": "assassin", "gold": 65, "mats": {"orc_tusk": 2, "scrap_hide": 2, "tattered_cloth": 1}},
	"dusk_wraps": {"class_id": "assassin", "gold": 60, "mats": {"orc_tusk": 2, "iron_ore": 1, "tattered_cloth": 1}},
	"dusk_greaves": {"class_id": "assassin", "gold": 65, "mats": {"ironbark_plate": 2, "scrap_hide": 2, "dented_plate": 1}},
	"dusk_shroud_cape": {"class_id": "assassin", "gold": 75, "mats": {"orc_tusk": 2, "warlord_horn": 1, "tattered_cloth": 2}},
	"eclipse_phantom_shroud": {"class_id": "assassin", "gold": 180, "mats": {"hellsteel_shard": 3, "demon_horn": 3, "overlord_core": 1, "tattered_cloth": 2}},
	"eclipse_visage": {"class_id": "assassin", "gold": 140, "mats": {"hellsteel_shard": 2, "demon_horn": 2, "dented_plate": 1}},
	"eclipse_claws": {"class_id": "assassin", "gold": 130, "mats": {"hellsteel_shard": 3, "sanguine_sinew": 2, "cracked_hilt": 1}},
	"eclipse_greaves": {"class_id": "assassin", "gold": 135, "mats": {"hellsteel_shard": 2, "obsidian_ore": 2, "dented_plate": 1}},
	"eclipse_veil_cape": {"class_id": "assassin", "gold": 160, "mats": {"demon_horn": 2, "outbreak_essence": 1, "overlord_core": 1, "tattered_cloth": 2}},
}

const CLASS_CRAFT_ORDER := {
	"dragoon": ["gale_halberd", "solar_lance", "gale_plate", "gale_helm", "gale_grips", "gale_boots", "gale_pennon", "solar_plate", "solar_helm", "solar_grips", "solar_boots", "drake_mantle"],
	"paladin": [
		"vanguard_warblade", "sunforged_mace",
		"knights_plate_mail", "knights_helm", "knights_gauntlets", "knights_greaves", "knights_banner_cape",
		"radiant_bastion_plate", "bastion_crown", "bastion_gauntlets", "bastion_sabatons", "royal_mantle_cape"
	],
	"ranger": [
		"hunters_recurve", "whisperwood_bow",
		"woodland_brigandine", "woodland_hood", "woodland_bracers", "woodland_striders", "leaf_cloak_cape",
		"shadowstalker_coat", "shadowstalker_mask", "shadowstalker_gloves", "shadowstalker_boots", "shadow_mantle_cape"
	],
	"mage": [
		"runic_ash_staff", "azure_focus_staff",
		"arcane_weave_vestment", "arcane_hat", "arcane_cuffs", "arcane_slippers", "arcane_stole_cape",
		"astral_sage_mantle", "astral_diadem", "astral_gloves", "astral_boots", "sage_cloak_cape"
	],
	"assassin": [
		"crimson_kris", "eclipse_fang",
		"duskstalker_vest", "dusk_cowl", "dusk_wraps", "dusk_greaves", "dusk_shroud_cape",
		"eclipse_phantom_shroud", "eclipse_visage", "eclipse_claws", "eclipse_greaves", "eclipse_veil_cape"
	],
}

const REGION_BOSS_TROPHY := {
	"goblin_forest": "goblin_crown_shard",
	"orc_highlands": "warlord_horn",
	"blood_caverns": "blood_heart",
	"demon_wastes": "overlord_core",
}

const REGION_BIOME_MAT := {
	"goblin_forest": "wild_herb",
	"orc_highlands": "iron_ore",
	"blood_caverns": "blood_crystal",
	"demon_wastes": "obsidian_ore",
}


static func material_spec(mat_id: String) -> Dictionary:
	return MATERIALS.get(mat_id, {})


static func format_mat_short(mat_id: String) -> String:
	var spec: Dictionary = MATERIALS.get(mat_id, {})
	return str(spec.get("short", mat_id.to_upper().left(7)))


static func recipe_for(template_id: String) -> Dictionary:
	return MONSTER_RECIPES.get(template_id, {})


static func class_recipe_ids(class_id: String) -> Array[String]:
	var out: Array[String] = []
	for tid: Variant in CLASS_CRAFT_ORDER.get(class_id, []):
		out.append(str(tid))
	return out


static func _add_drop(bag: Dictionary, mat_id: String, qty: int) -> void:
	if mat_id.is_empty() or qty <= 0:
		return
	bag[mat_id] = int(bag.get(mat_id, 0)) + qty


static func roll_mob_drops(enemy_kind: String, region_id: String, stage_index: int, is_elite: bool, is_outbreak: bool, rng: RandomNumberGenerator) -> Dictionary:
	var drops: Dictionary = {}
	var mult_chance := 1.0 + (0.35 if is_elite else 0.0) + (0.65 if is_outbreak else 0.0)
	var base_parts: Array = []
	var rare_part := ""
	match enemy_kind:
		"goblin":
			base_parts = ["goblin_fang", "scrap_hide"]
			rare_part = "scrap_hide"
		"orc":
			base_parts = ["orc_tusk", "ironbark_plate"]
			rare_part = "ironbark_plate"
		"blood_monster":
			base_parts = ["crimson_ichor", "sanguine_sinew"]
			rare_part = "sanguine_sinew"
		"demon", "demon_boss":
			base_parts = ["hellsteel_shard", "demon_horn"]
			rare_part = "demon_horn"
		_:
			base_parts = ["goblin_fang"]
			rare_part = "scrap_hide"

	# 1. Monster Part Drop
	var part_chance := minf(1.0, (0.62 + float(stage_index - 1) * 0.06) * mult_chance)
	if is_elite or is_outbreak or rng.randf() <= part_chance:
		var picked := str(base_parts[rng.randi_range(0, base_parts.size() - 1)])
		var qty := 2 if (is_outbreak and rng.randf() <= 0.45) else 1
		_add_drop(drops, picked, qty)
	if is_elite and rng.randf() <= 0.65:
		_add_drop(drops, rare_part, 1)

	# 2. Salvage Gear Piece Drop
	var salvage_chance := minf(0.95, 0.28 * mult_chance)
	if rng.randf() <= salvage_chance:
		var salv_pool := ["cracked_hilt", "dented_plate", "tattered_cloth", "arcane_dust"]
		_add_drop(drops, str(salv_pool[rng.randi_range(0, salv_pool.size() - 1)]), 1)

	# RpgState includes bosses in the elite flag. Only the successful
	# clear transaction awards a trophy, even if an elite dies on Stage 5.
	if is_outbreak and is_elite:
		_add_drop(drops, "outbreak_essence", 1)
	return drops


static func roll_biome_harvest_bonus(region_id: String, rng: RandomNumberGenerator) -> String:
	var mat_id := str(REGION_BIOME_MAT.get(region_id, "wild_herb"))
	if rng.randf() <= 0.40:
		return mat_id
	return ""


static func roll_clear_bonus_drops(region_id: String, stage_index: int, is_outbreak: bool, rng: RandomNumberGenerator) -> Dictionary:
	var drops: Dictionary = {}
	var biome_mat := str(REGION_BIOME_MAT.get(region_id, "wild_herb"))
	var trophy := str(REGION_BOSS_TROPHY.get(region_id, "goblin_crown_shard"))
	if is_outbreak:
		_add_drop(drops, "outbreak_essence", 2)
		_add_drop(drops, biome_mat, 3)
		_add_drop(drops, trophy, 1)
		if rng.randf() <= 0.35:
			_add_drop(drops, "boss_blueprint", 1)
	elif stage_index >= 5:
		_add_drop(drops, trophy, 1)
		_add_drop(drops, biome_mat, 2)
		if rng.randf() <= 0.25:
			_add_drop(drops, "boss_blueprint", 1)
	elif stage_index >= 3:
		_add_drop(drops, biome_mat, 1)
	return drops
