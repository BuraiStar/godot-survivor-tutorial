extends Item
class_name SkillGem
## A gem that grants a skill. Socketed into a skill slot, it spawns its
## weapon_script on the character (like an equipped weapon does).


func _init() -> void:
	item_type = ItemType.SKILL_GEM


## The built-in basic attack every player has: it uses your equipped
## weapons, so it has no weapon_script of its own, and it can't be removed.
static func create_basic_attack() -> SkillGem:
	var gem := SkillGem.new()
	gem.item_name = "Attack"
	gem.locked = true
	gem.description = "Attack with your equipped weapons.\nSupports here change your weapons.\nCan't be removed or swapped."
	return gem


var _tags_cache: Array = []
var _tags_cached := false


## The skill's tags (read from its weapon script). Empty for the Attack gem,
## whose tags come from your equipped weapons instead.
func get_tags() -> Array:
	if not _tags_cached:
		_tags_cached = true
		if weapon_script != null:
			var weapon: Weapon = weapon_script.new()
			_tags_cache = weapon.tags.duplicate()
			weapon.free()
	return _tags_cache


static func create(name: String, script: Script, info: String = "") -> SkillGem:
	var gem := SkillGem.new()
	gem.item_name = name
	gem.weapon_script = script
	gem.description = info
	return gem
