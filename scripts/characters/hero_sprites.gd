class_name HeroSprites
## Each class and each ascendancy has its own sprite
## (assets/characters/heroes/<id>.png, drawn by tools/make_hero_sprites.py).
## When you ascend, your sprite changes to your newest ascendancy's.

const FOLDER := "res://assets/characters/heroes/"
## Hero art is 64x64; shown at half size it is 32 game pixels tall (twice
## an enemy). The game renders at full screen resolution (stretch mode
## canvas_items), so every pixel of the 64x64 art still shows.
const SCALE := 0.5


## The sprite for a class ("Witch") or an ascendancy id ("queen_of_death").
static func get_texture(id: String) -> Texture2D:
	var path := FOLDER + id.to_lower() + ".png"
	if ResourceLoader.exists(path):
		return load(path)
	return PlayerFactory.PLAYER_TEXTURE


## The sprite this character should have now (class, or latest ascendancy).
static func for_character(character: BaseCharacter) -> Texture2D:
	if character.ascendancy != null:
		for i in range(character.ascendancy.ids.size() - 1, -1, -1):
			var path: String = FOLDER + character.ascendancy.ids[i] + ".png"
			if ResourceLoader.exists(path):
				return load(path)
	return get_texture(character.character_name)


## Puts the right sprite on the character (call after ascending).
static func apply(character: BaseCharacter) -> void:
	if character.sprite != null:
		character.sprite.texture = for_character(character)
		character.sprite.modulate = Color.WHITE
		character.sprite.scale = Vector2.ONE * SCALE
