extends Weapon
class_name Cyclone
## Skill gem (Barbarian): spin with your weapon, quickly hitting every enemy
## around you. Needs an axe, sword or mace; uses its damage.


func _init() -> void:
	weapon_name = "Cyclone"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 0.5
	weapon_speed_multiplier = 2.0  # many weak hits
	attack_type = AttackType.MELEE
	attack_range = 34.0
	mana_cost = 1.0


var _spin_left := 0.0


## Spin radius grows with attack size.
func get_attack_range() -> float:
	return super() * get_attack_size()


func attack(_target: BaseCharacter) -> void:
	var radius := get_attack_range()
	var target_group := "player" if get_wielder().is_enemy_type else "enemy"
	for node in get_tree().get_nodes_in_group(target_group):
		var other := node as BaseCharacter
		if other != null and other.health > 0.0 \
				and other.global_position.distance_to(global_position) <= radius:
			hit(other, get_damage())
	_spin_left = 0.3


func tick(delta: float) -> void:
	super(delta)
	if _spin_left > 0.0:
		_spin_left -= delta
		rotation += 18.0 * delta
	queue_redraw()


func _draw() -> void:
	if _spin_left <= 0.0:
		return
	var radius := get_attack_range()
	var colour := Color(0.95, 0.9, 0.8, 0.6)
	draw_arc(Vector2.ZERO, radius, 0.0, PI * 0.6, 12, colour, 2.0)
	draw_arc(Vector2.ZERO, radius, PI, PI * 1.6, 12, colour, 2.0)
	draw_arc(Vector2.ZERO, radius * 0.6, PI * 0.5, PI * 1.1, 10, Color(colour, 0.35), 1.0)
