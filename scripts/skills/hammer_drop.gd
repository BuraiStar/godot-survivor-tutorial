extends Weapon
class_name HammerDrop
## Skill gem (Barbarian): he slams the ground and a giant hammer falls from
## the sky onto an enemy, crushing everything in a big area and stunning
## what survives. A shadow and a warning ring grow where it will land.
## Needs an axe, sword or mace.

const RADIUS := 62.0  # before attack size
const FALL_TIME := 0.55
const STUN := 0.8


func _init() -> void:
	weapon_name = "Hammer Drop"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.AREA, SkillTags.Tag.SLAM, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 2.6
	weapon_speed_multiplier = 0.4
	attack_type = AttackType.MELEE
	attack_range = 210.0
	mana_cost = 10.0
	cast_animation = "slam"


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var drop := Drop.new()
	drop.weapon = self
	drop.source = wielder
	drop.damage = get_damage()
	drop.crit = _last_roll_crit
	drop.elements = get_elements()
	drop.damage_type = get_main_damage_type()
	drop.radius = RADIUS * get_attack_size()
	drop.target_groups = wielder.get_target_groups()
	drop.palette = get_palette()
	drop.position = at
	wielder.get_parent().add_child(drop)


## The falling hammer, its landing and the dent it leaves.
class Drop extends Node2D:
	const HAMMER := preload("res://assets/vfx/war_hammer.png")
	const IMPACT_SHEET := "res://assets/vfx/slam_impact.json"
	const DEBRIS_SHEETS := ["res://assets/vfx/quake_a.json", "res://assets/vfx/quake_b.json"]
	const DROP_HEIGHT := 190.0
	const STAY := 0.35
	const FADE := 0.3
	const HAMMER_SCALE := 1.3

	var weapon: Weapon
	var source: BaseCharacter
	var damage := 0.0
	var crit := false
	var elements: Array = []
	var damage_type: int = SkillTags.Tag.PHYSICAL
	var radius := 60.0
	var target_groups: Array = []
	var palette: SkillPalette
	var _age := 0.0
	var _landed := false

	func _ready() -> void:
		z_index = 8  # the hammer falls in front of everything

	func _physics_process(delta: float) -> void:
		_age += delta
		if not _landed and _age >= HammerDrop.FALL_TIME:
			_landed = true
			_land()
		if _age >= HammerDrop.FALL_TIME + STAY + FADE:
			queue_free()
		queue_redraw()

	func _land() -> void:
		var world := get_parent()
		var look := HeroAnimator.sheet_frames(IMPACT_SHEET)
		SkillPalette.apply(VfxBurst.spawn(world, global_position + Vector2(0, -4), look["frames"], look["fps"], radius / 40.0), palette)
		for i in 3:
			var debris := HeroAnimator.sheet_frames(DEBRIS_SHEETS.pick_random())
			var spot := global_position + Vector2.RIGHT.rotated(TAU * i / 3.0 + randf()) * radius * 0.55
			VfxBurst.spawn(world, spot, debris["frames"], debris["fps"], 0.6, true)
		Sfx.play_at("imp_slam", global_position, -3.0)
		Lighting.flash(world, global_position, Color(1.0, 0.85, 0.55), radius * 2.4, 0.35)
		AscFx.flash(world, global_position, "ring", Color(1.0, 0.9, 0.7), radius * 1.1, 0.35)
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, radius):
			c.take_damage(damage, damage_type, crit)
			Weapon.apply_ailments(c, damage, elements, crit)
			c.apply_stun(HammerDrop.STUN)
			if is_instance_valid(source) and source.health > 0.0:
				source.on_hit(c, damage, weapon if is_instance_valid(weapon) else null, crit)

	func _draw() -> void:
		var fall := clampf(_age / HammerDrop.FALL_TIME, 0.0, 1.0)
		var fade := 1.0
		if _landed:
			fade = clampf(1.0 - (_age - HammerDrop.FALL_TIME - STAY) / FADE, 0.0, 1.0)
		# Ground: the shadow grows as it comes down; a warning ring until it lands.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		if not _landed:
			draw_circle(Vector2.ZERO, radius, Color(1.0, 0.55, 0.25, 0.10))
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(1.0, 0.6, 0.3, 0.7), 2.0)
			draw_circle(Vector2.ZERO, radius * 0.55 * fall, Color(0.0, 0.0, 0.0, 0.35 * fall))
		else:
			# The dent: a dark crater with a cracked rim.
			draw_circle(Vector2.ZERO, radius * 0.5, Color(0.1, 0.07, 0.06, 0.55 * fade))
			for i in 8:
				var a := TAU * i / 8.0 + 0.3
				draw_line(Vector2.RIGHT.rotated(a) * radius * 0.45, Vector2.RIGHT.rotated(a + 0.15) * radius * 0.9,
					Color(0.08, 0.05, 0.05, 0.6 * fade), 2.0)
		draw_set_transform(Vector2.ZERO)
		# The hammer: head down, falling faster and faster (sunk a little once down).
		var y := -DROP_HEIGHT * (1.0 - fall * fall)
		var size := HAMMER.get_size() * HAMMER_SCALE
		var top_left := Vector2(-size.x / 2.0, y - size.y + 6.0)
		draw_texture_rect(HAMMER, Rect2(top_left.round(), size), false, Color(1, 1, 1, fade))
		if not _landed and fall > 0.4:
			# Speed lines above it.
			for i in 3:
				var x := (i - 1) * size.x * 0.3
				draw_line(Vector2(x, top_left.y - 4), Vector2(x, top_left.y - 4 - 30.0 * fall), Color(1, 1, 1, 0.35), 1.0)
