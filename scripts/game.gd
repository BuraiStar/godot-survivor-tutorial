extends Node2D
## The game world: spawns the player, the enemy spawner and the UI.

enum PlayerClass { WITCH, RANGER, BARBARIAN }

## Which class to play (until there is a class select screen).
@export var player_class: PlayerClass = PlayerClass.RANGER

const PLAYER_TEXTURE := preload("res://assets/characters/player.png")
const GRID_SIZE := 32
const GRID_EXTENT := 2048

var player: BaseCharacter


func _ready() -> void:
	player = _create_player()
	add_child(player)

	# Test items until there is loot.
	for item in StarterItems.create_test_items():
		player.inventory.add_item(item)

	var spawner := EnemySpawner.new()
	spawner.name = "EnemySpawner"
	add_child(spawner)

	var ui := GameUI.new()
	add_child(ui)
	ui.setup(player)


func _create_player() -> BaseCharacter:
	var character: BaseCharacter
	match player_class:
		PlayerClass.WITCH:
			character = Witch.new()
		PlayerClass.RANGER:
			character = Ranger.new()
		PlayerClass.BARBARIAN:
			character = Barbarian.new()
	character.name = "Player"
	character.add_to_group("player")
	character.collision_layer = 1 << 1  # "Player" layer
	character.collision_mask = 1 << 0   # collides with "Terrain"

	var sprite := Sprite2D.new()
	sprite.texture = PLAYER_TEXTURE
	character.add_child(sprite)
	character.sprite = sprite

	var collision := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 5.0
	collision.shape = circle
	character.add_child(collision)

	var camera := Camera2D.new()
	camera.position_smoothing_enabled = true
	character.add_child(camera)
	return character


## Placeholder ground: a grid, so you can see yourself move.
func _draw() -> void:
	draw_rect(Rect2(-GRID_EXTENT, -GRID_EXTENT, GRID_EXTENT * 2, GRID_EXTENT * 2), Color(0.16, 0.14, 0.17))
	var line_color := Color(1, 1, 1, 0.05)
	for i in range(-GRID_EXTENT, GRID_EXTENT + 1, GRID_SIZE):
		draw_line(Vector2(i, -GRID_EXTENT), Vector2(i, GRID_EXTENT), line_color)
		draw_line(Vector2(-GRID_EXTENT, i), Vector2(GRID_EXTENT, i), line_color)
