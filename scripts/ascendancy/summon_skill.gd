extends Weapon
class_name SummonSkill
## Ethereal Summoner: raises skeleton warriors and mages from corpses near
## you (one every RAISE_INTERVAL seconds while you're short, as long as
## there's a corpse in RAISE_RANGE). Only Minion supports fit.
## Undying Commander: twice as many, 30% more damage and life.
## Subclasses (Queen of Death) raise other minions: override get_wanted()
## and make_minion().

const RAISE_RANGE := 220.0
const RAISE_INTERVAL := 0.8
const SKELETON_TEXTURE := preload("res://assets/characters/skeleton.png")
const COMMANDER_BONUS := 1.3

var _minions := {}  # kind -> Array of Ally
var _raise_left := 0.0


func _init() -> void:
	weapon_name = "Ethereal Summonings"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.MINION]
	attack_type = AttackType.SPELL
	minion_supports_only = true
	min_damage = 0.0
	max_damage = 0.0
	mana_cost = 6.0


## kind -> how many to keep raised.
func get_wanted() -> Dictionary:
	var count := 2
	if get_wielder().has_ascendancy("undying_commander"):
		count = 4
	return {"warrior": count, "mage": count}


func get_minions(kind: String) -> Array:
	return _minions.get(kind, [])


func tick(delta: float) -> void:
	var wielder := get_wielder()
	if wielder == null or wielder.get_parent() == null:
		return
	for kind in _minions:
		_minions[kind] = _minions[kind].filter(func(m): return is_instance_valid(m) and m.health > 0.0 \
			and m.get_parent() == wielder.get_parent())
	_raise_left -= delta
	if _raise_left > 0.0:
		return
	var wanted := get_wanted()
	for kind in wanted:
		if get_minions(kind).size() >= wanted[kind]:
			continue
		var corpses := Corpse.find_near(get_tree(), wielder.global_position, RAISE_RANGE)
		if corpses.is_empty() or not wielder.spend_mana(get_mana_cost()):
			return
		raise(kind, corpses[0])
		_raise_left = RAISE_INTERVAL
		return


func raise(kind: String, corpse: Corpse) -> Ally:
	var wielder := get_wielder()
	var minion := make_minion(kind)
	minion.owner_character = wielder
	minion.position = corpse.position
	minion.max_health *= get_life_multiplier()
	minion.damage_multiplier = get_damage_multiplier()
	corpse.consume()
	wielder.get_parent().add_child(minion)
	Sfx.skill(self)
	AscFx.flash(wielder.get_parent(), minion.global_position, "ring", Color(0.6, 0.8, 1.0), 16.0, 0.4)
	if not _minions.has(kind):
		_minions[kind] = []
	_minions[kind].append(minion)
	return minion


func get_life_multiplier() -> float:
	var result := _support_product("minion_life_multiplier")
	if get_wielder().has_ascendancy("undying_commander"):
		result *= COMMANDER_BONUS
	return result


func get_damage_multiplier() -> float:
	var wielder := get_wielder()
	var result := wielder.damage_multiplier * _support_product("minion_damage_multiplier") \
		* wielder.get_tag_damage_multiplier([SkillTags.Tag.MINION])
	if wielder.has_ascendancy("undying_commander"):
		result *= COMMANDER_BONUS
	return result


## A minion of this kind (stats before supports).
func make_minion(kind: String) -> Ally:
	var level := get_wielder().level
	var minion := new_skeleton(Color(0.55, 0.85, 1.4, 0.85))
	if kind == "warrior":
		minion.character_name = "Skeleton Warrior"
		minion.move_mode = Ally.Move.CHASE
		minion.max_health = 25.0 + 7.0 * level
		minion.move_speed = 105.0
		var sword := Weapon.new()
		sword.weapon_name = "Ethereal Blade"
		sword.tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.PHYSICAL]
		sword.min_damage = 3.0 + 1.2 * level
		sword.max_damage = 5.0 + 1.8 * level
		sword.attack_range = 18.0
		sword.attacks_per_second = 1.3
		minion.give_weapon(sword)
	else:
		minion.character_name = "Skeleton Mage"
		minion.move_mode = Ally.Move.KEEP_DISTANCE
		minion.keep_distance = 95.0
		minion.max_health = 18.0 + 5.0 * level
		minion.move_speed = 90.0
		minion.sprite.modulate = Color(0.85, 0.6, 1.4, 0.85)
		var bolt := ProjectileWeapon.new()
		bolt.weapon_name = "Ethereal Bolt"
		bolt.tags = [SkillTags.Tag.SPELL, SkillTags.Tag.PROJECTILE, SkillTags.Tag.COLD]
		bolt.attack_type = AttackType.SPELL
		bolt.min_damage = 3.0 + 1.1 * level
		bolt.max_damage = 5.0 + 1.6 * level
		bolt.attack_range = 170.0
		bolt.attacks_per_second = 0.8
		bolt.projectile_speed = 240.0
		bolt.projectile_color = Color(0.75, 0.55, 1.0)
		minion.give_weapon(bolt)
	return minion


const SKELETON_SHEET := "res://assets/characters/enemies/skeleton_minion.json"

## An Ally that looks like a skeleton (tinted): the animated sword skeleton
## (idle, walk, attack), or the old still sprite if the sheet is missing.
static func new_skeleton(tint: Color, size: float = 1.0) -> Ally:
	var minion := Ally.new()
	var sprite := Sprite2D.new()
	sprite.texture = SKELETON_TEXTURE
	sprite.modulate = tint
	sprite.scale = Vector2.ONE * size
	minion.add_child(sprite)
	minion.sprite = sprite
	var sheet := HeroAnimator.load_from(SKELETON_SHEET)
	if sheet != null:
		sheet.name = "Animator"
		minion.add_child(sheet)
		minion.animator = sheet
		sheet.attach(sprite)
		sprite.scale = Vector2.ONE * size * Enemy.SHEET_SCALE
	minion.bar_colour = Color(0.6, 0.8, 1.0)
	return minion


func _exit_tree() -> void:
	for kind in _minions:
		for minion in _minions[kind]:
			if is_instance_valid(minion):
				minion.queue_free()
	_minions.clear()


func describe(_character: BaseCharacter) -> String:
	if get_wielder() == null:
		return ""
	var parts: Array[String] = []
	var wanted := get_wanted()
	for kind in wanted:
		parts.append("%d/%d %s" % [get_minions(kind).size(), wanted[kind], kind])
	return "   " + ", ".join(parts) + "  (raised from corpses)"
