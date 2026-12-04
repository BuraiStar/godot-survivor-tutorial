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
var _weapon_types_cache: Array = []
var _mana_cost_cache := 0.0
var _cached := false


## The skill's tags (read from its weapon script). Empty for the Attack gem,
## whose tags come from your equipped weapons instead.
func get_tags() -> Array:
	_read_script()
	return _tags_cache


## Whether using the skill costs mana (auras and the Attack gem don't).
func uses_mana() -> bool:
	_read_script()
	return _mana_cost_cache > 0.0


## Weapon types the skill needs one of (empty = any weapon, or none).
func get_required_weapon_types() -> Array:
	_read_script()
	return _weapon_types_cache


func _read_script() -> void:
	if _cached:
		return
	_cached = true
	if weapon_script != null:
		var weapon := create_weapon_node()
		_tags_cache = weapon.tags.duplicate()
		_weapon_types_cache = weapon.required_weapon_types.duplicate()
		_mana_cost_cache = weapon.mana_cost
		weapon.free()


static func create(name: String, script: Script, info: String = "") -> SkillGem:
	var gem := SkillGem.new()
	gem.item_name = name
	gem.weapon_script = script
	gem.description = info
	return gem
