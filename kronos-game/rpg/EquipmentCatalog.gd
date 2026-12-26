extends RefCounted
## Authoritative M3-F (Phase F2) Equipment Catalog & Instance Helpers.
## Defines the approved 3-slot (weapon, armor, accessory) F2 catalog:
##  - 3 protected T0 Starter Armors (exact 0-delta replacement of F1_TEMP_ARMOR_BRIDGE)
##  - 6 T1/T2 Weapons (including preserved legacy prototypes Sunforged Mace, Whisperwood Bow, Azure Focus Staff)
##  - 6 T1/T2 Armors (driving live 6-layer paper-doll armor/head/back tiers in heroes.png)
##  - 6 T1/T2 Accessories (Bulwark Crest explicitly usable by all trained classes)
## Zero new texture atlases — reuses heroes.png layers & icons.png icons.

const STASH_CAPACITY := 36
const SLOTS := ["weapon", "armor", "accessory", "head", "gloves", "boots", "cape"]
const ARMOR_SLOTS := ["armor", "head", "gloves", "boots", "cape"]
const SLOT_LABELS := {
	"weapon": "WPN", "armor": "BODY", "accessory": "ACC",
	"head": "HEAD", "gloves": "GLV", "boots": "BOOT", "cape": "CAPE"
}
# T2 front-loads part of the original five-piece budget into permanent shop gear.
# Set IDs follow visual tiers. Catalog tier 1 = T2 armor, tier 2 = T3 armor.
const SET_BONUSES := {
	"dragoon_t2": {"label":"GALE","bonus_name":"GALE LINE (5/5)","summary":"+5ATK +5ARM","stats":{"phys_atk":5,"armor":5},"signature":""},
	"dragoon_t3": {"label":"SOLAR","bonus_name":"SOLAR LINE (5/5)","summary":"+9ATK +16ARM +10MR","stats":{"phys_atk":9,"armor":16,"mres":10},"signature":""},
	"paladin_t2": {"label": "KNIGHTS PLATE", "bonus_name": "TEMPLAR VOW (5/5)", "summary": "+6ARM", "stats": {"armor": 6}, "signature": ""},
	"paladin_t3": {"label": "RADIANT BASTION", "bonus_name": "AEGIS SOVEREIGN (5/5)", "summary": "+35ARM +20MR +50HP BULWARK", "stats": {"armor": 35, "mres": 20, "max_hp": 50}, "signature": "bulwark_resolve"},
	"ranger_t2": {"label": "WOODLAND BRIG", "bonus_name": "GALEHUNTER (5/5)", "summary": "+4%SPD +4%CRIT", "stats": {"attack_speed_pct": 0.04, "crit_add": 0.04}, "signature": ""},
	"ranger_t3": {"label": "SHADOWSTALKER", "bonus_name": "VOID VOLLEYS (5/5)", "summary": "+12%AP +25%CDMG +8%SPD SUNDER", "stats": {"armor_pen_pct": 0.12, "crit_dmg_add": 0.25, "attack_speed_pct": 0.08}, "signature": "sunder_edge"},
	"mage_t2": {"label": "ARCANE WEAVE", "bonus_name": "LEYLINE FOCUS (5/5)", "summary": "+5MAG +5%MPEN", "stats": {"magic_power": 5, "magic_pen_pct": 0.05}, "signature": ""},
	"mage_t3": {"label": "ASTRAL SAGE", "bonus_name": "ARCHMAGE HALO (5/5)", "summary": "+18MAG +12%CRIT +20%CDMG", "stats": {"magic_power": 18, "crit_add": 0.12, "crit_dmg_add": 0.20}, "signature": "sunder_edge"},
	"assassin_t2": {"label": "DUSKSTALKER", "bonus_name": "CRIMSON EXEC (5/5)", "summary": "+6ATK +5%CR EXEC", "stats": {"phys_atk": 6, "crit_add": 0.05}, "signature": "executioner"},
	"assassin_t3": {"label": "ECLIPSE PHANTOM", "bonus_name": "SHADOWBLINK (5/5)", "summary": "+12ATK +15%SPD +25%CDMG", "stats": {"phys_atk": 12, "attack_speed_pct": 0.15, "crit_dmg_add": 0.25}, "signature": "executioner"}
}
# Three matching slots unlock one stat. Five replace it with the original full set.
const PARTIAL_SETS := {
	"dragoon_t2": {"stats":{"armor":3},"summary":"+3 ARM"},
	"dragoon_t3": {"stats":{"armor":8},"summary":"+8 ARM"},
	"paladin_t2": {"stats": {"armor": 2}, "summary": "+2 ARM"},
	"paladin_t3": {"stats": {"armor": 10}, "summary": "+10 ARM"},
	"ranger_t2": {"stats": {"attack_speed_pct": 0.02}, "summary": "+2% SPD"},
	"ranger_t3": {"stats": {"attack_speed_pct": 0.04}, "summary": "+4% SPD"},
	"mage_t2": {"stats": {"magic_power": 2}, "summary": "+2 MAG"},
	"mage_t3": {"stats": {"magic_power": 6}, "summary": "+6 MAG"},
	"assassin_t2": {"stats": {"phys_atk": 2}, "summary": "+2 ATK"},
	"assassin_t3": {"stats": {"phys_atk": 4}, "summary": "+4 ATK"}
}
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
	"dragoon": "starter_lancer_mail",
	"paladin": "starter_iron_hauberk",
	"ranger": "starter_leather_jerkin",
	"mage": "starter_cloth_robe",
	"assassin": "starter_nightweave_tunic"
}

const SHOP_ORDER := [
	# Weapons (T1 permanent -> T2 Rare prototypes)
	"vanguard_warblade", "sunforged_mace",
	"hunters_recurve", "whisperwood_bow",
	"runic_ash_staff", "azure_focus_staff",
	"crimson_kris", "eclipse_fang",
	# Armor (T1 permanent -> T2 Town Hall)
	"knights_plate_mail", "radiant_bastion_plate",
	"woodland_brigandine", "shadowstalker_coat",
	"arcane_weave_vestment", "astral_sage_mantle",
	"duskstalker_vest", "eclipse_phantom_shroud",
	# Accessories (T1 permanent -> T2 Town Hall)
	"iron_signet_ring", "hawkeye_charm", "gale_feather_brooch",
	"sunder_seal", "arcane_prism_amulet", "bulwark_crest",
	"gale_halberd", "solar_lance", "gale_plate", "solar_plate"
]

const MODULAR_ARMOR_ORDER := [
	# Paladin Modular Armor (Head, Gloves, Boots, Cape — T1 & T2)
	"knights_helm", "knights_gauntlets", "knights_greaves", "knights_banner_cape",
	"bastion_crown", "bastion_gauntlets", "bastion_sabatons", "royal_mantle_cape",
	# Ranger Modular Armor
	"woodland_hood", "woodland_bracers", "woodland_striders", "leaf_cloak_cape",
	"shadowstalker_mask", "shadowstalker_gloves", "shadowstalker_boots", "shadow_mantle_cape",
	# Mage Modular Armor
	"arcane_hat", "arcane_cuffs", "arcane_slippers", "arcane_stole_cape",
	"astral_diadem", "astral_gloves", "astral_boots", "sage_cloak_cape",
	# Assassin Modular Armor
	"dusk_cowl", "dusk_wraps", "dusk_greaves", "dusk_shroud_cape",
	"eclipse_visage", "eclipse_claws", "eclipse_greaves", "eclipse_veil_cape",
	"gale_helm", "gale_grips", "gale_boots", "gale_pennon", "solar_helm", "solar_grips", "solar_boots", "drake_mantle"
]

const TEMPLATES := {
	"gale_halberd": {"id": "gale_halberd", "name": "GALE HALBERD", "short": "GALE HALBERD", "slot": "weapon", "tier": 1, "rarity": "normal", "price": 80, "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["dragoon"], "stats": {"phys_atk": 6}, "paperdoll": {"weapon": "gale_halberd", "offhand": ""}, "icon": "sword", "summary": "+6ATK"},
	"solar_lance": {"id": "solar_lance", "name": "SOLAR LANCE", "short": "SOLAR LANCE", "slot": "weapon", "tier": 2, "rarity": "rare", "price": 450, "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": false, "allowed_classes": ["dragoon"], "stats": {"phys_atk": 13}, "paperdoll": {"weapon": "solar_lance", "offhand": ""}, "icon": "sword", "summary": "+13ATK"},
	"gale_plate": {"id": "gale_plate", "name": "GALE PLATE", "short": "GALE PLATE", "slot": "armor", "tier": 1, "rarity": "normal", "price": 115, "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["dragoon"], "stats": {"max_hp": 28, "armor": 19, "mres": 12}, "paperdoll": {"armor": "dragoon_t2", "head": "dragoon_t2", "back": "gale_pennon"}, "icon": "shield", "summary": "+28HP +19ARM +12MR", "set_id": "dragoon_t2"},
	"gale_helm": {"id": "gale_helm", "name": "GALE HELM", "short": "GALE HELM", "slot": "head", "tier": 1, "rarity": "normal", "price": 72, "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["dragoon"], "stats": {"max_hp": 14, "armor": 12, "mres": 8}, "paperdoll": {"head": "dragoon_t2"}, "icon": "shield", "summary": "+14HP +12ARM +8MR", "set_id": "dragoon_t2"},
	"gale_grips": {"id": "gale_grips", "name": "GALE GRIPS", "short": "GALE GRIPS", "slot": "gloves", "tier": 1, "rarity": "normal", "price": 70, "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["dragoon"], "stats": {"armor": 9, "phys_atk": 3}, "paperdoll": {"gloves": "dragoon_t2"}, "icon": "shield", "summary": "+9ARM +3ATK", "set_id": "dragoon_t2"},
	"gale_boots": {"id": "gale_boots", "name": "GALE BOOTS", "short": "GALE BOOTS", "slot": "boots", "tier": 1, "rarity": "normal", "price": 70, "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["dragoon"], "stats": {"max_hp": 10, "armor": 10, "mres": 6}, "paperdoll": {"boots": "dragoon_t2"}, "icon": "shield", "summary": "+10HP +10ARM +6MR", "set_id": "dragoon_t2"},
	"gale_pennon": {"id": "gale_pennon", "name": "GALE PENNON", "short": "GALE PENNON", "slot": "cape", "tier": 1, "rarity": "normal", "price": 78, "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["dragoon"], "stats": {"max_hp": 12, "armor": 6, "mres": 10}, "paperdoll": {"back": "gale_pennon"}, "icon": "shield", "summary": "+12HP +6ARM +10MR", "set_id": "dragoon_t2"},
	"solar_plate": {"id": "solar_plate", "name": "SOLAR PLATE", "short": "SOLAR PLATE", "slot": "armor", "tier": 2, "rarity": "rare", "price": 880, "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["dragoon"], "stats": {"max_hp": 42, "armor": 28, "mres": 19}, "paperdoll": {"armor": "dragoon_t3", "head": "dragoon_t3", "back": "drake_mantle"}, "icon": "shield", "summary": "+42HP +28ARM +19MR", "set_id": "dragoon_t3"},
	"solar_helm": {"id": "solar_helm", "name": "SOLAR HELM", "short": "SOLAR HELM", "slot": "head", "tier": 2, "rarity": "rare", "price": 740, "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["dragoon"], "stats": {"max_hp": 20, "armor": 17, "mres": 12}, "paperdoll": {"head": "dragoon_t3"}, "icon": "shield", "summary": "+20HP +17ARM +12MR", "set_id": "dragoon_t3"},
	"solar_grips": {"id": "solar_grips", "name": "SOLAR GRIPS", "short": "SOLAR GRIPS", "slot": "gloves", "tier": 2, "rarity": "rare", "price": 710, "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["dragoon"], "stats": {"armor": 14, "phys_atk": 6}, "paperdoll": {"gloves": "dragoon_t3"}, "icon": "shield", "summary": "+14ARM +6ATK", "set_id": "dragoon_t3"},
	"solar_boots": {"id": "solar_boots", "name": "SOLAR BOOTS", "short": "SOLAR BOOTS", "slot": "boots", "tier": 2, "rarity": "rare", "price": 710, "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["dragoon"], "stats": {"max_hp": 16, "armor": 15, "mres": 10}, "paperdoll": {"boots": "dragoon_t3"}, "icon": "shield", "summary": "+16HP +15ARM +10MR", "set_id": "dragoon_t3"},
	"drake_mantle": {"id": "drake_mantle", "name": "DRAKE MANTLE", "short": "DRAKE MANTLE", "slot": "cape", "tier": 2, "rarity": "rare", "price": 840, "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["dragoon"], "stats": {"max_hp": 20, "armor": 10, "mres": 16}, "paperdoll": {"back": "drake_mantle"}, "icon": "shield", "summary": "+20HP +10ARM +16MR", "set_id": "dragoon_t3"},
	"starter_lancer_mail": {"id": "starter_lancer_mail", "name": "LANCER MAIL", "short": "LANCER MAIL", "slot": "armor", "tier": 0, "rarity": "normal", "price": 0, "starter": true, "protected": true, "shop": false, "permanent_shop": false, "requires_town_hall": false, "allowed_classes": ["dragoon"], "stats": {"armor": 13, "mres": 9}, "paperdoll": {"armor": "dragoon_t1", "head": "dragoon_t1", "back": "lancer_sash"}, "icon": "shield", "summary": "+13ARM +9MR"},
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
	"starter_nightweave_tunic": {
		"id": "starter_nightweave_tunic", "name": "NIGHTWEAVE TUNIC", "short": "NIGHT TUNIC",
		"slot": "armor", "tier": 0, "rarity": "normal", "price": 0,
		"starter": true, "protected": true, "shop": false, "permanent_shop": false, "requires_town_hall": false,
		"allowed_classes": ["assassin"],
		"stats": {"armor": 10, "mres": 10},
		"paperdoll": {"armor": "assassin_t1", "head": "assassin_t1", "back": "assassin_scarf"},
		"icon": "shield", "summary": "+10 ARM +10 MRES"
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
		"slot": "weapon", "tier": 2, "rarity": "rare", "price": 450,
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
		"slot": "weapon", "tier": 2, "rarity": "rare", "price": 450,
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
		"slot": "weapon", "tier": 2, "rarity": "rare", "price": 450,
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": false,
		"allowed_classes": ["mage"],
		"stats": {"magic_power": 10, "magic_pen_pct": 0.10},
		"paperdoll": {"weapon": "astral_staff", "offhand": "floating_tome"},
		"icon": "star", "summary": "+10 MAG 10%MPEN"
	},
	"crimson_kris": {
		"id": "crimson_kris", "name": "CRIMSON KRIS TWINS", "short": "CRIMSON KRIS",
		"slot": "weapon", "tier": 1, "rarity": "normal", "price": 80,
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["assassin"],
		"stats": {"phys_atk": 5, "attack_speed_pct": 0.12, "crit_add": 0.06},
		"paperdoll": {"weapon": "crimson_kris", "offhand": "crimson_offhand"},
		"icon": "sword", "summary": "+5 ATK +12%SPD +6%CR"
	},
	"eclipse_fang": {
		"id": "eclipse_fang", "name": "ECLIPSE TWIN FANGS", "short": "ECLIPSE FANG",
		"slot": "weapon", "tier": 2, "rarity": "rare", "price": 450,
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": false,
		"allowed_classes": ["assassin"],
		"stats": {"phys_atk": 8, "attack_speed_pct": 0.18, "armor_pen_pct": 0.12},
		"paperdoll": {"weapon": "eclipse_fang", "offhand": "eclipse_offhand"},
		"icon": "sword", "summary": "+8 ATK +18%SPD 12%APEN"
	},

	# =========================================================================
	# ARMOR (T1 Permanent Shop + T2 Town Hall Unlock — Drives Paper-Doll Layers)
	# =========================================================================
	"knights_plate_mail": {
		"id": "knights_plate_mail", "name": "KNIGHTS PLATE MAIL", "short": "KNIGHT PLATE",
		"slot": "armor", "tier": 1, "rarity": "normal", "price": 120, "set_id": "paladin_t2",
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["paladin"],
		"stats": {"max_hp": 45, "armor": 52, "mres": 32},
		"paperdoll": {"armor": "paladin_t2", "head": "paladin_t2", "back": "knights_banner"},
		"icon": "shield", "summary": "+45HP +52ARM +32MR"
	},
	"radiant_bastion_plate": {
		"id": "radiant_bastion_plate", "name": "RADIANT BASTION PLATE", "short": "BASTION PLT",
		"slot": "armor", "tier": 2, "rarity": "rare", "price": 960, "set_id": "paladin_t3",
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true,
		"allowed_classes": ["paladin"],
		"stats": {"max_hp": 55, "armor": 62, "mres": 36},
		"paperdoll": {"armor": "paladin_t3", "head": "paladin_t3", "back": "royal_mantle"},
		"icon": "shield", "summary": "+55HP +62ARM +36MR"
	},
	"woodland_brigandine": {
		"id": "woodland_brigandine", "name": "WOODLAND BRIGANDINE", "short": "WOOD BRIG",
		"slot": "armor", "tier": 1, "rarity": "normal", "price": 110, "set_id": "ranger_t2",
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["ranger"],
		"stats": {"max_hp": 15, "armor": 22, "mres": 16, "attack_speed_pct": 0.02, "crit_add": 0.04},
		"paperdoll": {"armor": "ranger_t2", "head": "ranger_t2", "back": "leaf_cloak"},
		"icon": "shield", "summary": "15HP 22ARM 16MR 2%SP 4%CR"
	},
	"shadowstalker_coat": {
		"id": "shadowstalker_coat", "name": "SHADOWSTALKER COAT", "short": "SHADOW COAT",
		"slot": "armor", "tier": 2, "rarity": "rare", "price": 880, "set_id": "ranger_t3",
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true,
		"allowed_classes": ["ranger"],
		"stats": {"max_hp": 32, "armor": 34, "mres": 24, "attack_speed_pct": 0.05},
		"paperdoll": {"armor": "ranger_t3", "head": "ranger_t3", "back": "shadow_mantle"},
		"icon": "shield", "summary": "+32HP +34ARM +5%SPD"
	},
	"arcane_weave_vestment": {
		"id": "arcane_weave_vestment", "name": "ARCANE WEAVE VESTMENT", "short": "ARCANE VEST",
		"slot": "armor", "tier": 1, "rarity": "normal", "price": 110, "set_id": "mage_t2",
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["mage"],
		"stats": {"max_hp": 14, "armor": 18, "mres": 28, "magic_pen_pct": 0.04},
		"paperdoll": {"armor": "mage_t2", "head": "mage_t2", "back": "arcane_stole"},
		"icon": "shield", "summary": "14HP 18ARM 28MR 4%MPEN"
	},
	"astral_sage_mantle": {
		"id": "astral_sage_mantle", "name": "ASTRAL SAGE MANTLE", "short": "SAGE MANTLE",
		"slot": "armor", "tier": 2, "rarity": "rare", "price": 880, "set_id": "mage_t3",
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true,
		"allowed_classes": ["mage"],
		"stats": {"max_hp": 28, "armor": 26, "mres": 42, "magic_pen_pct": 0.04},
		"paperdoll": {"armor": "mage_t3", "head": "mage_t3", "back": "sage_cloak"},
		"icon": "shield", "summary": "+28HP +42MR 4%MPEN"
	},
	"duskstalker_vest": {
		"id": "duskstalker_vest", "name": "DUSKSTALKER VEST", "short": "DUSK VEST",
		"slot": "armor", "tier": 1, "rarity": "normal", "price": 110, "set_id": "assassin_t2",
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["assassin"],
		"stats": {"max_hp": 16, "armor": 20, "mres": 16, "crit_add": 0.04},
		"paperdoll": {"armor": "assassin_t2", "head": "assassin_t2", "back": "dusk_shroud"},
		"icon": "shield", "summary": "+16HP +20ARM +4%CR"
	},
	"eclipse_phantom_shroud": {
		"id": "eclipse_phantom_shroud", "name": "ECLIPSE PHANTOM SHROUD", "short": "ECLIPSE SHRD",
		"slot": "armor", "tier": 2, "rarity": "rare", "price": 880, "set_id": "assassin_t3",
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true,
		"allowed_classes": ["assassin"],
		"stats": {"max_hp": 30, "armor": 30, "mres": 24, "attack_speed_pct": 0.08},
		"paperdoll": {"armor": "assassin_t3", "head": "assassin_t3", "back": "eclipse_veil"},
		"icon": "shield", "summary": "+30HP +30ARM +8%SPD"
	},

	# =========================================================================
	# ACCESSORIES (T1 Permanent Shop + T2 Town Hall; Bulwark Crest = All Trained)
	# =========================================================================
	"iron_signet_ring": {
		"id": "iron_signet_ring", "name": "IRON SIGNET RING", "short": "IRON RING",
		"slot": "accessory", "tier": 1, "rarity": "normal", "price": 90,
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["paladin", "ranger", "mage", "assassin", "dragoon"],
		"stats": {"max_hp": 18, "armor": 8, "mres": 8},
		"paperdoll": {},
		"icon": "star", "summary": "+18HP +8ARM +8MR"
	},
	"hawkeye_charm": {
		"id": "hawkeye_charm", "name": "HAWK EYE CHARM", "short": "HAWK CHARM",
		"slot": "accessory", "tier": 1, "rarity": "normal", "price": 100,
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["paladin", "ranger", "mage", "assassin", "dragoon"],
		"stats": {"crit_add": 0.05, "crit_dmg_add": 0.10},
		"paperdoll": {},
		"icon": "star", "summary": "+5%CRIT +10%CDMG"
	},
	"gale_feather_brooch": {
		"id": "gale_feather_brooch", "name": "GALE FEATHER BROOCH", "short": "GALE BROOCH",
		"slot": "accessory", "tier": 1, "rarity": "normal", "price": 100,
		"starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false,
		"allowed_classes": ["paladin", "ranger", "mage", "assassin", "dragoon"],
		"stats": {"attack_speed_pct": 0.10},
		"paperdoll": {},
		"icon": "star", "summary": "+10% ASPD"
	},
	"sunder_seal": {
		"id": "sunder_seal", "name": "SUNDER SEAL", "short": "SUNDER SEAL",
		"slot": "accessory", "tier": 2, "rarity": "rare", "price": 190,
		"starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true,
		"allowed_classes": ["paladin", "ranger", "assassin", "dragoon"],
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
		"allowed_classes": ["paladin", "ranger", "mage", "assassin", "dragoon"],
		"stats": {"max_hp": 40, "armor": 20, "mres": 14},
		"paperdoll": {},
		"icon": "shield", "summary": "+40HP +20ARM +14MR"
	},

	# =========================================================================
	# MODULAR ARMOR PIECES (HEAD / GLOVES / BOOTS / CAPE — PACK 3.1a + 5/5 SETS)
	# =========================================================================
	# Paladin T1 & T2
	"knights_helm": {"id": "knights_helm", "name": "KNIGHTS PLUMED HELM", "short": "KNIGHT HELM", "slot": "head", "tier": 1, "rarity": "normal", "price": 75, "set_id": "paladin_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["paladin"], "stats": {"max_hp": 18, "armor": 16, "mres": 10}, "paperdoll": {"head": "paladin_t2"}, "icon": "shield", "summary": "+18HP +16ARM +10MR"},
	"knights_gauntlets": {"id": "knights_gauntlets", "name": "KNIGHTS GAUNTLETS", "short": "KNIGHT GLV", "slot": "gloves", "tier": 1, "rarity": "normal", "price": 70, "set_id": "paladin_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["paladin"], "stats": {"phys_atk": 2, "armor": 12}, "paperdoll": {"gloves": "paladin_t2"}, "icon": "shield", "summary": "+2ATK +12ARM"},
	"knights_greaves": {"id": "knights_greaves", "name": "KNIGHTS SABATONS", "short": "KNIGHT BOOT", "slot": "boots", "tier": 1, "rarity": "normal", "price": 70, "set_id": "paladin_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["paladin"], "stats": {"max_hp": 14, "armor": 14, "mres": 8}, "paperdoll": {"boots": "paladin_t2"}, "icon": "shield", "summary": "+14HP +14ARM +8MR"},
	"knights_banner_cape": {"id": "knights_banner_cape", "name": "KNIGHTS BANNER CAPE", "short": "KNIGHT CAPE", "slot": "cape", "tier": 1, "rarity": "normal", "price": 80, "set_id": "paladin_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["paladin"], "stats": {"max_hp": 17, "mres": 12, "armor": 10}, "paperdoll": {"back": "knights_banner"}, "icon": "shield", "summary": "+17HP +10ARM +12MR"},
	"bastion_crown": {"id": "bastion_crown", "name": "BASTION SOVEREIGN HELM", "short": "BASTION HLM", "slot": "head", "tier": 2, "rarity": "rare", "price": 750, "set_id": "paladin_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["paladin"], "stats": {"max_hp": 24, "armor": 22, "mres": 14}, "paperdoll": {"head": "paladin_t3"}, "icon": "shield", "summary": "+24HP +22ARM +14MR"},
	"bastion_gauntlets": {"id": "bastion_gauntlets", "name": "BASTION WAR GAUNTLETS", "short": "BASTION GLV", "slot": "gloves", "tier": 2, "rarity": "rare", "price": 700, "set_id": "paladin_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["paladin"], "stats": {"phys_atk": 4, "armor": 18, "mres": 10}, "paperdoll": {"gloves": "paladin_t3"}, "icon": "shield", "summary": "+4ATK +18ARM +10MR"},
	"bastion_sabatons": {"id": "bastion_sabatons", "name": "BASTION SABATONS", "short": "BASTION BT", "slot": "boots", "tier": 2, "rarity": "rare", "price": 700, "set_id": "paladin_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["paladin"], "stats": {"max_hp": 18, "armor": 20, "mres": 12}, "paperdoll": {"boots": "paladin_t3"}, "icon": "shield", "summary": "+18HP +20ARM +12MR"},
	"royal_mantle_cape": {"id": "royal_mantle_cape", "name": "ROYAL ERMINE MANTLE", "short": "ROYAL CAPE", "slot": "cape", "tier": 2, "rarity": "rare", "price": 800, "set_id": "paladin_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["paladin"], "stats": {"max_hp": 26, "armor": 14, "mres": 18}, "paperdoll": {"back": "royal_mantle"}, "icon": "shield", "summary": "+26HP +14ARM +18MR"},

	# Ranger T1 & T2
	"woodland_hood": {"id": "woodland_hood", "name": "WOODLAND FEATHER HOOD", "short": "WOOD HOOD", "slot": "head", "tier": 1, "rarity": "normal", "price": 70, "set_id": "ranger_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["ranger"], "stats": {"max_hp": 10, "armor": 10, "crit_add": 0.05}, "paperdoll": {"head": "ranger_t2"}, "icon": "shield", "summary": "+10HP +10ARM +5%CR"},
	"woodland_bracers": {"id": "woodland_bracers", "name": "WOODLAND ARCHER BRACERS", "short": "WOOD GLV", "slot": "gloves", "tier": 1, "rarity": "normal", "price": 68, "set_id": "ranger_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["ranger"], "stats": {"phys_atk": 2, "attack_speed_pct": 0.07}, "paperdoll": {"gloves": "ranger_t2"}, "icon": "shield", "summary": "+2ATK +7%SPD"},
	"woodland_striders": {"id": "woodland_striders", "name": "WOODLAND STRIDERS", "short": "WOOD BOOT", "slot": "boots", "tier": 1, "rarity": "normal", "price": 68, "set_id": "ranger_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["ranger"], "stats": {"armor": 10, "mres": 8, "attack_speed_pct": 0.06}, "paperdoll": {"boots": "ranger_t2"}, "icon": "shield", "summary": "+10ARM +8MR +6%SPD"},
	"leaf_cloak_cape": {"id": "leaf_cloak_cape", "name": "SILVERLEAF CLOAK", "short": "LEAF CAPE", "slot": "cape", "tier": 1, "rarity": "normal", "price": 75, "set_id": "ranger_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["ranger"], "stats": {"max_hp": 12, "mres": 12, "crit_add": 0.02}, "paperdoll": {"back": "leaf_cloak"}, "icon": "shield", "summary": "+12HP +12MR +2%CR"},
	"shadowstalker_mask": {"id": "shadowstalker_mask", "name": "SHADOWSTALKER MASK", "short": "SHADOW MSK", "slot": "head", "tier": 2, "rarity": "rare", "price": 700, "set_id": "ranger_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["ranger"], "stats": {"max_hp": 18, "armor": 14, "crit_add": 0.05}, "paperdoll": {"head": "ranger_t3"}, "icon": "shield", "summary": "+18HP +14ARM +5%CR"},
	"shadowstalker_gloves": {"id": "shadowstalker_gloves", "name": "SHADOWSTALKER GLOVES", "short": "SHADOW GLV", "slot": "gloves", "tier": 2, "rarity": "rare", "price": 675, "set_id": "ranger_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["ranger"], "stats": {"phys_atk": 4, "attack_speed_pct": 0.07, "armor_pen_pct": 0.04}, "paperdoll": {"gloves": "ranger_t3"}, "icon": "shield", "summary": "+4ATK +7%SPD 4%AP"},
	"shadowstalker_boots": {"id": "shadowstalker_boots", "name": "SHADOWSTALKER BOOTS", "short": "SHADOW BT", "slot": "boots", "tier": 2, "rarity": "rare", "price": 675, "set_id": "ranger_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["ranger"], "stats": {"armor": 15, "mres": 12, "attack_speed_pct": 0.06}, "paperdoll": {"boots": "ranger_t3"}, "icon": "shield", "summary": "+15ARM +12MR +6%SPD"},
	"shadow_mantle_cape": {"id": "shadow_mantle_cape", "name": "VOIDWALKER MANTLE", "short": "SHADOW CP", "slot": "cape", "tier": 2, "rarity": "rare", "price": 725, "set_id": "ranger_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["ranger"], "stats": {"max_hp": 20, "mres": 16, "crit_dmg_add": 0.10}, "paperdoll": {"back": "shadow_mantle"}, "icon": "shield", "summary": "+20HP +16MR +10%CD"},

	# Mage T1 & T2
	"arcane_hat": {"id": "arcane_hat", "name": "ARCANE RUNIC HAT", "short": "ARCANE HAT", "slot": "head", "tier": 1, "rarity": "normal", "price": 70, "set_id": "mage_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["mage"], "stats": {"magic_power": 6, "mres": 12}, "paperdoll": {"head": "mage_t2"}, "icon": "star", "summary": "+6MAG +12MR"},
	"arcane_cuffs": {"id": "arcane_cuffs", "name": "ARCANE RUNE CUFFS", "short": "ARCANE GLV", "slot": "gloves", "tier": 1, "rarity": "normal", "price": 68, "set_id": "mage_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["mage"], "stats": {"magic_power": 6, "attack_speed_pct": 0.04}, "paperdoll": {"gloves": "mage_t2"}, "icon": "star", "summary": "+6MAG +4%SPD"},
	"arcane_slippers": {"id": "arcane_slippers", "name": "ARCANE SILK SLIPPERS", "short": "ARCANE BT", "slot": "boots", "tier": 1, "rarity": "normal", "price": 68, "set_id": "mage_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["mage"], "stats": {"max_hp": 10, "armor": 8, "mres": 10}, "paperdoll": {"boots": "mage_t2"}, "icon": "shield", "summary": "+10HP +8ARM +10MR"},
	"arcane_stole_cape": {"id": "arcane_stole_cape", "name": "ARCANE STARLIT STOLE", "short": "ARCANE CP", "slot": "cape", "tier": 1, "rarity": "normal", "price": 75, "set_id": "mage_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["mage"], "stats": {"max_hp": 12, "mres": 14, "magic_pen_pct": 0.04}, "paperdoll": {"back": "arcane_stole"}, "icon": "star", "summary": "+12HP +14MR +4%MPEN"},
	"astral_diadem": {"id": "astral_diadem", "name": "ASTRAL SAGE DIADEM", "short": "ASTRAL HD", "slot": "head", "tier": 2, "rarity": "rare", "price": 700, "set_id": "mage_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["mage"], "stats": {"magic_power": 6, "mres": 18, "crit_add": 0.04}, "paperdoll": {"head": "mage_t3"}, "icon": "star", "summary": "+6MAG +18MR +4%CR"},
	"astral_gloves": {"id": "astral_gloves", "name": "ASTRAL RUNIC GLOVES", "short": "ASTRAL GLV", "slot": "gloves", "tier": 2, "rarity": "rare", "price": 675, "set_id": "mage_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["mage"], "stats": {"magic_power": 6, "magic_pen_pct": 0.05, "attack_speed_pct": 0.05}, "paperdoll": {"gloves": "mage_t3"}, "icon": "star", "summary": "+6MAG 5%MPEN +5%SPD"},
	"astral_boots": {"id": "astral_boots", "name": "ASTRAL SAGE BOOTS", "short": "ASTRAL BT", "slot": "boots", "tier": 2, "rarity": "rare", "price": 675, "set_id": "mage_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["mage"], "stats": {"max_hp": 16, "armor": 12, "mres": 16}, "paperdoll": {"boots": "mage_t3"}, "icon": "shield", "summary": "+16HP +12ARM +16MR"},
	"sage_cloak_cape": {"id": "sage_cloak_cape", "name": "ARCHMAGE HALO CLOAK", "short": "SAGE CAPE", "slot": "cape", "tier": 2, "rarity": "rare", "price": 750, "set_id": "mage_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["mage"], "stats": {"max_hp": 18, "mres": 20, "magic_power": 4}, "paperdoll": {"back": "sage_cloak"}, "icon": "star", "summary": "+18HP +4MAG +20MR"},

	# Assassin T1 & T2
	"dusk_cowl": {"id": "dusk_cowl", "name": "DUSKSTALKER COWL", "short": "DUSK COWL", "slot": "head", "tier": 1, "rarity": "normal", "price": 70, "set_id": "assassin_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["assassin"], "stats": {"max_hp": 10, "armor": 10, "crit_add": 0.06}, "paperdoll": {"head": "assassin_t2"}, "icon": "shield", "summary": "+10HP +10ARM +6%CR"},
	"dusk_wraps": {"id": "dusk_wraps", "name": "DUSKSTALKER WRAPS", "short": "DUSK GLV", "slot": "gloves", "tier": 1, "rarity": "normal", "price": 68, "set_id": "assassin_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["assassin"], "stats": {"phys_atk": 5, "attack_speed_pct": 0.05, "crit_add": 0.03}, "paperdoll": {"gloves": "assassin_t2"}, "icon": "sword", "summary": "+5ATK +5%SPD +3%CR"},
	"dusk_greaves": {"id": "dusk_greaves", "name": "DUSK SHIN GREAVES", "short": "DUSK BOOT", "slot": "boots", "tier": 1, "rarity": "normal", "price": 68, "set_id": "assassin_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["assassin"], "stats": {"armor": 10, "mres": 8, "attack_speed_pct": 0.05}, "paperdoll": {"boots": "assassin_t2"}, "icon": "shield", "summary": "+10ARM +8MR +5%SPD"},
	"dusk_shroud_cape": {"id": "dusk_shroud_cape", "name": "DUSK SHADOW SHROUD", "short": "DUSK CAPE", "slot": "cape", "tier": 1, "rarity": "normal", "price": 75, "set_id": "assassin_t2", "starter": false, "protected": false, "shop": true, "permanent_shop": true, "requires_town_hall": false, "allowed_classes": ["assassin"], "stats": {"max_hp": 12, "mres": 10, "crit_dmg_add": 0.08}, "paperdoll": {"back": "dusk_shroud"}, "icon": "shield", "summary": "+12HP +10MR +8%CD"},
	"eclipse_visage": {"id": "eclipse_visage", "name": "ECLIPSE PHANTOM VISAGE", "short": "ECLIPSE HD", "slot": "head", "tier": 2, "rarity": "rare", "price": 700, "set_id": "assassin_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["assassin"], "stats": {"max_hp": 18, "armor": 14, "crit_add": 0.06}, "paperdoll": {"head": "assassin_t3"}, "icon": "shield", "summary": "+18HP +14ARM +6%CR"},
	"eclipse_claws": {"id": "eclipse_claws", "name": "ECLIPSE REND CLAWS", "short": "ECLIPSE GLV", "slot": "gloves", "tier": 2, "rarity": "rare", "price": 675, "set_id": "assassin_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["assassin"], "stats": {"phys_atk": 5, "armor_pen_pct": 0.05, "crit_dmg_add": 0.10}, "paperdoll": {"gloves": "assassin_t3"}, "icon": "sword", "summary": "+5ATK 5%AP +10%CD"},
	"eclipse_greaves": {"id": "eclipse_greaves", "name": "ECLIPSE WIND GREAVES", "short": "ECLIPSE BT", "slot": "boots", "tier": 2, "rarity": "rare", "price": 675, "set_id": "assassin_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["assassin"], "stats": {"armor": 14, "mres": 12, "attack_speed_pct": 0.08}, "paperdoll": {"boots": "assassin_t3"}, "icon": "shield", "summary": "+14ARM +12MR +8%SPD"},
	"eclipse_veil_cape": {"id": "eclipse_veil_cape", "name": "ECLIPSE PHANTOM VEIL", "short": "ECLIPSE CP", "slot": "cape", "tier": 2, "rarity": "rare", "price": 725, "set_id": "assassin_t3", "starter": false, "protected": false, "shop": true, "permanent_shop": false, "requires_town_hall": true, "allowed_classes": ["assassin"], "stats": {"max_hp": 20, "mres": 16, "attack_speed_pct": 0.06}, "paperdoll": {"back": "eclipse_veil"}, "icon": "shield", "summary": "+20HP +16MR +6%SPD"}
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
const ALL_CLASSES := ["paladin", "ranger", "mage", "assassin", "dragoon"]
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
		"slots": {"weapon": ["paladin", "ranger", "assassin", "dragoon"], "gloves": ["paladin", "ranger", "assassin", "dragoon"], "accessory": ["paladin", "ranger", "assassin", "dragoon"]},
		"rolls": [[2, 3], [3, 5], [5, 7], [7, 10]]},
	"arcane": {"label": "ARCANE", "stat": "magic_power", "pct": false, "tag": "MAG",
		"slots": {"weapon": ["mage"], "gloves": ["mage"], "head": ["mage"], "accessory": ["mage"]},
		"rolls": [[2, 4], [4, 6], [6, 9], [9, 12]]},
	"sturdy": {"label": "STURDY", "stat": "max_hp", "pct": false, "tag": "HP",
		"slots": {"armor": ["paladin", "ranger", "mage", "assassin", "dragoon"], "head": ["paladin", "ranger", "mage", "assassin", "dragoon"], "gloves": ["paladin", "ranger", "mage", "assassin", "dragoon"], "boots": ["paladin", "ranger", "mage", "assassin", "dragoon"], "cape": ["paladin", "ranger", "mage", "assassin", "dragoon"], "accessory": ["paladin", "ranger", "mage", "assassin", "dragoon"]},
		"rolls": [[8, 14], [14, 22], [22, 32], [32, 45]]},
	"plated": {"label": "PLATED", "stat": "armor", "pct": false, "tag": "ARM",
		"slots": {"weapon": ["paladin"], "armor": ["paladin", "ranger", "mage", "assassin", "dragoon"], "head": ["paladin", "ranger", "mage", "assassin", "dragoon"], "gloves": ["paladin", "ranger", "mage", "assassin", "dragoon"], "boots": ["paladin", "ranger", "mage", "assassin", "dragoon"], "cape": ["paladin", "ranger", "mage", "assassin", "dragoon"], "accessory": ["paladin", "ranger", "mage", "assassin", "dragoon"]},
		"rolls": [[4, 7], [7, 11], [11, 16], [16, 22]]},
	"warded": {"label": "WARDED", "stat": "mres", "pct": false, "tag": "MR",
		"slots": {"armor": ["paladin", "ranger", "mage", "assassin", "dragoon"], "head": ["paladin", "ranger", "mage", "assassin", "dragoon"], "gloves": ["paladin", "ranger", "mage", "assassin", "dragoon"], "boots": ["paladin", "ranger", "mage", "assassin", "dragoon"], "cape": ["paladin", "ranger", "mage", "assassin", "dragoon"], "accessory": ["paladin", "ranger", "mage", "assassin", "dragoon"]},
		"rolls": [[4, 7], [7, 11], [11, 16], [16, 22]]},
	"swift": {"label": "SWIFT", "stat": "attack_speed_pct", "pct": true, "tag": "SPD",
		"slots": {"weapon": ["paladin", "ranger", "mage", "assassin", "dragoon"], "gloves": ["paladin", "ranger", "mage", "assassin", "dragoon"], "boots": ["paladin", "ranger", "mage", "assassin", "dragoon"], "accessory": ["paladin", "ranger", "mage", "assassin", "dragoon"]},
		"rolls": [[3, 5], [5, 8], [7, 11], [10, 14]]},
	"deadly": {"label": "DEADLY", "stat": "crit_add", "pct": true, "tag": "CR",
		"slots": {"weapon": ["paladin", "ranger", "mage", "assassin", "dragoon"], "head": ["paladin", "ranger", "mage", "assassin", "dragoon"], "gloves": ["paladin", "ranger", "mage", "assassin", "dragoon"], "accessory": ["paladin", "ranger", "mage", "assassin", "dragoon"]},
		"rolls": [[2, 3], [3, 5], [4, 7], [6, 9]]},
	"brutal": {"label": "BRUTAL", "stat": "crit_dmg_add", "pct": true, "tag": "CD",
		"slots": {"weapon": ["paladin", "ranger", "mage", "assassin", "dragoon"], "gloves": ["paladin", "ranger", "mage", "assassin", "dragoon"], "accessory": ["paladin", "ranger", "mage", "assassin", "dragoon"]},
		"rolls": [[4, 7], [7, 11], [10, 15], [14, 20]]},
	"piercing": {"label": "PIERCING", "stat": "armor_pen_pct", "pct": true, "tag": "AP",
		"slots": {"weapon": ["paladin", "ranger", "assassin", "dragoon"], "gloves": ["paladin", "ranger", "assassin", "dragoon"], "accessory": ["paladin", "ranger", "assassin", "dragoon"]},
		"rolls": [[3, 5], [5, 8], [7, 11], [10, 15]]},
	"runebreaker": {"label": "RUNEBREAKER", "stat": "magic_pen_pct", "pct": true, "tag": "MP",
		"slots": {"weapon": ["mage"], "head": ["mage"], "accessory": ["mage"]},
		"rolls": [[3, 5], [5, 8], [7, 11], [10, 15]]}
}

const SIGNATURE_ORDER := ["sunder_edge", "executioner", "bulwark_resolve"]
const SIGNATURES := {
	"sunder_edge": {"label": "SUNDER EDGE", "summary": "+8% PEN VS DEF>40", "slots": ["weapon", "gloves", "accessory"]},
	"executioner": {"label": "EXECUTIONER", "summary": "+10% DMG VS <35% HP", "slots": ["weapon", "gloves", "accessory"]},
	"bulwark_resolve": {"label": "BULWARK RESOLVE", "summary": "-15% HELLFIRE DMG", "slots": ["armor", "head", "boots", "cape", "accessory"]}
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
	if not affixes is Array or not is_finite(rm):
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
		if not (a_v.get("value") is float or a_v.get("value") is int):
			return false
		var raw := float(a_v.value)
		if not is_finite(raw):
			return false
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
	"weapon": [[45, 4, 2], [280, 6, 9]],
	"armor": [[65, 4, 3], [440, 8, 14]],
	"head": [[35, 2, 2], [390, 7, 12]],
	"gloves": [[30, 2, 1], [365, 6, 10]],
	"boots": [[30, 2, 1], [365, 6, 10]],
	"cape": [[35, 3, 1], [420, 8, 12]],
	"accessory": [[55, 2, 2], [120, 4, 4]]
}

static func all_craft_templates() -> Array[String]:
	var out: Array[String] = []
	for tid: String in SHOP_ORDER:
		out.append(tid)
	for tid: String in MODULAR_ARMOR_ORDER:
		out.append(tid)
	return out

static func recipe_cost(tid: String) -> Dictionary:
	if not (tid in SHOP_ORDER or tid in MODULAR_ARMOR_ORDER):
		return {}
	var tpl := template(tid)
	var amounts: Array = RECIPE_COSTS[tpl.slot][int(tpl.tier) - 1]
	return {"gold": amounts[0], "wood": amounts[1], "stone": amounts[2]}

static func enhance_cost(tier: int, target: int) -> Dictionary:
	if target < 1 or target > 9 or tier < 1 or tier > 4:
		return {}
	# Keep introductory enhancements affordable. Higher-tier upgrades
	# consume the stone surplus from balanced expeditions.
	var premium := target if tier >= 2 else 0
	return {"gold": tier * (12 + 6 * target) + 60 * premium,
		"wood": ENHANCE_WOOD[target - 1] + (premium >> 1),
		"stone": ENHANCE_STONE[target - 1] + premium}

static func enhancement_track(tid: String) -> Dictionary:
	var tpl := template(tid)
	match tpl.slot:
		"weapon":
			return {"magic_power" if "mage" in tpl.allowed_classes else "phys_atk": 2}
		"armor":
			return {"mres" if "mage" in tpl.allowed_classes else "armor": 3}
		"cape":
			# A predictable mixed-defense option against late spell and melee waves.
			return {"armor": 2, "mres": 2}
		"head", "gloves", "boots":
			return {"mres" if "mage" in tpl.allowed_classes else "armor": 2}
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
	if slot_filter == "all" or slot_filter == "armor" or (slot_filter in ARMOR_SLOTS):
		for tid: String in MODULAR_ARMOR_ORDER:
			var tpl: Dictionary = TEMPLATES[tid]
			if slot_filter == "all" or slot_filter == "armor" or str(tpl.slot) == slot_filter:
				out.append(tid)
	return out

static func rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, RARITY_COLORS["normal"]) as Color

static func rarity_short(rarity: String) -> String:
	return str(RARITY_SHORT.get(rarity, "NRM"))

static func _slot_template_id(eq: Dictionary, inv_items: Dictionary, slot: String) -> String:
	var ref := str(eq.get(slot, ""))
	if ref.is_empty():
		return ""
	return str(inv_items[ref].get("template_id", "")) if inv_items.has(ref) else ref

# One accessory can complement a partial or complete suit. Never mutate set definitions.
const SYNERGIES := {
	"bulwark_crest": {"summary": "+25HP", "stats": {"max_hp": 25}},
	"sunder_seal": {"summary": "+3ATK", "stats": {"phys_atk": 3}},
	"arcane_prism_amulet": {"summary": "+3MAG", "stats": {"magic_power": 3}},
}

static func active_set_bonus(char_dict: Dictionary, rpg_data: Dictionary = {}) -> Dictionary:
	var eq: Dictionary = char_dict.get("equipment", {})
	var inv_items: Dictionary = {}
	var inv_v: Variant = rpg_data.get("inventory", {})
	if inv_v is Dictionary and inv_v.get("items") is Dictionary:
		inv_items = inv_v.items
	var counts: Dictionary = {}
	for sk: String in ARMOR_SLOTS:
		var tid := _slot_template_id(eq, inv_items, sk)
		if slot_of(tid) != sk or not can_class_equip(tid, str(char_dict.get("class_id", ""))):
			continue
		var sid := str(TEMPLATES.get(tid, {}).get("set_id", ""))
		if not sid.is_empty() and SET_BONUSES.has(sid):
			counts[sid] = int(counts.get(sid, 0)) + 1
	var best_sid := ""
	var best_count := 0
	for sid_v: Variant in counts:
		var sid := str(sid_v)
		var cnt := int(counts[sid_v])
		if cnt > best_count:
			best_count = cnt
			best_sid = sid
	if best_sid.is_empty():
		return {"set_id": "", "count": 0, "max": 5, "threshold": 0, "active": false, "applied": {}, "spec": {}}
	var accessory := _slot_template_id(eq, inv_items, "accessory")
	var synergy := {}
	if best_count >= 3 and SYNERGIES.has(accessory) and can_class_equip(accessory, str(char_dict.get("class_id", ""))):
		synergy = SYNERGIES[accessory]
	return {
		"synergy": synergy,
		"set_id": best_sid,
		"count": best_count,
		"max": 5,
		# active stays full-only for paper dolls and existing callers.
		"active": best_count >= 5,
		"threshold": 5 if best_count >= 5 else (3 if best_count >= 3 else 0),
		"applied": SET_BONUSES[best_sid] if best_count >= 5 else (PARTIAL_SETS[best_sid] if best_count >= 3 else {}),
		"spec": SET_BONUSES[best_sid]
	}

static func paperdoll_layers(char_dict: Dictionary, rpg_data: Dictionary = {}) -> Dictionary:
	var cls_id := str(char_dict.get("class_id", "paladin"))
	if cls_id == "civilian":
		return {"back": "", "boots": "", "armor": "", "gloves": "", "head": "", "weapon": "", "offhand": "", "set_fx": ""}
	var eq: Dictionary = char_dict.get("equipment", {})
	var inv_items: Dictionary = {}
	var inv_v: Variant = rpg_data.get("inventory", {})
	if inv_v is Dictionary and inv_v.get("items") is Dictionary:
		inv_items = inv_v.items

	var w_tid := _slot_template_id(eq, inv_items, "weapon")
	var w_pd: Dictionary = TEMPLATES.get(w_tid, {}).get("paperdoll", {})

	var a_tid := _slot_template_id(eq, inv_items, "armor")
	var a_pd: Dictionary = TEMPLATES.get(a_tid, {}).get("paperdoll", {})

	var h_tid := _slot_template_id(eq, inv_items, "head")
	var h_pd: Dictionary = TEMPLATES.get(h_tid, {}).get("paperdoll", {})

	var g_tid := _slot_template_id(eq, inv_items, "gloves")
	var g_pd: Dictionary = TEMPLATES.get(g_tid, {}).get("paperdoll", {})

	var b_tid := _slot_template_id(eq, inv_items, "boots")
	var b_pd: Dictionary = TEMPLATES.get(b_tid, {}).get("paperdoll", {})

	var c_tid := _slot_template_id(eq, inv_items, "cape")
	var c_pd: Dictionary = TEMPLATES.get(c_tid, {}).get("paperdoll", {})

	var default_weap := "iron_mace" if cls_id == "paladin" else ("oak_bow" if cls_id == "ranger" else ("iron_dirk" if cls_id == "assassin" else "sapphire_staff"))
	if cls_id == "dragoon":
		default_weap = "iron_pike"
	var default_offh := "sunshield" if cls_id == "paladin" else ("parry_dirk" if cls_id == "assassin" else "")
	var weap := str(w_pd.get("weapon", default_weap)) if not w_pd.is_empty() else default_weap
	var offh := str(w_pd.get("offhand", default_offh)) if not w_pd.is_empty() else default_offh

	var arm := str(a_pd.get("armor", "")) if not a_pd.is_empty() else ""
	var head := str(h_pd.get("head", "")) if not h_pd.is_empty() else (str(a_pd.get("head", "")) if not a_pd.is_empty() else "")
	var gloves := str(g_pd.get("gloves", "")) if not g_pd.is_empty() else arm
	var boots := str(b_pd.get("boots", "")) if not b_pd.is_empty() else arm
	var back := str(c_pd.get("back", "")) if not c_pd.is_empty() else (str(a_pd.get("back", "")) if not a_pd.is_empty() else "")
	var sb := active_set_bonus(char_dict, rpg_data)
	var set_fx := cls_id if bool(sb.get("active", false)) else ""
	return {
		"back": back, "boots": boots, "armor": arm, "gloves": gloves, "head": head,
		"weapon": weap, "offhand": offh, "set_fx": set_fx
	}
