extends Weapon
class_name Contagion
## Skill gem (Witch): infects the enemies in a small area around the target
## with Contagion. For DURATION seconds it eats TICK_SHARE of the cast's
## damage straight off their health every TICK seconds, as true damage
## (energy shield, shock and resistances don't matter). When an infected
## enemy dies, the contagion jumps to the enemies near it, fresh.
## Needs a wand or staff.

const DURATION := 3.0
const TICK := 0.25
## The damage rolled is the total over the full duration.
const TICKS := 12
const AREA_RADIUS := 28.0
## How far it jumps from a dying host.
const SPREAD_RADIUS := 75.0

const POP_SHEET := "res://assets/vfx/green_flame_pop.json"
const COLOUR := Color(0.55, 1.0, 0.35)


func _init() -> void:
	weapon_name = "Contagion"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA, SkillTags.Tag.DURATION, SkillTags.Tag.CHAOS]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 16.0
	max_damage = 24.0
	attack_range = 190.0
	attacks_per_second = 0.9
	mana_cost = 8.0


func attack(target: BaseCharacter) -> void:
	var world := get_wielder().get_parent()
	var tick := get_damage() / TICKS
	var radius := AREA_RADIUS * get_attack_size()
	var groups := get_wielder().get_target_groups()
	_pop(world, target.global_position, 0.6 * get_attack_size(), get_palette())
	Lighting.flash(world, target.global_position, COLOUR, radius * 2.5, 0.3)
	for c in BaseCharacter.find_living(get_tree(), groups):
		if c.global_position.distance_to(target.global_position) <= radius:
			c.apply_contagion(tick, get_wielder(), groups)


static func _pop(world: Node, at: Vector2, scale_: float, palette_: SkillPalette = null) -> void:
	var look := HeroAnimator.sheet_frames(POP_SHEET)
	var fx := VfxBurst.spawn(world, at + Vector2(0, -8 * scale_), look["frames"], look["fps"], scale_, true)
	SkillPalette.apply(fx, palette_)


## host died while infected: the contagion leaps to everyone of the same
## side within SPREAD_RADIUS, each getting the full duration again.
static func spread(host: BaseCharacter) -> void:
	var world := host.get_parent()
	if world == null or not host.is_inside_tree():
		return
	var at := host.global_position
	_pop(world, at, 0.8)
	Lighting.flash(world, at, COLOUR, 90.0, 0.35)
	for c in BaseCharacter.find_living(host.get_tree(), host.contagion_groups):
		if c == host or c.global_position.distance_to(at) > SPREAD_RADIUS:
			continue
		var wisp := Wisp.new()
		wisp.from = at
		wisp.target = c
		wisp.tick = host.contagion_tick
		wisp.source = host.contagion_source if is_instance_valid(host.contagion_source) else null
		wisp.groups = host.contagion_groups
		world.add_child.call_deferred(wisp)


## A sickly mist rising off an infected character while it lasts.
static func attach_mist(host: BaseCharacter) -> void:
	for child in host.get_children():
		if child is Mist:
			return
	host.add_child(Mist.new())


## Flies from the dead host to a new one and infects it when it lands.
class Wisp extends Node2D:
	const FLIGHT := 0.28
	var from: Vector2
	var target: BaseCharacter
	var tick := 0.0
	var source: BaseCharacter
	var groups: Array = []
	var _t := 0.0
	var _trail: Array[Vector2] = []

	func _ready() -> void:
		z_index = 15
		global_position = from

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(target) or target.health <= 0.0:
			queue_free()
			return
		_t += delta
		var k := clampf(_t / FLIGHT, 0.0, 1.0)
		var end := target.global_position + Vector2(0, -10)
		var start := from + Vector2(0, -10)
		# An arc: up and over to the new host.
		global_position = start.lerp(end, k) + Vector2(0, -26.0 * sin(k * PI))
		_trail.push_front(global_position)
		if _trail.size() > 7:
			_trail.pop_back()
		if k >= 1.0:
			target.apply_contagion(tick, source, groups)
			Contagion._pop(get_parent(), target.global_position, 0.45)
			queue_free()
		queue_redraw()

	func _draw() -> void:
		for i in range(_trail.size() - 1, -1, -1):
			var f := 1.0 - float(i) / 7.0
			draw_circle(_trail[i] - global_position, 1.0 + 2.5 * f, Color(COLOUR, 0.6 * f))
		draw_circle(Vector2.ZERO, 3.5, Color(0.85, 1.0, 0.6))


## Green motes drifting up off an infected character.
class Mist extends CPUParticles2D:
	func _ready() -> void:
		position = Vector2(0, -8)
		amount = 10
		lifetime = 0.8
		emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		emission_sphere_radius = 8.0
		direction = Vector2.UP
		spread = 25.0
		gravity = Vector2(0, -20)
		initial_velocity_min = 6.0
		initial_velocity_max = 16.0
		scale_amount_min = 1.0
		scale_amount_max = 2.5
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.6, 1.0, 0.4, 0.9))
		ramp.set_color(1, Color(0.55, 0.25, 0.7, 0.0))
		color_ramp = ramp
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat
		emitting = true

	func _process(_delta: float) -> void:
		var host := get_parent() as BaseCharacter
		if host == null or host.contagion_time <= 0.0:
			queue_free()
