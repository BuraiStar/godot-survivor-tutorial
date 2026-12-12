extends Item
class_name SkillGem
## A gem that grants a skill. Socketed into a skill slot, it spawns its
## weapon_script on the character (like an equipped weapon does).
## Socketed skill gems gain the experience you gain. Once a gem has enough,
## you level it up yourself (button in the Skill Gems panel, max MAX_LEVEL):
## each level makes the skill stronger (see Weapon.gem_level) but costs
## more mana and needs more of its attribute (20 + 3 per level, e.g.
## Fireball level 3 needs 26 Int, level 4 needs 29). A gem whose needs you
## don't meet can't be levelled or socketed.

const MAX_LEVEL := 20
## Experience from level 1 to 2; each level needs EXP_GROWTH times more.
## (Level 20 takes about 16,000 experience in total.)
const BASE_EXP := 60.0
const EXP_GROWTH := 1.25

## Mana cost goes up this much per level (+6%).
const MANA_COST_PER_LEVEL := 0.06

var gem_level := 1
## Alt colour of the skill's effects (SkillPalette index, 0 = Default).
var palette_index := 0
## Experience towards the next level (stops when full: level it up).
var gem_exp := 0.0
## The attribute the gem needs ("strength", "dexterity", "intelligence"
## or "" for none), how much at level 1, and how much more per level.
var attribute := ""
var base_requirement := 20
var requirement_per_level := 3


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
var _inner_filter_cache := "mana"
var _minion_only_cache := false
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


## Adds experience (up to what the next level needs); returns true when
## the gem has just become ready to level up.
func add_exp(amount: float) -> bool:
	if locked or weapon_script == null or is_max_level() or is_ready_to_level():
		return false
	gem_exp = minf(gem_exp + amount, exp_to_next_level())
	return is_ready_to_level()


## Has the experience for the next level (it still needs the attribute).
func is_ready_to_level() -> bool:
	return not is_max_level() and weapon_script != null and gem_exp >= exp_to_next_level()


## How much of its attribute the gem needs at a level.
func requirement_for_level(level_: int) -> int:
	if attribute == "":
		return 0
	return base_requirement + requirement_per_level * (level_ - 1)


## Sets required_strength / dexterity / intelligence for the current level.
func update_requirements() -> void:
	required_strength = 0
	required_dexterity = 0
	required_intelligence = 0
	if attribute != "":
		set("required_" + attribute, requirement_for_level(gem_level))


## Why the gem can't be levelled up now ("" = it can).
func level_up_problem(character: BaseCharacter) -> String:
	if is_max_level():
		return "Max level"
	if not is_ready_to_level():
		return "Needs more experience"
	var needed := requirement_for_level(gem_level + 1)
	if attribute != "" and character != null and int(character.get(attribute)) < needed:
		return "Needs %d %s" % [needed, attribute.left(3).capitalize()]
	return ""


## Raises the level by one (check level_up_problem first).
func level_up() -> void:
	gem_level += 1
	gem_exp = 0.0
	update_requirements()


## Short text for the level-up button, e.g. "Fireball -> Lv 4 (29 Int)".
func level_up_text() -> String:
	var text := "%s -> Lv %d" % [item_name, gem_level + 1]
	if attribute != "":
		text += " (%d %s)" % [requirement_for_level(gem_level + 1), attribute.left(3).capitalize()]
	return text


## The skill's node, set to this gem's level.
func create_weapon_node() -> Weapon:
	var weapon := super()
	weapon.gem_level = gem_level
	weapon.mana_cost *= 1.0 + MANA_COST_PER_LEVEL * (gem_level - 1)
	weapon.apply_gem_level()
	return weapon


func get_info_text(character: BaseCharacter = null) -> String:
	var lines := Array(super(character).split("\n"))
	if locked or weapon_script == null:
		return "\n".join(lines)
	var level_line := "Level %d / %d" % [gem_level, MAX_LEVEL]
	if is_ready_to_level():
		level_line += "   READY TO LEVEL UP (O)"
	elif not is_max_level():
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


## MODIFIABLE skills: whether another skill gem can go in the first socket
## (see Weapon.inner_skill_filter).
func accepts_inner_skill(gem: SkillGem) -> bool:
	_read_script()
	if gem == null or gem.locked or gem.get_tags().has(SkillTags.Tag.MODIFIABLE):
		return false
	var gem_tags := gem.get_tags()
	match _inner_filter_cache:
		"aura":
			return gem_tags.has(SkillTags.Tag.AURA)
		"spell_or_melee":
			return not gem_tags.has(SkillTags.Tag.AURA) \
				and (gem_tags.has(SkillTags.Tag.SPELL) or gem_tags.has(SkillTags.Tag.MELEE))
		"any":
			return not gem_tags.has(SkillTags.Tag.AURA)
		"direct_arrow":
			# Arrows shot straight at an enemy (not ones lobbed into the air).
			return gem_tags.has(SkillTags.Tag.BOW) and gem_tags.has(SkillTags.Tag.PROJECTILE) \
				and not gem_tags.has(SkillTags.Tag.AERIAL)
	return gem.uses_mana()


## Summoning skills: only Minion supports fit.
func minion_supports_only() -> bool:
	_read_script()
	return _minion_only_cache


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
		_inner_filter_cache = weapon.inner_skill_filter
		_minion_only_cache = weapon.minion_supports_only
		weapon.free()


static func create(name: String, script: Script, info: String = "", attribute_: String = "",
		base_requirement_: int = 20, per_level: int = 3) -> SkillGem:
	var gem := SkillGem.new()
	gem.item_name = name
	gem.weapon_script = script
	gem.description = info
	gem.attribute = attribute_
	gem.base_requirement = base_requirement_
	gem.requirement_per_level = per_level
	gem.update_requirements()
	return gem
