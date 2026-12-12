extends Weapon
class_name AuraWeapon
## Always-on area around the wielder: every pulse damages every opponent
## inside the radius. The radius is attack_range * attack size (so Enlarge-type
## supports make it bigger). Drawn as a faint circle.

@export var aura_color: Color = Color(1.0, 0.5, 0.2)

var _drawn_radius := -1.0


## Each gem level makes the aura this much bigger.
const RADIUS_PER_GEM_LEVEL := 0.02


## The aura's radius: range scaled by attack size and gem level.
func get_attack_range() -> float:
	return super() * get_attack_size() * (1.0 + RADIUS_PER_GEM_LEVEL * (gem_level - 1))


func describe_gem_level() -> String:
	return super() + ", +%d%% radius" % roundi(RADIUS_PER_GEM_LEVEL * 100)


func attack(_target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var radius := get_attack_range()
	for other in get_wielder().get_opponents():
		if wielder.global_position.distance_to(other.global_position) <= radius:
			hit(other, get_damage())


func tick(delta: float) -> void:
	super(delta)
	if not is_equal_approx(_drawn_radius, get_attack_range()):
		queue_redraw()


func _draw() -> void:
	_drawn_radius = get_attack_range()
	draw_circle(Vector2.ZERO, _drawn_radius, Color(aura_color, 0.08))
	draw_arc(Vector2.ZERO, _drawn_radius, 0.0, TAU, 48, Color(aura_color, 0.35), 1.0)
