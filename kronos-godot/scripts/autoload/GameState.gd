extends Node
## Central GameState Singleton for Kronos.
## Manages pet stats (level, exp, coins, energy, joy), inventory, equipped cosmetics, and active rooms.

# ==============================================================================
# 🐾 CONSTANTS & LIMITS
# ==============================================================================
const MAX_ENERGY: float = 100.0
const MIN_ENERGY: float = 0.0
const MAX_JOY: float = 100.0
const MIN_JOY: float = 0.0
const MAX_HUNGER: float = 100.0
const MIN_HUNGER: float = 0.0
const HUNGER_DECAY_PER_SEC: float = 0.012 # 100% to 0% in ~138 mins of active play
const ENERGY_BUFF_THRESHOLD: float = 70.0
const BASE_EXP_PER_LEVEL: int = 100

# Item Catalog reference for item effects & shop catalog
const ITEM_DEFINITIONS: Dictionary = {
	# Treats & Snacks
	"snack_coffee": {
		"id": "snack_coffee",
		"name": "Pixel Espresso",
		"icon": "☕",
		"sprite_path": "res://assets/sprites/items/coffee.png",
		"category": "snack",
		"price": 40,
		"description": "Quick boost! Restores +25 Energy.",
		"energy_boost": 25.0,
		"joy_boost": 0.0,
		"hunger_boost": 25.0,
		"exp_boost": 0
	},
	"snack_croissant": {
		"id": "snack_croissant",
		"name": "Butter Croissant",
		"icon": "🥐",
		"sprite_path": "res://assets/sprites/items/croissant.png",
		"category": "snack",
		"price": 60,
		"description": "Crispy & warm! +35 Energy & +15 Joy.",
		"energy_boost": 35.0,
		"joy_boost": 15.0,
		"hunger_boost": 35.0,
		"exp_boost": 0
	},
	"snack_matcha": {
		"id": "snack_matcha",
		"name": "Ceremonial Matcha",
		"icon": "🍵",
		"sprite_path": "res://assets/sprites/items/matcha.png",
		"category": "snack",
		"price": 80,
		"description": "Zen state. +45 Energy & +25 Joy.",
		"energy_boost": 45.0,
		"joy_boost": 25.0,
		"hunger_boost": 35.0,
		"exp_boost": 0
	},
	"snack_donut": {
		"id": "snack_donut",
		"name": "Star Donut",
		"icon": "🍩",
		"sprite_path": "res://assets/sprites/items/donut.png",
		"category": "snack",
		"price": 100,
		"description": "Sugary delight! +60 Joy & +20 Energy.",
		"energy_boost": 20.0,
		"joy_boost": 60.0,
		"hunger_boost": 45.0,
		"exp_boost": 0
	},
	"snack_pancake": {
		"id": "snack_pancake",
		"name": "Souffle Pancakes",
		"icon": "🥞",
		"sprite_path": "res://assets/sprites/items/pancake.png",
		"category": "snack",
		"price": 110,
		"description": "Fluffy stacks with maple syrup! +50 Energy & +50 Joy.",
		"energy_boost": 50.0,
		"joy_boost": 50.0,
		"hunger_boost": 65.0,
		"exp_boost": 5
	},
	"snack_boba": {
		"id": "snack_boba",
		"name": "Brown Sugar Boba",
		"icon": "🧋",
		"sprite_path": "res://assets/sprites/items/boba.png",
		"category": "snack",
		"price": 120,
		"description": "Sweet iced milk tea! +40 Energy & +45 Joy.",
		"energy_boost": 40.0,
		"joy_boost": 45.0,
		"hunger_boost": 45.0,
		"exp_boost": 5
	},
	"snack_onigiri": {
		"id": "snack_onigiri",
		"name": "Salmon Onigiri",
		"icon": "🍙",
		"sprite_path": "res://assets/sprites/items/sushi.png",
		"category": "snack",
		"price": 130,
		"description": "Nori-wrapped rice ball! +55 Energy & +30 Joy.",
		"energy_boost": 55.0,
		"joy_boost": 30.0,
		"hunger_boost": 50.0,
		"exp_boost": 8
	},
	"snack_ramen": {
		"id": "snack_ramen",
		"name": "Midnight Ramen",
		"icon": "🍜",
		"sprite_path": "res://assets/sprites/items/ramen.png",
		"category": "snack",
		"price": 150,
		"description": "Hearty rich broth! +75 Energy & +40 Joy.",
		"energy_boost": 75.0,
		"joy_boost": 40.0,
		"hunger_boost": 75.0,
		"exp_boost": 10
	},
	"snack_bento": {
		"id": "snack_bento",
		"name": "Deluxe Bento",
		"icon": "🍱",
		"sprite_path": "res://assets/sprites/items/bento.png",
		"category": "snack",
		"price": 250,
		"description": "Feast of champions! Full restore + 25 bonus XP.",
		"energy_boost": 100.0,
		"joy_boost": 100.0,
		"hunger_boost": 100.0,
		"exp_boost": 25
	},
		"cosmetic_laurel_wreath": {
		"id": "cosmetic_laurel_wreath",
		"name": "Golden Laurel Wreath",
		"icon": "🌿",
		"category": "cosmetic",
		"slot": "head",
		"sprite_path": "res://assets/sprites/items/cosmetics/laurel_wreath.png",
		"price": 0,
		"unlock_level": 1,
		"description": "Golden laurel wreath awarded to true Kindred Spirits.",
		"joy_boost": 50.0
	},
	# Wearable Cosmetics
	# Head
	"cosmetic_crown": {
		"id": "cosmetic_crown",
		"name": "Golden Crown",
		"icon": "👑",
		"category": "cosmetic",
		"slot": "head",
		"sprite_path": "res://assets/sprites/items/cosmetics/crown.png",
		"price": 600,
		"description": "A glittering royal crown with jewels."
	},
	"cosmetic_wizard": {
		"id": "cosmetic_wizard",
		"name": "Wizard Hat",
		"icon": "🧙",
		"category": "cosmetic",
		"slot": "head",
		"sprite_path": "res://assets/sprites/items/cosmetics/wizard.png",
		"price": 900,
		"description": "Pointed starry sorcerer hat of deep focus."
	},
	"cosmetic_beanie": {
		"id": "cosmetic_beanie",
		"name": "Slouch Beanie",
		"icon": "🧶",
		"category": "cosmetic",
		"slot": "head",
		"sprite_path": "res://assets/sprites/items/cosmetics/beanie.png",
		"price": 280,
		"description": "Cozy knitted winter beanie for chilly focus sessions."
	},
	"cosmetic_chef": {
		"id": "cosmetic_chef",
		"name": "Toque Chef Hat",
		"icon": "👨‍🍳",
		"category": "cosmetic",
		"slot": "head",
		"sprite_path": "res://assets/sprites/items/cosmetics/chef.png",
		"price": 320,
		"description": "Crisp white baker hat for kitchen connoisseurs."
	},
	"cosmetic_cap": {
		"id": "cosmetic_cap",
		"name": "Baseball Cap",
		"icon": "🧢",
		"category": "cosmetic",
		"slot": "head",
		"sprite_path": "res://assets/sprites/items/cosmetics/cap.png",
		"price": 240,
		"description": "Retro backwards cap with vintage sporty flair."
	},
	# Face
	"cosmetic_shades": {
		"id": "cosmetic_shades",
		"name": "Cool Sunglasses",
		"icon": "🕶️",
		"category": "cosmetic",
		"slot": "face",
		"sprite_path": "res://assets/sprites/items/cosmetics/shades.png",
		"price": 350,
		"description": "Dark pixel shades for max swagger."
	},
	"cosmetic_glasses": {
		"id": "cosmetic_glasses",
		"name": "Round Glasses",
		"icon": "👓",
		"category": "cosmetic",
		"slot": "face",
		"sprite_path": "res://assets/sprites/items/cosmetics/glasses.png",
		"price": 220,
		"description": "Cute circular wireframe spectacles for deep study."
	},
	"cosmetic_monocle": {
		"id": "cosmetic_monocle",
		"name": "Brass Monocle",
		"icon": "🧐",
		"category": "cosmetic",
		"slot": "face",
		"sprite_path": "res://assets/sprites/items/cosmetics/monocle.png",
		"price": 400,
		"description": "Distinguished single lens with golden chain."
	},
	# Neck
	"cosmetic_bow": {
		"id": "cosmetic_bow",
		"name": "Red Bowtie",
		"icon": "🎀",
		"category": "cosmetic",
		"slot": "neck",
		"sprite_path": "res://assets/sprites/items/cosmetics/bow.png",
		"price": 200,
		"description": "A charming red bow to wear proudly."
	},
	"cosmetic_scarf": {
		"id": "cosmetic_scarf",
		"name": "Plaid Scarf",
		"icon": "🧣",
		"category": "cosmetic",
		"slot": "neck",
		"sprite_path": "res://assets/sprites/items/cosmetics/scarf.png",
		"price": 300,
		"description": "Warm flannel tartan scarf wrapped cozily."
	},
	"cosmetic_bell": {
		"id": "cosmetic_bell",
		"name": "Bell Collar",
		"icon": "🔔",
		"category": "cosmetic",
		"slot": "neck",
		"sprite_path": "res://assets/sprites/items/cosmetics/bell.png",
		"price": 250,
		"description": "Silken red collar with jingling golden bell."
	},
	# Room Decor
	# Bedroom Decor
	"decor_bonsai": {
		"id": "decor_bonsai",
		"name": "Mini Bonsai",
		"icon": "🪴",
		"category": "decor",
		"target_room": "room_bedroom",
		"target_room_name": "Temple of Morpheus",
		"price": 300,
		"description": "Tranquil miniature pine bonsai on the desk shelf."
	},
	"decor_lava_lamp": {
		"id": "decor_lava_lamp",
		"name": "Lava Lamp",
		"icon": "🏮",
		"category": "decor",
		"target_room": "room_bedroom",
		"target_room_name": "Temple of Morpheus",
		"price": 400,
		"description": "Mesmerizing glowing lava lamp on the nightstand."
	},
	# Living Room Decor
	"decor_boombox": {
		"id": "decor_boombox",
		"name": "Retro Boombox",
		"icon": "📻",
		"category": "decor",
		"target_room": "room_livingroom",
		"target_room_name": "Hearth of Hestia",
		"price": 450,
		"description": "Old-school cassette beatbox on the lounge credenza."
	},
	"decor_record_stack": {
		"id": "decor_record_stack",
		"name": "Vinyl Stack",
		"icon": "🎶",
		"category": "decor",
		"target_room": "room_livingroom",
		"target_room_name": "Hearth of Hestia",
		"price": 350,
		"description": "Color-coded vintage vinyl albums stacked beside turntable."
	},
	# Library Decor
	"decor_arcade": {
		"id": "decor_arcade",
		"name": "Arcade Cabinet",
		"icon": "🎮",
		"category": "decor",
		"target_room": "room_library",
		"target_room_name": "Tower of Urania",
		"price": 1200,
		"description": "Vintage tabletop pixel arcade cabinet with glowing demo screen."
	},
	"decor_telescope": {
		"id": "decor_telescope",
		"name": "Brass Telescope",
		"icon": "🔭",
		"category": "decor",
		"target_room": "room_library",
		"target_room_name": "Tower of Urania",
		"price": 500,
		"description": "Antique brass stargazing telescope pointed out the rafter window."
	},
	# Kitchen Decor
	"decor_spice_rack": {
		"id": "decor_spice_rack",
		"name": "Artisan Spice Rack",
		"icon": "🧂",
		"category": "decor",
		"target_room": "room_kitchen",
		"target_room_name": "Banks of the Styx",
		"price": 380,
		"description": "Handcrafted wooden spice rack with glass herb jars."
	},
	"decor_pastry_dome": {
		"id": "decor_pastry_dome",
		"name": "Glass Pastry Cloche",
		"icon": "🧁",
		"category": "decor",
		"target_room": "room_kitchen",
		"target_room_name": "Banks of the Styx",
		"price": 420,
		"description": "Elegant glass display cloche with blueberry muffins."
	},
	# Greenhouse Decor
	"decor_terrarium": {
		"id": "decor_terrarium",
		"name": "Glass Terrarium",
		"icon": "🌿",
		"category": "decor",
		"target_room": "room_greenhouse",
		"target_room_name": "Domain Elysian",
		"price": 450,
		"description": "Geometric brass & crystal terrarium housing rare moss."
	},
	"decor_fairy_lantern": {
		"id": "decor_fairy_lantern",
		"name": "Solar Fairy Lamp",
		"icon": "💡",
		"category": "decor",
		"target_room": "room_greenhouse",
		"target_room_name": "Domain Elysian",
		"price": 360,
		"description": "Hanging blown-glass lantern casting fairy light motes."
	},
	# Rooms / Real Estate
	"room_bedroom": {
		"id": "room_bedroom",
		"name": "Temple of Morpheus",
		"icon": "🛏️",
		"category": "room",
		"price": 0,
		"unlock_level": 1,
		"description": "A tranquil domain of dreams, featuring the Font of Lethe and the Starlight Weaver."
	},
	"room_livingroom": {
		"id": "room_livingroom",
		"name": "Hearth of Hestia",
		"icon": "🛋️",
		"category": "room",
		"price": 250,
		"unlock_level": 2,
		"description": "Dark walnut lounge with a crackling brick fireplace, vinyl turntable, and plush sofa."
	},
	"room_library": {
		"id": "room_library",
		"name": "Tower of Urania",
		"icon": "📚",
		"category": "room",
		"price": 450,
		"unlock_level": 3,
		"description": "Cathedral bookshelves, stained glass windows, celestial globe, and candlelight."
	},
	"room_kitchen": {
		"id": "room_kitchen",
		"name": "Banks of the Styx",
		"icon": "🍳",
		"category": "room",
		"price": 700,
		"unlock_level": 4,
		"description": "Terracotta tiled kitchen with iron oven, hanging copper pans, and coffee station."
	},
	"room_greenhouse": {
		"id": "room_greenhouse",
		"name": "Domain Elysian",
		"icon": "🌿",
		"category": "room",
		"price": 950,
		"unlock_level": 5,
		"description": "Sunlit glass conservatory with lush Monstera, blooming flowers, and floating butterflies."
	},
	# Adoptable Pets
	"pet_shiba": {
		"id": "pet_shiba",
		"name": "Loyal Shiba",
		"default_name": "Kronos",
		"icon": "🐕",
		"category": "pet",
		"species": "shiba",
		"price": 0,
		"unlock_level": 1,
		"description": "The original loyal companion! Fluffy curled tail, energetic typing, and warm smiles."
	},
	"pet_cat": {
		"id": "pet_cat",
		"name": "Calico Cat",
		"default_name": "Mochi",
		"icon": "🐱",
		"category": "pet",
		"species": "cat",
		"price": 300,
		"unlock_level": 2,
		"description": "Cozy sleepy kitty with cute twitchy ears, box naps, and coffee sips."
	},
	"pet_bunny": {
		"id": "pet_bunny",
		"name": "Fluffy Bunny",
		"default_name": "Boba",
		"icon": "🐰",
		"category": "pet",
		"species": "bunny",
		"price": 600,
		"unlock_level": 4,
		"description": "Snowy white rabbit with floppy ears, hopping walk, and carrot snacks."
	},
	"pet_penguin": {
		"id": "pet_penguin",
		"name": "Chubby Penguin",
		"default_name": "Pippin",
		"icon": "🐧",
		"category": "pet",
		"species": "penguin",
		"price": 900,
		"unlock_level": 6,
		"description": "Adorably round tuxedo penguin in a red scarf with a cute waddle."
	},

	"snack_energy_drink": {
		"id": "snack_energy_drink",
		"name": "Neon Energy Drink",
		"icon": "⚡",
		"sprite_path": "res://assets/sprites/items/energy_drink.png",
		"category": "snack",
		"price": 180,
		"description": "Massive energy spike! +80 Energy.",
		"energy_boost": 80.0,
		"joy_boost": 0.0,
		"hunger_boost": 50.0,
		"exp_boost": 0
	},
	"snack_mystery_box": {
		"id": "snack_mystery_box",
		"name": "Mystery Treat Box",
		"icon": "🎁",
		"sprite_path": "res://assets/sprites/items/mystery_box.png",
		"category": "snack",
		"price": 250,
		"description": "A gacha bundle! +50 Energy, +50 Joy, +20 EXP.",
		"energy_boost": 50.0,
		"joy_boost": 50.0,
		"hunger_boost": 80.0,
		"exp_boost": 20
	},
	"cosmetic_jacket": {
		"id": "cosmetic_jacket",
		"name": "Varsity Jacket",
		"icon": "🧥",
		"category": "cosmetic",
		"slot": "body",
		"sprite_path": "res://assets/sprites/items/cosmetics/jacket.png",
		"price": 800,
		"description": "Sporty retro jacket for the active companion."
	},
	"cosmetic_robe": {
		"id": "cosmetic_robe",
		"name": "Wizard Robe",
		"icon": "🌌",
		"category": "cosmetic",
		"slot": "body",
		"sprite_path": "res://assets/sprites/items/cosmetics/robe.png",
		"price": 1100,
		"description": "Starry robes. Pairs perfectly with the Wizard Hat."
	},
	"cosmetic_cardigan": {
		"id": "cosmetic_cardigan",
		"name": "Cozy Cardigan",
		"icon": "🧶",
		"category": "cosmetic",
		"slot": "body",
		"sprite_path": "res://assets/sprites/items/cosmetics/cardigan.png",
		"price": 750,
		"description": "Oversized knitted cardigan for late night study."
	},
	"cosmetic_headphones": {
		"id": "cosmetic_headphones",
		"name": "Lo-Fi Headphones",
		"icon": "🎧",
		"category": "cosmetic",
		"slot": "head",
		"sprite_path": "res://assets/sprites/items/cosmetics/headphones.png",
		"price": 950,
		"description": "Cancel out the noise and focus."
	},
	"cosmetic_beret": {
		"id": "cosmetic_beret",
		"name": "French Beret",
		"icon": "🎨",
		"category": "cosmetic",
		"slot": "head",
		"sprite_path": "res://assets/sprites/items/cosmetics/beret.png",
		"price": 400,
		"description": "An artist's inspiration."
	},
	"cosmetic_halo": {
		"id": "cosmetic_halo",
		"name": "Angel Halo",
		"icon": "👼",
		"category": "cosmetic",
		"slot": "head",
		"sprite_path": "res://assets/sprites/items/cosmetics/halo.png",
		"price": 1500,
		"description": "A floating ring of golden light."
	},
	"cosmetic_visor": {
		"id": "cosmetic_visor",
		"name": "Cyber Visor",
		"icon": "🕶️",
		"category": "cosmetic",
		"slot": "face",
		"sprite_path": "res://assets/sprites/items/cosmetics/visor.png",
		"price": 850,
		"description": "Holographic tactical readout visor."
	},
	"cosmetic_blush": {
		"id": "cosmetic_blush",
		"name": "Rosy Blush Stickers",
		"icon": "😊",
		"category": "cosmetic",
		"slot": "face",
		"sprite_path": "res://assets/sprites/items/cosmetics/blush.png",
		"price": 300,
		"description": "Permanent cute flushed cheeks."
	},
	"pet_redpanda": {
		"id": "pet_redpanda",
		"name": "Red Panda",
		"default_name": "Rusty",
		"icon": "🐼",
		"category": "pet",
		"species": "redpanda",
		"price": 1500,
		"unlock_level": 10,
		"description": "Playful and rare! Loves apples and naps on high shelves."
	},
	"pet_capybara": {
		"id": "pet_capybara",
		"name": "Capybara",
		"default_name": "Coconut",
		"icon": "🥥",
		"category": "pet",
		"species": "capybara",
		"price": 1800,
		"unlock_level": 12,
		"description": "The chillest companion. Unbothered by tight deadlines."
	},
	"pet_owl": {
		"id": "pet_owl",
		"name": "Barn Owl",
		"default_name": "Archimedes",
		"icon": "🦉",
		"category": "pet",
		"species": "owl",
		"price": 2000,
		"unlock_level": 15,
		"description": "A wise night owl, perfect for late-night programming sessions."
	},
	"pet_fox": {
		"id": "pet_fox",
		"name": "Red Fox",
		"default_name": "Kitsune",
		"icon": "🦊",
		"category": "pet",
		"species": "fox",
		"price": 1200,
		"unlock_level": 8,
		"description": "Vibrant amber fox with a huge fluffy brush tail and curious leaps."
	}
}

# ==============================================================================
# 🏆 ACHIEVEMENT / TROPHY DEFINITIONS (Trophies of Olympus)
# ==============================================================================
const ACHIEVEMENT_DEFINITIONS: Dictionary = {
	"ach_first_step": {
		"id": "ach_first_step",
		"title": "First Step",
		"icon": "⏱️",
		"category": "Focus",
		"description": "Complete your 1st focus session.",
		"target_stat": "focus_sprints",
		"target_value": 1,
		"reward_coins": 25,
		"reward_xp": 50
	},
	"ach_deep_flow": {
		"id": "ach_deep_flow",
		"title": "Deep Flow",
		"icon": "⚡",
		"category": "Focus",
		"description": "Complete a continuous 60-minute focus sprint.",
		"target_stat": "max_single_sprint_minutes",
		"target_value": 60,
		"reward_coins": 50,
		"reward_xp": 100
	},
	"ach_unstoppable": {
		"id": "ach_unstoppable",
		"title": "Unstoppable",
		"icon": "🔥",
		"category": "Focus",
		"description": "Reach a 7-day focus streak.",
		"target_stat": "streak",
		"target_value": 7,
		"reward_coins": 100,
		"reward_xp": 250
	},
	"ach_century_club": {
		"id": "ach_century_club",
		"title": "Century Club",
		"icon": "🏛️",
		"category": "Focus",
		"description": "Log 100 total hours of focus time.",
		"target_stat": "total_focus_hours",
		"target_value": 100,
		"reward_coins": 500,
		"reward_xp": 1000
	},
	"ach_night_owl": {
		"id": "ach_night_owl",
		"title": "Night Owl",
		"icon": "🌙",
		"category": "Focus",
		"description": "Complete a focus sprint between 12:00 AM – 5:00 AM.",
		"target_stat": "night_sprints",
		"target_value": 1,
		"reward_coins": 30,
		"reward_xp": 60
	},
	"ach_card_initiate": {
		"id": "ach_card_initiate",
		"title": "Card Initiate",
		"icon": "🃏",
		"category": "Study",
		"description": "Create your 1st flashcard.",
		"target_stat": "cards_created",
		"target_value": 1,
		"reward_coins": 15,
		"reward_xp": 30
	},
	"ach_scholar": {
		"id": "ach_scholar",
		"title": "Scholar of Alexandria",
		"icon": "🧠",
		"category": "Study",
		"description": "Complete 50 Active Recall drill reviews.",
		"target_stat": "drill_reviews",
		"target_value": 50,
		"reward_coins": 75,
		"reward_xp": 150
	},
	"ach_perfect_recall": {
		"id": "ach_perfect_recall",
		"title": "Master of Recall",
		"icon": "🎯",
		"category": "Study",
		"description": "Score 10 'Easy' drill ratings in a row.",
		"target_stat": "perfect_recall_streak",
		"target_value": 10,
		"reward_coins": 50,
		"reward_xp": 100
	},
	"ach_pet_lover": {
		"id": "ach_pet_lover",
		"title": "Pet Lover",
		"icon": "🐾",
		"category": "Companion",
		"description": "Pet your companion 25 times.",
		"target_stat": "pets_count",
		"target_value": 25,
		"reward_coins": 30,
		"reward_xp": 60
	},
	"ach_gourmet": {
		"id": "ach_gourmet",
		"title": "Gourmet Feast",
		"icon": "🥐",
		"category": "Companion",
		"description": "Feed your companion 20 treats.",
		"target_stat": "snacks_fed",
		"target_value": 20,
		"reward_coins": 40,
		"reward_xp": 80
	},
	"ach_kindred_spirit": {
		"id": "ach_kindred_spirit",
		"title": "Kindred Spirit",
		"icon": "💖",
		"category": "Companion",
		"description": "Reach Max Friendship (Heart Rank 5) with any pet.",
		"target_stat": "max_affection_level",
		"target_value": 5,
		"reward_coins": 100,
		"reward_xp": 200,
		"reward_item": "Golden Laurel Wreath"
	},
	"ach_fashion_icon": {
		"id": "ach_fashion_icon",
		"title": "Fashion Icon",
		"icon": "🎩",
		"category": "Companion",
		"description": "Equip 3 cosmetics simultaneously.",
		"target_stat": "equipped_cosmetics_count",
		"target_value": 3,
		"reward_coins": 30,
		"reward_xp": 50
	},
	"ach_full_house": {
		"id": "ach_full_house",
		"title": "Ark of Olympus",
		"icon": "🏡",
		"category": "Companion",
		"description": "Adopt all 5 companion species.",
		"target_stat": "unlocked_pets_count",
		"target_value": 5,
		"reward_coins": 150,
		"reward_xp": 300
	},
	"ach_midas_touch": {
		"id": "ach_midas_touch",
		"title": "Midas Touch",
		"icon": "💰",
		"category": "Economy",
		"description": "Earn 1,000 lifetime focus coins.",
		"target_stat": "lifetime_coins",
		"target_value": 1000,
		"reward_coins": 100,
		"reward_xp": 200
	},
	"ach_cosmos_master": {
		"id": "ach_cosmos_master",
		"title": "Master of Cosmos",
		"icon": "🌌",
		"category": "Realm",
		"description": "Unlock all 5 room domains.",
		"target_stat": "unlocked_rooms_count",
		"target_value": 5,
		"reward_coins": 200,
		"reward_xp": 400
	},
	"ach_styx_voyage": {
		"id": "ach_styx_voyage",
		"title": "Ferryman's Guest",
		"icon": "🛶",
		"category": "Realm",
		"description": "Discover and visit the Banks of the Styx.",
		"target_stat": "visited_styx",
		"target_value": 1,
		"reward_coins": 50,
		"reward_xp": 100
	}
}

# ==============================================================================
# 📊 STATE VARIABLES
# ==============================================================================
var pet_name: String = "Kronos"
var pet_species: String = "shiba"
var level: int = 1
var exp: int = 0
var coins: int = 0
var knowledge_points: int = 0
var energy: float = 80.0
var joy: float = 80.0
var hunger: float = 100.0
var _hunger_decay_accumulator: float = 0.0
var streak: int = 0
var equipped_cosmetic: String = "" # Active head/neck accessory
var equipped_cosmetics: Dictionary = {} # Multi-slot support: {"head": "cosmetic_crown", "face": "cosmetic_shades", "neck": "cosmetic_bow"}
var active_view_room: String = "room_bedroom" # Default bedroom environment
var pet_room: String = "room_bedroom" # Where the main pet is located
var active_room: String = "room_bedroom" # Backwards compatibility alias for active_view_room
var inventory: Array[Dictionary] = [] # Array of {"item_id": String, "quantity": int, "metadata": Dictionary}
var placed_decor: Dictionary = {} # {"decor_bonsai": true, "decor_boombox": true}

enum Weather { CLEAR, RAIN, SNOW, STAR_SHOWER }
var current_weather: int = Weather.CLEAR
var _weather_timer: float = 60.0

# Unlocked Progression Real Estate & Household Pets
var unlocked_rooms: Array[String] = ["room_bedroom", "room_livingroom", "room_library", "room_kitchen", "room_greenhouse"]
var unlocked_pets: Array[String] = ["pet_shiba", "pet_cat", "pet_fox", "pet_bunny", "pet_penguin", "pet_redpanda", "pet_capybara", "pet_owl"]
var selected_pet_index: int = 0
var study_buddy_idx: int = -1
var active_pets: Array[Dictionary] = [
	{
		"id": "pet_shiba",
		"name": "Kronos",
		"species": "shiba",
		"room": "room_bedroom",
		"energy": 80.0,
		"joy": 80.0,
		"hunger": 100.0,
		"equipped_cosmetics": {},
		"is_outside": false,
		"expedition_end_unix": 0,
		"expedition_destination": "",
		"adopted_at_unix": 0
	}
]

# House Lighting & Interactive Object States
var room_lights: Dictionary = {
	"room_bedroom": false,
	"room_livingroom": false,
	"room_library": false,
	"room_kitchen": false,
	"room_greenhouse": false
}

var object_states: Dictionary = {
	"bedroom_bed_open": false,
	"bedroom_window_open": false
}

# Audio & Notification Preferences
var audio_settings: Dictionary = {
	"master_volume": 0.8,
	"ambience_volume": 0.5,
	"sfx_volume": 0.7,
	"is_muted": false,
	"ambience_enabled": true,
	"timer_notifs_enabled": true,
	"pet_nudges_enabled": true
}

# Passive presence accumulator
var _passive_presence_accumulator: float = 0.0

# Micro-Tasks & Daily Quests State
var tasks: Array[Dictionary] = []
var active_task_id: String = ""
var daily_quests: Array[Dictionary] = []
var quest_generation_date: String = ""

# Flashcard Study Deck State

# Achievements & Progression
var unlocked_achievements: Array[String] = []
var achievement_progress: Dictionary = {}
var pet_friendship: Dictionary = {}
var minigame_high_scores: Dictionary = {"snack_catch": 0, "plant_bloom": 0, "memory_match": 0}
var daily_focus_history: Dictionary = {}
var lifetime_focus_minutes: int = 0
var flashcard_deck: Array[Dictionary] = [
	{
		"id": "card_1",
		"q": "What does UI stand for?",
		"a": "User Interface",
		"subject": "General Tech"
	},
	{
		"id": "card_2",
		"q": "What is the main programming language used in Godot?",
		"a": "GDScript",
		"subject": "Godot"
	},
	{
		"id": "card_3",
		"q": "What does API stand for?",
		"a": "Application Programming Interface",
		"subject": "General Tech"
	},
	{
		"id": "card_4",
		"q": "What is 'Active Recall'?",
		"a": "Retrieving information from memory without looking at the answer.",
		"subject": "Study Methods"
	}
]

const QUEST_TEMPLATES: Array[Dictionary] = [
	{
		"id": "quest_focus",
		"title": "Focus Master",
		"description": "Complete 2 Focus Sprints",
		"icon": "⏱️",
		"target_type": "focus_session",
		"target_count": 2,
		"reward_coins": 150,
		"reward_exp": 50
	},
	{
		"id": "quest_snack",
		"title": "Pet Nutritionist",
		"description": "Feed Shiba 1 snack treat",
		"icon": "🥐",
		"target_type": "feed_snack",
		"target_count": 1,
		"reward_coins": 100,
		"reward_exp": 40
	},
	{
		"id": "quest_explore",
		"title": "House Explorer",
		"description": "Visit 3 different rooms",
		"icon": "🚪",
		"target_type": "room_change",
		"target_count": 3,
		"reward_coins": 80,
		"reward_exp": 30
	},
	{
		"id": "quest_cuddle",
		"title": "Affectionate Bond",
		"description": "Pet your companion 5 times",
		"icon": "💖",
		"target_type": "pet_cuddle",
		"target_count": 5,
		"reward_coins": 120,
		"reward_exp": 45
	}
]

var _last_checked_hour: int = -1
var _midnight_check_accumulator: float = 0.0

# ==============================================================================
# ⚙️ LIFECYCLE
# ==============================================================================
func _ready() -> void:
	randomize()
	_last_checked_hour = Time.get_time_dict_from_system().get("hour", 12)
	check_and_generate_daily_quests()
	_connect_quest_listeners()
	_connect_achievement_listeners()
	_emit_all_stats()

func _process(delta: float) -> void:
	_check_morning_light_shutoff()
	_check_midnight_rollover(delta)
	
	# Gentle Hunger Decay (~138 mins full to empty, halved during deep work focus)
	_hunger_decay_accumulator += delta
	if _hunger_decay_accumulator >= 5.0:
		var decay_amount: float = HUNGER_DECAY_PER_SEC * _hunger_decay_accumulator
		if has_node("/root/TimerEngine"):
			var te = get_node("/root/TimerEngine")
			if te and te.get("is_running") == true:
				decay_amount *= 0.5
		_hunger_decay_accumulator = 0.0
		for i in range(active_pets.size()):
			var cur_h: float = float(active_pets[i].get("hunger", 100.0))
			active_pets[i]["hunger"] = clampf(cur_h - decay_amount, MIN_HUNGER, MAX_HUNGER)
		if selected_pet_index >= 0 and selected_pet_index < active_pets.size():
			hunger = active_pets[selected_pet_index]["hunger"]
	
	# Generous Passive Presence EXP (+1 EXP / 15s) and Coins (+1 Coin / 30s)
	_passive_presence_accumulator += delta
	if _passive_presence_accumulator >= 15.0:
		_passive_presence_accumulator = 0.0
		add_exp(1)
		# Add 1 passive coin every 30s
		if int(Time.get_unix_time_from_system()) % 30 == 0:
			add_coins(1, "passive_presence")

## Automatically checks at midnight if the calendar day rolled over
func _check_midnight_rollover(delta: float) -> void:
	_midnight_check_accumulator += delta
	if _midnight_check_accumulator >= 15.0:
		_midnight_check_accumulator = 0.0
		var today_str: String = Time.get_date_string_from_system()
		if quest_generation_date != "" and quest_generation_date != today_str:
			check_and_generate_daily_quests()

## Automatically shuts off all house lights when real-world time crosses into morning (06:00)
func _check_morning_light_shutoff() -> void:
	var cur_hour: int = Time.get_time_dict_from_system().get("hour", 12)
	if cur_hour == 6 and _last_checked_hour != 6:
		for r_id in room_lights.keys():
			if room_lights[r_id]:
				room_lights[r_id] = false
				EventBus.room_light_toggled.emit(r_id, false)
	_last_checked_hour = cur_hour

# ==============================================================================
# 🏠 ROOM REAL ESTATE & MULTI-PET HOUSEHOLD API
# ==============================================================================
## Maximum allowed pets roaming in the household based on player Level
func get_max_pet_slots() -> int:
	return 8 # Unlock all 8 slots instantly for all companion species

func is_room_unlocked(r_id: String) -> bool:
	if r_id == "room_bedroom":
		return true
	return unlocked_rooms.has(r_id)

func is_in_study_library() -> bool:
	return is_room_unlocked("room_library") and (active_view_room == "room_library" or active_room == "room_library")

func buy_room(r_id: String) -> bool:
	if is_room_unlocked(r_id):
		return false
	var def = ITEM_DEFINITIONS.get(r_id, null)
	if not def:
		return false
	var price: int = int(def.get("price", 0))
	var req_lvl: int = int(def.get("unlock_level", 1))
	if level < req_lvl or coins < price:
		return false
		
	coins -= price
	unlocked_rooms.append(r_id)
	EventBus.coins_changed.emit(coins, -price, "room_unlock")
	EventBus.room_unlocked.emit(r_id)
	if AudioManager:
		AudioManager.play_sfx("chime")
	if DatabaseManager:
		DatabaseManager.save_game()
	return true

func is_pet_unlocked(p_id: String) -> bool:
	if p_id == "pet_shiba":
		return true
	return unlocked_pets.has(p_id)

## Selects active companion by index and syncs active stats
func select_pet(index: int) -> void:
	if index < 0 or index >= active_pets.size():
		return
	selected_pet_index = index
	var p: Dictionary = active_pets[index]
	energy = float(p.get("energy", 80.0))
	joy = float(p.get("joy", 80.0))
	equipped_cosmetics = p.get("equipped_cosmetics", {}).duplicate()
	pet_species = p.get("species", "shiba")
	pet_name = p.get("name", "Companion")
	pet_room = p.get("room", active_view_room)
	EventBus.active_pet_selected.emit(index, p)
	EventBus.energy_changed.emit(energy, MAX_ENERGY, is_energy_buffed())
	EventBus.joy_changed.emit(joy, MAX_JOY)
	if DatabaseManager:
		DatabaseManager.save_game()

func stow_pet(p_id: String) -> bool:
	if active_pets.size() <= 1:
		return false
	for i in range(active_pets.size() - 1, -1, -1):
		if active_pets[i].get("id", "") == p_id:
			active_pets.remove_at(i)
			if selected_pet_index >= active_pets.size():
				selected_pet_index = active_pets.size() - 1
			EventBus.pet_list_changed.emit(active_pets)
			if DatabaseManager:
				DatabaseManager.save_game()
			return true
	return false

func adopt_pet(p_id: String, as_household: bool, custom_name: String = "") -> bool:
	var def = ITEM_DEFINITIONS.get(p_id, null)
	if not def:
		return false
	var price: int = int(def.get("price", 0))
	# If already unlocked, it's free to switch or add!
	if unlocked_pets.has(p_id):
		price = 0
		
	var req_lvl: int = int(def.get("unlock_level", 1))
	if level < req_lvl or coins < price:
		return false
		
	coins -= price
	if not unlocked_pets.has(p_id):
		unlocked_pets.append(p_id)
		
	var final_name: String = custom_name if custom_name != "" else def.get("default_name", "Companion")
	var spec: String = def.get("species", "shiba")
	var p_data: Dictionary = {
		"id": p_id,
		"name": final_name,
		"species": spec,
		"room": active_view_room,
		"energy": 80.0,
		"joy": 80.0,
		"equipped_cosmetics": {},
		"is_outside": false,
		"expedition_end_unix": 0,
		"expedition_destination": "",
		"adopted_at_unix": int(Time.get_unix_time_from_system())
	}
	
	if as_household and active_pets.size() < get_max_pet_slots():
		active_pets.append(p_data)
	else:
		# Replace main companion
		pet_species = spec
		pet_name = final_name
		if not active_pets.is_empty():
			active_pets[0] = p_data
		else:
			active_pets.append(p_data)
			
	EventBus.coins_changed.emit(coins, -price, "pet_adoption")
	EventBus.pet_adopted.emit(p_data, as_household)
	EventBus.pet_list_changed.emit(active_pets)
	
	# Trigger celebratory delivery box in room!
	EventBus.pet_delivery_box_spawned.emit(p_data, Vector2(120.0, 115.0))
	
	if DatabaseManager:
		DatabaseManager.save_game()
	return true

func remove_pet(p_id: String) -> bool:
	if active_pets.size() <= 1:
		return false # Cannot remove last pet
		
	var removed = false
	for i in range(active_pets.size()):
		if active_pets[i].get("id", "") == p_id:
			active_pets.remove_at(i)
			removed = true
			break
			
	if removed:
		# Update legacy main companion reference if we removed the first pet
		pet_species = active_pets[0].get("species", "shiba")
		pet_name = active_pets[0].get("name", "Companion")
		
		EventBus.pet_list_changed.emit(active_pets)
		if DatabaseManager:
			DatabaseManager.save_game()
			
	return removed

func reset_to_clean_slate() -> void:
	coins = 0
	level = 1
	exp = 0
	energy = 80.0
	joy = 80.0
	streak = 0
	pet_name = "Kronos"
	pet_species = "shiba"
	active_view_room = "room_bedroom"
	pet_room = "room_bedroom"
	unlocked_rooms = ["room_bedroom", "room_livingroom", "room_library", "room_kitchen", "room_greenhouse"]
	unlocked_pets = ["pet_shiba", "pet_cat", "pet_fox", "pet_bunny", "pet_penguin", "pet_redpanda", "pet_capybara", "pet_owl"]
	selected_pet_index = 0
	active_pets = [
		{"id": "pet_shiba", "name": "Kronos", "species": "shiba", "room": "room_bedroom", "energy": 80.0, "joy": 50.0, "equipped_cosmetics": {}}
	]
	inventory.clear()
	placed_decor.clear()
	check_and_generate_daily_quests()
	_emit_all_stats()
	EventBus.pet_list_changed.emit(active_pets)
	EventBus.room_changed.emit(active_view_room)
	if DatabaseManager:
		DatabaseManager.save_game()

# ==============================================================================
# 💡 HOUSE LIGHTING & OBJECT INTERACTION API
# ==============================================================================
## Toggles the light state of a specific room, emitting room_light_toggled
func toggle_room_light(room_id: String) -> bool:
	var next_state: bool = not room_lights.get(room_id, false)
	room_lights[room_id] = next_state
	EventBus.room_light_toggled.emit(room_id, next_state)
	return next_state

## Returns whether the light switch in a room is currently ON
func is_room_light_on(room_id: String) -> bool:
	return room_lights.get(room_id, false)

## Sets the state of an interactive room object
func set_object_state(object_id: String, state_value: Variant) -> void:
	object_states[object_id] = state_value
	EventBus.object_state_changed.emit(object_id, state_value)

## Returns the current state of an interactive room object
func get_object_state(object_id: String, default_value: Variant = false) -> Variant:
	return object_states.get(object_id, default_value)

# ==============================================================================
# 📈 PROGRESSION, STATS & EXPERIENCE
# ==============================================================================
## Calculates the required EXP to reach the next level
func get_exp_required_for_level(lvl: int) -> int:
	return BASE_EXP_PER_LEVEL * lvl

## Adds coins to balance
func add_coins(amount: int, reason: String = "generic") -> void:
	if amount == 0:
		return
	coins = maxi(0, coins + amount)
	EventBus.coins_changed.emit(coins, amount, reason)

## Adds Knowledge Points (KP) from flashcards / active recall
func add_knowledge_points(amount: int, reason: String = "active_recall") -> void:
	if amount == 0:
		return
	knowledge_points = maxi(0, knowledge_points + amount)
	EventBus.knowledge_points_changed.emit(knowledge_points, amount, reason)

## Spends coins if sufficient balance exists
func spend_coins(amount: int, reason: String = "generic") -> bool:
	if amount <= 0:
		return true
	if coins < amount:
		return false
	coins -= amount
	EventBus.coins_changed.emit(coins, -amount, reason)
	return true

## Adds EXP and handles cascading level ups and pet slot unlocks
func add_exp(amount: int) -> void:
	if amount <= 0:
		return
	exp += amount
	
	var old_slots: int = get_max_pet_slots()
	while true:
		var req_exp: int = get_exp_required_for_level(level)
		if exp >= req_exp:
			exp -= req_exp
			level += 1
			EventBus.level_up.emit(level)
			var new_slots: int = get_max_pet_slots()
			if new_slots > old_slots:
				old_slots = new_slots
				EventBus.max_pets_changed.emit(new_slots)
		else:
			break
			
	var current_req: int = get_exp_required_for_level(level)
	EventBus.exp_changed.emit(exp, current_req, level)

## Returns the current real-world season ("spring", "summer", "autumn", "winter")
func get_current_season() -> String:
	var month: int = Time.get_date_dict_from_system().get("month", 8)
	if month >= 3 and month <= 5:
		return "spring"
	elif month >= 6 and month <= 8:
		return "summer"
	elif month >= 9 and month <= 11:
		return "autumn"
	else:
		return "winter"

## Returns whether the pet has enough energy to qualify for the focus speed buff (+50% coin earning speed)
func is_energy_buffed() -> bool:
	return energy >= ENERGY_BUFF_THRESHOLD

## Sets pet energy clamped between 0 and 100
func set_energy(value: float) -> void:
	var old_buffed: bool = is_energy_buffed()
	energy = clampf(value, MIN_ENERGY, MAX_ENERGY)
	if selected_pet_index >= 0 and selected_pet_index < active_pets.size():
		active_pets[selected_pet_index]["energy"] = energy
	var new_buffed: bool = is_energy_buffed()
	EventBus.energy_changed.emit(energy, MAX_ENERGY, new_buffed)

## Adds energy (or removes if negative)
func add_energy(amount: float) -> void:
	set_energy(energy + amount)

## Returns current active pet energy
func get_active_energy() -> float:
	if selected_pet_index >= 0 and selected_pet_index < active_pets.size():
		return float(active_pets[selected_pet_index].get("energy", energy))
	return energy

## Returns energy of specific pet
func get_pet_energy(pet_idx: int) -> float:
	if pet_idx >= 0 and pet_idx < active_pets.size():
		return float(active_pets[pet_idx].get("energy", 80.0))
	return 80.0

## Sets pet joy clamped between 0 and 100
func set_joy(value: float) -> void:
	joy = clampf(value, MIN_JOY, MAX_JOY)
	if selected_pet_index >= 0 and selected_pet_index < active_pets.size():
		active_pets[selected_pet_index]["joy"] = joy
	EventBus.joy_changed.emit(joy, MAX_JOY)

## Adds joy (or removes if negative)
func add_joy(amount: float) -> void:
	set_joy(joy + amount)

## Returns current active pet joy
func get_active_joy() -> float:
	if selected_pet_index >= 0 and selected_pet_index < active_pets.size():
		return float(active_pets[selected_pet_index].get("joy", joy))
	return joy

## Returns joy of specific pet
func get_pet_joy(pet_idx: int) -> float:
	if pet_idx >= 0 and pet_idx < active_pets.size():
		return float(active_pets[pet_idx].get("joy", 80.0))
	return 80.0

## Adjusts joy for a specific pet
func adjust_pet_joy(pet_idx: int, amount: float) -> void:
	if pet_idx >= 0 and pet_idx < active_pets.size():
		var cur = float(active_pets[pet_idx].get("joy", 80.0))
		var new_joy = clampf(cur + amount, MIN_JOY, MAX_JOY)
		active_pets[pet_idx]["joy"] = new_joy
		if pet_idx == selected_pet_index:
			joy = new_joy
			EventBus.joy_changed.emit(joy, MAX_JOY)

## Returns hunger of specific pet (0.0 to 100.0)
func get_pet_hunger(pet_idx: int) -> float:
	if pet_idx >= 0 and pet_idx < active_pets.size():
		return float(active_pets[pet_idx].get("hunger", 100.0))
	return hunger

## Sets hunger of specific pet
func set_pet_hunger(pet_idx: int, val: float) -> void:
	if pet_idx >= 0 and pet_idx < active_pets.size():
		var new_val: float = clampf(val, MIN_HUNGER, MAX_HUNGER)
		active_pets[pet_idx]["hunger"] = new_val
		if pet_idx == selected_pet_index:
			hunger = new_val

## Adjusts hunger of specific pet
func adjust_pet_hunger(pet_idx: int, delta: float) -> void:
	if pet_idx >= 0 and pet_idx < active_pets.size():
		var cur: float = float(active_pets[pet_idx].get("hunger", 100.0))
		set_pet_hunger(pet_idx, cur + delta)

## Sets focus streak
func set_streak(new_streak: int) -> void:
	streak = maxi(0, new_streak)
	EventBus.streak_changed.emit(streak)

## Increments focus streak
func increment_streak() -> void:
	set_streak(streak + 1)

## Resets focus streak (e.g. on manual skip)
func reset_streak() -> void:
	set_streak(0)

# ==============================================================================
# 🎒 INVENTORY MANAGEMENT
# ==============================================================================
## Adds an item to inventory or increases existing quantity
func add_item(item_id: String, quantity: int = 1, metadata: Dictionary = {}) -> void:
	if quantity <= 0:
		return
	
	var found: bool = false
	for item in inventory:
		if item.get("item_id", "") == item_id:
			var current_qty: int = item.get("quantity", 0)
			item["quantity"] = current_qty + quantity
			found = true
			break
			
	if not found:
		inventory.append({
			"item_id": item_id,
			"quantity": quantity,
			"metadata": metadata
		})
		
	EventBus.item_acquired.emit(item_id, quantity)
	EventBus.inventory_changed.emit(inventory)

## Removes an item from inventory
func remove_item(item_id: String, quantity: int = 1) -> bool:
	if quantity <= 0:
		return true
		
	for i in range(inventory.size() - 1, -1, -1):
		var item: Dictionary = inventory[i]
		if item.get("item_id", "") == item_id:
			var current_qty: int = item.get("quantity", 0)
			if current_qty > quantity:
				item["quantity"] = current_qty - quantity
				EventBus.item_removed.emit(item_id, quantity)
				EventBus.inventory_changed.emit(inventory)
				return true
			elif current_qty == quantity:
				inventory.remove_at(i)
				EventBus.item_removed.emit(item_id, quantity)
				EventBus.inventory_changed.emit(inventory)
				return true
			else:
				return false
	return false

## Checks if inventory has at least `quantity` of `item_id`
func has_item(item_id: String, quantity: int = 1) -> bool:
	for item in inventory:
		if item.get("item_id", "") == item_id:
			return item.get("quantity", 0) >= quantity
	return false

## Gets quantity of specific item
func get_item_count(item_id: String) -> int:
	for item in inventory:
		if item.get("item_id", "") == item_id:
			return item.get("quantity", 0)
	return 0

## Uses an item from inventory and applies stat bonuses to specified pet (or selected pet)
func use_item(item_id: String, target_pet_idx: int = -1) -> bool:
	if not has_item(item_id, 1):
		return false
		
	var item_def: Dictionary = ITEM_DEFINITIONS.get(item_id, {})
	var energy_boost: float = item_def.get("energy_boost", 0.0)
	var joy_boost: float = item_def.get("joy_boost", 0.0)
	var hunger_boost: float = item_def.get("hunger_boost", 0.0)
	if hunger_boost <= 0.0 and item_def.get("category", "") == "snack":
		hunger_boost = clampf(energy_boost * 1.0, 30.0, 100.0)
	var exp_boost: int = item_def.get("exp_boost", 0)
	
	var target_idx: int = target_pet_idx if (target_pet_idx >= 0 and target_pet_idx < active_pets.size()) else selected_pet_index
	
	if remove_item(item_id, 1):
		if target_idx >= 0 and target_idx < active_pets.size():
			var p: Dictionary = active_pets[target_idx]
			var cur_e: float = float(p.get("energy", 80.0))
			var cur_j: float = float(p.get("joy", 80.0))
			var cur_h: float = float(p.get("hunger", 100.0))
			p["energy"] = clampf(cur_e + energy_boost, MIN_ENERGY, MAX_ENERGY)
			p["joy"] = clampf(cur_j + joy_boost, MIN_JOY, MAX_JOY)
			p["hunger"] = clampf(cur_h + hunger_boost, MIN_HUNGER, MAX_HUNGER)
			
			if target_idx == selected_pet_index:
				set_energy(p["energy"])
				set_joy(p["joy"])
				hunger = p["hunger"]
				
			var p_id: String = p.get("id", "pet_shiba")
			add_pet_affection(p_id, 10)
		else:
			if energy_boost > 0.0:
				add_energy(energy_boost)
			if joy_boost > 0.0:
				add_joy(joy_boost)
			if hunger_boost > 0.0:
				hunger = clampf(hunger + hunger_boost, MIN_HUNGER, MAX_HUNGER)
				
		if exp_boost > 0:
			add_exp(exp_boost)
			
		EventBus.item_used.emit(item_id, item_def)
		EventBus.pet_fed.emit(target_idx, item_id, item_def)
		if DatabaseManager:
			DatabaseManager.save_game()
		return true
		
	return false

# ==============================================================================
# 👗 COSMETICS & ROOMS
# ==============================================================================
## Equips a cosmetic item into a slot ("head", "neck", "face", etc.) for specified pet
func equip_cosmetic(slot: String, cosmetic_id: String, pet_idx: int = -1) -> void:
	var target_idx: int = pet_idx if (pet_idx >= 0 and pet_idx < active_pets.size()) else selected_pet_index
	if target_idx >= 0 and target_idx < active_pets.size():
		var p: Dictionary = active_pets[target_idx]
		if not p.has("equipped_cosmetics") or not (p["equipped_cosmetics"] is Dictionary):
			p["equipped_cosmetics"] = {}
		p["equipped_cosmetics"][slot] = cosmetic_id
		
		if target_idx == selected_pet_index:
			equipped_cosmetics[slot] = cosmetic_id
			equipped_cosmetic = cosmetic_id
			
		EventBus.cosmetic_equipped.emit(target_idx, slot, cosmetic_id)
		check_achievement_progress("equipped_cosmetics_count", 0, get_total_equipped_cosmetics_count())
		if DatabaseManager:
			DatabaseManager.save_game()

## Unequips cosmetic from slot for specified pet
func unequip_cosmetic(slot: String, pet_idx: int = -1) -> void:
	var target_idx: int = pet_idx if (pet_idx >= 0 and pet_idx < active_pets.size()) else selected_pet_index
	if target_idx >= 0 and target_idx < active_pets.size():
		var p: Dictionary = active_pets[target_idx]
		if p.has("equipped_cosmetics") and p["equipped_cosmetics"] is Dictionary:
			p["equipped_cosmetics"].erase(slot)
			
		if target_idx == selected_pet_index:
			if equipped_cosmetics.has(slot):
				equipped_cosmetics.erase(slot)
			if equipped_cosmetic == slot:
				equipped_cosmetic = ""
				
		EventBus.cosmetic_unequipped.emit(target_idx, slot)
		check_achievement_progress("equipped_cosmetics_count", 0, get_total_equipped_cosmetics_count())
		if DatabaseManager:
			DatabaseManager.save_game()

## Checks if a specific cosmetic item is equipped on a specific pet
func is_pet_cosmetic_equipped(pet_idx: int, cosmetic_id: String) -> bool:
	if pet_idx >= 0 and pet_idx < active_pets.size():
		var p: Dictionary = active_pets[pet_idx]
		var ec = p.get("equipped_cosmetics", {})
		if ec is Dictionary:
			for s in ec.keys():
				if ec[s] == cosmetic_id:
					return true
	return false

## Checks if any active pet or current pet has cosmetic equipped
func is_cosmetic_equipped(cosmetic_id: String, pet_idx: int = -1) -> bool:
	if pet_idx >= 0:
		return is_pet_cosmetic_equipped(pet_idx, cosmetic_id)
	for i in range(active_pets.size()):
		if is_pet_cosmetic_equipped(i, cosmetic_id):
			return true
	if equipped_cosmetic == cosmetic_id:
		return true
	for s in equipped_cosmetics.keys():
		if equipped_cosmetics[s] == cosmetic_id:
			return true
	return false

## Returns which pet index is wearing the cosmetic (-1 if none)
func get_pet_wearing_cosmetic(cosmetic_id: String) -> int:
	for i in range(active_pets.size()):
		if is_pet_cosmetic_equipped(i, cosmetic_id):
			return i
	return -1

## Returns total number of cosmetics equipped across all pets
func get_total_equipped_cosmetics_count() -> int:
	var total: int = 0
	for p in active_pets:
		var ec = p.get("equipped_cosmetics", {})
		if ec is Dictionary:
			total += ec.size()
	return maxi(total, equipped_cosmetics.size())

## Returns item definition dict
func get_item_def(item_id: String) -> Dictionary:
	return ITEM_DEFINITIONS.get(item_id, {})

## Returns array of item definitions for category ("snack", "cosmetic", "decor")
func get_items_by_category(category: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for k in ITEM_DEFINITIONS.keys():
		var def: Dictionary = ITEM_DEFINITIONS[k]
		if def.get("category", "") == category:
			result.append(def)
	return result

# ==============================================================================
# 🐾 LIVING HOUSEHOLD, STUDY BUDDY & EXPEDITIONS
# ==============================================================================
## Returns current designated study buddy index (-1 if none, falls back to 0 if valid)
func get_study_buddy_idx() -> int:
	if study_buddy_idx >= 0 and study_buddy_idx < active_pets.size():
		return study_buddy_idx
	return 0 if not active_pets.is_empty() else -1

## Assigns a companion to be the primary study buddy during focus sprints
func assign_study_buddy(room_filter: String = "") -> int:
	if active_pets.is_empty():
		study_buddy_idx = -1
		return -1
	
	var candidates: Array[int] = []
	for i in range(active_pets.size()):
		var p = active_pets[i]
		if p.get("is_outside", false):
			continue
		if room_filter != "" and p.get("room", "") != room_filter:
			continue
		candidates.append(i)
	
	if not candidates.is_empty():
		study_buddy_idx = candidates.pick_random()
	else:
		# Fallback to any non-outside pet or selected_pet_index
		study_buddy_idx = selected_pet_index if selected_pet_index < active_pets.size() else 0
	
	return study_buddy_idx

## Clears the current study buddy assignment
func clear_study_buddy() -> void:
	study_buddy_idx = -1

## Returns true if a pet is a recent newcomer (under 10 minutes since adoption)
func is_pet_newcomer(pet_idx: int) -> bool:
	if pet_idx < 0 or pet_idx >= active_pets.size():
		return false
	var adopted_at: int = int(active_pets[pet_idx].get("adopted_at_unix", 0))
	if adopted_at <= 0:
		return false # Initial or legacy pet, no grace period
	var elapsed = Time.get_unix_time_from_system() - adopted_at
	return elapsed < 600 # 10 minute grace period

## Returns true if a pet is currently outdoors on an expedition
func is_pet_outside(pet_idx: int) -> bool:
	if pet_idx >= 0 and pet_idx < active_pets.size():
		return active_pets[pet_idx].get("is_outside", false) == true
	return false

## Returns remaining seconds for a pet's outdoor expedition
func get_pet_expedition_remaining(pet_idx: int) -> float:
	if not is_pet_outside(pet_idx):
		return 0.0
	var end_unix = int(active_pets[pet_idx].get("expedition_end_unix", 0))
	var cur_unix = int(Time.get_unix_time_from_system())
	return maxf(0.0, float(end_unix - cur_unix))

## Starts an autonomous or requested outdoor stroll / expedition for a pet
func start_pet_expedition(pet_idx: int, duration_sec: float = 0.0, destination: String = "garden") -> bool:
	if pet_idx < 0 or pet_idx >= active_pets.size():
		return false
	if is_pet_outside(pet_idx) or is_pet_newcomer(pet_idx):
		return false
		
	if duration_sec <= 0.0:
		duration_sec = randf_range(180.0, 300.0) # 3 to 5 minutes as requested
		
	var cur_unix = int(Time.get_unix_time_from_system())
	active_pets[pet_idx]["is_outside"] = true
	active_pets[pet_idx]["expedition_end_unix"] = cur_unix + int(duration_sec)
	active_pets[pet_idx]["expedition_destination"] = destination
	
	EventBus.pet_expedition_started.emit(pet_idx, duration_sec, destination)
	EventBus.pet_list_changed.emit(active_pets)
	if DatabaseManager:
		DatabaseManager.save_game()
	return true

## Completes an expedition, returns a souvenir reward dictionary, and awards stats/items
func complete_pet_expedition(pet_idx: int) -> Dictionary:
	if pet_idx < 0 or pet_idx >= active_pets.size():
		return {}
	var p: Dictionary = active_pets[pet_idx]
	p["is_outside"] = false
	p["expedition_end_unix"] = 0
	var destination = p.get("expedition_destination", "garden")
	p["expedition_destination"] = ""
	
	# Vitals & affection boost
	adjust_pet_joy(pet_idx, 15.0)
	add_pet_affection(p.get("id", ""), 10)
	
	# Roll souvenir table
	var roll = randf()
	var souvenir: Dictionary = {}
	if roll < 0.45:
		# Gold Coins
		var reward_coins = randi_range(15, 35)
		add_coins(reward_coins, "expedition_souvenir")
		souvenir = {
			"type": "coins",
			"name": "%d Gold Coins" % reward_coins,
			"amount": reward_coins,
			"icon": "🪙",
			"desc": "Found sparkling coins along the path in the %s!" % destination
		}
	elif roll < 0.80:
		# Snack item
		var snack_options = ["snack_croissant", "snack_boba", "snack_coffee", "snack_cookie"]
		var chosen_id = snack_options.pick_random()
		add_item(chosen_id, 1)
		var def = ITEM_DEFINITIONS.get(chosen_id, {})
		souvenir = {
			"type": "item",
			"item_id": chosen_id,
			"name": def.get("name", "Snack"),
			"amount": 1,
			"icon": "🥐",
			"desc": "Brought back a fresh snack found on the stroll!"
		}
	else:
		# Rare lucky find
		var reward_coins = randi_range(40, 60)
		add_coins(reward_coins, "expedition_lucky_find")
		souvenir = {
			"type": "trinket",
			"name": "Lucky Clover & %d G" % reward_coins,
			"amount": reward_coins,
			"icon": "🍀",
			"desc": "Discovered a shimmering four-leaf clover full of good luck!"
		}
		
	EventBus.pet_expedition_returned.emit(pet_idx, souvenir)
	EventBus.pet_list_changed.emit(active_pets)
	if DatabaseManager:
		DatabaseManager.save_game()
	return souvenir

## Recalls a pet immediately from outside (e.g. user whistle button)
func recall_pet_from_outside(pet_idx: int) -> bool:
	if not is_pet_outside(pet_idx):
		return false
	active_pets[pet_idx]["is_outside"] = false
	active_pets[pet_idx]["expedition_end_unix"] = 0
	active_pets[pet_idx]["expedition_destination"] = ""
	EventBus.pet_list_changed.emit(active_pets)
	if DatabaseManager:
		DatabaseManager.save_game()
	return true

## Dispatches a fetcher companion to guide a separated pet back to the active room
func send_pet_to_fetch(fetcher_idx: int, target_idx: int) -> bool:
	if fetcher_idx < 0 or fetcher_idx >= active_pets.size():
		return false
	if target_idx < 0 or target_idx >= active_pets.size():
		return false
	if fetcher_idx == target_idx:
		return false
	
	var target = active_pets[target_idx]
	if target.get("is_outside", false):
		recall_pet_from_outside(target_idx)
	target["room"] = active_view_room
	
	EventBus.pet_fetch_started.emit(fetcher_idx, target_idx)
	EventBus.pet_list_changed.emit(active_pets)
	if DatabaseManager:
		DatabaseManager.save_game()
	return true

const ROOM_ORDER: Array[String] = [
	"room_greenhouse",
	"room_kitchen",
	"room_livingroom",
	"room_bedroom",
	"room_library"
]

const ROOM_TOPOLOGY: Dictionary = {
	"room_greenhouse": {
		"name": "Greenhouse",
		"left": "",
		"right": "room_kitchen",
		"right_label": "Kitchen"
	},
	"room_kitchen": {
		"name": "Kitchen",
		"left": "room_greenhouse",
		"right": "room_livingroom",
		"left_label": "Greenhouse",
		"right_label": "Living Room"
	},
	"room_livingroom": {
		"name": "Living Room",
		"left": "room_kitchen",
		"right": "room_bedroom",
		"left_label": "Kitchen",
		"right_label": "Bedroom"
	},
	"room_bedroom": {
		"name": "Study Bedroom",
		"left": "room_livingroom",
		"right": "room_library",
		"left_label": "Living Room",
		"right_label": "Library"
	},
	"room_library": {
		"name": "Library",
		"left": "room_bedroom",
		"right": "",
		"left_label": "Bedroom"
	}
}

## Returns relative horizontal direction (-1 for Left, +1 for Right, 0 for Same) between two rooms
func get_room_direction(from_room: String, to_room: String) -> int:
	var from_idx: int = ROOM_ORDER.find(from_room)
	var to_idx: int = ROOM_ORDER.find(to_room)
	if from_idx == -1 or to_idx == -1 or from_idx == to_idx:
		return 0
	return 1 if to_idx > from_idx else -1

## Sets active room / environment currently viewed by the user
func set_view_room(room_id: String) -> void:
	if active_view_room == room_id:
		return
	active_view_room = room_id
	active_room = room_id
	if DatabaseManager:
		DatabaseManager.save_game()
	EventBus.room_changed.emit(active_view_room)

## Sets the room where the pet is currently located
func set_pet_room(room_id: String) -> void:
	if pet_room == room_id:
		return
	pet_room = room_id
	# Update active_pets array
	if not active_pets.is_empty():
		active_pets[selected_pet_index]["room"] = room_id
	EventBus.pet_room_changed.emit(pet_room)
	if DatabaseManager:
		DatabaseManager.save_game()

## Summons ALL pets to the user's current view room
func call_pet_to_view() -> void:
	pet_room = active_view_room
	# Bring every companion back to the current view room
	for p in active_pets:
		p["room"] = active_view_room
	EventBus.pet_room_changed.emit(pet_room)
	EventBus.pet_called.emit(active_view_room)
	if DatabaseManager:
		DatabaseManager.save_game()

## Returns whether the pet is in the user's current view room
func is_pet_in_current_view() -> bool:
	return pet_room == active_view_room

## Returns whether the pet is in the current room (alias for is_pet_in_current_view)
func is_pet_in_current_room() -> bool:
	return is_pet_in_current_view()

## Backwards-compatibility alias for set_view_room
func set_room(room_id: String) -> void:
	set_view_room(room_id)

# ==============================================================================
# 🪴 ROOM DECORATION MANAGEMENT
# ==============================================================================
## Places a decor item in its designated room
func place_decor(item_id: String) -> bool:
	if not has_item(item_id, 1):
		return false
	var def: Dictionary = ITEM_DEFINITIONS.get(item_id, {})
	var target_r: String = def.get("target_room", "")
	placed_decor[item_id] = true
	EventBus.decor_placed.emit(item_id, target_r, true)
	return true

## Removes/stows a placed decor item
func remove_decor(item_id: String) -> bool:
	if placed_decor.has(item_id):
		placed_decor.erase(item_id)
		var def: Dictionary = ITEM_DEFINITIONS.get(item_id, {})
		var target_r: String = def.get("target_room", "")
		EventBus.decor_placed.emit(item_id, target_r, false)
		return true
	return false

## Toggles placed state of decor item
func toggle_decor(item_id: String) -> bool:
	if is_decor_placed(item_id):
		remove_decor(item_id)
		return false
	else:
		place_decor(item_id)
		return true

## Checks if a decor item is currently placed in its room
func is_decor_placed(item_id: String) -> bool:
	return placed_decor.get(item_id, false)

## Returns array of placed decor item IDs for a specific room
func get_placed_decor_for_room(room_id: String) -> Array[String]:
	var result: Array[String] = []
	for item_id in placed_decor.keys():
		if placed_decor.get(item_id, false):
			var def: Dictionary = ITEM_DEFINITIONS.get(item_id, {})
			if def.get("target_room", "") == room_id:
				result.append(item_id)
	return result

# ==============================================================================
# 📋 SPRINT TASKS & POMODORO CAPACITY API
# ==============================================================================
## Returns sanitized tasks array with default sprint/budget metadata
func get_tasks() -> Array[Dictionary]:
	for t in tasks:
		if not t.has("category"): t["category"] = "General"
		if not t.has("priority"): t["priority"] = "medium"
		if not t.has("status"): t["status"] = "done" if t.get("completed", false) else "sprint"
		if not t.has("pomodoro_estimate"): t["pomodoro_estimate"] = 1
		if not t.has("pomodoro_spent"): t["pomodoro_spent"] = 0
		if not t.has("notes"): t["notes"] = ""
		if not t.has("created_at"): t["created_at"] = Time.get_unix_time_from_system()
		if not t.has("completed_at"): t["completed_at"] = 0
	return tasks

## Adds a new sprint task with Pomodoro budget and priority
func add_sprint_task(title: String, category: String = "General", priority: String = "medium", status: String = "sprint", pomodoros: int = 1, notes: String = "") -> Dictionary:
	var clean_t: String = title.strip_edges()
	if clean_t.is_empty():
		return {}
		
	var task: Dictionary = {
		"id": "task_%d_%d" % [int(Time.get_unix_time_from_system()), randi() % 1000],
		"title": clean_t,
		"category": category.strip_edges() if not category.strip_edges().is_empty() else "General",
		"priority": priority.to_lower(), # "high", "medium", "low"
		"status": status.to_lower(),     # "backlog", "sprint", "done"
		"pomodoro_estimate": maxi(1, pomodoros),
		"pomodoro_spent": 0,
		"notes": notes.strip_edges(),
		"completed": (status.to_lower() == "done"),
		"created_at": Time.get_unix_time_from_system(),
		"completed_at": Time.get_unix_time_from_system() if (status.to_lower() == "done") else 0
	}
	
	tasks.append(task)
	if active_task_id.is_empty() and status.to_lower() != "done":
		set_active_task(task["id"])
		
	EventBus.task_added.emit(task)
	if DatabaseManager:
		DatabaseManager.save_game()
	return task

## Backwards-compatible shorthand adding task
func add_task(title: String) -> Dictionary:
	var parsed: Dictionary = quick_parse_task(title)
	return add_sprint_task(
		parsed.get("title", title),
		parsed.get("category", "General"),
		parsed.get("priority", "medium"),
		"sprint",
		parsed.get("pomodoros", 1)
	)

## Parses quick-add syntax e.g. "Ship feature #Dev [3p] !high"
func quick_parse_task(raw_text: String) -> Dictionary:
	var text = raw_text.strip_edges()
	var category: String = "General"
	var priority: String = "medium"
	var pomodoros: int = 1
	
	# Priority parsing: !high, !urgent, !med, !low
	var p_regex = RegEx.new()
	p_regex.compile("!(high|urgent|med|medium|low)")
	var p_match = p_regex.search(text)
	if p_match:
		var p_str = p_match.get_string(1).to_lower()
		if p_str == "urgent" or p_str == "high": priority = "high"
		elif p_str == "low": priority = "low"
		else: priority = "medium"
		text = text.replace(p_match.get_string(0), "").strip_edges()
		
	# Category parsing: #Dev, #Study, #Design, #Writing, #Admin, #Lore
	var c_regex = RegEx.new()
	c_regex.compile("#(\\w+)")
	var c_match = c_regex.search(text)
	if c_match:
		var c_str = c_match.get_string(1).to_lower()
		if c_str.begins_with("dev") or c_str.begins_with("code"): category = "Development"
		elif c_str.begins_with("study") or c_str.begins_with("learn"): category = "Study"
		elif c_str.begins_with("des") or c_str.begins_with("art"): category = "Design"
		elif c_str.begins_with("writ") or c_str.begins_with("doc"): category = "Writing"
		elif c_str.begins_with("admin"): category = "Admin"
		elif c_str.begins_with("lore"): category = "Lore"
		else: category = c_match.get_string(1).capitalize()
		text = text.replace(c_match.get_string(0), "").strip_edges()
		
	# Pomodoro estimate: [3p], [2pom], [4]
	var b_regex = RegEx.new()
	b_regex.compile("\\[(\\d+)\\s*(?:p|pom|pomodoro)?\\]")
	var b_match = b_regex.search(text)
	if b_match:
		pomodoros = maxi(1, int(b_match.get_string(1)))
		text = text.replace(b_match.get_string(0), "").strip_edges()
		
	return {
		"title": text if not text.is_empty() else raw_text,
		"category": category,
		"priority": priority,
		"pomodoros": pomodoros
	}

## Updates an existing task's attributes
func update_task(task_id: String, updates: Dictionary) -> bool:
	for t in tasks:
		if t.get("id", "") == task_id:
			for k in updates.keys():
				t[k] = updates[k]
			if updates.has("completed"):
				t["status"] = "done" if updates["completed"] else "sprint"
			EventBus.task_toggled.emit(task_id, t.get("completed", false))
			if DatabaseManager:
				DatabaseManager.save_game()
			return true
	return false

## Moves a task to a different Kanban status lane ("backlog", "sprint", "done")
func move_task_status(task_id: String, new_status: String) -> bool:
	var s_clean = new_status.to_lower()
	for t in tasks:
		if t.get("id", "") == task_id:
			t["status"] = s_clean
			t["completed"] = (s_clean == "done")
			if s_clean == "done":
				t["completed_at"] = Time.get_unix_time_from_system()
			EventBus.task_toggled.emit(task_id, t["completed"])
			if DatabaseManager:
				DatabaseManager.save_game()
			return true
	return false

## Toggles a task completion state
func toggle_task(task_id: String) -> bool:
	for t in tasks:
		if t.get("id", "") == task_id:
			var next_state: bool = not t.get("completed", false)
			t["completed"] = next_state
			t["status"] = "done" if next_state else "sprint"
			t["completed_at"] = Time.get_unix_time_from_system() if next_state else 0
			EventBus.task_toggled.emit(task_id, next_state)
			if DatabaseManager:
				DatabaseManager.save_game()
			return next_state
	return false

## Deletes a task
func delete_task(task_id: String) -> bool:
	for i in range(tasks.size()):
		if tasks[i].get("id", "") == task_id:
			tasks.remove_at(i)
			if active_task_id == task_id:
				active_task_id = tasks[0]["id"] if tasks.size() > 0 else ""
				var new_title = get_active_task_title()
				EventBus.active_task_selected.emit(active_task_id, new_title)
			EventBus.task_deleted.emit(task_id)
			if DatabaseManager:
				DatabaseManager.save_game()
			return true
	return false

## Sets the active focus task and syncs category to TimerEngine
func set_active_task(task_id: String) -> void:
	active_task_id = task_id
	var t = get_active_task()
	var title: String = t.get("title", "General Deep Work") if not t.is_empty() else "General Deep Work"
	var category: String = t.get("category", "Development") if not t.is_empty() else "Development"
	EventBus.active_task_selected.emit(active_task_id, title)
	if TimerEngine:
		TimerEngine.active_task_name = title
		TimerEngine.active_category = category
	if DatabaseManager:
		DatabaseManager.save_game()

## Gets the active task Dictionary
func get_active_task() -> Dictionary:
	for t in tasks:
		if t.get("id", "") == active_task_id:
			return t
	return {}

## Gets the active task title string
func get_active_task_title() -> String:
	var t = get_active_task()
	return t.get("title", "General Deep Work") if not t.is_empty() else "General Deep Work"

## Computes comprehensive daily Sprint Capacity and Pomodoro velocity
func get_sprint_capacity() -> Dictionary:
	var all_t: Array[Dictionary] = get_tasks()
	var planned_pomodoros: int = 0
	var spent_pomodoros: int = 0
	var backlog_count: int = 0
	var sprint_count: int = 0
	var done_count: int = 0
	
	for t in all_t:
		var status = t.get("status", "sprint").to_lower()
		var p_est = int(t.get("pomodoro_estimate", 1))
		var p_spent = int(t.get("pomodoro_spent", 0))
		
		match status:
			"backlog":
				backlog_count += 1
			"sprint":
				sprint_count += 1
				planned_pomodoros += p_est
				spent_pomodoros += p_spent
			"done":
				done_count += 1
				spent_pomodoros += maxi(p_spent, p_est)
				
	var capacity_limit_poms: int = 12 # 12 Pomodoros = 5.0h deep work (Healthy Daily Ceiling)
	var velocity_pct: float = 0.0
	if planned_pomodoros > 0:
		velocity_pct = minf(100.0, float(spent_pomodoros) / float(planned_pomodoros) * 100.0)
		
	return {
		"planned_poms": planned_pomodoros,
		"spent_poms": spent_pomodoros,
		"planned_minutes": planned_pomodoros * 25,
		"spent_minutes": spent_pomodoros * 25,
		"capacity_limit_poms": capacity_limit_poms,
		"capacity_load_pct": minf(100.0, float(planned_pomodoros) / float(capacity_limit_poms) * 100.0),
		"velocity_pct": velocity_pct,
		"backlog_count": backlog_count,
		"sprint_count": sprint_count,
		"done_count": done_count
	}

# ==============================================================================
# 📜 DAILY PET QUESTS API
# ==============================================================================
## Checks date and generates fresh daily quests ONLY when crossing midnight (00:00) into a new calendar day
func check_and_generate_daily_quests() -> void:
	var today_str: String = Time.get_date_string_from_system()
	
	# If quests already exist for today's date, do NOT reset them!
	if quest_generation_date == today_str and not daily_quests.is_empty():
		return
		
	quest_generation_date = today_str
	daily_quests.clear()
	
	for tpl in QUEST_TEMPLATES:
		var q: Dictionary = {
			"id": tpl["id"],
			"title": tpl["title"],
			"description": tpl["description"],
			"icon": tpl["icon"],
			"target_type": tpl["target_type"],
			"target_count": tpl["target_count"],
			"current_count": 0,
			"reward_coins": tpl["reward_coins"],
			"reward_exp": tpl["reward_exp"],
			"claimed": false
		}
		daily_quests.append(q)
		
	EventBus.quests_updated.emit()
	if DatabaseManager:
		DatabaseManager.save_game()

## Advances progress for any active quest matching the target_type
func progress_quest(target_type: String, amount: int = 1) -> void:
	var changed: bool = false
	for q in daily_quests:
		if q.get("target_type", "") == target_type and not q.get("claimed", false):
			var cur: int = int(q.get("current_count", 0))
			var target: int = int(q.get("target_count", 1))
			if cur < target:
				q["current_count"] = mini(target, cur + amount)
				changed = true
				
	if changed:
		EventBus.quests_updated.emit()
		if DatabaseManager:
			DatabaseManager.save_game()

## Claims a completed quest reward
func claim_quest(quest_id: String) -> bool:
	for q in daily_quests:
		if q.get("id", "") == quest_id:
			var cur: int = int(q.get("current_count", 0))
			var target: int = int(q.get("target_count", 1))
			var claimed: bool = q.get("claimed", false)
			if cur >= target and not claimed:
				q["claimed"] = true
				var reward_coins: int = int(q.get("reward_coins", 100))
				var reward_exp: int = int(q.get("reward_exp", 50))
				add_coins(reward_coins, "quest_reward")
				add_exp(reward_exp)
				EventBus.quest_claimed.emit(quest_id, reward_coins, reward_exp)
				EventBus.quests_updated.emit()
				if AudioManager:
					AudioManager.play_sfx("coin")
				if DatabaseManager:
					DatabaseManager.save_game()
				return true
	return false

func _connect_quest_listeners() -> void:
	EventBus.session_completed.connect(func(type, _c, _x, _s): 
		if type == "work": 
			progress_quest("focus_session")
	)
	EventBus.item_used.connect(func(_id, data): 
		if data.get("category", "") == "snack": 
			progress_quest("feed_snack")
	)
	EventBus.room_changed.connect(func(_r): 
		progress_quest("room_change")
	)
	EventBus.pet_interacted.connect(func(t): 
		if t == "pet" or t == "cuddle": 
			progress_quest("pet_cuddle")
	)

# ==============================================================================
# 📚 FLASHCARD STUDY DECK MANAGEMENT
# ==============================================================================
## Edits an existing flashcard (with optional hint)
func edit_flashcard(card_id: String, new_q: String, new_a: String, new_subject: String = "General", new_hint: String = "") -> bool:
	var q_trimmed: String = new_q.strip_edges()
	var a_trimmed: String = new_a.strip_edges()
	if q_trimmed == "" or a_trimmed == "":
		return false
	for i in range(flashcard_deck.size()):
		if flashcard_deck[i].get("id", "") == card_id:
			flashcard_deck[i]["q"] = q_trimmed
			flashcard_deck[i]["a"] = a_trimmed
			flashcard_deck[i]["subject"] = new_subject.strip_edges() if new_subject.strip_edges() != "" else "General"
			flashcard_deck[i]["hint"] = new_hint.strip_edges()
			EventBus.flashcards_updated.emit()
			if DatabaseManager:
				DatabaseManager.save_game()
			return true
	return false

## Adds a new flashcard to the deck with SM-2 metadata and optional hint initialized
func add_flashcard(question: String, answer: String, subject: String = "General", hint: String = "") -> String:
	var q_trimmed: String = question.strip_edges()
	var a_trimmed: String = answer.strip_edges()
	if q_trimmed == "" or a_trimmed == "":
		return ""
	var card_id: String = "card_" + str(Time.get_unix_time_from_system()) + "_" + str(randi() % 1000)
	var card: Dictionary = {
		"id": card_id,
		"q": q_trimmed,
		"a": a_trimmed,
		"hint": hint.strip_edges(),
		"subject": subject.strip_edges() if subject.strip_edges() != "" else "General",
		"ef": 2.5,
		"repetitions": 0,
		"interval_days": 0,
		"last_reviewed_unix": 0,
		"next_due_unix": 0,
		"total_reviews": 0,
		"lapses": 0
	}
	flashcard_deck.append(card)
	EventBus.flashcards_updated.emit()
	if DatabaseManager:
		DatabaseManager.save_game()
	return card_id

## Deletes a flashcard by id
func delete_flashcard(card_id: String) -> bool:
	for i in range(flashcard_deck.size()):
		if flashcard_deck[i].get("id", "") == card_id:
			flashcard_deck.remove_at(i)
			EventBus.flashcards_updated.emit()
			if DatabaseManager:
				DatabaseManager.save_game()
			return true
	return false

## Returns current list of flashcards (with backwards compatibility fallback for missing SM-2 fields)
func get_flashcards() -> Array[Dictionary]:
	for card in flashcard_deck:
		if not card.has("ef"): card["ef"] = 2.5
		if not card.has("repetitions"): card["repetitions"] = 0
		if not card.has("interval_days"): card["interval_days"] = 0
		if not card.has("last_reviewed_unix"): card["last_reviewed_unix"] = 0
		if not card.has("next_due_unix"): card["next_due_unix"] = 0
		if not card.has("total_reviews"): card["total_reviews"] = 0
		if not card.has("lapses"): card["lapses"] = 0
		if not card.has("hint"): card["hint"] = ""
	return flashcard_deck

## Submits an SM-2 active recall review rating (1 = Again, 2 = Hard, 3 = Good, 4 = Easy, 5 = Perfect)
func submit_sm2_review(card_id: String, quality: int) -> Dictionary:
	var q_clamped: int = clampi(quality, 1, 5)
	var card_idx: int = -1
	for i in range(flashcard_deck.size()):
		if flashcard_deck[i].get("id", "") == card_id:
			card_idx = i
			break
			
	if card_idx == -1:
		return {}
		
	var card: Dictionary = flashcard_deck[card_idx]
	var old_ef: float = card.get("ef", 2.5)
	var old_reps: int = card.get("repetitions", 0)
	var old_interval: int = card.get("interval_days", 0)
	
	# SuperMemo SM-2 Easiness Factor formula:
	# EF' = EF + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02))
	var q_factor: float = float(5 - q_clamped)
	var new_ef: float = maxf(1.3, old_ef + (0.1 - q_factor * (0.08 + q_factor * 0.02)))
	
	var new_reps: int = old_reps
	var new_interval: int = 1
	
	if q_clamped < 3:
		# Failed recall -> Reset repetitions to 0, schedule 1 day
		new_reps = 0
		new_interval = 1
		card["lapses"] = card.get("lapses", 0) + 1
	else:
		# Passed recall -> Increment repetitions & compute interval
		if old_reps == 0:
			new_interval = 1
		elif old_reps == 1:
			new_interval = 6
		else:
			new_interval = maxi(1, int(round(float(old_interval) * new_ef)))
		new_reps = old_reps + 1
		
	var now_unix: int = int(Time.get_unix_time_from_system())
	var next_due: int = now_unix + (new_interval * 86400)
	
	card["ef"] = new_ef
	card["repetitions"] = new_reps
	card["interval_days"] = new_interval
	card["last_reviewed_unix"] = now_unix
	card["next_due_unix"] = next_due
	card["total_reviews"] = card.get("total_reviews", 0) + 1
	flashcard_deck[card_idx] = card
	
	# Gamified KP (Knowledge Points) & EXP Rewards
	var earned_kp: int = 2
	var earned_exp: int = 10
	match q_clamped:
		1: earned_kp = 1; earned_exp = 5
		2: earned_kp = 2; earned_exp = 10
		3: earned_kp = 5; earned_exp = 20
		4: earned_kp = 8; earned_exp = 35
		5: earned_kp = 12; earned_exp = 50
		
	add_knowledge_points(earned_kp, "sm2_review")
	add_exp(earned_exp)
	
	EventBus.flashcards_updated.emit()
	if DatabaseManager:
		DatabaseManager.save_game()
		
	return {
		"card": card,
		"interval": new_interval,
		"earned_kp": earned_kp,
		"earned_exp": earned_exp,
		"repetitions": new_reps,
		"ef": new_ef
	}

## Returns all flashcards currently due for spaced review
func get_due_flashcards(subject_filter: String = "all") -> Array[Dictionary]:
	var cards: Array[Dictionary] = get_flashcards()
	var now_unix: int = int(Time.get_unix_time_from_system())
	var due_list: Array[Dictionary] = []
	
	for c in cards:
		if subject_filter != "all" and not c.get("subject", "").to_lower().contains(subject_filter.to_lower()):
			continue
		var due_unix: int = int(c.get("next_due_unix", 0))
		if due_unix <= now_unix:
			due_list.append(c)
			
	return due_list

## Computes comprehensive Spaced Repetition retention, breakdown, and deck metrics
func get_srs_stats() -> Dictionary:
	var cards: Array[Dictionary] = get_flashcards()
	var now_unix: int = int(Time.get_unix_time_from_system())
	var total: int = cards.size()
	var due_count: int = 0
	var learning_count: int = 0
	var reviewing_count: int = 0
	var mastered_count: int = 0
	var total_reviews: int = 0
	var total_lapses: int = 0
	
	for c in cards:
		var due_unix: int = int(c.get("next_due_unix", 0))
		var reps: int = int(c.get("repetitions", 0))
		var ef: float = float(c.get("ef", 2.5))
		
		if due_unix <= now_unix:
			due_count += 1
			
		if reps >= 5 and ef >= 2.2:
			mastered_count += 1
		elif reps >= 2:
			reviewing_count += 1
		else:
			learning_count += 1
			
		total_reviews += int(c.get("total_reviews", 0))
		total_lapses += int(c.get("lapses", 0))
		
	var retention_pct: float = 100.0
	if total_reviews > 0:
		retention_pct = maxf(0.0, 100.0 - (float(total_lapses) / float(total_reviews) * 100.0))
		
	return {
		"total_cards": total,
		"due_cards": due_count,
		"learning_cards": learning_count,
		"reviewing_cards": reviewing_count,
		"mastered_cards": mastered_count,
		"retention_pct": retention_pct,
		"total_reviews": total_reviews
	}

## Calculates upcoming 7-day review forecast buckets
func get_srs_forecast() -> Dictionary:
	var cards: Array[Dictionary] = get_flashcards()
	var now_unix: int = int(Time.get_unix_time_from_system())
	
	var today_count: int = 0
	var tomorrow_count: int = 0
	var days_2_3_count: int = 0
	var days_4_7_count: int = 0
	var later_count: int = 0
	
	for c in cards:
		var due_unix: int = int(c.get("next_due_unix", 0))
		var diff_sec: int = due_unix - now_unix
		var diff_days: float = float(diff_sec) / 86400.0
		
		if diff_days <= 0.0:
			today_count += 1
		elif diff_days <= 1.0:
			tomorrow_count += 1
		elif diff_days <= 3.0:
			days_2_3_count += 1
		elif diff_days <= 7.0:
			days_4_7_count += 1
		else:
			later_count += 1
			
	return {
		"today": today_count,
		"tomorrow": tomorrow_count,
		"days_2_3": days_2_3_count,
		"days_4_7": days_4_7_count,
		"later": later_count
	}

## Bulk imports flashcards from Markdown, Question/Answer pairs, or CSV/TSV
func bulk_import_flashcards(raw_text: String, default_subject: String = "General") -> int:
	var lines: PackedStringArray = raw_text.split("\n")
	var imported_count: int = 0
	var pending_q: String = ""
	var pending_a: String = ""
	var pending_hint: String = ""
	var subj: String = default_subject.strip_edges() if default_subject.strip_edges() != "" else "General"
	
	for raw_line in lines:
		var line: String = raw_line.strip_edges()
		if line.is_empty():
			continue
			
		# Pattern 1: Q: ... and A: ...
		if line.begins_with("Q:") or line.begins_with("q:"):
			if not pending_q.is_empty() and not pending_a.is_empty():
				add_flashcard(pending_q, pending_a, subj, pending_hint)
				imported_count += 1
				pending_q = ""
				pending_a = ""
				pending_hint = ""
			pending_q = line.substr(2).strip_edges()
			continue
		elif line.begins_with("A:") or line.begins_with("a:"):
			pending_a = line.substr(2).strip_edges()
			if not pending_q.is_empty() and not pending_a.is_empty():
				add_flashcard(pending_q, pending_a, subj, pending_hint)
				imported_count += 1
				pending_q = ""
				pending_a = ""
				pending_hint = ""
			continue
		elif line.begins_with("Hint:") or line.begins_with("hint:"):
			pending_hint = line.substr(5).strip_edges()
			continue
			
		# Pattern 2: Front | Back (Pipe delimiter)
		if "|" in line:
			var parts = line.split("|")
			if parts.size() >= 2 and not parts[0].strip_edges().is_empty() and not parts[1].strip_edges().is_empty():
				var h_part: String = parts[2].strip_edges() if parts.size() > 2 else ""
				add_flashcard(parts[0].strip_edges(), parts[1].strip_edges(), subj, h_part)
				imported_count += 1
				continue
				
		# Pattern 3: - Term: Definition or Term: Definition
		if ":" in line:
			var clean = line
			if clean.begins_with("-") or clean.begins_with("•"):
				clean = clean.substr(1).strip_edges()
			var parts = clean.split(":", true, 1)
			if parts.size() == 2 and not parts[0].strip_edges().is_empty() and not parts[1].strip_edges().is_empty():
				add_flashcard(parts[0].strip_edges(), parts[1].strip_edges(), subj)
				imported_count += 1
				continue
				
		# Pattern 4: Tab or CSV delimiter
		if "\t" in line:
			var parts = line.split("\t")
			if parts.size() >= 2 and not parts[0].strip_edges().is_empty() and not parts[1].strip_edges().is_empty():
				var h_part: String = parts[2].strip_edges() if parts.size() > 2 else ""
				add_flashcard(parts[0].strip_edges(), parts[1].strip_edges(), subj, h_part)
				imported_count += 1
				continue
				
	# Final check for pending Q/A
	if not pending_q.is_empty() and not pending_a.is_empty():
		add_flashcard(pending_q, pending_a, subj, pending_hint)
		imported_count += 1
		
	return imported_count

## Loads pre-crafted curated Starter Packs for quick onboarding
func load_starter_deck(pack_id: String) -> int:
	var added: int = 0
	match pack_id:
		"godot":
			var godot_cards: Array[Dictionary] = [
				{"q": "What is GDScript Autoload?", "a": "A singleton node instantiated automatically at game startup, accessible globally from any script.", "s": "Godot", "h": "Think singleton pattern."},
				{"q": "How do you defer a physics or node tree modification during a signal callback?", "a": "Call `set_deferred('prop_name', value)` or `call_deferred('func_name')`.", "s": "Godot", "h": "Deferred execution."},
				{"q": "What is the replacement for Godot 3's `update()` in Godot 4 `_draw()`?", "a": "`queue_redraw()` triggers a canvas redraw on the next frame.", "s": "Godot", "h": "Queue canvas redraw."},
				{"q": "How does `_physics_process(delta)` differ from `_process(delta)`?", "a": "`_physics_process` runs at a fixed tick rate (default 60Hz) for physics; `_process` runs every render frame.", "s": "Godot", "h": "Fixed vs variable delta."},
				{"q": "What is a PackedScene in Godot?", "a": "A serialized scene resource saved to disk (`.tscn`) that can be instantiated dynamically via `instantiate()`.", "s": "Godot", "h": "Prefab / template."},
				{"q": "How do you connect a signal using a callable in GDScript?", "a": "`my_node.signal_name.connect(_on_handler_function)`", "s": "Godot", "h": "Signal connection syntax."}
			]
			for c in godot_cards:
				add_flashcard(c["q"], c["a"], c["s"], c["h"])
				added += 1
		"web":
			var web_cards: Array[Dictionary] = [
				{"q": "What is TypeScript Strict Mode?", "a": "Enables strict type-checking flags like `noImplicitAny`, `strictNullChecks`, and `strictFunctionTypes`.", "s": "TypeScript", "h": "Zero implicit any."},
				{"q": "Why must every React `useEffect` have a cleanup function when setting intervals/listeners?", "a": "To prevent memory leaks and duplicate listeners on component unmount or re-render.", "s": "TypeScript", "h": "Return teardown function."},
				{"q": "What is the CSS `image-rendering: pixelated` property used for?", "a": "Preserves crisp nearest-neighbor scaling for pixel art without anti-aliasing blur.", "s": "Design", "h": "Nearest-neighbor."},
				{"q": "What is Memoization (`useMemo` / `useCallback`)?", "a": "Caching expensive computation results or function references between renders based on dependency arrays.", "s": "TypeScript", "h": "Performance caching."}
			]
			for c in web_cards:
				add_flashcard(c["q"], c["a"], c["s"], c["h"])
				added += 1
		"lore":
			var lore_cards: Array[Dictionary] = [
				{"q": "Who is Kronos the Shiba?", "a": "Your celestial Sovereign companion who safeguards your focus sanctuary and rewards deep work with coins and KP.", "s": "Lore", "h": "Companion mascot."},
				{"q": "What is the Energy Buff Threshold in Kronos?", "a": "When Pet Energy is ≥ 70%, focus coin generation speed is boosted by +50% (+1 coin every 6.7s).", "s": "Lore", "h": "70% buff threshold."},
				{"q": "What is Flowmodoro mode?", "a": "A stop-watch style timer where you focus freely, and your break time is dynamically earned as 1/5th of focused time.", "s": "Lore", "h": "Dynamic break math."}
			]
			for c in lore_cards:
				add_flashcard(c["q"], c["a"], c["s"], c["h"])
				added += 1
				
	return added

## Exports flashcards to Notion / Obsidian Markdown format
func export_deck_markdown() -> String:
	var cards: Array[Dictionary] = get_flashcards()
	var md: String = "# 🧠 Kronos Study Deck Export\n"
	md += "*Generated on " + Time.get_datetime_string_from_system() + " • Total Cards: " + str(cards.size()) + "*\n\n---\n\n"
	
	for c in cards:
		md += "### " + c.get("q", "Question") + "\n"
		md += "- **Subject**: `" + c.get("subject", "General") + "`\n"
		var h = c.get("hint", "").strip_edges()
		if not h.is_empty():
			md += "- **Hint**: *" + h + "*\n"
		md += "- **Answer**: " + c.get("a", "Answer") + "\n"
		md += "- **SM-2 Status**: Interval: " + str(c.get("interval_days", 0)) + "d | EF: " + str(c.get("ef", 2.5)) + " | Reps: " + str(c.get("repetitions", 0)) + "\n\n"
		
	return md

## Exports flashcards to Anki CSV format
func export_deck_csv() -> String:
	var cards: Array[Dictionary] = get_flashcards()
	var csv: String = "Front,Back,Subject,Hint,IntervalDays,EF\n"
	for c in cards:
		var q = c.get("q", "").replace('"', '""')
		var a = c.get("a", "").replace('"', '""')
		var s = c.get("subject", "General").replace('"', '""')
		var h = c.get("hint", "").replace('"', '""')
		var i = str(c.get("interval_days", 0))
		var ef = str(c.get("ef", 2.5))
		csv += '"%s","%s","%s","%s",%s,%s\n' % [q, a, s, h, i, ef]
	return csv

## Records a minigame score, returns true if a new high score was set
func record_minigame_score(game_id: String, score: int) -> bool:
	var prev: int = minigame_high_scores.get(game_id, 0)
	if score > prev:
		minigame_high_scores[game_id] = score
		if DatabaseManager:
			DatabaseManager.save_game()
		return true
	return false

## Retrieves the current high score for a minigame
func get_minigame_high_score(game_id: String) -> int:
	return minigame_high_scores.get(game_id, 0)

## Logs completed focus minutes to today's date in daily_focus_history
func log_focus_minutes(minutes: int) -> void:
	if minutes <= 0:
		return
	lifetime_focus_minutes += minutes
	var date_str: String = Time.get_date_string_from_system()
	var current: int = daily_focus_history.get(date_str, 0)
	daily_focus_history[date_str] = current + minutes
	if DatabaseManager:
		DatabaseManager.save_game()

# ==============================================================================
# 💾 SERIALIZATION / DATA EXPORT
# ==============================================================================
## Exports complete game state to a Dictionary
func serialize() -> Dictionary:
	return {
		"pet_name": pet_name,
		"pet_species": pet_species,
		"level": level,
		"exp": exp,
		"coins": coins,
		"knowledge_points": knowledge_points,
		"hunger": hunger,
		"energy": energy,
		"joy": joy,
		"unlocked_rooms": unlocked_rooms.duplicate(),
		"unlocked_pets": unlocked_pets.duplicate(),
		"active_pets": active_pets.duplicate(true),
		"selected_pet_index": selected_pet_index,
		"equipped_cosmetic": equipped_cosmetic,
		
		"active_room": active_view_room,
		"active_view_room": active_view_room,
		"pet_room": pet_room,
		"inventory": inventory,
		"placed_decor": placed_decor,
		"room_lights": room_lights,
		"object_states": object_states,
		"audio_settings": audio_settings,
		"tasks": tasks,
		"active_task_id": active_task_id,
		"daily_quests": daily_quests,
		"quest_generation_date": quest_generation_date,
		"flashcard_deck": flashcard_deck,
		"unlocked_achievements": unlocked_achievements,
		"achievement_progress": achievement_progress,
		"pet_friendship": pet_friendship,
		"minigame_high_scores": minigame_high_scores,
		"daily_focus_history": daily_focus_history,
		"lifetime_focus_minutes": lifetime_focus_minutes,
		"last_saved_unix": Time.get_unix_time_from_system()
	}

## Loads state from a Dictionary
func sanitize_active_pets() -> void:
	var unique_ids = []
	for i in range(active_pets.size() - 1, -1, -1):
		var pid = active_pets[i].get("id", "")
		if unique_ids.has(pid):
			active_pets.remove_at(i)
		else:
			unique_ids.append(pid)
	if selected_pet_index >= active_pets.size():
		selected_pet_index = max(0, active_pets.size() - 1)

func deserialize(data: Dictionary) -> void:
	pet_name = data.get("pet_name", "Kronos")
	pet_species = data.get("pet_species", "shiba")
	level = data.get("level", 1)
	exp = data.get("exp", 0)
	coins = data.get("coins", 0)
	knowledge_points = data.get("knowledge_points", 0)
	energy = data.get("energy", 80.0)
	joy = data.get("joy", 80.0)
	hunger = data.get("hunger", 100.0)
	streak = data.get("streak", 0)
	
	if data.has("flashcard_deck") and data["flashcard_deck"] is Array:
		flashcard_deck.clear()
		for c in data["flashcard_deck"]:
			if c is Dictionary:
				flashcard_deck.append(c)
	
	var raw_rooms = data.get("unlocked_rooms", ["room_bedroom"])
	unlocked_rooms.clear()
	if raw_rooms is Array:
		for r in raw_rooms:
			unlocked_rooms.append(str(r))
	for default_r in ["room_bedroom", "room_livingroom", "room_library", "room_kitchen", "room_greenhouse"]:
		if not unlocked_rooms.has(default_r):
			unlocked_rooms.append(default_r)
		
	var raw_pets = data.get("unlocked_pets", ["pet_shiba"])
	unlocked_pets.clear()
	if raw_pets is Array:
		for p in raw_pets:
			unlocked_pets.append(str(p))
	for default_p in ["pet_shiba", "pet_cat", "pet_fox", "pet_bunny", "pet_penguin", "pet_redpanda", "pet_capybara", "pet_owl"]:
		if not unlocked_pets.has(default_p):
			unlocked_pets.append(default_p)
		
	
	selected_pet_index = data.get("selected_pet_index", 0)
	
	# LEGACY MIGRATION: If save has global energy/joy, grab them to migrate to first pet
	var legacy_energy = data.get("energy", 80.0)
	var legacy_joy = data.get("joy", 50.0)
	var legacy_cosmetics = data.get("equipped_cosmetics", {})
	
	var raw_active_pets = data.get("active_pets", [])
	active_pets.clear()
	if raw_active_pets is Array and raw_active_pets.size() > 0:
		var idx = 0
		for raw_ap in raw_active_pets:
			if raw_ap is Dictionary:
				var ap: Dictionary = raw_ap.duplicate(true)
				if not ap.has("energy") and idx == 0:
					ap["energy"] = legacy_energy
					ap["joy"] = legacy_joy
					ap["equipped_cosmetics"] = legacy_cosmetics
				if not ap.has("energy"):
					ap["energy"] = 80.0
					ap["joy"] = 50.0
					ap["equipped_cosmetics"] = {}
				if not ap.has("hunger"):
					ap["hunger"] = 100.0
				if not ap.has("is_outside"):
					ap["is_outside"] = false
					ap["expedition_end_unix"] = 0
					ap["expedition_destination"] = ""
					ap["adopted_at_unix"] = 0
				active_pets.append(ap)
				idx += 1
	else:
		active_pets.append({
			"id": "pet_shiba",
			"name": pet_name,
			"species": pet_species,
			"room": "room_bedroom",
			"energy": 80.0,
			"joy": 80.0,
			"hunger": 100.0,
			"equipped_cosmetics": {},
			"is_outside": false,
			"expedition_end_unix": 0,
			"expedition_destination": "",
			"adopted_at_unix": 0
		})
		
	equipped_cosmetic = data.get("equipped_cosmetic", "")
	equipped_cosmetics = data.get("equipped_cosmetics", {})
	active_view_room = data.get("active_view_room", data.get("active_room", "room_bedroom"))
	active_room = active_view_room
	pet_room = data.get("pet_room", "room_bedroom")
	
	var raw_decor = data.get("placed_decor", {})
	placed_decor.clear()
	if raw_decor is Dictionary:
		for k in raw_decor.keys():
			placed_decor[k] = raw_decor[k]
	
	var raw_lights = data.get("room_lights", {})
	if raw_lights is Dictionary:
		for k in raw_lights.keys():
			room_lights[k] = raw_lights[k]
			
	var raw_objs = data.get("object_states", {})
	if raw_objs is Dictionary:
		for k in raw_objs.keys():
			object_states[k] = raw_objs[k]
			
	var raw_audio = data.get("audio_settings", {})
	if raw_audio is Dictionary:
		for k in raw_audio.keys():
			audio_settings[k] = raw_audio[k]
	
	var raw_inv = data.get("inventory", [])
	inventory.clear()
	if raw_inv is Array:
		for item in raw_inv:
			if item is Dictionary:
				var norm_item: Dictionary = item.duplicate()
				if norm_item.has("id") and not norm_item.has("item_id"):
					norm_item["item_id"] = norm_item["id"]
				if norm_item.has("count") and not norm_item.has("quantity"):
					norm_item["quantity"] = norm_item["count"]
				inventory.append(norm_item)
				
	# If fresh profile or empty inventory, provide starter snacks
	if inventory.is_empty():
		inventory.append({"item_id": "snack_coffee", "quantity": 2, "metadata": ITEM_DEFINITIONS.get("snack_coffee", {})})
		inventory.append({"item_id": "snack_croissant", "quantity": 2, "metadata": ITEM_DEFINITIONS.get("snack_croissant", {})})
		inventory.append({"item_id": "snack_donut", "quantity": 1, "metadata": ITEM_DEFINITIONS.get("snack_donut", {})})
				
	var raw_tasks = data.get("tasks", [])
	tasks.clear()
	if raw_tasks is Array:
		for t in raw_tasks:
			if t is Dictionary:
				tasks.append(t)
	active_task_id = data.get("active_task_id", "")
	if active_task_id.is_empty() and tasks.size() > 0:
		active_task_id = tasks[0].get("id", "")
		
	var raw_quests = data.get("daily_quests", [])
	daily_quests.clear()
	if raw_quests is Array:
		for q in raw_quests:
			if q is Dictionary:
				daily_quests.append(q)
	quest_generation_date = data.get("quest_generation_date", "")
	
	var raw_achs = data.get("unlocked_achievements", [])
	unlocked_achievements.clear()
	if raw_achs is Array:
		for a in raw_achs:
			unlocked_achievements.append(str(a))
			
	var raw_prog = data.get("achievement_progress", {})
	achievement_progress.clear()
	if raw_prog is Dictionary:
		for k in raw_prog.keys():
			achievement_progress[k] = raw_prog[k]
			
	var raw_friend = data.get("pet_friendship", {})
	pet_friendship.clear()
	if raw_friend is Dictionary:
		for k in raw_friend.keys():
			pet_friendship[k] = raw_friend[k]

	var raw_scores = data.get("minigame_high_scores", {})
	minigame_high_scores = {"snack_catch": 0, "plant_bloom": 0, "memory_match": 0}
	daily_focus_history = {}
	lifetime_focus_minutes = 0
	daily_focus_history = data.get("daily_focus_history", {})
	lifetime_focus_minutes = data.get("lifetime_focus_minutes", 0)
	if raw_scores is Dictionary:
		for k in raw_scores.keys():
			minigame_high_scores[k] = int(raw_scores[k])

	check_and_generate_daily_quests()
				
	_emit_all_stats()
	EventBus.pet_list_changed.emit(active_pets)

## Sets an individual audio setting and applies volume changes
func set_audio_setting(key: String, val: Variant) -> void:
	audio_settings[key] = val
	EventBus.audio_settings_changed.emit()
	if has_node("/root/AudioManager"):
		var am = get_node("/root/AudioManager")
		if am and am.has_method("update_volumes"):
			am.update_volumes()
	if DatabaseManager:
		DatabaseManager.save_game()

func _emit_all_stats() -> void:
	EventBus.coins_changed.emit(coins, 0, "init")
	EventBus.exp_changed.emit(exp, get_exp_required_for_level(level), level)
	EventBus.energy_changed.emit(energy, MAX_ENERGY, is_energy_buffed())
	EventBus.joy_changed.emit(joy, MAX_JOY)
	EventBus.streak_changed.emit(streak)
	EventBus.inventory_changed.emit(inventory)
	EventBus.room_changed.emit(active_view_room)
	EventBus.pet_room_changed.emit(pet_room)
	EventBus.quests_updated.emit()
	EventBus.stats_updated.emit(serialize())

# ==============================================================================
# 🏆 ACHIEVEMENTS & TROPHIES API
# ==============================================================================
## Returns the full list of achievements with unlock status and current progress
func get_achievement_list() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for ach_id in ACHIEVEMENT_DEFINITIONS.keys():
		var ach = ACHIEVEMENT_DEFINITIONS[ach_id].duplicate()
		ach["is_unlocked"] = unlocked_achievements.has(ach_id)
		var stat_key: String = ach.get("target_stat", "")
		ach["current_progress"] = get_achievement_stat(stat_key)
		list.append(ach)
	return list

func is_achievement_unlocked(ach_id: String) -> bool:
	return unlocked_achievements.has(ach_id)

func get_achievement_stat(stat_name: String) -> int:
	match stat_name:
		"streak": return streak
		"unlocked_rooms_count": return unlocked_rooms.size()
		"unlocked_pets_count": return unlocked_pets.size()
		"equipped_cosmetics_count": return equipped_cosmetics.size()
		"max_affection_level":
			var max_lvl: int = 1
			for p_id in pet_friendship.keys():
				max_lvl = maxi(max_lvl, pet_friendship[p_id].get("level", 1))
			return max_lvl
		_: return int(achievement_progress.get(stat_name, 0))

## Updates progress on a tracked stat and triggers unlock if goal met
func check_achievement_progress(stat_name: String, delta: int = 1, absolute_val: int = -1) -> void:
	if absolute_val >= 0:
		achievement_progress[stat_name] = absolute_val
	else:
		achievement_progress[stat_name] = int(achievement_progress.get(stat_name, 0)) + delta
		
	var cur_val: int = get_achievement_stat(stat_name)
	
	for ach_id in ACHIEVEMENT_DEFINITIONS.keys():
		if unlocked_achievements.has(ach_id):
			continue
		var ach = ACHIEVEMENT_DEFINITIONS[ach_id]
		if ach.get("target_stat", "") == stat_name:
			var target_val: int = int(ach.get("target_value", 1))
			if cur_val >= target_val:
				unlock_achievement(ach_id)

## Explicitly unlocks an achievement and grants rewards
func unlock_achievement(ach_id: String) -> bool:
	if unlocked_achievements.has(ach_id) or not ACHIEVEMENT_DEFINITIONS.has(ach_id):
		return false
		
	unlocked_achievements.append(ach_id)
	var ach = ACHIEVEMENT_DEFINITIONS[ach_id]
	
	# Grant rewards
	var r_coins: int = int(ach.get("reward_coins", 0))
	var r_xp: int = int(ach.get("reward_xp", 0))
	var r_item: String = ach.get("reward_item", "")
	
	if r_coins > 0: add_coins(r_coins, "achievement")
	if r_xp > 0: add_exp(r_xp)
	if r_item == "Golden Laurel Wreath":
		add_item("cosmetic_laurel_wreath", 1)
		
	EventBus.achievement_unlocked.emit(ach_id, ach)
	if DatabaseManager:
		DatabaseManager.save_game()
	return true

# ==============================================================================
# 💖 PET FRIENDSHIP & AFFECTION API
# ==============================================================================
## Returns friendship data {level: int, xp: int, max_xp: int} for specified pet
func get_pet_affection(p_id: String = "") -> Dictionary:
	if p_id == "":
		p_id = active_pets[0].get("id", "pet_shiba") if active_pets.size() > 0 else "pet_shiba"
		
	if not pet_friendship.has(p_id):
		pet_friendship[p_id] = {"level": 1, "xp": 0}
		
	var data = pet_friendship[p_id]
	var lvl: int = int(data.get("level", 1))
	var xp_val: int = int(data.get("xp", 0))
	var max_xp: int = get_affection_required_for_level(lvl)
	return {"level": lvl, "xp": xp_val, "max_xp": max_xp}

func get_affection_required_for_level(lvl: int) -> int:
	match lvl:
		1: return 50
		2: return 100
		3: return 180
		4: return 300
		_: return 500

## Adds affection EXP to pet
func add_pet_affection(p_id: String = "", amount: int = 5) -> void:
	if p_id == "":
		p_id = active_pets[0].get("id", "pet_shiba") if active_pets.size() > 0 else "pet_shiba"
		
	if not pet_friendship.has(p_id):
		pet_friendship[p_id] = {"level": 1, "xp": 0}
		
	var data = pet_friendship[p_id]
	var lvl: int = int(data.get("level", 1))
	var cur_xp: int = int(data.get("xp", 0)) + amount
	var max_xp: int = get_affection_required_for_level(lvl)
	
	if cur_xp >= max_xp and lvl < 5:
		cur_xp -= max_xp
		lvl += 1
		data["level"] = lvl
		data["xp"] = cur_xp
		EventBus.affection_changed.emit(p_id, lvl, cur_xp, amount)
		check_achievement_progress("max_affection_level", 0, lvl)
		if NotificationManager:
			NotificationManager.show_toast("💖 Friendship Increased! Level %d" % lvl, NotificationManager.ToastType.SUCCESS)
	else:
		data["xp"] = cur_xp
		EventBus.affection_changed.emit(p_id, lvl, cur_xp, amount)
		
	if DatabaseManager:
		DatabaseManager.save_game()

func _connect_achievement_listeners() -> void:
	EventBus.session_completed.connect(func(type, _coins, _xp, _streak):
		check_achievement_progress("focus_sprints", 1)
		check_achievement_progress("streak", 0, streak)
		var hour: int = Time.get_time_dict_from_system().get("hour", 12)
		if hour >= 0 and hour < 5:
			check_achievement_progress("night_sprints", 1)
		add_pet_affection("", 10)
		
		# If work session completed and active task exists, increment pomodoro_spent
		if type == "work" and not active_task_id.is_empty():
			for t in tasks:
				if t.get("id", "") == active_task_id:
					t["pomodoro_spent"] = int(t.get("pomodoro_spent", 0)) + 1
					EventBus.task_toggled.emit(active_task_id, t.get("completed", false))
					break
	)
	EventBus.coins_changed.connect(func(_bal, delta, _reason):
		if delta > 0:
			check_achievement_progress("lifetime_coins", delta)
	)
	EventBus.item_used.connect(func(_item_id, item_data):
		if item_data.get("category", "") == "snack":
			check_achievement_progress("snacks_fed", 1)
			add_pet_affection("", 15)
	)
	EventBus.pet_interacted.connect(func(itype):
		if itype == "pet":
			check_achievement_progress("pets_count", 1)
			add_pet_affection("", 5)
	)
	EventBus.flashcard_reviewed.connect(func(_card_id, rating):
		check_achievement_progress("drill_reviews", 1)
		if rating == "easy":
			var cur_perfect = int(achievement_progress.get("perfect_recall_streak", 0)) + 1
			check_achievement_progress("perfect_recall_streak", 0, cur_perfect)
		else:
			achievement_progress["perfect_recall_streak"] = 0
	)
	EventBus.flashcard_created.connect(func(_cid):
		check_achievement_progress("cards_created", 1)
	)
	EventBus.cosmetic_equipped.connect(func(_pidx, _slot, _cid):
		check_achievement_progress("equipped_cosmetics_count", 0, get_total_equipped_cosmetics_count())
	)
	EventBus.pet_adopted.connect(func(_pdata, _as_h):
		check_achievement_progress("unlocked_pets_count", 0, unlocked_pets.size())
	)
	EventBus.room_unlocked.connect(func(_rid):
		check_achievement_progress("unlocked_rooms_count", 0, unlocked_rooms.size())
	)
	EventBus.room_changed.connect(func(rid):
		if rid == "room_styx":
			check_achievement_progress("visited_styx", 1)
	)

# ==============================================================================
# 🧪 DEVELOPER CHEATS & RESET HELPER (For Fast Testing)
# ==============================================================================
func reset_to_defaults() -> void:
	pet_name = "Kronos"
	pet_species = "shiba"
	level = 1
	exp = 0
	coins = 50
	knowledge_points = 0
	energy = 80.0
	joy = 80.0
	hunger = 100.0
	streak = 0
	equipped_cosmetic = ""
	equipped_cosmetics.clear()
	active_view_room = "room_bedroom"
	active_room = "room_bedroom"
	pet_room = "room_bedroom"
	inventory = [
		{"item_id": "snack_coffee", "quantity": 2, "metadata": {}},
		{"item_id": "snack_croissant", "quantity": 1, "metadata": {}}
	]
	placed_decor.clear()
	unlocked_rooms = ["room_bedroom", "room_livingroom", "room_library", "room_kitchen", "room_greenhouse"]
	unlocked_pets = ["pet_shiba", "pet_cat", "pet_fox", "pet_bunny", "pet_penguin", "pet_redpanda", "pet_capybara", "pet_owl"]
	selected_pet_index = 0
	active_pets = [
		{"id": "pet_shiba", "name": "Kronos", "species": "shiba", "room": "room_bedroom", "energy": 80.0, "joy": 50.0, "hunger": 100.0, "equipped_cosmetics": {}}
	]
	unlocked_achievements.clear()
	achievement_progress.clear()
	pet_friendship = {
		"pet_shiba": {"level": 1, "xp": 0}
	}
	minigame_high_scores = {"snack_catch": 0, "plant_bloom": 0, "memory_match": 0}
	daily_focus_history = {}
	lifetime_focus_minutes = 0
	flashcard_deck = [
		{"id": "card_1", "q": "What does UI stand for?", "a": "User Interface", "subject": "General Tech"},
		{"id": "card_2", "q": "What is the main programming language used in Godot?", "a": "GDScript", "subject": "Godot"},
		{"id": "card_3", "q": "What does API stand for?", "a": "Application Programming Interface", "subject": "General Tech"},
		{"id": "card_4", "q": "What is 'Active Recall'?", "a": "Retrieving information from memory without looking at the answer.", "subject": "Study Methods"}
	]
	EventBus.flashcards_updated.emit()
	_emit_all_stats()
	EventBus.pet_list_changed.emit(active_pets)

func dev_add_coins(amt: int = 500) -> void:
	add_coins(amt, "dev_cheat")
	if NotificationManager:
		NotificationManager.show_toast("🧪 DEV: +%d Coins added!" % amt, NotificationManager.ToastType.SUCCESS)

func dev_add_friendship(amt: int = 50) -> void:
	add_pet_affection("", amt)
	if NotificationManager:
		NotificationManager.show_toast("🧪 DEV: +%d Pet Friendship XP added!" % amt, NotificationManager.ToastType.SUCCESS)

func dev_simulate_drills(count: int = 10) -> void:
	for i in range(count):
		EventBus.flashcard_reviewed.emit("dev_card", "easy")
	if NotificationManager:
		NotificationManager.show_toast("🧪 DEV: Simulated %d Easy Drills!" % count, NotificationManager.ToastType.SUCCESS)

func dev_simulate_pets(count: int = 10) -> void:
	for i in range(count):
		EventBus.pet_interacted.emit("pet")
	if NotificationManager:
		NotificationManager.show_toast("🧪 DEV: Simulated %d Pet Cuddles!" % count, NotificationManager.ToastType.SUCCESS)

func dev_fill_vitals() -> void:
	set_energy(100.0)
	set_joy(100.0)
	if NotificationManager:
		NotificationManager.show_toast("🧪 DEV: Vitals restored to 100%!", NotificationManager.ToastType.SUCCESS)

