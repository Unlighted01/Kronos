extends RefCounted
## Authoritative M3-F (Phase F2) Equipment Catalog & Instance Helpers.
## Defines the approved 3-slot (weapon, armor, accessory) F2 catalog:
##  - 3 protected T0 Starter Armors (exact 0-delta replacement of F1_TEMP_ARMOR_BRIDGE)
##  - 6 T1/T2 Weapons (including preserved legacy prototypes Sunforged Mace, Whisperwood Bow, Azure Focus Staff)
##  - 6 T1/T2 Armors (driving live 6-layer paper-doll armor/head/back tiers in heroes.png)
##  - 6 T1/T2 Accessories (Bulwark Crest explicitly usable by all trained classes)
## Zero new texture atlases — reuses heroes.png layers & icons.png icons.

const STASH_CAPACITY := 36
const SLOTS := ["weapon", "armor", "accessory"]
const RARITY_COLORS := {
	"normal": Color("c8d0d8"),
	"rare": Color("7cc6ff"),
	"epic": Color("c896ff"),
	"legendary": Color("ffd866"),
	"unique": Color("ff9468")
}
const RARITY_SHORT := {
	"normal": "NRM",
	"rare": "RAR",
	"epic": "EPC",
	"legendary": "LEG",
	"unique": "UNQ"
}

const STARTER_ARMOR_BY_CLASS := {
	"paladin": "starter_iron_hauberk",
	"ranger": "starter_leather_jerkin",
	"mage": "starter_cloth_robe"
}

const SHOP_ORDER := [
	# Weapons (T1 permanent -> T2 Rare prototypes)
	"vanguard_warblade", "sunforged_mace",
	"hunters_recurve", "whisperwood_bow",
	"runic_ash_staff", "azure_focus_staff",
	# Armor (T1 permanent -> T2 Town Hall)
	"knights_plate_mail", "radiant_bastion_plate",
	"woodland_brigandine", "shadowstalker_coat",
	"arcane_weave_vestment", "astral_sage_mantle",
	# Accessories (T1 permanent -> T2 Town Hall)
	"iron_signet_ring", "hawkeye_charm", "gale_feather_brooch",
	"sunder_seal", "arcane_prism_amulet", "bulwark_crest"
]

const TEMPLATES := {
	# =========================================================================
	# T0 PROTECTED STARTER ARMOR (Exact replacement for F1_TEMP_ARMOR_BRIDGE)
	# =========================================================================
	"starter_iron_hauberk": {
		"id": "starter_iron_hauberk", "name": "SQUIRE IRON HAUBERK", "short": "IRON HAUBERK",
		"slot": "armor", "tier": 0, "rarity": "normal", "price": 0,
		"starter": true, "protected": true, "shop": false, "permanent_shop": false, "requires_town_hall": false,
		"allowed_classes": ["paladin"],
		"stats": {"armor": 28, "mres": 16},
		"paperdoll": {"armor": "paladin_t1", "head": "paladin_t1", "back": "crimson_cape"},
		"icon": "shield", "summary": "+28 ARM +16 MRES"
	},
	"starter_leather_jerkin": {
		"id": "starter_leather_jerkin", "name": "SCOUT LEATHER JERKIN", "short": "LEATHER JERK",
		"slot": "armor", "tier": 0, "rarity": "normal", "price": 0,
		"starter": true, "protected": true, "shop": false, "permanent_shop": false, "requires_town_hall": false,
		"allowed_classes": ["ranger"],
		"stats": {"armor": 12, "mres": 10},
		"paperdoll": {"armor": "ranger_t1", "head": "ranger_t1", "back": "oak_quiver"},
		"icon": "shield", "summary": "+12 ARM +10 MRES"
	},
	"starter_cloth_robe": {
		"id": "starter_cloth_robe", "name": "APPRENTICE CLOTH ROBE", "short": "CLOTH ROBE",
		"slot": "armor", "tier": 0, "rarity": "normal", "price": 0,
		"starter": true, "protected": true, "shop": false, "permanent_shop": false, "requires_town_hall": false,
		"allowed_classes": ["mage"],
		"stats": {"armor": 10, "mres": 16},
		"paperdoll": {"armor": "mage_t1", "head": "mage_t1", "back": ""},
		"icon": "shield", "summary": "+10 ARM +16 MRES"
	},

	# =========================================================================
	# WEAPONS (T1 Permanent Shop + Preserved Legacy T2 Rare Prototypes)
	# =========================================================================
	"vanguard_warblade": {
		"id": "vanguard_warblade", "name": "VANGUARD WARBLADE", "short": "VANG BLADE",
		"slot": "weapon", "tier": 1, "rarity": "normal", "price": 80,
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["paladin"],
		"stats": {"phys_atk": 4, "armor": 10},
		"paperdoll": {"weapon": "sunblade", "offhand": "radiant_kite"},
		"icon": "sword", "summary": "+4 ATK +10 ARM"
	},
	"sunforged_mace": {
		"id": "sunforged_mace", "name": "SUNFORGED MACE", "short": "SUN MACE",
		"slot": "weapon", "tier": 2, "rarity": "rare", "price": 150,
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": false,
		"allowed_classes": ["paladin"],
		"stats": {"phys_atk": 8, "armor": 18},
		"paperdoll": {"weapon": "runehammer", "offhand": "aegis_tower"},
		"icon": "sword", "summary": "+8 ATK +18 ARM"
	},
	"hunters_recurve": {
		"id": "hunters_recurve", "name": "HUNTERS RECURVE", "short": "RECURVE BOW",
		"slot": "weapon", "tier": 1, "rarity": "normal", "price": 80,
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["ranger"],
		"stats": {"phys_atk": 3, "attack_speed_pct": 0.08},
		"paperdoll": {"weapon": "elven_bow", "offhand": ""},
		"icon": "sword", "summary": "+3 ATK +8%SPD"
	},
	"whisperwood_bow": {
		"id": "whisperwood_bow", "name": "WHISPERWOOD BOW", "short": "WHISP BOW",
		"slot": "weapon", "tier": 2, "rarity": "rare", "price": 150,
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": false,
		"allowed_classes": ["ranger"],
		"stats": {"phys_atk": 6, "attack_speed_pct": 0.15, "armor_pen_pct": 0.08},
		"paperdoll": {"weapon": "void_bow", "offhand": ""},
		"icon": "sword", "summary": "+6 ATK +15%SPD 8%APEN"
	},
	"runic_ash_staff": {
		"id": "runic_ash_staff", "name": "RUNIC ASH STAFF", "short": "ASH STAFF",
		"slot": "weapon", "tier": 1, "rarity": "normal", "price": 80,
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["mage"],
		"stats": {"magic_power": 5, "magic_pen_pct": 0.05},
		"paperdoll": {"weapon": "star_staff", "offhand": ""},
		"icon": "star", "summary": "+5 MAG 5%MPEN"
	},
	"azure_focus_staff": {
		"id": "azure_focus_staff", "name": "AZURE FOCUS STAFF", "short": "AZURE STF",
		"slot": "weapon", "tier": 2, "rarity": "rare", "price": 150,
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": false,
		"allowed_classes": ["mage"],
		"stats": {"magic_power": 10, "magic_pen_pct": 0.10},
		"paperdoll": {"weapon": "astral_staff", "offhand": "floating_tome"},
		"icon": "star", "summary": "+10 MAG 10%MPEN"
	},

	# =========================================================================
	# ARMOR (T1 Permanent Shop + T2 Town Hall Unlock — Drives Paper-Doll Layers)
	# =========================================================================
	"knights_plate_mail": {
		"id": "knights_plate_mail", "name": "KNIGHTS PLATE MAIL", "short": "KNIGHT PLATE",
		"slot": "armor", "tier": 1, "rarity": "normal", "price": 120,
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["paladin"],
		"stats": {"max_hp": 25, "armor": 42, "mres": 24},
		"paperdoll": {"armor": "paladin_t2", "head": "paladin_t2", "back": "crimson_cape"},
		"icon": "shield", "summary": "+25HP +42ARM +24MR"
	},
	"radiant_bastion_plate": {
		"id": "radiant_bastion_plate", "name": "RADIANT BASTION PLATE", "short": "BASTION PLT",
		"slot": "armor", "tier": 2, "rarity": "rare", "price": 240,
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true,
		"allowed_classes": ["paladin"],
		"stats": {"max_hp": 55, "armor": 62, "mres": 36},
		"paperdoll": {"armor": "paladin_t3", "head": "paladin_t3", "back": "royal_mantle"},
		"icon": "shield", "summary": "+55HP +62ARM +36MR"
	},
	"woodland_brigandine": {
		"id": "woodland_brigandine", "name": "WOODLAND BRIGANDINE", "short": "WOOD BRIG",
		"slot": "armor", "tier": 1, "rarity": "normal", "price": 110,
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["ranger"],
		"stats": {"max_hp": 15, "armor": 22, "mres": 16},
		"paperdoll": {"armor": "ranger_t2", "head": "ranger_t2", "back": "leaf_cloak"},
		"icon": "shield", "summary": "+15HP +22ARM +16MR"
	},
	"shadowstalker_coat": {
		"id": "shadowstalker_coat", "name": "SHADOWSTALKER COAT", "short": "SHADOW COAT",
		"slot": "armor", "tier": 2, "rarity": "rare", "price": 220,
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true,
		"allowed_classes": ["ranger"],
		"stats": {"max_hp": 32, "armor": 34, "mres": 24, "attack_speed_pct": 0.05},
		"paperdoll": {"armor": "ranger_t3", "head": "ranger_t3", "back": "shadow_mantle"},
		"icon": "shield", "summary": "+32HP +34ARM +5%SPD"
	},
	"arcane_weave_vestment": {
		"id": "arcane_weave_vestment", "name": "ARCANE WEAVE VESTMENT", "short": "ARCANE VEST",
		"slot": "armor", "tier": 1, "rarity": "normal", "price": 110,
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["mage"],
		"stats": {"max_hp": 14, "armor": 18, "mres": 28},
		"paperdoll": {"armor": "mage_t2", "head": "mage_t2", "back": "arcane_stole"},
		"icon": "shield", "summary": "+14HP +18ARM +28MR"
	},
	"astral_sage_mantle": {
		"id": "astral_sage_mantle", "name": "ASTRAL SAGE MANTLE", "short": "SAGE MANTLE",
		"slot": "armor", "tier": 2, "rarity": "rare", "price": 220,
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true,
		"allowed_classes": ["mage"],
		"stats": {"max_hp": 28, "armor": 26, "mres": 42, "magic_pen_pct": 0.04},
		"paperdoll": {"armor": "mage_t3", "head": "mage_t3", "back": "sage_cloak"},
		"icon": "shield", "summary": "+28HP +42MR 4%MPEN"
	},

	# =========================================================================
	# ACCESSORIES (T1 Permanent Shop + T2 Town Hall; Bulwark Crest = All Trained)
	# =========================================================================
	"iron_signet_ring": {
		"id": "iron_signet_ring", "name": "IRON SIGNET RING", "short": "IRON RING",
		"slot": "accessory", "tier": 1, "rarity": "normal", "price": 90,
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["paladin", "ranger", "mage"],
		"stats": {"max_hp": 18, "armor": 8, "mres": 8},
		"paperdoll": {},
		"icon": "star", "summary": "+18HP +8ARM +8MR"
	},
	"hawkeye_charm": {
		"id": "hawkeye_charm", "name": "HAWK EYE CHARM", "short": "HAWK CHARM",
		"slot": "accessory", "tier": 1, "rarity": "normal", "price": 100,
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["paladin", "ranger", "mage"],
		"stats": {"crit_add": 0.05, "crit_dmg_add": 0.10},
		"paperdoll": {},
		"icon": "star", "summary": "+5%CRIT +10%CDMG"
	},
	"gale_feather_brooch": {
		"id": "gale_feather_brooch", "name": "GALE FEATHER BROOCH", "short": "GALE BROOCH",
		"slot": "accessory", "tier": 1, "rarity": "normal", "price": 100,
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["paladin", "ranger", "mage"],
		"stats": {"attack_speed_pct": 0.10},
		"paperdoll": {},
		"icon": "star", "summary": "+10% ASPD"
	},
	"sunder_seal": {
		"id": "sunder_seal", "name": "SUNDER SEAL", "short": "SUNDER SEAL",
		"slot": "accessory", "tier": 2, "rarity": "rare", "price": 190,
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true,
		"allowed_classes": ["paladin", "ranger"],
		"stats": {"phys_atk": 4, "armor_pen_pct": 0.12},
		"paperdoll": {},
		"icon": "sword", "summary": "+4ATK 12%APEN"
	},
	"arcane_prism_amulet": {
		"id": "arcane_prism_amulet", "name": "ARCANE PRISM AMULET", "short": "PRISM AMUL",
		"slot": "accessory", "tier": 2, "rarity": "rare", "price": 190,
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true,
		"allowed_classes": ["mage"],
		"stats": {"magic_power": 5, "magic_pen_pct": 0.12, "crit_add": 0.04},
		"paperdoll": {},
		"icon": "star", "summary": "+5MAG 12%MPEN +4%CR"
	},
	"bulwark_crest": {
		"id": "bulwark_crest", "name": "BULWARK CREST", "short": "BULWARK",
		"slot": "accessory", "tier": 2, "rarity": "rare", "price": 200,
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true,
		"allowed_classes": ["paladin", "ranger", "mage"],
		"stats": {"max_hp": 40, "armor": 20, "mres": 14},
		"paperdoll": {},
		"icon": "shield", "summary": "+40HP +20ARM +14MR"
	}
}

static func template(template_id: String) -> Dictionary:
	return TEMPLATES.get(template_id, {})

static func has_template(template_id: String) -> bool:
	return TEMPLATES.has(template_id)

static func starter_armor_template_for(class_id: String) -> String:
	return str(STARTER_ARMOR_BY_CLASS.get(class_id, ""))

static func is_starter_template(template_id: String) -> bool:
	return bool(TEMPLATES.get(template_id, {}).get("starter", false))

static func is_protected_item(item_rec: Dictionary) -> bool:
	if bool(item_rec.get("locked", false)):
		return true
	return bool(TEMPLATES.get(str(item_rec.get("template_id", "")), {}).get("protected", false))

static func can_class_equip(template_id: String, class_id: String) -> bool:
	if not TEMPLATES.has(template_id) or class_id == "civilian":
		return false
	var allowed: Array = TEMPLATES[template_id].get("allowed_classes", [])
	return allowed.is_empty() or (class_id in allowed)

static func slot_of(template_id: String) -> String:
	return str(TEMPLATES.get(template_id, {}).get("slot", ""))

static func make_instance(uid: String, template_id: String, equipped_by := "", source := "shop", starter_owner := "") -> Dictionary:
	var tpl: Dictionary = TEMPLATES.get(template_id, {})
	if tpl.is_empty():
		return {}
	return {
		"uid": uid,
		"template_id": template_id,
		"rarity": str(tpl.get("rarity", "normal")),
		"item_level": maxi(0, int(tpl.get("tier", 1))),
		"enhance_level": 0,
		"roll_mult": 1.0,
		"affixes": [],
		"signature_effect": "",
		"equipped_by": equipped_by,
		"locked": bool(tpl.get("protected", false)),
		"starter_owner": starter_owner,
		"source": source
	}

static func instance_stats(item_rec: Dictionary) -> Dictionary:
	var tpl: Dictionary = TEMPLATES.get(str(item_rec.get("template_id", "")), {})
	if tpl.is_empty():
		return {}
	return (tpl.get("stats", {}) as Dictionary).duplicate(true)

static func stash_used(inventory: Dictionary) -> int:
	var items: Variant = inventory.get("items", {})
	if not items is Dictionary:
		return 0
	var count := 0
	for uid_v: Variant in items:
		var rec: Variant = items[uid_v]
		if rec is Dictionary and str(rec.get("equipped_by", "")).is_empty():
			count += 1
	return count

static func stash_capacity(inventory: Dictionary) -> int:
	return clampi(int(inventory.get("capacity", STASH_CAPACITY)), 1, 200)

static func shop_templates_for_slot(slot_filter := "all") -> Array[String]:
	var out: Array[String] = []
	for tid: String in SHOP_ORDER:
		var tpl: Dictionary = TEMPLATES[tid]
		if slot_filter == "all" or str(tpl.slot) == slot_filter:
			out.append(tid)
	return out

static func rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, RARITY_COLORS["normal"]) as Color

static func rarity_short(rarity: String) -> String:
	return str(RARITY_SHORT.get(rarity, "NRM"))

static func paperdoll_layers(char_dict: Dictionary, rpg_data: Dictionary = {}) -> Dictionary:
	var cls_id := str(char_dict.get("class_id", "paladin"))
	if cls_id == "civilian":
		return {"back": "", "armor": "", "head": "", "weapon": "", "offhand": ""}
	var eq: Dictionary = char_dict.get("equipment", {})
	var inv_items: Dictionary = {}
	var inv_v: Variant = rpg_data.get("inventory", {})
	if inv_v is Dictionary and inv_v.get("items") is Dictionary:
		inv_items = inv_v.items

	var w_ref := str(eq.get("weapon", ""))
	var w_tid := str(inv_items[w_ref].get("template_id", "")) if (not w_ref.is_empty() and inv_items.has(w_ref)) else w_ref
	var w_pd: Dictionary = TEMPLATES.get(w_tid, {}).get("paperdoll", {})

	var a_ref := str(eq.get("armor", ""))
	var a_tid := str(inv_items[a_ref].get("template_id", "")) if (not a_ref.is_empty() and inv_items.has(a_ref)) else a_ref
	var a_pd: Dictionary = TEMPLATES.get(a_tid, {}).get("paperdoll", {})

	var default_weap := "iron_mace" if cls_id == "paladin" else ("oak_bow" if cls_id == "ranger" else "sapphire_staff")
	var default_offh := "sunshield" if cls_id == "paladin" else ""
	var weap := str(w_pd.get("weapon", default_weap)) if not w_pd.is_empty() else default_weap
	var offh := str(w_pd.get("offhand", default_offh)) if not w_pd.is_empty() else default_offh

	# Equipped armor directly drives armor/head/back paper-doll layers; empty armor renders unarmored base!
	var arm := str(a_pd.get("armor", "")) if not a_pd.is_empty() else ""
	var head := str(a_pd.get("head", "")) if not a_pd.is_empty() else ""
	var back := str(a_pd.get("back", "")) if not a_pd.is_empty() else ""
	return {"back": back, "armor": arm, "head": head, "weapon": weap, "offhand": offh}
