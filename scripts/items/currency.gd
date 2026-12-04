extends Item
class_name Currency
## Stackable orbs that change items. Drag an orb onto an item in your
## inventory to use one (not on equipped items: unequip them first).

enum Kind { TRANSMUTATION, ALCHEMY, CHAOS, SCOURING }

const INFO := {
	Kind.TRANSMUTATION: ["Orb of Transmutation", "Makes a normal item magic\n(1-2 random modifiers)."],
	Kind.ALCHEMY: ["Orb of Alchemy", "Makes a normal item rare\n(4 random modifiers)."],
	Kind.CHAOS: ["Chaos Orb", "Rerolls a rare item's 4 modifiers."],
	Kind.SCOURING: ["Orb of Scouring", "Removes all modifiers,\nmaking the item normal."],
}

## Shop price of one orb.
const PRICES := {Kind.TRANSMUTATION: 8, Kind.ALCHEMY: 30, Kind.CHAOS: 40, Kind.SCOURING: 15}

@export var kind: Kind = Kind.ALCHEMY


func _init() -> void:
	item_type = ItemType.CURRENCY
	max_stack = 20


static func create(kind_: Kind, count: int = 1) -> Currency:
	var orb := Currency.new()
	orb.kind = kind_
	orb.item_name = INFO[kind_][0]
	orb.description = INFO[kind_][1] + "\nDrag onto an item in your inventory."
	orb.stack_count = count
	return orb


func get_value() -> int:
	return PRICES[kind] * stack_count


## Whether this orb does something to the target item.
func can_apply_to(target: Item) -> bool:
	if target == null or target == self or not Affixes.can_have_affixes(target):
		return false
	match kind:
		Kind.TRANSMUTATION, Kind.ALCHEMY:
			return target.rarity == Rarity.NORMAL
		Kind.CHAOS:
			return target.rarity == Rarity.RARE
		Kind.SCOURING:
			return target.rarity != Rarity.NORMAL
	return false


## Changes the target. Doesn't use up the orb (the caller does that).
func apply_to(target: Item) -> void:
	match kind:
		Kind.TRANSMUTATION:
			Affixes.make_magic(target)
		Kind.ALCHEMY, Kind.CHAOS:
			Affixes.make_rare(target)
		Kind.SCOURING:
			Affixes.make_normal(target)
