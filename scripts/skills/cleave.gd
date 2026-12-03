extends Weapon
class_name Cleave
## Skill gem: a wide swing that hits the target and every enemy close to it.
## Needs an axe or sword; uses its damage. Area grows with attack size.

## Radius around the target (before attack size) that also gets hit.
const BASE_RADIUS := 28.0


func _init() -> void:
	weapon_name = "Cleave"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD]
	uses_weapon_damage = true
	damage_effectiveness = 1.1
	weapon_speed_multiplier = 0.9
	attack_type = AttackType.MELEE
	attack_range = 50.0
	mana_cost = 3.0


func attack(target: BaseCharacter) -> void:
	var radius := BASE_RADIUS * get_attack_size()
	var target_group := "player" if get_wielder().is_enemy_type else "enemy"
	for node in get_tree().get_nodes_in_group(target_group):
		var other := node as BaseCharacter
		if other != null and other.health > 0.0 \
				and other.global_position.distance_to(target.global_position) <= radius:
			other.take_damage(get_damage())
