extends Item
class_name SkillGem
## A gem that grants a skill. Socketed into a skill slot, it spawns its
## weapon_script on the character (like an equipped weapon does).
## Socketed skill gems gain the experience you gain and level up (max
## MAX_LEVEL); each level makes the skill stronger (see Weapon.gem_level).

const MAX_LEVEL := 20
## Experience from level 1 to 2; each level needs EXP_GROWTH times more.
## (Level 20 takes about 16,000 experience in total.)
const BASE_EXP := 60.0
const EXP_GROWTH := 1.25

var gem_level := 1
## Experience towards the next level.
var gem_exp := 0.0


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


func exp_to_next_level() -> float:
	return BASE_EXP * pow(EXP_GROWTH, gem_level - 1)


func is_max_level() -> bool:
	return gem_level >= MAX_LEVEL


## Adds experience; returns true if the gem levelled up.
func add_exp(amount: float) -> bool:
	if locked or weapon_script == null or is_max_level():
		return false
	gem_exp += amount
	var levelled := false
	while not is_max_level() and gem_exp >= exp_to_next_level():
		gem_exp -= exp_to_next_level()
		gem_level += 1
		levelled = true
	if is_max_level():
		gem_exp = 0.0
	return levelled


## The skill's node, set to this gem's level.
func create_weapon_node() -> Weapon:
	var weapon := super()
	weapon.gem_level = gem_level
	weapon.apply_gem_level()
	return weapon


func get_info_text(character: BaseCharacter = null) -> String:
	var lines := Array(super(character).split("\n"))
	if locked or weapon_script == null:
		return "\n".join(lines)
	var level_line := "Level %d / %d" % [gem_level, MAX_LEVEL]
	if not is_max_level():
		level_line += "   (exp %d / %d)" % [floori(gem_exp), ceili(exp_to_next_level())]
	var weapon := create_weapon_node()
	lines.insert(1, level_line)
	lines.insert(2, "Per level: " + weapon.describe_gem_level())
	weapon.free()
	return "\n".join(lines)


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
