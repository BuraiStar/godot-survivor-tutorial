extends Item
class_name SupportGem
## Socketed next to a skill gem (up to 6 per skill). Changes that skill only.
## Multipliers stack by multiplying: two 1.3x damage supports = 1.69x.

@export_group("Support")
@export var damage_multiplier: float = 1.0
@export var attack_speed_multiplier: float = 1.0
@export var attack_size_multiplier: float = 1.0
@export var mana_cost_multiplier: float = 1.0
@export var added_projectiles: int = 0
## Chain Lightning: on hit, lightning jumps to this many more enemies.
@export var chain_bounces: int = 0
## Minion supports: life and damage of minions (Mirror Arrow's clone).
@export var minion_life_multiplier: float = 1.0
@export var minion_damage_multiplier: float = 1.0
## Super Slam: after a slam hits, the ground erupts in a ring around it
## SUPER_SLAM_DELAY seconds later, hitting for this share of a hit's damage
## (0 = none).
@export var super_slam_damage: float = 0.0
## Ancestral Slam: when the slam starts and there is another enemy in range,
## a clone appears ANCESTRAL_DELAY seconds later and does the same slam on
## that enemy, dealing this share of your damage (0 = none).
@export var ancestral_damage: float = 0.0
## Volcano Eruption: when a slam hits, a volcano opens under the main enemy
## hit (and with VOLCANO_EXTRA_CHANCE under each other one); it spits
## Volcano.BALLS molten fireballs that hit for this share of a hit's damage.
@export var volcano_damage: float = 0.0
## Generic effects (see SupportFx, Weapon.support_sum): effect -> value
## (a share, chance or count). Lesser / Greater scale them like the rest.
@export var effects := {}
## The skill must have at least one of these tags. Empty = works with any skill.
@export var supported_tags: Array[SkillTags.Tag] = []

## Every support comes as Lesser, normal and Greater versions (weaker or
## stronger, see GemCatalog.make_tier). They are one family: a skill takes
## only one gem of each family, whatever its tier.
enum Tier { LESSER, NORMAL, GREATER }
@export var tier: Tier = Tier.NORMAL
## The support's base name ("Multiple Projectiles"); "" = its item_name.
@export var family: String = ""

const SUPER_SLAM_DELAY := 0.25
const ANCESTRAL_DELAY := 0.05
const VOLCANO_EXTRA_CHANCE := 0.05


## How each generic effect reads in the tooltip: "%p" = the value as a
## percentage, "%n" = as a whole number, "%f" = with one decimal.
const EFFECT_TEXT := {
	"added_fire": "Adds %p of the hit as fire damage",
	"added_cold": "Adds %p of the hit as cold damage",
	"added_lightning": "Adds %p of the hit as lightning damage",
	"added_chaos": "Adds %p of the hit as chaos damage",
	"added_physical": "Adds %p of the hit as physical damage",
	"crit_chance": "+%p critical strike chance",
	"crit_multi": "+%p critical strike damage",
	"lucky": "%p chance to roll for a crit twice",
	"life_leech": "Leeches %p of damage as life",
	"mana_leech": "Leeches %p of damage as mana",
	"es_leech": "Leeches %p of damage as energy shield",
	"crit_leech": "Critical strikes leech %p of damage as life",
	"cull": "Kills enemies left below %p life\n(not bosses)",
	"vs_elite": "Hits deal %p extra damage to\nrare, unique and boss enemies",
	"vs_boss": "Hits deal %p extra damage to bosses",
	"vs_burning": "Hits deal %p extra damage to\nburning enemies",
	"vs_chilled": "Hits deal %p extra damage to\nchilled enemies",
	"vs_shocked": "Hits deal %p extra damage to\nshocked enemies",
	"vs_frozen": "Hits deal %p extra damage to\nfrozen enemies",
	"vs_bleeding": "Hits deal %p extra damage to\nbleeding enemies",
	"vs_poisoned": "Hits deal %p extra damage to\npoisoned enemies",
	"vs_stunned": "Hits deal %p extra damage to\nstunned enemies",
	"vs_full_life": "Hits deal %p extra damage to\nenemies at full life",
	"vs_low_life": "Hits deal %p extra damage to\nenemies below 35% life",
	"vs_close": "Hits deal %p extra damage to\nenemies close to you",
	"vs_far": "Hits deal %p extra damage to\nenemies far from you",
	"bleed_chance": "%p chance to cause bleeding",
	"crit_bleed": "Critical strikes: %p chance to\ncause bleeding",
	"poison_chance": "%p chance to poison",
	"ignite_add": "+%p chance to ignite (fire hits)",
	"burn_damage": "Ignites burn %p harder",
	"shock_add": "%p chance to shock",
	"chill_add": "%p chance to chill",
	"freeze_chance": "%p chance to freeze for 1s\n(not bosses)",
	"proliferate": "%p chance that the target's burn,\nchill and shock spread to\nenemies around it",
	"knockback_chance": "%p chance to knock back",
	"stun_chance": "%p chance to stun for 0.5s",
	"fire_burst": "%p chance for a fiery burst at the\ntarget (50% of the hit as fire)",
	"cold_burst": "%p chance for a frost burst at the\ntarget (50% of the hit as cold)",
	"lightning_burst": "%p chance for lightning to arc from\nthe target to 2 more enemies (50%)",
	"splash": "Enemies right by the target take\n%p of the hit",
	"call_targets": "Also hits %n more enemies near the\ntarget for 60% of the hit",
	"kill_explode": "Enemies it kills explode for %p of\ntheir life as fire damage",
	"kill_chain": "Enemies it kills release lightning\nthat jumps %n times",
	"kill_life": "Kills restore %p of your life",
	"kill_mana": "Kills restore %p of your mana",
	"kill_onslaught": "%p chance on kill: +20% attack\nand movement speed for 3s",
	"kill_damage": "Kills give +%p damage for 4s\n(up to 5 times)",
	"hit_rage": "Hits give +%p attack speed for 3s\n(up to 10 times)",
	"hit_shield": "Hits give a shield of %p of the\ndamage (up to 25% of your life)",
	"crit_power": "Critical strikes give +%p crit\nchance for 4s (up to 3 times)",
	"echo_chance": "%p chance to repeat the skill",
	"echo_other": "%p chance to cast it again at\nanother enemy",
	"mana_refund": "%p chance to cost no mana",
	"range": "+%p range",
	"projectile_speed": "%p projectile speed",
	"pierce": "Projectiles pierce %n more enemies",
	"ricochets": "Projectiles bounce to %n more enemies",
	"homing": "Projectiles home in on enemies",
	"explode": "Projectiles explode on impact\n(%n px radius)",
}


static func describe_effect(key: String, value: float) -> String:
	var text: String = EFFECT_TEXT.get(key, key + ": %f")
	var percent := "%d%%" % roundi(value * 100.0)
	if key == "projectile_speed":
		percent = "%+d%%" % roundi(value * 100.0)
	text = text.replace("+%p", "%+d%%" % roundi(value * 100.0))
	return text.replace("%p", percent).replace("%n", str(roundi(value))).replace("%f", "%.1f" % value)


func get_family() -> String:
	return family if family != "" else item_name


func _init() -> void:
	item_type = ItemType.SUPPORT_GEM


## Whether this support can link to a skill with these tags.
func can_support(skill_tags: Array) -> bool:
	if supported_tags.is_empty():
		return true
	for tag in supported_tags:
		if skill_tags.has(tag):
			return true
	return false


func get_info_text(character: BaseCharacter = null) -> String:
	var lines: Array[String] = [item_name, ["Lesser ", "", "Greater "][tier] + "Support Gem"]
	lines.append_array(_requirement_lines(character))
	if supported_tags.is_empty():
		lines.append("Supports: any skill")
	else:
		lines.append("Supports: %s skills" % SkillTags.to_text(supported_tags).replace(", ", " or "))
	if damage_multiplier != 1.0:
		lines.append("%+d%% more damage" % roundi((damage_multiplier - 1.0) * 100))
	if attack_speed_multiplier != 1.0:
		lines.append("%+d%% more attack speed" % roundi((attack_speed_multiplier - 1.0) * 100))
	if attack_size_multiplier != 1.0:
		lines.append("%+d%% more attack size" % roundi((attack_size_multiplier - 1.0) * 100))
	if minion_life_multiplier != 1.0:
		lines.append("%+d%% more minion life" % roundi((minion_life_multiplier - 1.0) * 100))
	if minion_damage_multiplier != 1.0:
		lines.append("%+d%% more minion damage" % roundi((minion_damage_multiplier - 1.0) * 100))
	if chain_bounces != 0:
		lines.append("On hit, lightning jumps to %d more\nenemies for %d%% of the hit's damage\n(at most %d chains a second)" % [chain_bounces, roundi(Weapon.CHAIN_DAMAGE_SHARE * 100), roundi(ChainLightning.SUPPORT_CHAINS_PER_SECOND)])
	if super_slam_damage > 0.0:
		lines.append("%.2fs after a slam hits, the earth\nerupts in a ring around it for %d%%\nof its damage" % [SUPER_SLAM_DELAY, roundi(super_slam_damage * 100)])
	if ancestral_damage > 0.0:
		lines.append("If there is another enemy in range,\na clone of you appears %.2fs after\nthe slam starts and slams it too,\nfor %d%% of your damage, then melts away" % [ANCESTRAL_DELAY, roundi(ancestral_damage * 100)])
	if volcano_damage > 0.0:
		lines.append("When a slam hits, a volcano erupts\nunder the main enemy hit (%d%% chance\nunder each other one), spitting %d\nmolten fireballs for %d%% of its\ndamage as fire" % [roundi(VOLCANO_EXTRA_CHANCE * 100), Volcano.BALLS, roundi(volcano_damage * 100)])
	if added_projectiles != 0:
		lines.append("%+d projectiles" % added_projectiles)
	for key in effects:
		lines.append(describe_effect(key, effects[key]))
	if mana_cost_multiplier != 1.0:
		lines.append("%+d%% mana cost" % roundi((mana_cost_multiplier - 1.0) * 100))
	if description != "":
		lines.append(description)
	lines.append("One %s gem per skill\n(Lesser, normal or Greater)" % get_family())
	return "\n".join(lines)
