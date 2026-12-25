shader_type spatial;
render_mode cull_disabled, unshaded;
// Golden criss-cross ironwork, cut out of flat panels.
void fragment() {
	vec2 p = UV * vec2(3.0, 5.0);
	vec2 f = abs(fract(p) - 0.5);
	float bar = max(step(0.42, max(f.x, f.y)), step(abs(f.x - f.y), 0.07));
	if (bar < 0.5) {
		discard;
	}
	ALBEDO = mix(vec3(1.0, 0.62, 0.2), vec3(1.0, 0.85, 0.5), step(0.97, fract(sin(dot(floor(p * 2.0), vec2(12.9, 78.2)) + floor(TIME * 6.0)) * 4375.5)));
}
