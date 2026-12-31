shader_type spatial;
// Option 3: the hero's silhouette, drawn only where something stands in
// front of them (inverted depth test), so they're never lost behind a prop.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_inverted, blend_mix;

uniform sampler2D sheet : source_color, filter_nearest;
uniform vec4 colour : source_color = vec4(0.45, 0.85, 1.0, 0.75);

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = colour.rgb;
	ALPHA = colour.a;
}
