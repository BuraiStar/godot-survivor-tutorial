shader_type canvas_item;
// Dissolves a pixel-art sprite pixel by pixel, from the feet up, with a
// glowing edge on the pixels about to vanish. progress: 0 whole, 1 gone.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge_color : source_color = vec4(0.55, 1.0, 0.45, 1.0);
// How many pixels high a frame is (sheet cell), for the bottom-up sweep.
uniform float cell_height = 64.0;
// Share of the sweep that is random speckle (the rest goes bottom-up).
uniform float noise_share = 0.4;
uniform float edge_width = 0.06;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 c = COLOR;  // already the texture times the modulate
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);  // whole art pixels: stays crisp
	float height = 1.0 - mod(px.y, cell_height) / cell_height;  // 0 at feet
	float v = mix(height, hash(floor(px / 2.0)), noise_share);  // 2x2 chunks  // when this pixel goes
	float t = progress * (1.0 + edge_width);
	if (v < t - edge_width) {
		c.a = 0.0;
	} else if (v < t) {
		c.rgb = mix(c.rgb, edge_color.rgb, 0.7) * 1.15;
		c.a = c.a > 0.0 ? 1.0 : 0.0;
	}
	COLOR = c;
}
