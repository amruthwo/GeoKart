shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
// A bubble-wrap shell: clear in the middle, bright at the rim, dotted with little domes.
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec2 cell = vec2(UV.x * 22.0 + TIME * 0.6, UV.y * 12.0);
	cell.x += 0.5 * mod(floor(cell.y), 2.0);
	float d = length(fract(cell) - 0.5);
	float ring = smoothstep(0.42, 0.36, d) - smoothstep(0.34, 0.26, d) * 0.75;
	float glint = smoothstep(0.12, 0.06, length(fract(cell) - vec2(0.38, 0.36)));
	ALBEDO = mix(vec3(0.2, 0.65, 1.0), vec3(0.9, 1.0, 1.0), clamp(rim + glint, 0.0, 1.0));
	ALPHA = clamp(0.1 + rim * 0.75 + ring * 0.28 + glint * 0.6, 0.0, 0.92);
}
