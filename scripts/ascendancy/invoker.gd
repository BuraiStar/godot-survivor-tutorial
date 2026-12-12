class_name Invoker
## Invoker: every 10 seconds a random spell is invoked (inspired by the
## Invoker hero's spell list):
##   Sun Strike      - a beam of sunlight crashes down on an enemy after a moment
##   Chaos Meteor    - a meteor lands and rolls on, burning what it touches
##   Tornado         - a whirlwind that tears through enemies in a line, lifting them
##   Cold Snap       - freezes an enemy; it takes cold damage over and over
##   EMP             - after a delay, a big lightning blast
##   Deafening Blast - a sound wave in front of you that knocks enemies back
##   Ice Wall        - a wall of ice that slows and chills enemies touching it
##   Alacrity        - you attack 40% faster for 6 seconds
##   Forge Spirits   - two fire spirits fight for you for 15 seconds
##   Ghost Walk      - enemies lose track of you for 3 seconds; nearby ones slow

const SPELLS := ["Sun Strike", "Chaos Meteor", "Tornado", "Cold Snap", "EMP",
	"Deafening Blast", "Ice Wall", "Alacrity", "Forge Spirits", "Ghost Walk"]


## Spell damage for the player's level and spell bonuses.
static func spell_damage(player: BaseCharacter, base: float, per_level: float) -> float:
	return (base + per_level * player.level) * player.damage_multiplier \
		* player.get_tag_damage_multiplier([SkillTags.Tag.SPELL])


## Casts a random spell; returns its name.
static func cast_random(player: BaseCharacter) -> String:
	var spell: String = SPELLS.pick_random()
	cast(player, spell)
	return spell


static func cast(player: BaseCharacter, spell: String) -> void:
	var world := player.get_parent()
	if world == null:
		return
	var tree := player.get_tree()
	var target := _target(player)
	var aim := target.global_position if target != null else player.global_position + Vector2.RIGHT * 60.0
	var direction := player.global_position.direction_to(aim)
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	DamageNumber.spawn_text(world, player.global_position + Vector2(0, -10), spell + "!", Color(1.0, 0.75, 0.35), 10)
	match spell:
		"Sun Strike":
			AscFx.blast(world, player, aim, 24.0, spell_damage(player, 40.0, 10.0),
				Color(1.0, 0.9, 0.45), SkillTags.Tag.FIRE, [SkillTags.Tag.FIRE], 1.2)
		"EMP":
			AscFx.blast(world, player, aim, 75.0, spell_damage(player, 15.0, 4.0),
				Color(0.55, 0.7, 1.0), SkillTags.Tag.LIGHTNING, [SkillTags.Tag.LIGHTNING], 1.6)
		"Deafening Blast":
			var cone := AscFx.flash(world, player.global_position, "cone", Color(0.8, 0.85, 1.0), 150.0, 0.4)
			cone.target = direction
			cone.angle = deg_to_rad(80)
			for enemy in AscFx.enemies_near(tree, player.global_position, 150.0):
				var to_enemy := enemy.global_position - player.global_position
				if absf(angle_difference(direction.angle(), to_enemy.angle())) <= deg_to_rad(40):
					enemy.take_damage(spell_damage(player, 12.0, 3.0), SkillTags.Tag.PHYSICAL)
					enemy.apply_knockback(to_enemy, AscFx.push_distance(enemy, 30.0))
					enemy.apply_chill(0.5, 2.0)
		"Alacrity":
			player.ascendancy.alacrity_left = 6.0
			AscFx.flash(world, player.global_position, "ring", Color(1.0, 0.6, 0.3), 20.0, 0.5)
		"Ghost Walk":
			player.untargetable_time = 3.0
			BaseCharacter.invalidate_living()
			AscFx.flash(world, player.global_position, "implode", Color(0.7, 0.8, 1.0), 40.0, 0.5)
			for enemy in AscFx.enemies_near(tree, player.global_position, 90.0):
				enemy.apply_chill(0.4, 3.0)
		"Forge Spirits":
			for i in 2:
				world.add_child(_forge_spirit(player, i))
		_:
			var effect := InvokerSpell.new()
			effect.kind = spell
			effect.source = player
			effect.target = target
			effect.direction = direction
			match spell:
				"Chaos Meteor":
					effect.position = aim
					effect.damage = spell_damage(player, 6.0, 1.5)
				"Tornado":
					effect.position = player.position
					effect.damage = spell_damage(player, 14.0, 4.0)
				"Cold Snap":
					effect.position = aim
					effect.damage = spell_damage(player, 6.0, 2.0)
				"Ice Wall":
					effect.position = player.position + direction * 45.0
					effect.damage = spell_damage(player, 2.0, 0.6)
			world.add_child(effect)


static func _target(player: BaseCharacter) -> BaseCharacter:
	var best: BaseCharacter = null
	var best_distance := 260.0
	for enemy in player.get_opponents():
		var distance := enemy.global_position.distance_to(player.global_position)
		if distance < best_distance:
			best = enemy
			best_distance = distance
	return best


static func _forge_spirit(player: BaseCharacter, index: int) -> Ally:
	var spirit := Ally.new()
	spirit.character_name = "Forge Spirit"
	spirit.look = "spirit"
	spirit.owner_character = player
	spirit.move_mode = Ally.Move.KEEP_DISTANCE
	spirit.keep_distance = 80.0
	spirit.floating = true
	spirit.time_left = 15.0
	spirit.max_health = 30.0 + 6.0 * player.level
	spirit.damage_multiplier = player.damage_multiplier * player.get_tag_damage_multiplier([SkillTags.Tag.SPELL])
	spirit.bar_colour = Color(1.0, 0.5, 0.2)
	spirit.position = player.position + Vector2(-14 + 28 * index, -10)
	var flame := ProjectileWeapon.new()
	flame.weapon_name = "Spirit Flame"
	flame.tags = [SkillTags.Tag.SPELL, SkillTags.Tag.PROJECTILE, SkillTags.Tag.FIRE]
	flame.attack_type = Weapon.AttackType.SPELL
	flame.min_damage = 3.0 + 1.2 * player.level
	flame.max_damage = 5.0 + 1.8 * player.level
	flame.attack_range = 170.0
	flame.attacks_per_second = 1.2
	flame.projectile_speed = 230.0
	flame.projectile_color = Color(1.0, 0.55, 0.2)
	spirit.give_weapon(flame)
	return spirit
