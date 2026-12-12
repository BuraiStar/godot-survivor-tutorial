shader_type canvas_item;
// Melts a pixel-art sprite down into the floor: each column of art pixels
// sags towards the feet line at its own speed (so it drips unevenly),
// darkening to blood red as it goes. progress: 0 standing, 1 gone.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float cell_height = 64.0;
// The row (within a cell) the feet stand on: the floor it melts into.
uniform float feet_row = 50.0;
uniform vec4 melt_color : source_color = vec4(0.62, 0.05, 0.06, 1.0);
uniform vec4 dark_color : source_color = vec4(0.25, 0.02, 0.04, 1.0);

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.17);
}

void fragment() {
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);  // whole art pixels
	float cell_top = px.y - mod(px.y, cell_height);
	float local_y = px.y - cell_top;
	// Columns melt at different speeds, in 2-pixel-wide drips.
	float column = floor(px.x / 2.0);
	float speed = mix(1.25, 2.0, hash(column));  // every column is down by progress 0.8
	float sag = clamp(progress * speed, 0.0, 1.0);
	float height_left = 1.0 - sag;  // share of the body still standing
	vec4 c = vec4(0.0);
	if (local_y <= feet_row && height_left > 0.001) {
		// Squash the column down onto the feet line.
		float src_y = feet_row - (feet_row - local_y) / height_left;
		if (src_y >= 0.0) {
			vec2 src = vec2(px.x, cell_top + floor(src_y)) + 0.5;
			c = texture(TEXTURE, src * TEXTURE_PIXEL_SIZE);
		}
	}
	// Redden as it melts; the bottom of each column goes darkest.
	float depth = clamp((local_y - (feet_row - 6.0)) / 6.0, 0.0, 1.0);
	vec3 red = mix(melt_color.rgb, dark_color.rgb, depth);
	c.rgb = mix(c.rgb, red, clamp(progress * 1.6, 0.0, 0.9));
	c.a *= 1.0 - smoothstep(0.6, 0.85, progress);  // the last stubs soak away
	COLOR = vec4(c.rgb * COLOR.rgb, c.a * COLOR.a);
}
