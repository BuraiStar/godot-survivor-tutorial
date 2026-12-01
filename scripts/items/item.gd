extends Resource
class_name Item
## An item that can sit in the inventory or be equipped.
## Can be made in code (see create_weapon) or as a .tres file in the editor.

enum ItemType { WEAPON, SHIELD, HELMET, BODY_ARMOUR, GLOVES, BOOTS, BELT, RING }

@export var item_name: String = "Item"
@export var item_type: ItemType = ItemType.WEAPON
@export_multiline var description: String = ""
@export var icon: Texture2D

@export_group("Weapon")
## Weapons only: the weapon script that is spawned on the character when equipped.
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
