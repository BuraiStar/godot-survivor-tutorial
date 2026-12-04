extends Node2D
class_name Encounter
## Base for the optional events in fight rooms (Breach, Abyss, Challenge
## Statue; see MapNode.EncounterType). Each sits somewhere in the room, DORMANT
## until you start it, then ACTIVE (spawning its own enemies) until DONE.
## While one is active the room doesn't end: finish it first.
## The chest arrow (ChestPointer) also points at dormant encounters.

signal finished

enum State { DORMANT, ACTIVE, DONE }

var state := State.DORMANT
## Set by Game before adding it: the room's spawner (enemy scaling) and floor.
var spawner: EnemySpawner
var floor_number := 1

## Enemies this encounter spawned that are still alive.
var mobs: Array[Enemy] = []


static func create(type: MapNode.EncounterType) -> Encounter:
	match type:
		MapNode.EncounterType.BREACH:
			return Breach.new()
		MapNode.EncounterType.ABYSS:
			return Abyss.new()
		MapNode.EncounterType.CHALLENGE:
			return ChallengeStatue.new()
	return null


func _ready() -> void:
	add_to_group("encounter")
	z_index = -2


func is_active() -> bool:
	return state == State.ACTIVE


## Shown on the objective line while active, e.g. "Breach: 12s".
func get_status_text() -> String:
	return ""


func get_title() -> String:
	return "Event"


## Colour of its arrow and marker.
func get_colour() -> Color:
	return Color.WHITE


func get_player() -> BaseCharacter:
	return get_tree().get_first_node_in_group("player") as BaseCharacter


func player_distance() -> float:
	var player := get_player()
	return INF if player == null else global_position.distance_to(player.global_position)


## Spawns one of this encounter's enemies (scaled like the room's), tinted
## and renamed, e.g. "Breach Zombie".
func spawn_mob(at: Vector2, type: Enemy.EnemyType, tint: Color, name_prefix: String) -> Enemy:
	var enemy := spawner.spawn(spawner._pick_enemy(), at, type)
	enemy.character_name = "%s %s" % [name_prefix, enemy.character_name]
	if enemy.sprite != null:
		enemy.sprite.modulate *= tint
	enemy.died.connect(_on_mob_died.bind(enemy))
	mobs.append(enemy)
	return enemy


func _on_mob_died(enemy: Enemy) -> void:
	mobs.erase(enemy)


## Removes the encounter's enemies without loot (e.g. a breach closing).
func clear_mobs() -> void:
	for enemy in mobs:
		if is_instance_valid(enemy):
			enemy.queue_free()
	mobs.clear()


func spawn_chest(at: Vector2) -> Chest:
	var chest := Chest.new()
	chest.floor_number = floor_number
	chest.gold_multiplier = spawner.gold_multiplier_for_chests() if spawner != null else 1.0
	chest.position = Arena.current.find_open_spot(at, 10.0) if Arena.current != null else at
	get_parent().add_child(chest)
	return chest


func finish() -> void:
	if state == State.DONE:
		return
	state = State.DONE
	finished.emit()


## A random open spot on a circle around centre (Vector2.INF if none found).
static func open_spot_on_ring(centre: Vector2, radius: float) -> Vector2:
	for attempt in 12:
		var spot := centre + Vector2.RIGHT.rotated(randf() * TAU) * radius
		if Arena.current == null or Arena.current.is_walkable(spot, 7.0):
			return spot
	return Vector2.INF


## Label floating above the encounter (prompts like "E: Challenge").
func make_label(text: String, colour: Color, y: float) -> Label:
	var label := Label.new()
	label.text = text
	label.modulate = colour
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(-60, y)
	label.size = Vector2(120, 10)
	add_child(label)
	return label
