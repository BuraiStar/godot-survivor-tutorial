extends Weapon
class_name AuraWeapon
## Always-on area around the wielder: every pulse damages every opponent
## inside the radius. The radius is attack_range * attack size (so Enlarge-type
## supports make it bigger). Drawn as a faint circle.

@export var aura_color: Color = Color(1.0, 0.5, 0.2)

var _drawn_radius := -1.0


## The aura's radius: range scaled by attack size.
func get_attack_range() -> float:
	return super() * get_attack_size()


func attack(_target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var radius := get_attack_range()
	var target_group := "player" if wielder.is_enemy_type else "enemy"
	for node in get_tree().get_nodes_in_group(target_group):
		var other := node as BaseCharacter
		if other != null and other.health > 0.0 \
				and wielder.global_position.distance_to(other.global_position) <= radius:
			other.take_damage(get_damage())


func tick(delta: float) -> void:
	super(delta)
	if not is_equal_approx(_drawn_radius, get_attack_range()):
		queue_redraw()


func _draw() -> void:
	_drawn_radius = get_attack_range()
	draw_circle(Vector2.ZERO, _drawn_radius, Color(aura_color, 0.08))
	draw_arc(Vector2.ZERO, _drawn_radius, 0.0, TAU, 48, Color(aura_color, 0.35), 1.0)
