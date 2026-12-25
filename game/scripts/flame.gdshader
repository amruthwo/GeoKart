shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled;
// UV.y runs from the flame's tip to its base.
uniform vec3 color : source_color = vec3(0.2, 0.6, 1.0);

void vertex() {
	float tip = 1.0 - UV.y;
	VERTEX.xz += tip * 0.09 * vec2(sin(TIME * 47.0), cos(TIME * 39.0));
}

void fragment() {
	ALBEDO = mix(color * 0.5, mix(color, vec3(1.0), 0.7), smoothstep(0.35, 0.9, UV.y)) * smoothstep(0.0, 0.25, UV.y);
}
