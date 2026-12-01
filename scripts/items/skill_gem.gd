extends Item
class_name SkillGem
## A gem that grants a skill. Socketed into a skill slot, it spawns its
## weapon_script on the character (like an equipped weapon does).


func _init() -> void:
	item_type = ItemType.SKILL_GEM


static func create(name: String, script: Script, info: String = "") -> SkillGem:
	var gem := SkillGem.new()
	gem.item_name = name
	gem.weapon_script = script
	gem.description = info
	return gem
