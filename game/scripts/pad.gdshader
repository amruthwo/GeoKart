shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled;

void fragment() {
	float v = fract(UV.y * 3.0 + abs(UV.x - 0.5) * 1.6 - TIME * 2.5);
	ALBEDO = mix(vec3(0.05, 0.25, 0.9), vec3(0.2, 1.0, 1.0), smoothstep(0.45, 0.55, v));
}
