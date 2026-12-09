class_name GemCatalog
## Every skill and support gem. The shop sells the skills that suit your
## class (plus auras, which anyone can use).

const T := SkillTags.Tag

## [name, script path, description, classes ("" = any class)]
const SKILLS := [
	["Magic Bolt", "res://scripts/skills/magic_bolt.gd", "Fires a slow magic bolt.", "Witch"],
	["Fireball", "res://scripts/skills/fireball.gd", "Hurls a ball of fire.", "Witch"],
	["Corpse Explosion", "res://scripts/ascendancy/corpse_explosion.gd", "Blows up to 4 corpses near you, hurting\nenemies around them (more for bigger corpses).", "Witch"],
	["Spark", "res://scripts/skills/spark.gd", "Fires 4 slow sparks that crackle along a\nwandering path, hitting each enemy once.\nThey bounce off walls.", "Witch"],
	["Summon Skeletons", "res://scripts/skills/summon_skeletons.gd", "Raises skeleton warriors from corpses\nnear you (2, +1 every 5 gem levels).\nWeaker than Ethereal Summonings.\nOnly Minion supports fit.", "Witch"],
	["Zap", "res://scripts/skills/zap.gd", "A thunder strike hits an enemy, then\nlightning jumps to the next closest\nenemy, up to 3 times. Can shock.", "Witch"],
	["Ice Trap", "res://scripts/skills/ice_trap.gd", "Throws an ice trap by an enemy. When an\nenemy steps on it, it blows up in a frost\nexplosion. Chills.", "Witch"],
	["Ice Pillar", "res://scripts/skills/ice_pillar.gd", "Raises an ice pillar in the enemies' way.\nBreak it yourself: it shatters in a frost\nexplosion and a ring of ice spikes.", "Witch"],
	["Frost Nova", "res://scripts/skills/frost_nova.gd", "Every 3 seconds, while enemies are near,\na ring of frost bursts out around you.\nChills.", "Witch"],
	["Comet", "res://scripts/skills/comet.gd", "Calls down a comet on an enemy:\nbig cold damage in an area.", "Witch"],
	["Power Shot", "res://scripts/skills/power_shot.gd", "Fires a powerful arrow.", "Ranger"],
	["Split Shot", "res://scripts/skills/split_shot.gd", "Fires 3 arrows in a fan.", "Ranger"],
	["Mirror Shot", "res://scripts/skills/mirror_shot.gd", "An arrow that bounces between\nup to 3 enemies.", "Ranger"],
	["Burning Arrow", "res://scripts/skills/burning_arrow.gd", "A flaming arrow that can ignite.", "Ranger"],
	["Arrow Barrage", "res://scripts/skills/arrow_barrage.gd", "Kneel and fire a volley into the sky:\narrows rain on an area in 3 waves,\n0.25s apart. Each wave hits everything\nin the area. You can't move while firing.", "Ranger"],
	["Bomb Barrage", "res://scripts/skills/bomb_barrage.gd", "Kneel and lob a bomb arrow: it explodes\non the target, then 4 smaller blasts go\noff around it in an X, turned 45 degrees\nfrom your shot. Fire damage.\nYou can't move while firing.", "Ranger"],
	["Mines", "res://scripts/skills/frost_mines.gd", "Kneel and fire 3 mines that land around\nyou (up to 9). An enemy stepping on one\nsets off a frost nova. Chills.\nYou can't move while firing.", "Ranger"],
	["Mirror Arrow", "res://scripts/skills/mirror_arrow.gd", "Every 15s, summons a clone with 15% of\nyour stats that taunts enemies.\nPut a skill gem that costs mana (not an\naura) in its FIRST socket: the clone uses\nit, with the other supports.", "Ranger"],
	["Heavy Strike", "res://scripts/skills/heavy_strike.gd", "A slow, heavy melee hit.", "Barbarian"],
	["Cleave", "res://scripts/skills/cleave.gd", "Hits the target and enemies around it.", "Barbarian"],
	["Leap Slam", "res://scripts/skills/leap_slam.gd", "Leap to an enemy and slam the ground,\nhitting all around and knocking them\nback (80% x the enemy's knockback\nchance; bosses never). Can't be hit\nin the air.", "Barbarian"],
	["Cyclone", "res://scripts/skills/cyclone.gd", "Spin, rapidly hitting every\nenemy around you. Each hit has a\nsmall chance to knock back (10% x the\nenemy's knockback chance; bosses never).", "Barbarian"],
	["Quake", "res://scripts/skills/quake.gd", "An upward swing that sends 5 waves\nof stone spikes out in a cone (1 to 5\nclusters). Each wave hits an enemy\nonce, with a 25% x the enemy's\nknockback chance to knock it back\n(bosses never).", "Barbarian"],
	["Burning Aura", "res://scripts/skills/burning_aura.gd", "Burns enemies around you.\nCan ignite them.", ""],
	["Frost Aura", "res://scripts/skills/frost_aura.gd", "Chills (slows) enemies around you.", ""],
	["Storm Aura", "res://scripts/skills/storm_aura.gd", "Lightning around you that can shock\nenemies (they take more damage).", ""],
	["Haste", "res://scripts/skills/haste_aura.gd", "+15% attack and cast speed,\n+10% movement speed.", ""],
]


## A skill gem by name (null if there's none).
static func create_by_name(gem_name: String) -> SkillGem:
	for row in SKILLS:
		if row[0] == gem_name:
			return create_skill(row)
	return null


## Class skills need the class's main attribute: 20, +3 per gem level.
## Any-class auras need a little of one attribute: 0, +2 per level.
const CLASS_ATTRIBUTE := {"Witch": "intelligence", "Ranger": "dexterity", "Barbarian": "strength"}
const AURA_ATTRIBUTE := {"Burning Aura": "strength", "Frost Aura": "intelligence",
	"Storm Aura": "intelligence", "Haste": "dexterity"}


static func create_skill(row: Array) -> SkillGem:
	if row[3] == "":
		return SkillGem.create(row[0], load(row[1]), row[2], AURA_ATTRIBUTE.get(row[0], ""), 0, 2)
	return SkillGem.create(row[0], load(row[1]), row[2], CLASS_ATTRIBUTE.get(row[3], ""))


static func all_skills() -> Array[Item]:
	var gems: Array[Item] = []
	for row in SKILLS:
		gems.append(create_skill(row))
	return gems


## Skill gems for a class (by character_name), including any-class ones.
static func skills_for_class(class_name_: String) -> Array[Item]:
	var gems: Array[Item] = []
	for row in SKILLS:
		if row[3] == "" or row[3] == class_name_:
			gems.append(create_skill(row))
	return gems


## Support gems: name, supported tags (empty = any skill), then effects.
static func all_supports() -> Array[Item]:
	var gems: Array[Item] = []
	gems.append(_support("Multiple Projectiles", [T.PROJECTILE], {"added_projectiles": 2, "damage_multiplier": 0.75, "mana_cost_multiplier": 1.3}))
	gems.append(_support("Brutality", [], {"damage_multiplier": 1.3, "mana_cost_multiplier": 1.2}))
	gems.append(_support("Faster Attacks", [T.ATTACK], {"attack_speed_multiplier": 1.25, "mana_cost_multiplier": 1.1}))
	gems.append(_support("Faster Casting", [T.SPELL], {"attack_speed_multiplier": 1.25, "mana_cost_multiplier": 1.1}))
	gems.append(_support("Enlarge", [T.AREA, T.PROJECTILE], {"attack_size_multiplier": 1.5}))
	gems.append(_support("Heavy Blows", [T.MELEE], {"damage_multiplier": 1.4, "attack_speed_multiplier": 0.9}))
	gems.append(_support("Searing Heat", [T.FIRE], {"damage_multiplier": 1.35}))
	gems.append(_support("Wide Aura", [T.AURA], {"attack_size_multiplier": 1.4}))
	gems.append(_support("Minion Life", [T.MINION], {"minion_life_multiplier": 1.6}))
	gems.append(_support("Chain Lightning", [T.SPELL, T.ATTACK], {"chain_bounces": 3, "mana_cost_multiplier": 1.2}))
	gems.append(_support("Minion Damage", [T.MINION], {"minion_damage_multiplier": 1.5, "mana_cost_multiplier": 1.2}))
	return gems


static func _support(name: String, supported_tags: Array, effects: Dictionary) -> SupportGem:
	var gem := SupportGem.new()
	gem.item_name = name
	gem.supported_tags.assign(supported_tags)
	for property in effects:
		gem.set(property, effects[property])
	return gem
