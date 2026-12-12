extends Node2D
class_name Puddle
## Torrent Raider: a puddle of water left where a projectile hits. Lightning
## striking a puddle also strikes every puddle touching it, up to
## MAX_LINKS puddles away, hitting every enemy standing in them.

const RADIUS := 22.0
const LIFETIME := 6.0
const MAX_PUDDLES := 30
const MAX_LINKS := 3

var _age := 0.0
var _flash := 0.0


## A new puddle at the spot, or refreshes one that's already there.
static func spawn(world: Node, at: Vector2) -> Puddle:
	var tree := world.get_tree()
	var puddles := tree.get_nodes_in_group("puddle")
	for puddle in puddles:
		if puddle.global_position.distance_to(at) < RADIUS * 0.5:
			puddle._age = 0.0
			return puddle
	if puddles.size() >= MAX_PUDDLES:
		puddles[0].queue_free()  # oldest
	var puddle := Puddle.new()
	puddle.position = at
	world.add_child(puddle)
	return puddle


func _ready() -> void:
	add_to_group("puddle")
	z_index = -1


## Puddles linked to this one (touching, then touching those...), with how
## many links away each is: [[puddle, links], ...].
func get_linked() -> Array:
	var result := [[self, 0]]
	var seen := {self: true}
	var index := 0
	while index < result.size():
		var current: Puddle = result[index][0]
		var links: int = result[index][1]
		index += 1
		if links >= MAX_LINKS:
			continue
		for other in get_tree().get_nodes_in_group("puddle"):
			if seen.has(other) or other.is_queued_for_deletion():
				continue
			if other.global_position.distance_to(current.global_position) <= RADIUS * 2.0:
				seen[other] = true
				result.append([other, links + 1])
	return result


## Lightning hits this puddle and the ones linked to it.
func strike(source: BaseCharacter, hit_damage: float) -> void:
	var damage := maxf(hit_damage * 1.5, 8.0 + 3.0 * source.level)
	var world := get_parent()
	var hit := {}
	var linked := get_linked()
	for entry in linked:
		var puddle: Puddle = entry[0]
		puddle._flash = 0.4
		AscFx.bolt(world, puddle.global_position + Vector2(randf_range(-8, 8), -120), puddle.global_position)
		for enemy in AscFx.enemies_near(get_tree(), puddle.global_position, RADIUS + 4.0):
			if not hit.has(enemy):
				hit[enemy] = true
				enemy.take_damage(damage, SkillTags.Tag.LIGHTNING)
				enemy.apply_shock(Weapon.SHOCK_AMOUNT, Weapon.SHOCK_DURATION)
	# Arcs between linked puddles.
	for i in range(1, linked.size()):
		var puddle: Puddle = linked[i][0]
		var nearest: Puddle = linked[0][0]
		for j in i:
			if linked[j][0].global_position.distance_to(puddle.global_position) <= RADIUS * 2.0:
				nearest = linked[j][0]
				break
		AscFx.bolt(world, nearest.global_position, puddle.global_position)


func _process(delta: float) -> void:
	_age += delta
	_flash = maxf(_flash - delta, 0.0)
	if _age >= LIFETIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var fade := clampf((LIFETIME - _age) / 1.0, 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
	draw_circle(Vector2.ZERO, RADIUS, Color(0.25, 0.5, 0.95, 0.35 * fade))
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 24, Color(0.5, 0.75, 1.0, 0.5 * fade), 1.0)
	if _flash > 0.0:
		draw_circle(Vector2.ZERO, RADIUS, Color(0.9, 0.95, 1.0, _flash))
