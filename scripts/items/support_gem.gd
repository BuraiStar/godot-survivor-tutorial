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
	if mana_cost_multiplier != 1.0:
		lines.append("%+d%% mana cost" % roundi((mana_cost_multiplier - 1.0) * 100))
	if description != "":
		lines.append(description)
	lines.append("One %s gem per skill\n(Lesser, normal or Greater)" % get_family())
	return "\n".join(lines)
