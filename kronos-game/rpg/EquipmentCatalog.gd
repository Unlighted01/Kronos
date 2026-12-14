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
		"source": source,
		"origin": "curated"
	}

# =============================================================================
# M3-F PHASE F3: RARITY RULES, BOUNDED AFFIX POOL & LEGENDARY SIGNATURES
# =============================================================================
const FLAT_KEYS := ["max_hp", "phys_atk", "magic_power", "armor", "mres"]
const ALL_CLASSES := ["paladin", "ranger", "mage"]
const GENERATABLE_RARITIES := ["normal", "rare", "epic", "legendary"]
const GEN_VERSION := 1

# roll_mult applies to FLAT stats only (never rate stats, so caps cannot be approached by rarity alone)
const RARITY_RULES := {
	"normal": {"band": [0.97, 1.03], "affixes": 0, "signature": false},
	"rare": {"band": [1.04, 1.10], "affixes": 1, "signature": false},
	"epic": {"band": [1.10, 1.18], "affixes": 2, "signature": false},
	"legendary": {"band": [1.16, 1.24], "affixes": 2, "signature": true}
}

# Smithy WARES (provisional, designer-approved Option A)
const WARES_SLOTS := 3
const WARES_REFRESH_CLEARS := 2
const WARES_WEIGHTS := {"normal": 70, "rare": 25, "epic": 5}
const WARES_PRICE_MULT := {"normal": 1.0, "rare": 1.6, "epic": 2.4}

const AFFIX_ORDER := ["keen", "arcane", "sturdy", "plated", "warded", "swift", "deadly", "brutal", "piercing", "runebreaker"]
# slots: slot -> classes the affix is legal for. An affix is legal on a template only if EVERY class that can
# equip that template is legal for it (guarantees zero dead rolls). rolls: per item tier 1..4, [min,max]
# (whole percent for pct affixes).
const AFFIXES := {
	"keen": {"label": "KEEN", "stat": "phys_atk", "pct": false, "tag": "ATK",
		"slots": {"weapon": ["paladin", "ranger"], "accessory": ["paladin", "ranger"]},
		"rolls": [[2, 3], [3, 5], [5, 7], [7, 10]]},
	"arcane": {"label": "ARCANE", "stat": "magic_power", "pct": false, "tag": "MAG",
		"slots": {"weapon": ["mage"], "accessory": ["mage"]},
		"rolls": [[2, 4], [4, 6], [6, 9], [9, 12]]},
	"sturdy": {"label": "STURDY", "stat": "max_hp", "pct": false, "tag": "HP",
		"slots": {"armor": ["paladin", "ranger", "mage"], "accessory": ["paladin", "ranger", "mage"]},
		"rolls": [[8, 14], [14, 22], [22, 32], [32, 45]]},
	"plated": {"label": "PLATED", "stat": "armor", "pct": false, "tag": "ARM",
		"slots": {"weapon": ["paladin"], "armor": ["paladin", "ranger", "mage"], "accessory": ["paladin", "ranger", "mage"]},
		"rolls": [[4, 7], [7, 11], [11, 16], [16, 22]]},
	"warded": {"label": "WARDED", "stat": "mres", "pct": false, "tag": "MR",
		"slots": {"armor": ["paladin", "ranger", "mage"], "accessory": ["paladin", "ranger", "mage"]},
		"rolls": [[4, 7], [7, 11], [11, 16], [16, 22]]},
	"swift": {"label": "SWIFT", "stat": "attack_speed_pct", "pct": true, "tag": "SPD",
		"slots": {"weapon": ["paladin", "ranger", "mage"], "accessory": ["paladin", "ranger", "mage"]},
		"rolls": [[3, 5], [5, 8], [7, 11], [10, 14]]},
	"deadly": {"label": "DEADLY", "stat": "crit_add", "pct": true, "tag": "CR",
		"slots": {"weapon": ["paladin", "ranger", "mage"], "accessory": ["paladin", "ranger", "mage"]},
		"rolls": [[2, 3], [3, 5], [4, 7], [6, 9]]},
	"brutal": {"label": "BRUTAL", "stat": "crit_dmg_add", "pct": true, "tag": "CD",
		"slots": {"weapon": ["paladin", "ranger", "mage"], "accessory": ["paladin", "ranger", "mage"]},
		"rolls": [[4, 7], [7, 11], [10, 15], [14, 20]]},
	"piercing": {"label": "PIERCING", "stat": "armor_pen_pct", "pct": true, "tag": "AP",
		"slots": {"weapon": ["paladin", "ranger"], "accessory": ["paladin", "ranger"]},
		"rolls": [[3, 5], [5, 8], [7, 11], [10, 15]]},
	"runebreaker": {"label": "RUNEBREAKER", "stat": "magic_pen_pct", "pct": true, "tag": "MP",
		"slots": {"weapon": ["mage"], "accessory": ["mage"]},
		"rolls": [[3, 5], [5, 8], [7, 11], [10, 15]]}
}

const SIGNATURE_ORDER := ["sunder_edge", "executioner", "bulwark_resolve"]
const SIGNATURES := {
	"sunder_edge": {"label": "SUNDER EDGE", "summary": "+8% PEN VS DEF>40", "slots": ["weapon", "accessory"]},
	"executioner": {"label": "EXECUTIONER", "summary": "+10% DMG VS <35% HP", "slots": ["weapon", "accessory"]},
	"bulwark_resolve": {"label": "BULWARK RESOLVE", "summary": "-15% HELLFIRE DMG", "slots": ["armor", "accessory"]}
}

static func template_classes(template_id: String) -> Array:
	var allowed: Array = TEMPLATES.get(template_id, {}).get("allowed_classes", [])
	return ALL_CLASSES.duplicate() if allowed.is_empty() else allowed

static func affix_legal_for_template(affix_id: String, template_id: String) -> bool:
	if not AFFIXES.has(affix_id) or not TEMPLATES.has(template_id):
		return false
	var slot := str(TEMPLATES[template_id].get("slot", ""))
	var slot_classes: Variant = (AFFIXES[affix_id].slots as Dictionary).get(slot)
	if not slot_classes is Array:
		return false
	for cls: Variant in template_classes(template_id):
		if not (cls in slot_classes):
			return false
	return true

static func legal_affixes(template_id: String) -> Array[String]:
	var out: Array[String] = []
	for aid: String in AFFIX_ORDER:
		if affix_legal_for_template(aid, template_id):
			out.append(aid)
	return out

static func legal_signatures(template_id: String) -> Array[String]:
	var out: Array[String] = []
	var slot := str(TEMPLATES.get(template_id, {}).get("slot", ""))
	for sid: String in SIGNATURE_ORDER:
		if slot in SIGNATURES[sid].slots:
			out.append(sid)
	return out

static func affix_roll_range(affix_id: String, template_id: String) -> Array:
	var tier_idx := clampi(int(TEMPLATES.get(template_id, {}).get("tier", 1)), 1, 4) - 1
	return (AFFIXES[affix_id].rolls as Array)[tier_idx]

static func is_generated(item_rec: Dictionary) -> bool:
	return str(item_rec.get("origin", "curated")) == "generated"

static func format_affix(affix_id: String, value: float) -> String:
	if not AFFIXES.has(affix_id):
		return ""
	var a: Dictionary = AFFIXES[affix_id]
	if bool(a.pct):
		return "+%d%% %s" % [int(roundf(value * 100.0)), str(a.tag)]
	return "+%d %s" % [int(roundf(value)), str(a.tag)]

static func instance_signatures(item_rec: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var sig := str(item_rec.get("signature_effect", ""))
	if SIGNATURES.has(sig):
		out.append(sig)
	return out

static func has_extras(item_rec: Dictionary) -> bool:
	return not (item_rec.get("affixes", []) as Array).is_empty() or not str(item_rec.get("signature_effect", "")).is_empty()

static func instance_summary(item_rec: Dictionary, max_chars := 28) -> String:
	var tpl: Dictionary = TEMPLATES.get(str(item_rec.get("template_id", "")), {})
	if tpl.is_empty():
		return ""
	if not is_generated(item_rec) and int(item_rec.get("enhance_level", 0)) == 0:
		return str(tpl.get("summary", "")).left(max_chars)
	var st := instance_stats(item_rec)
	var parts: Array[String] = []
	for pair: Array in [["phys_atk", "ATK", false], ["magic_power", "MAG", false], ["max_hp", "HP", false], ["armor", "ARM", false], ["mres", "MR", false], ["attack_speed_pct", "SPD", true], ["crit_add", "CR", true], ["crit_dmg_add", "CD", true], ["armor_pen_pct", "AP", true], ["magic_pen_pct", "MP", true]]:
		var v := float(st.get(str(pair[0]), 0.0))
		if v == 0.0:
			continue
		if bool(pair[2]):
			parts.append("%d%%%s" % [int(roundf(v * 100.0)), str(pair[1])])
		else:
			parts.append("%d%s" % [int(roundf(v)), str(pair[1])])
	return " ".join(parts).left(max_chars)

static func valid_instance(item_rec: Dictionary) -> bool:
	## Authoritative structural validation of ONE item record (used by the save validator).
	var tid := str(item_rec.get("template_id", ""))
	if not TEMPLATES.has(tid):
		return false
	var rarity := str(item_rec.get("rarity", ""))
	var origin := str(item_rec.get("origin", "curated"))
	var affixes: Variant = item_rec.get("affixes", [])
	var sig := str(item_rec.get("signature_effect", ""))
	var rm := float(item_rec.get("roll_mult", 1.0))
	if not affixes is Array:
		return false
	if origin == "curated":
		return (affixes as Array).is_empty() and sig.is_empty() and absf(rm - 1.0) < 0.0005 and rarity != "unique"
	if origin != "generated":
		return false  # handcrafted/Unique items are not obtainable until F5
	if bool(TEMPLATES[tid].get("starter", false)) or rarity not in GENERATABLE_RARITIES:
		return false
	var rules: Dictionary = RARITY_RULES[rarity]
	var band: Array = rules.band
	if rm < float(band[0]) - 0.0006 or rm > float(band[1]) + 0.0006:
		return false
	if (affixes as Array).size() != int(rules.affixes):
		return false
	var seen: Dictionary = {}
	for a_v: Variant in affixes:
		if not a_v is Dictionary:
			return false
		var aid := str(a_v.get("id", ""))
		if seen.has(aid) or not affix_legal_for_template(aid, tid):
			return false
		seen[aid] = true
		var spec: Dictionary = AFFIXES[aid]
		var rng_r: Array = affix_roll_range(aid, tid)
		var raw := float(a_v.get("value", -1.0))
		var whole := raw * 100.0 if bool(spec.pct) else raw
		if absf(whole - roundf(whole)) > 0.001 or whole < float(rng_r[0]) - 0.001 or whole > float(rng_r[1]) + 0.001:
			return false
	if bool(rules.signature):
		return SIGNATURES.has(sig) and sig in legal_signatures(tid)
	return sig.is_empty()

const ENHANCE_CAP := {"normal": 3, "rare": 5, "epic": 7, "legendary": 9}
const ENHANCE_WOOD := [0, 0, 1, 1, 2, 2, 3, 3, 4]
const ENHANCE_STONE := [0, 0, 0, 1, 1, 2, 2, 3, 3]
const RECIPE_COSTS := {
	"weapon": [[45, 4, 2], [100, 6, 3]],
	"armor": [[65, 4, 3], [145, 6, 5]],
	"accessory": [[55, 2, 2], [120, 4, 4]]
}

static func recipe_cost(tid: String) -> Dictionary:
	if tid not in SHOP_ORDER:
		return {}
	var tpl := template(tid)
	var amounts: Array = RECIPE_COSTS[tpl.slot][int(tpl.tier) - 1]
	return {"gold": amounts[0], "wood": amounts[1], "stone": amounts[2]}

static func enhance_cost(tier: int, target: int) -> Dictionary:
	if target < 1 or target > 9 or tier < 1 or tier > 4:
		return {}
	return {"gold": tier * (12 + 6 * target), "wood": ENHANCE_WOOD[target - 1], "stone": ENHANCE_STONE[target - 1]}

static func enhancement_track(tid: String) -> Dictionary:
	var tpl := template(tid)
	match tpl.slot:
		"weapon":
			return {"magic_power" if "mage" in tpl.allowed_classes else "phys_atk": 2}
		"armor":
			return {"mres" if "mage" in tpl.allowed_classes else "armor": 3}
	if tid == "sunder_seal":
		return {"phys_atk": 1}
	if tid == "arcane_prism_amulet":
		return {"magic_power": 1}
	return {"max_hp": 3}

static func instance_stats(item_rec: Dictionary) -> Dictionary:
	var tpl: Dictionary = TEMPLATES.get(str(item_rec.get("template_id", "")), {})
	if tpl.is_empty():
		return {}
	var rm := clampf(float(item_rec.get("roll_mult", 1.0)), 0.5, 2.0)
	var out: Dictionary = {}
	var base: Dictionary = tpl.get("stats", {})
	for k: Variant in base:
		var key := str(k)
		if key in FLAT_KEYS:
			out[key] = int(roundf(float(base[k]) * rm))
		else:
			out[key] = base[k]
	for a_v: Variant in item_rec.get("affixes", []):
		if not a_v is Dictionary:
			continue
		var aid := str(a_v.get("id", ""))
		if not AFFIXES.has(aid):
			continue
		var spec: Dictionary = AFFIXES[aid]
		var stat := str(spec.stat)
		if bool(spec.pct):
			out[stat] = float(out.get(stat, 0.0)) + float(a_v.get("value", 0.0))
		else:
			out[stat] = int(out.get(stat, 0)) + int(roundf(float(a_v.get("value", 0.0))))
	var level := int(item_rec.get("enhance_level", 0))
	if level > 0:
		var track := enhancement_track(str(tpl.id))
		for key in track:
			out[key] = int(out.get(key, 0)) + level * int(track[key])
	return out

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
