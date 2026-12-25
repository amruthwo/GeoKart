shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// An oily puddle with a rainbow sheen.
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float a = atan(p.y, p.x);
	float edge = 0.78 + 0.1 * sin(a * 3.0 + 1.0) + 0.07 * sin(a * 7.0);
	float r = length(p);
	float sheen = r * 7.0 + 0.8 * sin(a * 2.0 + TIME) - TIME * 0.6;
	vec3 rainbow = 0.5 + 0.5 * cos(sheen + vec3(0.0, 2.1, 4.2));
	vec3 col = mix(vec3(0.03, 0.01, 0.07), rainbow, 0.55 * smoothstep(0.1, 0.6, r));
	ALBEDO = mix(col, vec3(0.6, 0.45, 1.0), smoothstep(edge - 0.1, edge - 0.03, r));
	ALPHA = 1.0 - smoothstep(edge - 0.02, edge, r);
}
