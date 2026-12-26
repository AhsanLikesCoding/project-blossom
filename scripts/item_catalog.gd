extends RefCounted

# Shared RPG catalog of weapons, armors, and consumables for Project Blossom.

const ITEMS := {
	# --- WEAPONS ---
	"blossom_blade": {
		"id": "blossom_blade",
		"name": "Greatsword of Blossom",
		"type": "weapon",
		"damage": 34.0,
		"desc": "Starter noble steel blade. Balanced & sharp.",
		"steel": Color(0.86, 0.90, 0.96),
		"edge": Color(1.0, 1.0, 1.0),
		"fuller": Color(0.28, 0.34, 0.44),
		"rune": Color(0.56, 0.84, 1.0),
	},
	"moonlight_cleaver": {
		"id": "moonlight_cleaver",
		"name": "Moonlight Cleaver",
		"type": "weapon",
		"damage": 52.0,
		"desc": "Pale frost-forged greatsword humming with lunar light.",
		"steel": Color(0.68, 0.88, 0.98),
		"edge": Color(0.92, 1.0, 1.0),
		"fuller": Color(0.18, 0.40, 0.56),
		"rune": Color(0.32, 0.96, 1.0),
	},
	"ember_greatsword": {
		"id": "ember_greatsword",
		"name": "Ember Greatsword",
		"type": "weapon",
		"damage": 60.0,
		"desc": "Tempered in castle furnaces; radiates golden heat.",
		"steel": Color(0.52, 0.34, 0.28),
		"edge": Color(1.0, 0.84, 0.48),
		"fuller": Color(0.26, 0.12, 0.08),
		"rune": Color(1.0, 0.46, 0.12),
	},
	"royal_claymore": {
		"id": "royal_claymore",
		"name": "Royal Golden Claymore",
		"type": "weapon",
		"damage": 65.0,
		"desc": "Ceremonial blade of the high kingdom treasury.",
		"steel": Color(0.96, 0.84, 0.46),
		"edge": Color(1.0, 0.98, 0.84),
		"fuller": Color(0.56, 0.40, 0.14),
		"rune": Color(1.0, 0.92, 0.42),
	},
	"abyssal_shadowblade": {
		"id": "abyssal_shadowblade",
		"name": "Abyssal Shadowblade",
		"type": "weapon",
		"damage": 74.0,
		"desc": "Boss relic steeped in graveyard shadows.",
		"steel": Color(0.20, 0.16, 0.28),
		"edge": Color(0.84, 0.68, 1.0),
		"fuller": Color(0.08, 0.06, 0.12),
		"rune": Color(0.76, 0.28, 1.0),
	},

	# --- ARMORS ---
	"traveler_fur": {
		"id": "traveler_fur",
		"name": "Traveler's Fur",
		"type": "armor",
		"bonus_hp": 0.0,
		"defense": 0.0,
		"desc": "Light, soft fur coat. Zero extra defense.",
		"collar_color": Color(0.32, 0.16, 0.11),
	},
	"knights_pauldron": {
		"id": "knights_pauldron",
		"name": "Knight's Pauldron",
		"type": "armor",
		"bonus_hp": 30.0,
		"defense": 0.15,
		"desc": "+30 Max HP • Reduces incoming damage by 15%.",
		"collar_color": Color(0.54, 0.56, 0.62),
	},
	"cryptbone_mail": {
		"id": "cryptbone_mail",
		"name": "Cryptbone Mail",
		"type": "armor",
		"bonus_hp": 45.0,
		"defense": 0.22,
		"desc": "+45 Max HP • Reduces incoming damage by 22%.",
		"collar_color": Color(0.72, 0.70, 0.62),
	},
	"royal_plate": {
		"id": "royal_plate",
		"name": "Royal Castle Plate",
		"type": "armor",
		"bonus_hp": 60.0,
		"defense": 0.28,
		"desc": "+60 Max HP • Reduces incoming damage by 28%.",
		"collar_color": Color(0.88, 0.70, 0.24),
	},
	"sovereign_aegis": {
		"id": "sovereign_aegis",
		"name": "Sovereign Blossom Aegis",
		"type": "armor",
		"bonus_hp": 85.0,
		"defense": 0.38,
		"desc": "Boss relic: +85 Max HP • 38% damage reduction.",
		"collar_color": Color(0.95, 0.42, 0.64),
	},

	# --- CONSUMABLES ---
	"soul_shard": {
		"id": "soul_shard",
		"name": "Sunlit Soul Shard",
		"type": "consumable",
		"use_kind": "souls",
		"value": 250,
		"desc": "Use to absorb +250 Souls immediately.",
	},
	"ember_draught": {
		"id": "ember_draught",
		"name": "Ember Draught",
		"type": "consumable",
		"use_kind": "full_restore",
		"value": 1,
		"desc": "Use to fully restore HP, FP, and Stamina.",
	},
	"golden_seed": {
		"id": "golden_seed",
		"name": "Golden Blossom Seed",
		"type": "consumable",
		"use_kind": "refill_flask",
		"value": 1,
		"desc": "Use to restore +1 Golden Flask (or +60 HP if full).",
	},
}

const ENEMY_DROPS := [
	"soul_shard",
	"ember_draught",
	"golden_seed",
	"moonlight_cleaver",
	"knights_pauldron",
]

static func get_item(item_id: String) -> Dictionary:
	return ITEMS.get(item_id, {})
