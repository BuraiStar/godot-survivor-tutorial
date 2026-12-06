extends RefCounted
class_name Ascendancy
## Ascendancy classes: at level 10 every hero picks one of two classes, and at
## level 30 one of two that branch from it. Each gives passive effects and
## some give skills (added to the Skill Gems panel, can't be removed).
##
##   Barbarian: Totem Maker -> God Totem Emperor / Divinity Sculptor
##              Feralist    -> Berserker / Untamed War Chieftain
##   Ranger:    Bowmaster   -> Sniper / Artillerist
##              Wind Dancer -> Torrent Raider / Typhoon Lord
##   Witch:     Ethereal Summoner -> Queen of Death / Undying Commander
##              Grand Magi        -> Ultimate Wizard / Invoker
##
## One Ascendancy object per player (BaseCharacter.ascendancy): it keeps the
## chosen ids and any running state, and BaseCharacter calls its hooks.

const LEVELS := [10, 30]

## id -> [name, hero, parent id ("" = level 10 choice), description]
const DATA := {
	"totem_maker": ["Totem Maker", "Barbarian", "",
		"Gain the Ancestral Totems skill: 2 totems near you\nuse the spell or melee skill you put in its\nfirst socket. Totems you leave behind (100px)\ncrumble and rise again next to you."],
	"feralist": ["Feralist", "Barbarian", "",
		"Hits heal you. The lower your life, the more\ndamage you deal (up to +60%).\n+10% attack speed. 25% chance on hit to\nmake enemies bleed."],
	"totem_emperor": ["God Totem Emperor", "Barbarian", "totem_maker",
		"4 more totems (6 in all).\nTotem skills cost much less mana.\nTotems deal 40% more damage while\nyou stand near them."],
	"divinity_sculptor": ["Divinity Sculptor", "Barbarian", "totem_maker",
		"Gain two skills:\n- Aura Statue: a statue near you that\n  uses an aura you put in it.\n- Colossus: a giant statue that slowly\n  follows you and sweeps enemies with lasers."],
	"berserker": ["Berserker", "Barbarian", "feralist",
		"Gain Berserker's Wrath: when an enemy hits\nyou, 5% chance to use the skill in its first\nsocket for free (not from burning or the floor).\nTake 25% less damage."],
	"war_chieftain": ["Untamed War Chieftain", "Barbarian", "feralist",
		"+25% damage, +15% attack speed.\nEvery hit: +5% attack speed (up to +50%),\nlosing 2% a second while you don't hit.\nKills can call down a hammer on enemies."],
	"bowmaster": ["Bowmaster", "Ranger", "",
		"Focus (R): toggle on for 35% faster attacks\nand 30% cheaper skills, but move 35% slower."],
	"wind_dancer": ["Wind Dancer", "Ranger", "",
		"+15% movement speed. Every 10s, blocks a hit\nand blasts nearby enemies away (bigger\nmonsters move less, bosses not at all).\nYour projectiles home in on enemies."],
	"sniper": ["Sniper", "Ranger", "bowmaster",
		"Projectile skills deal 75% more damage.\nProjectiles pierce every enemy and fly\n60% faster."],
	"artillerist": ["Artillerist", "Ranger", "bowmaster",
		"Projectile hits have a 15% chance to cause:\nan explosion, a frost bomb, a poison cloud,\na pull towards the spot or a shock nova."],
	"torrent_raider": ["Torrent Raider", "Ranger", "wind_dancer",
		"Projectile hits leave puddles of water.\n5% chance on hit for lightning to strike the\npuddle and every puddle touching it\n(up to 3 puddles away)."],
	"typhoon_lord": ["Typhoon Lord", "Ranger", "wind_dancer",
		"Dashing releases a wind blast. +15% movement\nspeed, faster and longer dashes. Projectiles\nblow enemies back: slammed into walls they\ntake extra damage; they knock others aside."],
	"ethereal_summoner": ["Ethereal Summoner", "Witch", "",
		"Gain Ethereal Summonings: raise 2 skeleton\nwarriors and 2 skeleton mages from corpses.\nOnly Minion supports fit it."],
	"grand_magi": ["Grand Magi", "Witch", "",
		"+30% spell damage.\nSpell areas and projectiles 25% bigger."],
	"queen_of_death": ["Queen of Death", "Witch", "ethereal_summoner",
		"Your skeletons are replaced by 3 skills:\nthe Reaper (scythe swings and dashes), an\nUndead Priest (heals, shields, pillars of light)\nand a Grand Magi Skeleton (fireballs, black\nholes, earthquakes). All rise from corpses."],
	"undying_commander": ["Undying Commander", "Witch", "ethereal_summoner",
		"Twice as many skeletons (4 warriors, 4 mages).\nMinions deal 30% more damage and have\n30% more life."],
	"ultimate_wizard": ["Ultimate Wizard", "Witch", "grand_magi",
		"Spells have a 30% chance to echo: cast again\na quarter second later.\nSpell areas 20% bigger again."],
	"invoker": ["Invoker", "Witch", "grand_magi",
		"Every 10 seconds you invoke a random spell:\nSun Strike, Chaos Meteor, Tornado, Cold Snap,\nEMP, Deafening Blast, Ice Wall, Alacrity,\nForge Spirits or Ghost Walk."],
}

# Numbers
const FERAL_LIFE_ON_HIT := 1.0
const FERAL_LIFE_LEECH := 0.04
const FERAL_LOW_LIFE_DAMAGE := 0.6
const FERAL_BLEED_CHANCE := 0.25
const BERSERK_DAMAGE_TAKEN := 0.75
const FRENZY_PER_HIT := 0.05
const FRENZY_MAX := 0.5
const FRENZY_DECAY := 0.02
const HAMMER_CHANCE := 0.2
const FOCUS_SPEED := 1.35
const FOCUS_COST := 0.7
const FOCUS_MOVE := 0.65
const SNIPER_DAMAGE := 1.75
const SNIPER_SPEED := 1.6
const ARTILLERY_CHANCE := 0.15
const WIND_BLOCK_COOLDOWN := 10.0
const WIND_BLOCK_RADIUS := 90.0
const HOMING := 5.0
const LIGHTNING_CHANCE := 0.05
const TYPHOON_PUSH := 40.0
const ECHO_CHANCE := 0.3
const ECHO_DELAY := 0.25
const INVOKE_TIME := 10.0

var player: BaseCharacter
var ids: Array[String] = []

var focus_on := false
var frenzy := 0.0
var block_cooldown := 0.0
var invoke_left := INVOKE_TIME
var alacrity_left := 0.0
var last_invoked := ""
var _since_hit := 99.0
var _echoing := false
var _echoes := []  # [seconds left, weakref(weapon), weakref(target)]


# --- Choosing --------------------------------------------------------------------

## The classes the player can pick right now (empty if none / already picked).
static func get_choices(character: BaseCharacter) -> Array[String]:
	var result: Array[String] = []
	var chosen: Array[String] = []
	if character.ascendancy != null:
		chosen = character.ascendancy.ids
	var tier := chosen.size()
	if tier >= LEVELS.size() or character.level < LEVELS[tier]:
		return result
	var parent: String = "" if tier == 0 else chosen[tier - 1]
	for id in DATA:
		if DATA[id][1] == character.character_name and DATA[id][2] == parent:
			result.append(id)
	return result


static func choose(character: BaseCharacter, id: String) -> void:
	if character.ascendancy == null:
		character.ascendancy = Ascendancy.new()
		character.ascendancy.player = character
	character.ascendancy.ids.append(id)
	character.ascendancy._apply(id)
	if character.is_player_controlled:
		HeroSprites.apply(character)  # each ascendancy has its own look
	character.gear_changed.emit()


static func get_display_name(id: String) -> String:
	return DATA[id][0]


## e.g. "Feralist / Berserker" ("" with none).
func get_title() -> String:
	return " / ".join(ids.map(func(id): return DATA[id][0]))


func has(id: String) -> bool:
	return ids.has(id)


func _apply(id: String) -> void:
	match id:
		"totem_maker":
			_grant("Ancestral Totems", TotemSkill, "Summons totems near you that use the\nspell or melee skill in the FIRST socket.", id)
		"divinity_sculptor":
			_grant("Aura Statue", AuraStatueSkill, "A statue near you that uses the aura\nin the FIRST socket.", id)
			_grant("Colossus", ColossusSkill, "A giant statue follows you and sweeps\nenemies with a burning laser.", id)
		"feralist":
			player.attack_speed_multiplier += 0.1
		"berserker":
			_grant("Berserker's Wrath", BerserkerWrath, "When an enemy hits you: 5% chance to use\nthe skill in the FIRST socket for free.", id)
			player.damage_taken_multiplier *= BERSERK_DAMAGE_TAKEN
		"war_chieftain":
			player.damage_multiplier += 0.25
			player.attack_speed_multiplier += 0.15
		"wind_dancer":
			player.move_speed_bonus += 0.15
		"typhoon_lord":
			player.move_speed_bonus += 0.15
			player.dash_distance *= 1.3
			player.dash_duration *= 0.75
		"ethereal_summoner":
			_grant("Ethereal Summonings", SummonSkill, "Raises skeleton warriors and mages from\ncorpses near you. Only Minion supports fit.", id)
		"queen_of_death":
			player.remove_granted_skills("ethereal_summoner")
			_grant("Summon Reaper", SummonReaper, "Raises the Reaper from a corpse: a huge\nminion with a scythe.", id)
			_grant("Summon Undead Priest", SummonPriest, "Raises a priest that heals you, shields\nyou and calls pillars of light.", id)
			_grant("Summon Grand Magi Skeleton", SummonMagi, "Raises a skeleton archmage: fireballs,\nblack holes and earthquakes.", id)
		"grand_magi":
			player.tag_damage_bonus[SkillTags.Tag.SPELL] = player.tag_damage_bonus.get(SkillTags.Tag.SPELL, 0.0) + 0.3


func _grant(gem_name: String, script: Script, info: String, id: String) -> void:
	var gem := SkillGem.create(gem_name, script, info)
	player.grant_skill(gem, id)


# --- Multipliers -------------------------------------------------------------------

func get_damage_multiplier(weapon: Weapon) -> float:
	var result := 1.0
	if has("feralist"):
		var missing := 1.0 - player.health / maxf(player.max_health, 1.0)
		result *= 1.0 + FERAL_LOW_LIFE_DAMAGE * clampf(missing, 0.0, 1.0)
	if has("sniper") and weapon.tags.has(SkillTags.Tag.PROJECTILE):
		result *= SNIPER_DAMAGE
	return result


func get_attack_speed_multiplier() -> float:
	var result := 1.0
	if has("war_chieftain"):
		result *= 1.0 + frenzy
	if has("bowmaster") and focus_on:
		result *= FOCUS_SPEED
	if alacrity_left > 0.0:
		result *= 1.4
	return result


func get_mana_cost_multiplier(_weapon: Weapon) -> float:
	return FOCUS_COST if has("bowmaster") and focus_on else 1.0


func get_move_speed_multiplier() -> float:
	return FOCUS_MOVE if has("bowmaster") and focus_on else 1.0


func get_size_multiplier(skill_tags: Array) -> float:
	if not skill_tags.has(SkillTags.Tag.SPELL):
		return 1.0
	var result := 1.0
	if has("grand_magi"):
		result *= 1.25
	if has("ultimate_wizard"):
		result *= 1.2
	return result


# --- Hooks -------------------------------------------------------------------------

func on_hit(target: BaseCharacter, damage: float) -> void:
	if has("feralist"):
		player.heal(FERAL_LIFE_ON_HIT + damage * FERAL_LIFE_LEECH)
		if randf() < FERAL_BLEED_CHANCE:
			target.apply_dot("bleed", damage * 0.3, 4.0)
	if has("war_chieftain"):
		frenzy = minf(frenzy + FRENZY_PER_HIT, FRENZY_MAX)
		_since_hit = 0.0
		if target.health <= 0.0 and randf() < HAMMER_CHANCE and target.get_parent() != null:
			HammerSlam.drop(player, _nearest_enemy(target.global_position, 120.0, target), target.global_position)


func on_projectile_hit(projectile: Projectile, target: BaseCharacter, damage: float) -> void:
	var world := player.get_parent()
	if world == null:
		return
	var spot := target.global_position
	if has("artillerist") and randf() < ARTILLERY_CHANCE:
		AscFx.artillery(player, spot, damage)
	if has("torrent_raider"):
		var puddle := Puddle.spawn(world, spot)
		if randf() < LIGHTNING_CHANCE:
			puddle.strike(player, damage)
	if has("typhoon_lord") and target.health > 0.0:
		var distance := AscFx.push_distance(target, TYPHOON_PUSH)
		target.apply_knockback(projectile.direction, distance, damage * 0.5, true)
		AscFx.flash(world, spot, "ring", Color(0.8, 0.95, 1.0), 14.0, 0.2)


func modify_projectile(projectile: Projectile, _weapon: Weapon) -> void:
	if has("sniper"):
		projectile.pierce = -1
		projectile.speed *= SNIPER_SPEED
		projectile.max_distance *= 1.3
	if has("wind_dancer"):
		projectile.homing = HOMING


func on_skill_used(weapon: Weapon, target: BaseCharacter) -> void:
	if _echoing or not has("ultimate_wizard") or not weapon.tags.has(SkillTags.Tag.SPELL) \
			or weapon.tags.has(SkillTags.Tag.AURA) or randf() >= ECHO_CHANCE:
		return
	# Echo: the same spell again a moment later (not on top of the first).
	_echoes.append([ECHO_DELAY, weakref(weapon), weakref(target) if target != null else null])


func _update_echoes(delta: float) -> void:
	for echo in _echoes.duplicate():
		echo[0] -= delta
		if echo[0] > 0.0:
			continue
		_echoes.erase(echo)
		var weapon: Weapon = echo[1].get_ref()
		if weapon == null or not weapon.is_inside_tree() or player.health <= 0.0:
			continue
		var target: BaseCharacter = echo[2].get_ref() if echo[2] != null else null
		if target == null or target.health <= 0.0:
			target = weapon.find_target()
		if target == null:
			continue
		_echoing = true
		weapon.attack(target)
		_echoing = false
		if player.get_parent() != null:
			DamageNumber.spawn_text(player.get_parent(), player.global_position, "Echo", Color(0.8, 0.7, 1.0), 8)


## Wind Dancer: blocks a hit every 10 seconds and blasts enemies away.
func try_block_hit() -> bool:
	if not has("wind_dancer") or block_cooldown > 0.0:
		return false
	block_cooldown = WIND_BLOCK_COOLDOWN
	var world := player.get_parent()
	if world != null:
		DamageNumber.spawn_text(world, player.global_position, "Blocked!", Color(0.7, 1.0, 0.9), 10)
		AscFx.flash(world, player.global_position, "ring", Color(0.7, 1.0, 0.9), WIND_BLOCK_RADIUS, 0.35)
	for enemy in AscFx.enemies_near(player.get_tree(), player.global_position, WIND_BLOCK_RADIUS):
		enemy.apply_knockback(enemy.global_position - player.global_position, AscFx.push_distance(enemy, 50.0))
	return true


## Berserker's Wrath: a chance to fire its skill when an enemy hits you.
func on_hit_taken(_amount: float) -> void:
	if not has("berserker"):
		return
	for slot in player.skill_slots:
		if slot.weapon_node is BerserkerWrath:
			slot.weapon_node.on_wielder_hit()


## Typhoon Lord: a wind blast where you dash from.
func on_dash() -> void:
	if not has("typhoon_lord") or player.get_parent() == null:
		return
	var damage := (6.0 + 2.0 * player.level) * player.damage_multiplier
	AscFx.flash(player.get_parent(), player.global_position, "ring", Color(0.8, 0.95, 1.0), 70.0, 0.3)
	for enemy in AscFx.enemies_near(player.get_tree(), player.global_position, 70.0):
		enemy.take_damage(damage, SkillTags.Tag.PHYSICAL)
		enemy.apply_knockback(enemy.global_position - player.global_position,
			AscFx.push_distance(enemy, 60.0), damage * 0.5, true)


func update(delta: float) -> void:
	block_cooldown = maxf(block_cooldown - delta, 0.0)
	_update_echoes(delta)
	alacrity_left = maxf(alacrity_left - delta, 0.0)
	if has("war_chieftain"):
		_since_hit += delta
		if _since_hit > 0.5:
			frenzy = maxf(frenzy - FRENZY_DECAY * delta, 0.0)
	if has("bowmaster") and player.is_player_controlled and Input.is_action_just_pressed("focus"):
		toggle_focus()
	if has("invoker"):
		invoke_left -= delta
		if invoke_left <= 0.0 and not player.get_opponents().is_empty():
			invoke_left = INVOKE_TIME
			last_invoked = Invoker.cast_random(player)


func toggle_focus() -> void:
	focus_on = not focus_on
	if player.get_parent() != null:
		DamageNumber.spawn_text(player.get_parent(), player.global_position,
			"Focus" if focus_on else "Focus off", Color(1.0, 0.9, 0.5), 9)


func _nearest_enemy(from: Vector2, max_distance: float, skip: BaseCharacter) -> Vector2:
	var best := from
	var best_distance := max_distance
	for enemy in AscFx.enemies_near(player.get_tree(), from, max_distance):
		if enemy == skip:
			continue
		var distance := from.distance_to(enemy.global_position)
		if distance < best_distance:
			best = enemy.global_position
			best_distance = distance
	return best
