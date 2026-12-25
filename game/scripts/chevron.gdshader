shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform float way = 1.0;

void fragment() {
	float v = fract(UV.x * 1.0 * way + abs(UV.y - 0.5) * 0.9 - TIME * 1.1);
	vec3 col = mix(vec3(0.06, 0.03, 0.12), vec3(1.0, 0.8, 0.1), step(0.5, v));
	ALBEDO = col;
	EMISSION = col * 0.8;
}
