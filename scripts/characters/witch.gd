extends BaseCharacter
class_name Witch
## Intelligence-based caster: high mana, casts spells from a distance.


func _init() -> void:
	character_name = "Witch"
	max_health = 70.0
	max_energy_shield = 40.0
	max_mana = 120.0
	strength = 6
	intelligence = 20
	intelligence_per_level = 3
	dexterity = 10
	mana_regen = 5.0
	# Space blinks: appears at the spot instantly, longer cooldown than a dash.
	dash_is_blink = true
	dash_distance = 110.0
	dash_cooldown = 2.5


func create_starting_item() -> Item:
	return ItemCatalog.create("Tree Branch")
