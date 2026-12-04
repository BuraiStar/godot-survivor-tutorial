extends Node2D
class_name Projectile
## Flies in a straight line and damages the first opponent it touches.
## Drawn as a simple line until we have art for it.

var direction := Vector2.RIGHT
var speed: float = 300.0
var damage: float = 0.0
## Groups it can hit: the shooter's opponents (see BaseCharacter.get_target_groups).
var target_groups: Array = ["enemy"]
## How close (in pixels) a target must be to count as hit.
var hit_radius: float = 8.0
## Removes itself after travelling this far.
var max_distance: float = 300.0
var color := Color.WHITE
## Who fired it, told about hits for on-hit effects (may be dead by then).
var source: BaseCharacter
## Elements of the hit (fire / cold / lightning) for ailments, and whether it crit.
var elements: Array = []
var crit := false
## SkillTags.Tag the hit shows as (damage number colour).
var damage_type: int = SkillTags.Tag.PHYSICAL
## Bounces left: after a hit it flies on to the closest enemy it hasn't hit.
var ricochets: int = 0
## Fire hits: ignite chance and burn strength (from the weapon).
var ignite_chance := Weapon.IGNITE_CHANCE
var ignite_dps := Weapon.IGNITE_DPS
## How far it looks for the next enemy to bounce to.
const RICOCHET_RANGE := 160.0

var _already_hit: Array[BaseCharacter] = []

var _distance_travelled: float = 0.0


func _ready() -> void:
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	var step := speed * delta
	global_position += direction * step
	_distance_travelled += step
	# Walls and rocks stop projectiles.
	if Arena.current != null and Arena.current.is_blocked(global_position):
		queue_free()
		return

	for target in BaseCharacter.find_living(get_tree(), target_groups):
		if _already_hit.has(target):
			continue
		if global_position.distance_squared_to(target.global_position) <= hit_radius * hit_radius:
			target.take_damage(damage, damage_type, crit)
			Weapon.apply_ailments(target, damage, elements, crit, ignite_chance, ignite_dps)
			if is_instance_valid(source) and source.health > 0.0:
				source.on_hit(target, damage)
			_already_hit.append(target)
			if ricochets > 0 and _bounce_from(target):
				return
			queue_free()
			return

	if _distance_travelled >= max_distance:
		queue_free()


## Turns towards the closest enemy not hit yet. False if there is none in range.
func _bounce_from(from: BaseCharacter) -> bool:
	var best: BaseCharacter = null
	var best_distance := RICOCHET_RANGE
	for other in BaseCharacter.find_living(get_tree(), target_groups):
		if _already_hit.has(other):
			continue
		var distance := from.global_position.distance_to(other.global_position)
		if distance < best_distance:
			best = other
			best_distance = distance
	if best == null:
		return false
	ricochets -= 1
	direction = global_position.direction_to(best.global_position)
	rotation = direction.angle()
	_distance_travelled = 0.0
	return true


func _draw() -> void:
	draw_line(Vector2(-6, 0), Vector2(6, 0), color, 2.0)
