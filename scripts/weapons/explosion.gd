extends Node2D
class_name Explosion
## Warning: a circle outline with a filled circle growing inside it. When the
## fill reaches the outline it explodes, damaging the player if inside.
## Used by the "Bursting" monster modifier.

## Seconds between appearing and exploding, so you can step away.
@export var delay: float = 1.0
## How long the blast flash stays on screen.
const FLASH_TIME := 0.25
@export var radius: float = 45.0
@export var damage: float = 6.0
## Groups it damages (default: you and your clones).
var target_groups: Array = BaseCharacter.ENEMY_TARGET_GROUPS
@export var colour := Color(1.0, 0.85, 0.3)
## Elements (fire / cold / lightning) and crit, for ailments on the targets.
var elements: Array = []
var crit := false
var damage_type: int = SkillTags.Tag.PHYSICAL
## Who made it, told about hits (on-hit effects). null for monster blasts.
var source: BaseCharacter
## The skill that made it (its supports react to its hits; may be gone).
var skill: Weapon
## Chain Lightning support: jumps from each enemy hit (0 = none).
var chain_bounces := 0
var chain_damage_share := 0.5
## Alt colour (SkillPalette) for its chains; null = original.
var palette: SkillPalette
## Animated effect played when it goes off (one of these sheets, at
## random, sized burst_scale), and whether to also throw frost particles.
var burst_sheets: Array[String] = []
var burst_scale := 0.5
var frost_particles := false
## false: no warning circle or flash drawn (the animated effect is enough).
var draw_shapes := true
## Comet: also draw a comet falling onto the spot during the warning.
var falling_comet := false

## Sound when it goes off ("" = one for its damage type; "-" = none).
var sound := ""
var _time := 0.0
var _exploded := false


func _physics_process(delta: float) -> void:
	_time += delta
	if not _exploded and _time >= delay:
		_exploded = true
		if sound == "":
			Sfx.explosion(global_position, damage_type, -6.0 if radius < 40.0 else -3.0)
		elif sound != "-":
			Sfx.play_at(sound, global_position, -2.0)
		Lighting.flash(get_parent(), global_position, colour, radius * 2.2, 0.35)
		if not burst_sheets.is_empty():
			IceFx.burst(get_parent(), burst_sheets.pick_random(), global_position, burst_scale, palette)
		if frost_particles:
			IceFx.frost_particles(get_parent(), global_position, radius, palette)
		# (through the grid of nearby characters: big fights set off dozens a second)
		for target in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, radius):
			if is_instance_valid(target) and target.health > 0.0:
				target.is_ground_damage = true  # "when hit" effects ignore it
				target.take_damage(damage, damage_type, crit)
				target.is_ground_damage = false
				Weapon.apply_ailments(target, damage, elements, crit)
				if is_instance_valid(source) and source.health > 0.0:
					source.on_hit(target, damage, skill if is_instance_valid(skill) else null, crit)
					if chain_bounces > 0:
						ChainLightning.start(get_parent(), source, target, damage * chain_damage_share, chain_bounces, crit, palette)
	if _time >= delay + FLASH_TIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	if not draw_shapes:
		return
	if not _exploded:
		var progress := clampf(_time / delay, 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius, Color(colour, 0.08))  # faint danger zone
		draw_circle(Vector2.ZERO, radius * progress, Color(colour, 0.35))  # grows to the edge
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(colour, 0.9), 2.0)  # outline
		if falling_comet:
			var comet_pos := Vector2(40, -160) * (1.0 - progress)
			draw_line(comet_pos, comet_pos + Vector2(14, -50), Color(colour, 0.5), 3.0)  # tail
			draw_circle(comet_pos, 5.0, colour.lightened(0.5))
	else:
		# Blast: a bright flash that pushes out a little and fades.
		var t := clampf((_time - delay) / FLASH_TIME, 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius * (1.0 + 0.15 * t), Color(colour.lightened(0.5), 0.8 * (1.0 - t)))
		draw_arc(Vector2.ZERO, radius * (1.0 + 0.3 * t), 0.0, TAU, 48, Color(Color.WHITE, 1.0 - t), 2.0)
