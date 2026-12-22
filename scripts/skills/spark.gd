extends ProjectileWeapon
class_name Spark
## Skill gem: fires a burst of slow sparks that crackle along in a
## semi-random path: every so often each one turns a little, keeping
## roughly its first direction. They fly through enemies (hitting each once),
## bounce off walls and fizzle out after a while. Needs a wand or staff.

const BASE_SPARKS := 4
const SPARK_SHEETS: Array[String] = [
	"res://assets/vfx/spark_a.json",
	"res://assets/vfx/spark_b.json",
	"res://assets/vfx/spark_c.json",
]


func _init() -> void:
	weapon_name = "Spark"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.PROJECTILE, SkillTags.Tag.LIGHTNING]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 3.0
	max_damage = 11.0
	attack_range = 170.0
	attacks_per_second = 1.2
	mana_cost = 6.0
	projectile_speed = 95.0
	spread_degrees = 18.0
	projectile_color = Color(0.6, 0.85, 1.0)


## Sparks this cast: 4, +1 per extra projectile from supports.
func get_spark_count() -> int:
	return BASE_SPARKS + maxi(get_projectile_count() - 1, 0)


func attack(target: BaseCharacter) -> void:
	var wielder := get_wielder()
	if wielder == null or wielder.get_parent() == null:
		return
	var base_direction := wielder.global_position.direction_to(target.global_position)
	var count := get_spark_count()
	var look := HeroAnimator.sheet_frames(SPARK_SHEETS.pick_random())
	for i in count:
		var spark := SparkBolt.new()
		var offset := (i - (count - 1) / 2.0) * spread_degrees
		spark.direction = base_direction.rotated(deg_to_rad(offset + randf_range(-6.0, 6.0)))
		spark.speed = projectile_speed * randf_range(0.85, 1.15)
		spark.damage = get_damage()
		spark.crit = _last_roll_crit
		spark.elements = get_elements()
		spark.damage_type = get_main_damage_type()
		spark.target_groups = wielder.get_target_groups()
		spark.hit_radius = 7.0 * get_attack_size()
		spark.colour = projectile_color
		spark.source = wielder
		spark.skill = self
		spark.chain_bounces = get_chain_bounces()
		spark.palette = get_palette()
		if spark.palette != null:
			spark.material = spark.palette.get_material()
			spark.colour = spark.palette.get_colour()
		spark.frames.assign(look["frames"])
		spark.frames_per_second = look["fps"]
		spark.chain_damage_share = CHAIN_DAMAGE_SHARE
		spark.position = wielder.position  # set before adding: the trail starts here
		wielder.get_parent().add_child(spark)
