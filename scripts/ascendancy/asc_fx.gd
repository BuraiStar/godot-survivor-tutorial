class_name AscFx
## Shared helpers for ascendancy effects: finding enemies, damaging areas,
## pushing enemies (by size), and quick flashes / lightning bolts.

## Normal enemies are pushed the full amount + a bit (100-120 for 50),
## bigger ones less, bosses not at all.
const PUSH_BY_TYPE := {
	Enemy.EnemyType.NORMAL: 2.2, Enemy.EnemyType.MAGIC: 1.6, Enemy.EnemyType.RARE: 1.0,
	Enemy.EnemyType.UNIQUE: 0.6, Enemy.EnemyType.BOSS: 0.0,
}


static func push_distance(target: BaseCharacter, base: float) -> float:
	var enemy := target as Enemy
	if enemy == null:
		return base
	var factor: float = PUSH_BY_TYPE.get(enemy.enemy_type, 1.0)
	if enemy.enemy_type == Enemy.EnemyType.NORMAL:
		factor *= randf_range(0.91, 1.09)  # 100-120 for base 50
	return base * factor


## Living enemies within radius of a point.
static func enemies_near(tree: SceneTree, at: Vector2, radius: float) -> Array[BaseCharacter]:
	var result: Array[BaseCharacter] = []
	for enemy in BaseCharacter.find_living(tree, BaseCharacter.PLAYER_TARGET_GROUPS):
		if enemy.global_position.distance_to(at) <= radius:
			result.append(enemy)
	return result


## Damages every enemy in the circle (no on-hit effects, so nothing chains).
static func hit_area(tree: SceneTree, at: Vector2, radius: float, damage: float,
		damage_type: int = SkillTags.Tag.PHYSICAL, elements: Array = []) -> Array[BaseCharacter]:
	var hits := enemies_near(tree, at, radius)
	for enemy in hits:
		enemy.take_damage(damage, damage_type)
		Weapon.apply_ailments(enemy, damage, elements, false)
	return hits


## A blast that goes off after delay seconds (shows a warning circle first).
static func blast(world: Node, source: BaseCharacter, at: Vector2, radius: float, damage: float,
		colour: Color, damage_type: int, elements: Array = [], delay: float = 0.0) -> Explosion:
	var explosion := Explosion.new()
	explosion.delay = delay
	explosion.radius = radius
	explosion.damage = damage
	explosion.target_groups = BaseCharacter.PLAYER_TARGET_GROUPS
	explosion.colour = colour
	explosion.damage_type = damage_type
	explosion.elements = elements
	explosion.source = source
	explosion.position = at
	world.add_child.call_deferred(explosion)
	return explosion


static func flash(world: Node, at: Vector2, kind: String, colour: Color, radius: float, lifetime: float) -> FxFlash:
	var fx := FxFlash.new()
	fx.kind = kind
	fx.colour = colour
	fx.radius = radius
	fx.lifetime = lifetime
	fx.position = at
	world.add_child.call_deferred(fx)
	return fx


## A jagged lightning bolt between two points (world positions).
static func bolt(world: Node, from: Vector2, to: Vector2, colour: Color = Color(0.7, 0.85, 1.0),
		max_branches: int = 4) -> void:
	var fx := FxFlash.new()
	fx.kind = "bolt"
	fx.max_branches = max_branches
	fx.count_bolt()
	fx.colour = colour
	fx.lifetime = 0.25
	fx.position = from
	fx.target = to - from
	world.add_child.call_deferred(fx)


## Artillerist: one of five random effects where a projectile hit.
static func artillery(player: BaseCharacter, at: Vector2, damage: float) -> void:
	var world := player.get_parent()
	var tree := player.get_tree()
	match randi() % 5:
		0:  # explosion
			blast(world, player, at, 40.0, damage * 0.8, Color(1.0, 0.55, 0.2), SkillTags.Tag.FIRE, [SkillTags.Tag.FIRE])
		1:  # frost bomb
			blast(world, player, at, 45.0, damage * 0.6, Color(0.55, 0.85, 1.0), SkillTags.Tag.COLD, [SkillTags.Tag.COLD], 0.5)
		2:  # poison cloud
			flash(world, at, "circle", Color(0.45, 0.9, 0.3), 36.0, 0.6)
			for enemy in enemies_near(tree, at, 36.0):
				enemy.apply_dot("poison", damage * 0.4, 4.0)
		3:  # pull everything towards the spot
			flash(world, at, "implode", Color(0.7, 0.5, 1.0), 80.0, 0.35)
			for enemy in enemies_near(tree, at, 80.0):
				var offset := at - enemy.global_position
				enemy.apply_knockback(offset, maxf(offset.length() - 6.0, 0.0) * minf(push_distance(enemy, 1.0), 1.0))
		4:  # shock nova
			flash(world, at, "ring", Color(1.0, 0.95, 0.4), 50.0, 0.3)
			for enemy in hit_area(tree, at, 50.0, damage * 0.5, SkillTags.Tag.LIGHTNING):
				enemy.apply_shock(Weapon.SHOCK_AMOUNT, Weapon.SHOCK_DURATION)


## A free spot distance away from a point (walkable, not behind a wall),
## trying the given direction first and then all around. Falls back to from.
static func find_spot(from: Vector2, direction: Vector2, distance: float, radius: float = 6.0) -> Vector2:
	var arena := Arena.current
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	for i in 12:
		var turn := (i + 1) / 2 * (TAU / 12.0) * (1 if i % 2 == 0 else -1)
		for scale in [1.0, 0.7]:
			var spot: Vector2 = from + direction.rotated(turn) * distance * scale
			if arena == null or (arena.is_walkable(spot, radius) and arena.has_line_of_sight(from, spot)):
				return spot
	return from
