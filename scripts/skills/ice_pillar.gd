extends Weapon
class_name IcePillarSkill
## Skill gem (Witch): raises an ice pillar among the enemies. It's an
## obstacle: enemies walk around it and never attack it. YOU break it: your
## attacks and skills can hit it (it's in the "breakable" group), and when
## it breaks it shatters in a frost explosion (cold damage around it) and
## shoots SPIKES ice spikes outwards in a ring (more with extra-projectile
## supports). Left alone it melts after PILLAR_LIFETIME (no shatter).
## At most MAX_PILLARS at once. Needs a wand or staff.

const MAX_PILLARS := 2
const PILLAR_LIFETIME := 10.0
## The pillar's life: this many of the skill's average hits.
const LIFE_IN_HITS := 3.0
const SPIKES := 8
const SPIKE_SPEED := 170.0
const SPIKE_RANGE := 150.0
const SHATTER_RADIUS := 40.0
const PILLAR_SHEET := "res://assets/vfx/ice_pillar.json"
const SPIKE_SHEET := "res://assets/vfx/ice_spike.json"
const SHATTER_SHEET := "res://assets/vfx/frost_explosion.json"

var _pillars: Array[IcePillar] = []


func _init() -> void:
	weapon_name = "Ice Pillar"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.PROJECTILE, SkillTags.Tag.AREA, SkillTags.Tag.COLD]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 7.0
	max_damage = 13.0
	attack_range = 150.0
	attacks_per_second = 0.5
	mana_cost = 12.0


## Casts at real enemies (not at pillars), while fewer than MAX_PILLARS stand.
func find_target() -> BaseCharacter:
	_pillars = _pillars.filter(func(p): return is_instance_valid(p) and p.health > 0.0)
	if _pillars.size() >= MAX_PILLARS:
		return null
	var wielder := get_wielder()
	if wielder == null:
		return null
	var closest: BaseCharacter = null
	var closest_distance := get_attack_range() * get_attack_range()
	for other in BaseCharacter.find_living(get_tree(), ["enemy"]):
		var distance := wielder.global_position.distance_squared_to(other.global_position)
		if distance <= closest_distance:
			closest = other
			closest_distance = distance
	return closest


func get_spike_count() -> int:
	return SPIKES + maxi(get_projectile_count() - 1, 0) * 2


func attack(target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var pillar := IcePillar.new()
	pillar.character_name = "Ice Pillar"
	pillar.skill = self
	var damage := get_damage_range()
	pillar.max_health = maxf((damage.x + damage.y) / 2.0 * LIFE_IN_HITS, 5.0)
	pillar.time_left = PILLAR_LIFETIME
	# Just in front of the enemy (on your side), in its way.
	var direction := wielder.global_position.direction_to(target.global_position)
	var distance := wielder.global_position.distance_to(target.global_position)
	pillar.position = AscFx.find_spot(wielder.position, direction, maxf(distance - 14.0, 20.0), 8.0)
	wielder.get_parent().add_child(pillar)
	_pillars.append(pillar)


## The pillar was broken at `at`: a frost explosion and a ring of ice spikes.
func shatter(at: Vector2, world: Node) -> void:
	var wielder := get_wielder()
	var palette := get_palette()
	var blast := Explosion.new()
	blast.delay = 0.0
	blast.radius = SHATTER_RADIUS * get_attack_size()
	blast.damage = get_damage()
	blast.crit = _last_roll_crit
	blast.elements = get_elements()
	blast.damage_type = get_main_damage_type()
	blast.target_groups = ["enemy"]
	blast.source = wielder
	blast.skill = self
	blast.colour = IceFx.FROST
	blast.chain_bounces = get_chain_bounces()
	blast.chain_damage_share = CHAIN_DAMAGE_SHARE
	blast.palette = palette
	blast.burst_sheets = [SHATTER_SHEET]
	blast.burst_scale = blast.radius * 2.2 / 64.0
	blast.frost_particles = true
	blast.draw_shapes = false
	blast.position = at
	world.add_child(blast)
	var look := HeroAnimator.sheet_frames(SPIKE_SHEET)
	var count := get_spike_count()
	var turn := randf() * TAU
	for i in count:
		var spike := Projectile.new()
		spike.direction = Vector2.RIGHT.rotated(turn + TAU * i / count)
		spike.speed = SPIKE_SPEED
		spike.damage = get_damage()
		spike.crit = _last_roll_crit
		spike.elements = get_elements()
		spike.damage_type = get_main_damage_type()
		spike.target_groups = ["enemy"]
		spike.hit_radius = 7.0
		spike.max_distance = SPIKE_RANGE
		spike.color = IceFx.FROST
		spike.frames.assign(look["frames"])
		spike.frames_per_second = look["fps"]
		spike.sprite_scale = 0.7
		spike.source = wielder
		spike.skill = self
		spike.skill_tags = tags
		spike.chain_bounces = get_chain_bounces()
		spike.chain_damage_share = CHAIN_DAMAGE_SHARE
		if palette != null:
			spike.palette = palette
			spike.material = palette.get_material()
		spike.position = at
		world.add_child(spike)


func _exit_tree() -> void:
	for pillar in _pillars:
		if is_instance_valid(pillar):
			pillar.skill = null  # taken out: melt quietly
			pillar.queue_free()
	_pillars.clear()


## For the Skill Gems panel.
func describe(_character: BaseCharacter) -> String:
	var damage := get_damage_range()
	return "   %d-%d dmg  explosion + %d spikes  %.1f mana" % [damage.x, damage.y, get_spike_count(), get_mana_cost()]
