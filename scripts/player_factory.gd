class_name PlayerFactory
## Builds a playable hero: sprite, collision and camera.

const PLAYER_TEXTURE := preload("res://assets/characters/player.png")


static func create(hero_script: Script, tint: Color = Color.WHITE) -> BaseCharacter:
	var character: BaseCharacter = hero_script.new()
	character.name = "Player"
	character.add_to_group("player")
	character.is_player_controlled = true
	character.collision_layer = 1 << 1  # "Player" layer
	character.collision_mask = 1 << 0   # collides with "Terrain"

	var sprite := Sprite2D.new()
	sprite.texture = HeroSprites.get_texture(character.character_name)
	sprite.modulate = tint
	sprite.scale = Vector2.ONE * HeroSprites.SCALE
	character.add_child(sprite)
	character.sprite = sprite
	var animator := HeroSprites.make_animator(character.character_name)
	if animator != null:
		animator.name = "Animator"
		sprite.scale = Vector2.ONE * HeroSprites.ANIMATED_SCALE
		character.add_child(animator)
		character.animator = animator
		animator.attach(sprite)

	var collision := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.0
	collision.shape = circle
	character.add_child(collision)

	var camera := Camera2D.new()
	camera.position_smoothing_enabled = true
	character.add_child(camera)

	character.initialize()
	return character
