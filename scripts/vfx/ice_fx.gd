class_name IceFx
## Shared helpers for the ice skills' effects (Ice Trap, Ice Pillar, Frost
## Nova): one-shot sprite effects and a burst of frost particles.

const FROST := Color(0.75, 0.92, 1.0)


## Plays an effect sheet once at a spot (recoloured by the palette, if any).
static func burst(world: Node, sheet: String, at: Vector2, scale_: float, palette: SkillPalette = null) -> VfxBurst:
	var look := HeroAnimator.sheet_frames(sheet)
	var fx := VfxBurst.spawn(world, at, look["frames"], look["fps"], scale_)
	SkillPalette.apply(fx, palette)
	return fx


## Snowflake-like specks flying out from a spot and fading, about radius far.
static func frost_particles(world: Node, at: Vector2, radius: float, palette: SkillPalette = null) -> void:
	var particles := CPUParticles2D.new()
	particles.position = at
	particles.z_index = 6
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = clampi(int(radius * 0.6), 10, 40)
	particles.lifetime = 0.7
	particles.direction = Vector2.UP
	particles.spread = 180.0
	particles.gravity = Vector2(0, 30)
	particles.initial_velocity_min = radius * 0.9
	particles.initial_velocity_max = radius * 1.8
	particles.damping_min = radius * 1.2
	particles.damping_max = radius * 1.8
	particles.scale_amount_min = 1.0
	particles.scale_amount_max = 2.0
	var ramp := Gradient.new()
	var colour := palette.get_colour(0.8) if palette != null else FROST
	ramp.set_color(0, Color.WHITE)
	ramp.set_color(1, Color(colour, 0.0))
	ramp.add_point(0.4, colour)
	particles.color_ramp = ramp
	particles.finished.connect(particles.queue_free)
	world.add_child.call_deferred(particles)
	particles.emitting = true
