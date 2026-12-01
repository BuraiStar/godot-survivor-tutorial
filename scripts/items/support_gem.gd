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


func _init() -> void:
	item_type = ItemType.SUPPORT_GEM


func get_info_text() -> String:
	var lines: Array[String] = [item_name, "Support Gem"]
	if damage_multiplier != 1.0:
		lines.append("%+d%% more damage" % roundi((damage_multiplier - 1.0) * 100))
	if attack_speed_multiplier != 1.0:
		lines.append("%+d%% more attack speed" % roundi((attack_speed_multiplier - 1.0) * 100))
	if attack_size_multiplier != 1.0:
		lines.append("%+d%% more attack size" % roundi((attack_size_multiplier - 1.0) * 100))
	if added_projectiles != 0:
		lines.append("%+d projectiles" % added_projectiles)
	if mana_cost_multiplier != 1.0:
		lines.append("%+d%% mana cost" % roundi((mana_cost_multiplier - 1.0) * 100))
	if description != "":
		lines.append(description)
	return "\n".join(lines)
