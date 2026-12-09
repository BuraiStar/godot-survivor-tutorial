class_name HeroSprites
## Each class and each ascendancy has its own sprite
## (assets/characters/heroes/<id>.png, drawn by tools/make_hero_sprites.py).
## When you ascend, your sprite changes to your newest ascendancy's.

const FOLDER := "res://assets/characters/heroes/"
## Hero art is 64x64; shown at half size it is 32 game pixels tall (twice
## an enemy). The game renders at full screen resolution (stretch mode
## canvas_items), so every pixel of the 64x64 art still shows.
const SCALE := 0.5

## Heroes with an animated sprite sheet (Aseprite JSON export). These use
## the sheet for every animation and keep it after ascending.
const ANIMATED := {
	"Witch": "res://assets/characters/heroes/witch_anim/witch_sheet.json",
	"Ranger": "res://assets/characters/heroes/ranger_anim/ranger_sheet.json",
	"Barbarian": "res://assets/characters/heroes/barbarian_anim/barbarian_sheet.json",
}
## The witch's cells are 42x42, the ranger's 64x64 and the barbarian's
## 128x176 (the same pixel size, with room for his axe swings; his feet sit
## 18 px under the cell centre, like the ranger's); at 2/3 scale each art pixel is exactly 2 screen
## pixels at 1080p (the 640x360 game is drawn 3x).
const ANIMATED_SCALE := 2.0 / 3.0


## An animator for this class, or null if it has no sprite sheet.
static func make_animator(hero_name: String) -> HeroAnimator:
	if not ANIMATED.has(hero_name):
		return null
	return HeroAnimator.load_from(ANIMATED[hero_name])


## The sprite for a class ("Witch") or an ascendancy id ("queen_of_death").
static func get_texture(id: String) -> Texture2D:
	if ANIMATED.has(id):
		var animator := make_animator(id)
		if animator != null:
			var still := animator.get_still()
			animator.free()
			return still
	var path := FOLDER + id.to_lower() + ".png"
	if ResourceLoader.exists(path):
		return load(path)
	return PlayerFactory.PLAYER_TEXTURE


## Portraits (hero select, ascendancy choice): every animated hero's
## standing frame cut out at the same pixel size, whatever its sheet's cell
## size, on a PORTRAIT_CANVAS canvas with the feet PORTRAIT_FEET rows from the
## top (it grows if a hero doesn't fit).
const PORTRAIT_CANVAS := Vector2i(64, 52)
const PORTRAIT_FEET := 50
static var _portraits := {}


static func get_portrait(id: String) -> Texture2D:
	if not ANIMATED.has(id):
		return get_texture(id)
	if not _portraits.has(id):
		var still := get_texture(id)
		var image := still.get_image() if still != null else null
		if image == null:
			return still
		image.convert(Image.FORMAT_RGBA8)
		var used := image.get_used_rect()
		var below := PORTRAIT_CANVAS.y - PORTRAIT_FEET
		var size := Vector2i(maxi(PORTRAIT_CANVAS.x, used.size.x), maxi(PORTRAIT_CANVAS.y, used.size.y + below))
		var canvas := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		canvas.blit_rect(image, used, Vector2i((size.x - used.size.x) / 2, size.y - below - used.size.y))
		_portraits[id] = ImageTexture.create_from_image(canvas)
	return _portraits[id]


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
	if character.animator != null:
		return  # the sprite sheet stays after ascending
	if character.sprite != null:
		character.sprite.texture = for_character(character)
		character.sprite.modulate = Color.WHITE
		character.sprite.scale = Vector2.ONE * SCALE
