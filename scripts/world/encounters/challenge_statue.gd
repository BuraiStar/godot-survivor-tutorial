extends Encounter
class_name ChallengeStatue
## A Challenge Statue (like Risk of Rain's Shrine of Combat). Stand next to it
## and press E: it summons a wave of magic, rare or unique monsters (shown by
## its gem's colour). Kill them all for a chest.
##
## How many, by the statue's tier (UNIQUE_BASE grows every 10 floors):
##   unique: 1 on floors 1-10, 2 on floors 11-20, ...
##   rare:   RATIO x the unique count;  magic: RATIO x the rare count.

const INTERACT_RADIUS := 22.0
const RATIO := 3
const WAVE_RADIUS := 70.0
const TIERS := [Enemy.EnemyType.MAGIC, Enemy.EnemyType.RARE, Enemy.EnemyType.UNIQUE]
const TIER_NAMES := {Enemy.EnemyType.MAGIC: "Magic", Enemy.EnemyType.RARE: "Rare", Enemy.EnemyType.UNIQUE: "Unique"}

var tier: Enemy.EnemyType = Enemy.EnemyType.MAGIC
var _total := 0
var _prompt: Label
var _time := 0.0


func _init() -> void:
	tier = TIERS.pick_random()


## How many monsters a statue of this tier summons on a floor.
static func wave_size(tier_: Enemy.EnemyType, floor_number_: int) -> int:
	var unique := 1 + (floor_number_ - 1) / 10
	match tier_:
		Enemy.EnemyType.RARE:
			return unique * RATIO
		Enemy.EnemyType.MAGIC:
			return unique * RATIO * RATIO
	return unique


func get_title() -> String:
	return "Challenge Statue"


func get_colour() -> Color:
	return _gem_colour()


func get_status_text() -> String:
	return "Challenge: %d / %d %s left" % [mobs.size(), _total, TIER_NAMES[tier].to_lower()]


func _ready() -> void:
	super()
	add_to_group("interactable")  # the touch controls' Use button
	_prompt = make_label("", _gem_colour().lightened(0.3), -30)


func _gem_colour() -> Color:
	match tier:
		Enemy.EnemyType.RARE:
			return Color(1.0, 0.9, 0.4)
		Enemy.EnemyType.UNIQUE:
			return Color(1.0, 0.6, 0.25)
	return Color(0.55, 0.65, 1.0)


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if state == State.DORMANT:
		var near := player_distance() <= INTERACT_RADIUS
		_prompt.text = TouchControls.prompt("E: Challenge (%d %s)" % [wave_size(tier, floor_number), TIER_NAMES[tier]]) if near else TIER_NAMES[tier] + " Challenge"
	elif state == State.ACTIVE and mobs.is_empty():
		spawn_chest(global_position + Vector2(0, 18))
		finish()
		_prompt.text = "Challenge complete"


## Whether "interact" (E / Use) would start it now.
func can_interact() -> bool:
	return state == State.DORMANT and player_distance() <= INTERACT_RADIUS


func _unhandled_input(event: InputEvent) -> void:
	if state == State.DORMANT and event.is_action_pressed("interact") and player_distance() <= INTERACT_RADIUS:
		get_viewport().set_input_as_handled()
		start()


func start() -> void:
	if state != State.DORMANT:
		return
	state = State.ACTIVE
	_prompt.text = ""
	_total = wave_size(tier, floor_number)
	for i in _total:
		var at := open_spot_on_ring(global_position, WAVE_RADIUS * randf_range(0.8, 1.2))
		if at == Vector2.INF:
			at = Arena.current.find_open_spot(global_position + Vector2(WAVE_RADIUS, 0), 7.0) if Arena.current != null else global_position
		spawn_mob(at, tier, Color.WHITE, "Challenger")


func _draw() -> void:
	# A stone obelisk with a glowing gem on top (dim once used).
	var stone := Color(0.55, 0.53, 0.5) if state == State.DORMANT else Color(0.35, 0.33, 0.32)
	draw_rect(Rect2(-6, 2, 12, 4), stone.darkened(0.3))
	draw_colored_polygon(PackedVector2Array([Vector2(-4, 2), Vector2(4, 2), Vector2(3, -14), Vector2(-3, -14)]), stone)
	var gem := _gem_colour() if state != State.DONE else Color(0.4, 0.4, 0.4)
	var pulse := 1.0 + (0.2 * sin(_time * 3.0) if state == State.DORMANT else 0.0)
	if state == State.DORMANT:
		draw_circle(Vector2(0, -16), 7.0 * pulse, Color(gem, 0.2))
	draw_circle(Vector2(0, -16), 2.5, gem)
	if state == State.DORMANT and player_distance() <= INTERACT_RADIUS:
		draw_arc(Vector2.ZERO, INTERACT_RADIUS, 0, TAU, 32, Color(gem, 0.5), 1.0)
