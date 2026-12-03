extends Resource
class_name Item
## An item that can sit in the inventory or be equipped.
## Can be made in code (see create_weapon) or as a .tres file in the editor.

enum ItemType { WEAPON, SHIELD, HELMET, BODY_ARMOUR, GLOVES, BOOTS, BELT, RING, SKILL_GEM, SUPPORT_GEM }
## Kind of weapon. Skills can require one (e.g. Fireball needs a Wand or Staff).
enum WeaponType { NONE, BOW, WAND, STAFF, AXE, SWORD, MACE }

@export var item_name: String = "Item"
@export var item_type: ItemType = ItemType.WEAPON
@export_multiline var description: String = ""
@export var icon: Texture2D
## Locked items can't be moved out of their slot (e.g. the basic Attack gem).
@export var locked: bool = false

@export_group("Weapon")
## Weapons and skill gems: the weapon script that is spawned on the character when equipped.
@export var weapon_script: Script
@export var weapon_type: WeaponType = WeaponType.NONE
## Stats that replace the weapon script's defaults (property name -> value),
## e.g. {"min_damage": 6}. Lets many weapons share one script (see ItemCatalog).
@export var weapon_stats: Dictionary = {}

@export_group("Requirements")
## Needed to equip/socket the item. 0 = no requirement.
@export var required_level: int = 0
@export var required_strength: int = 0
@export var required_dexterity: int = 0
@export var required_intelligence: int = 0

@export_group("Defences")
## Added to the character's own values while equipped.
@export var defence: float = 0.0
@export var evasion: float = 0.0
@export var spell_block: float = 0.0


static func create_weapon(name: String, script: Script) -> Item:
	var item := Item.new()
	item.item_name = name
	item.item_type = ItemType.WEAPON
	item.weapon_script = script
	return item


## Creates the Weapon node for this item, with weapon_stats applied.
func create_weapon_node() -> Weapon:
	var weapon: Weapon = weapon_script.new()
	for property in weapon_stats:
		var value = weapon_stats[property]
		if value is Array:
			(weapon.get(property) as Array).assign(value)  # keeps typed arrays (tags) typed
		else:
			weapon.set(property, value)
	if weapon_type != WeaponType.NONE:
		weapon.weapon_type = weapon_type
	if item_type == ItemType.WEAPON:
		weapon.weapon_name = item_name
	return weapon


## e.g. "Level 3, 20 Str". Empty if there are no requirements.
func get_requirements_text() -> String:
	var parts: Array[String] = []
	if required_level > 0:
		parts.append("Level %d" % required_level)
	if required_strength > 0:
		parts.append("%d Str" % required_strength)
	if required_dexterity > 0:
		parts.append("%d Dex" % required_dexterity)
	if required_intelligence > 0:
		parts.append("%d Int" % required_intelligence)
	return ", ".join(parts)


## Requirement line for the hover box, marked if the character doesn't meet it.
func _requirement_lines(character: BaseCharacter) -> Array[String]:
	var lines: Array[String] = []
	var text := get_requirements_text()
	if text != "":
		var unmet := character != null and not character.meets_requirements(self)
		lines.append("Requires " + text + ("  (NOT MET)" if unmet else ""))
	return lines


## Short text shown in the hover box. Subclasses add their own lines.
## Pass the character to mark requirements it doesn't meet.
func get_info_text(character: BaseCharacter = null) -> String:
	var type_name: String = ItemType.keys()[item_type].capitalize()
	if weapon_type != WeaponType.NONE:
		type_name = WeaponType.keys()[weapon_type].capitalize()
	var lines: Array[String] = [item_name, type_name]
	lines.append_array(_requirement_lines(character))
	if weapon_script != null:
		var weapon := create_weapon_node()
		if not weapon.required_weapon_types.is_empty():
			var unmet := character != null and character.find_attack_weapon(weapon.required_weapon_types) == null
			lines.append("Needs %s%s" % [Item.weapon_types_text(weapon.required_weapon_types), "  (NOT EQUIPPED)" if unmet else ""])
		if not weapon.tags.is_empty():
			lines.append("Tags: " + SkillTags.to_text(weapon.tags))
		if weapon.uses_weapon_damage:
			lines.append("Deals %d%% of weapon damage" % roundi(weapon.damage_effectiveness * 100))
			lines.append("Attack speed: %d%% of weapon" % roundi(weapon.weapon_speed_multiplier * 100))
		else:
			lines.append("%s damage: %d-%d" % [Weapon.AttackType.keys()[weapon.attack_type].capitalize(), weapon.min_damage, weapon.max_damage])
			lines.append("Attacks per second: %.2f" % weapon.attacks_per_second)
		lines.append("Range: %d" % weapon.attack_range)
		if weapon.mana_cost > 0.0:
			lines.append("Mana cost: %d" % weapon.mana_cost)
		if weapon.projectile_count > 1:
			lines.append("Projectiles: %d" % weapon.projectile_count)
		weapon.free()
	if defence != 0.0:
		lines.append("Defence: +%d" % defence)
	if evasion != 0.0:
		lines.append("Evasion: +%d" % evasion)
	if spell_block != 0.0:
		lines.append("Spell block: +%d%%" % spell_block)
	if description != "":
		lines.append(description)
	return "\n".join(lines)


## e.g. "an Axe, Sword or Mace", "a Wand or Staff"
static func weapon_types_text(types: Array) -> String:
	var names: Array[String] = []
	for type in types:
		names.append(WeaponType.keys()[type].capitalize())
	var text := names[-1] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " or " + names[-1]
	return ("an " if "AEIOU".contains(text[0]) else "a ") + text
