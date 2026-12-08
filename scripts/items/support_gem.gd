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
## The skill must have at least one of these tags. Empty = works with any skill.
@export var supported_tags: Array[SkillTags.Tag] = []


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
	var lines: Array[String] = [item_name, "Support Gem"]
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
	if added_projectiles != 0:
		lines.append("%+d projectiles" % added_projectiles)
	if mana_cost_multiplier != 1.0:
		lines.append("%+d%% mana cost" % roundi((mana_cost_multiplier - 1.0) * 100))
	if description != "":
		lines.append(description)
	return "\n".join(lines)
