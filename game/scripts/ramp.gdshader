shader_type spatial;
render_mode unshaded, cull_disabled;
// A jump ramp: orange with bright arrows running up it, and dark sides.

void fragment() {
	if (UV.y < -1.0) {
		ALBEDO = vec3(0.16, 0.07, 0.2);
	} else {
		float v = fract(UV.y * 2.5 + abs(UV.x - 0.5) * 1.6 - TIME * -1.6);
		vec3 color = mix(vec3(0.95, 0.3, 0.05), vec3(1.0, 0.85, 0.2), smoothstep(0.45, 0.55, v));
		float edge = step(0.94, abs(UV.x - 0.5) * 2.0) + step(UV.y, 0.05);
		ALBEDO = mix(color, vec3(1.0), clamp(edge, 0.0, 1.0));
	}
}
