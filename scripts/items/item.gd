extends Resource
class_name Item
## An item that can sit in the inventory or be equipped.
## Can be made in code (see create_weapon) or as a .tres file in the editor.

enum ItemType { WEAPON, SHIELD, HELMET, BODY_ARMOUR, GLOVES, BOOTS, BELT, RING, SKILL_GEM, SUPPORT_GEM }

@export var item_name: String = "Item"
@export var item_type: ItemType = ItemType.WEAPON
@export_multiline var description: String = ""
@export var icon: Texture2D
## Locked items can't be moved out of their slot (e.g. the basic Attack gem).
@export var locked: bool = false

@export_group("Weapon")
## Weapons and skill gems: the weapon script that is spawned on the character when equipped.
@export var weapon_script: Script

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


## Short text shown in the hover box. Subclasses add their own lines.
func get_info_text() -> String:
	var lines: Array[String] = [item_name, ItemType.keys()[item_type].capitalize()]
	if weapon_script != null:
		var weapon: Weapon = weapon_script.new()
		if not weapon.tags.is_empty():
			lines.append("Tags: " + SkillTags.to_text(weapon.tags))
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
