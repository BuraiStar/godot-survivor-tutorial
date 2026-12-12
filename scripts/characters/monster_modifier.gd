extends RefCounted
class_name MonsterModifier
## Extra power a magic or rare enemy rolls (see Enemy._roll_modifiers).
##   Magic: 1 modifier, named "<Monster> of <suffix>", e.g. "Zombie of Frost".
##   Rare:  2-3 modifiers, named from them, e.g. "Glacial Stalker" (Frost + Haste).
## Stat changes are applied once when the enemy spawns; the effects (chill,
## burn, leech, explode...) are run by Enemy through the hooks below.

## id -> settings. To add a modifier: add a row here, and if it does something
## on hit / every frame / on death, handle its id in the hooks below.
const ALL := {
	"frost": {
		"suffix": "Frost",
		"description": "Hits add cold damage and chill",
		"colour": Color(0.55, 0.8, 1.0),
		"adjectives": ["Frozen", "Glacial", "Rimed"],
		"nouns": ["Frostbite", "Chill", "Rime"],
	},
	"flames": {
		"suffix": "Flames",
		"description": "Hits add fire damage and ignite",
		"colour": Color(1.0, 0.55, 0.25),
		"adjectives": ["Burning", "Smouldering", "Infernal"],
		"nouns": ["Cinder", "Pyre", "Ember"],
	},
	"haste": {
		"suffix": "Haste",
		"description": "+40% move and +30% attack speed",
		"colour": Color(0.6, 1.0, 0.6),
		"adjectives": ["Swift", "Frenzied", "Fleet"],
		"nouns": ["Stalker", "Blur", "Runner"],
		"move_speed": 1.4,
		"attack_speed": 1.3,
	},
	"giant": {
		"suffix": "the Giant",
		"description": "Larger, +50% life, +30% damage",
		"colour": Color(0.9, 0.75, 0.55),
		"adjectives": ["Hulking", "Massive", "Towering"],
		"nouns": ["Brute", "Colossus", "Hulk"],
		"health": 1.5,
		"damage": 1.3,
		"move_speed": 0.85,
		"size": 1.3,
	},
	"vitality": {
		"suffix": "Vitality",
		"description": "+30% life, regenerates life",
		"colour": Color(1.0, 0.5, 0.5),
		"adjectives": ["Undying", "Tireless", "Mending"],
		"nouns": ["Heart", "Ward", "Pulse"],
		"health": 1.3,
	},
	"leeching": {
		"suffix": "Leeching",
		"description": "Heals from the damage it deals",
		"colour": Color(0.85, 0.3, 0.4),
		"adjectives": ["Vampiric", "Thirsting", "Bloodstained"],
		"nouns": ["Leech", "Thirst", "Fang"],
	},
	"bursting": {
		"suffix": "Bursting",
		"description": "Explodes 1s after dying (25% of its life)",
		"colour": Color(1.0, 0.85, 0.3),
		"adjectives": ["Volatile", "Swollen", "Bloated"],
		"nouns": ["Bomb", "Blast", "Pustule"],
	},
}

## Frost / Flames: extra damage of that element, as a share of the hit.
const ELEMENTAL_DAMAGE := 0.5
## Frost: how much slower the target moves, and for how long.
const CHILL_AMOUNT := 0.35
const CHILL_DURATION := 2.0
## Flames: burn for this share of the hit each second, for IGNITE_DURATION.
const IGNITE_DPS := 0.4
const IGNITE_DURATION := 3.0
const VITALITY_REGEN := 0.04
const LEECH := 1.0
## Bursting: seconds from death to the blast, its size, and its damage as a
## share of the enemy's max life.
const BURST_DELAY := 1.0
const BURST_RADIUS := 45.0
const BURST_LIFE_DAMAGE := 0.25

var id: String


static func create(id_: String) -> MonsterModifier:
	var modifier := MonsterModifier.new()
	modifier.id = id_
	return modifier


## n different random modifiers.
static func roll(count: int) -> Array[MonsterModifier]:
	var ids := ALL.keys()
	ids.shuffle()
	var result: Array[MonsterModifier] = []
	for i in mini(count, ids.size()):
		result.append(create(ids[i]))
	return result


## Rare names: an adjective from one modifier + a noun from another.
static func make_rare_name(modifiers: Array[MonsterModifier]) -> String:
	var first: Dictionary = ALL[modifiers[0].id]
	var second: Dictionary = ALL[modifiers[1 % modifiers.size()].id]
	return "%s %s" % [first["adjectives"].pick_random(), second["nouns"].pick_random()]


func get_suffix() -> String:
	return ALL[id]["suffix"]


func get_description() -> String:
	return ALL[id]["description"]


func get_colour() -> Color:
	return ALL[id]["colour"]


## A stat multiplier ("health", "damage", "move_speed", "attack_speed", "size"); 1.0 if unchanged.
func get_stat(stat: String) -> float:
	return ALL[id].get(stat, 1.0)


# --- Hooks (called by Enemy) -------------------------------------------------

## The enemy hit target for damage.
func on_hit(enemy: Enemy, target: BaseCharacter, damage: float) -> void:
	match id:
		"frost":
			target.take_damage(damage * ELEMENTAL_DAMAGE, SkillTags.Tag.COLD)
			target.apply_chill(CHILL_AMOUNT, CHILL_DURATION)
		"flames":
			target.take_damage(damage * ELEMENTAL_DAMAGE, SkillTags.Tag.FIRE)
			target.apply_ignite(damage * IGNITE_DPS, IGNITE_DURATION)
		"leeching":
			enemy.heal(damage * LEECH)


## Every physics frame.
func update(enemy: Enemy, delta: float) -> void:
	match id:
		"vitality":
			if enemy.health < enemy.max_health:
				enemy.heal(enemy.max_health * VITALITY_REGEN * delta)


## Right before the enemy is removed.
func on_death(enemy: Enemy) -> void:
	match id:
		"bursting":
			var explosion := Explosion.new()
			explosion.delay = BURST_DELAY
			explosion.radius = BURST_RADIUS
			explosion.damage = enemy.max_health * BURST_LIFE_DAMAGE
			explosion.colour = get_colour()
			explosion.position = enemy.position
			enemy.get_parent().add_child(explosion)
