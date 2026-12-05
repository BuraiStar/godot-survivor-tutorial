extends Weapon
class_name MagiSpells
## The Grand Magi Skeleton's spells (one at random every few seconds):
##   big fireball - explodes on hitting an enemy or a wall
##   black hole   - pulls enemies in and hurts them for a few seconds
##   earthquake   - a little damage to every enemy on screen

const EARTHQUAKE_AREA := Vector2(330, 190)


func _init() -> void:
	weapon_name = "Grand Magi Spells"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA, SkillTags.Tag.FIRE]
	attack_type = AttackType.SPELL
	attack_range = 210.0
	attacks_per_second = 1.0 / 3.2


func attack(target: BaseCharacter) -> void:
	var magi := get_wielder()
	var world := magi.get_parent()
	match randi() % 3:
		0:
			var ball := Projectile.new()
			ball.direction = magi.global_position.direction_to(target.global_position)
			ball.speed = 170.0
			ball.damage = get_damage()
			ball.damage_type = SkillTags.Tag.FIRE
			ball.elements = [SkillTags.Tag.FIRE]
			ball.target_groups = magi.get_target_groups()
			ball.hit_radius = 12.0
			ball.scale = Vector2.ONE * 2.2
			ball.max_distance = 320.0
			ball.color = Color(1.0, 0.5, 0.15)
			ball.source = magi
			ball.explode_radius = 50.0
			world.add_child(ball)
			ball.global_position = magi.global_position
		1:
			var hole := BlackHole.new()
			hole.damage_per_second = get_damage() * 0.5
			hole.position = target.global_position
			world.add_child(hole)
		2:
			var player: BaseCharacter = (magi as Ally).owner_character if magi is Ally else magi
			var centre := player.global_position if is_instance_valid(player) else magi.global_position
			var damage := get_damage() * 0.3
			for enemy in BaseCharacter.find_living(get_tree(), magi.get_target_groups()):
				var offset := (enemy.global_position - centre).abs()
				if offset.x <= EARTHQUAKE_AREA.x and offset.y <= EARTHQUAKE_AREA.y:
					enemy.take_damage(damage, SkillTags.Tag.PHYSICAL)
					enemy.apply_chill(0.4, 0.8)
					AscFx.flash(world, enemy.global_position, "ring", Color(0.7, 0.5, 0.3), 12.0, 0.4)
			DamageNumber.spawn_text(world, magi.global_position, "Earthquake!", Color(0.85, 0.65, 0.4), 9)
