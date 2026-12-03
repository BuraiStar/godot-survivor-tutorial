extends RefCounted
class_name ItemLocation
## Points at one place an item can be: an inventory cell, an equipment slot,
## a skill gem socket or a support gem socket. Used for moving items around
## (e.g. drag and drop in the UI).

enum Kind { INVENTORY, EQUIPMENT, SKILL, SUPPORT }

## Skill slot index used for the basic Attack row (it is not one of the
## numbered skill slots).
const ATTACK_SLOT := -1

var kind: Kind
## Inventory index, Equipment.Slot, or skill slot index.
var index: int
## Support socket (0-5), only for Kind.SUPPORT.
var support_index: int


static func _make(kind_: Kind, index_: int, support_index_: int = 0) -> ItemLocation:
	var location := ItemLocation.new()
	location.kind = kind_
	location.index = index_
	location.support_index = support_index_
	return location


static func inventory(inventory_index: int) -> ItemLocation:
	return _make(Kind.INVENTORY, inventory_index)


static func equipment(slot: Equipment.Slot) -> ItemLocation:
	return _make(Kind.EQUIPMENT, slot)


static func skill(skill_slot_index: int) -> ItemLocation:
	return _make(Kind.SKILL, skill_slot_index)


static func support(skill_slot_index: int, socket: int) -> ItemLocation:
	return _make(Kind.SUPPORT, skill_slot_index, socket)


## The basic Attack gem's socket (locked).
static func attack() -> ItemLocation:
	return _make(Kind.SKILL, ATTACK_SLOT)


## A support socket of the basic Attack.
static func attack_support(socket: int) -> ItemLocation:
	return _make(Kind.SUPPORT, ATTACK_SLOT, socket)


func equals(other: ItemLocation) -> bool:
	return other != null and kind == other.kind and index == other.index \
		and support_index == other.support_index
