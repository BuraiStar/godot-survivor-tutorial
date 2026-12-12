shader_type canvas_item;
// Skill alt colours: replaces each pixel's colour with the palette gradient's
// colour at that pixel's brightness (dark edges -> left end, white-hot core
// -> right end). Keeps the pixel's alpha, so shapes and fades are unchanged.

uniform sampler2D gradient : filter_linear, repeat_disable;

void fragment() {
	// COLOR here is already texture x modulate (white for drawn lines).
	float value = max(max(COLOR.r, COLOR.g), COLOR.b);
	float luma = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	float t = clamp(mix(luma, value, 0.5), 0.0, 1.0);
	COLOR.rgb = texture(gradient, vec2(t, 0.5)).rgb;
}
