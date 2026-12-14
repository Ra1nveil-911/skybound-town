shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
void fragment() {
	float r = length(UV - .5) * 2.;
	ALBEDO = vec3(.025, .047, .022);
	ALPHA = .32 * (1.0 - smoothstep(.08, .98, r));
}
