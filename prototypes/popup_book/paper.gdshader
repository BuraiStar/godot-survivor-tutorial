shader_type canvas_item;
// Option 1: a cut-out paper edge round each sprite.
const vec4 EDGE = vec4(0.95, 0.92, 0.84, 1.0);
const float WIDTH = 1.0;
varying vec4 tint;  // the sprite's modulate (COLOR in fragment already has the texture in it)

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = WIDTH / vec2(textureSize(TEXTURE, 0));
	float a = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
	a = max(a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
	a = max(a, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
	a = max(a, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
	a = max(a, texture(TEXTURE, UV + px).a);
	a = max(a, texture(TEXTURE, UV - px).a);
	a = max(a, texture(TEXTURE, UV + vec2(px.x, -px.y)).a);
	a = max(a, texture(TEXTURE, UV + vec2(-px.x, px.y)).a);
	float edge = step(0.5, a) * (1.0 - step(0.5, c.a));
	COLOR = mix(c, EDGE, edge) * tint;
}
