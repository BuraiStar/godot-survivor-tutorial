extends Node
class_name ChainLightning
## Lightning that jumps from an enemy that was just hit to the next closest
## enemy (within RANGE, never the same one twice), `bounces` times, one jump
## every JUMP_DELAY seconds. Each jump draws a bolt, plays a zap effect and
## deals lightning damage (which can shock). Used by the Zap skill and the
## Chain Lightning support gem.

const RANGE := 110.0
const JUMP_DELAY := 0.08
const ZAP_SHEETS: Array[String] = [
	"res://assets/vfx/zap_a.json",
	"res://assets/vfx/zap_b.json",
	"res://assets/vfx/zap_c.json",
]
const ZAP_SCALE := 0.6
const BOLT_COLOUR := Color(0.7, 0.85, 1.0)
## Effects budget: arcs aren't drawn while this many are on screen (the
## jumps still happen and still hit).
static var MAX_BOLTS := 50  # set by the Graphics quality option

## Chain Lightning support limit: each character can start at most this many
## support chains a second (it saves up to that many; Zap's own jumps don't
## count). Keeps skills that hit a whole crowd many times a second (Cyclone
## in 100 enemies = 400 hits/s) from making thousands of jumps a second.
const SUPPORT_CHAINS_PER_SECOND := 20.0
static var _chain_tokens := {}  # character instance id -> [tokens, time]

## Living enemies, looked up once per physics frame and shared by every
## chain (hundreds of jumps a second in a big fight).
static var _targets_frame := -1
static var _targets: Array[BaseCharacter] = []
static var _targets_groups: Array = []

## Total jumps made this run (a debug/performance statistic).
static var jumps_made := 0

var source: BaseCharacter
var damage := 0.0
var crit := false
var bounces_left := 0
## Alt colour of the skill that started it (null = normal blue).
var palette: SkillPalette
var target_groups: Array = []
var _from := Vector2.ZERO
var _hit: Array[BaseCharacter] = []
var _wait := 0.0


## Starts a chain from `first` (already hit, so it is skipped).
## limited: a support's chain, counted against SUPPORT_CHAINS_PER_SECOND
## (false for Zap's own jumps).
static func start(world: Node, source_: BaseCharacter, first: BaseCharacter, damage_: float,
		bounces: int, crit_: bool = false, palette_: SkillPalette = null, limited: bool = true) -> void:
	if world == null or bounces <= 0 or not is_instance_valid(first):
		return
	if limited and is_instance_valid(source_) and not _take_token(source_):
		return
	var chain := ChainLightning.new()
	chain.source = source_
	chain.damage = damage_
	chain.crit = crit_
	chain.bounces_left = bounces
	chain.palette = palette_
	chain.target_groups = source_.get_target_groups() if is_instance_valid(source_) else ["enemy"]
	chain._from = first.global_position
	chain._hit.append(first)
	chain._wait = JUMP_DELAY
	world.add_child.call_deferred(chain)


## Token bucket per character: refills at SUPPORT_CHAINS_PER_SECOND, holds
## at most that many.
static func _take_token(character: BaseCharacter) -> bool:
	var id := character.get_instance_id()
	var now := Time.get_ticks_msec() / 1000.0
	var bucket: Array = _chain_tokens.get(id, [SUPPORT_CHAINS_PER_SECOND, now])
	var tokens := minf(bucket[0] + (now - bucket[1]) * SUPPORT_CHAINS_PER_SECOND, SUPPORT_CHAINS_PER_SECOND)
	if tokens < 1.0:
		_chain_tokens[id] = [tokens, now]
		return false
	_chain_tokens[id] = [tokens - 1.0, now]
	return true


## A zap effect (one of the three, at random) at a spot.
static func zap_effect(world: Node, at: Vector2, palette_: SkillPalette = null, scale_: float = ZAP_SCALE,
		optional: bool = true) -> void:
	var look := HeroAnimator.sheet_frames(ZAP_SHEETS.pick_random())
	SkillPalette.apply(VfxBurst.spawn(world, at, look["frames"], look["fps"], scale_, optional), palette_)


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = JUMP_DELAY
	var next := _closest()
	if next == null:
		queue_free()
		return
	var world := get_parent()
	if FxFlash.bolts_playing < MAX_BOLTS:
		AscFx.bolt(world, _from, next.global_position, palette.get_colour() if palette != null else BOLT_COLOUR)
	zap_effect(world, next.global_position, palette)
	next.take_damage(damage, SkillTags.Tag.LIGHTNING, crit)
	Weapon.apply_ailments(next, damage, [SkillTags.Tag.LIGHTNING], crit)
	if is_instance_valid(source) and source.health > 0.0:
		source.on_hit(next, damage)
	jumps_made += 1
	_hit.append(next)
	_from = next.global_position
	bounces_left -= 1
	if bounces_left <= 0:
		queue_free()


func _living_targets() -> Array[BaseCharacter]:
	var frame := Engine.get_physics_frames()
	if frame != _targets_frame or _targets_groups != target_groups:
		_targets_frame = frame
		_targets_groups = target_groups
		_targets = BaseCharacter.find_living(get_tree(), target_groups)
	return _targets


func _closest() -> BaseCharacter:
	var best: BaseCharacter = null
	var best_distance := RANGE * RANGE
	for other in _living_targets():
		if not is_instance_valid(other) or other.health <= 0.0 or _hit.has(other):
			continue
		var distance := _from.distance_squared_to(other.global_position)
		if distance <= best_distance:
			best = other
			best_distance = distance
	return best
