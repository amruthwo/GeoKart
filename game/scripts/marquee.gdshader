shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Sign faces: chasing bulbs around the edge, with a sunburst or a playful LED show inside.
uniform vec3 color : source_color = vec3(1.0, 0.2, 0.5);
uniform vec2 size = vec2(8.0, 3.0);
uniform float show = 0.0;  // 0 sign background, 1 LED animation
uniform float seed = 0.0;

vec3 rainbow(float t) {
	return 0.5 + 0.5 * cos(6.2832 * (t + vec3(0.0, 0.33, 0.67)));
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	vec2 edge = size * 0.5 - abs(p);
	float rim = min(edge.x, edge.y);
	vec3 col;
	if (show > 0.5) {
		vec2 led = floor(UV * size * 5.0) / 5.0;
		float t = TIME * 0.8 + seed * 9.0;
		float mode = mod(floor(t * 0.22 + seed * 5.0), 3.0);
		if (mode < 1.0) {
			col = rainbow(length(led - size * 0.5) * 0.22 - t * 0.6);
			col *= 0.35 + 0.65 * step(0.5, fract(length(led - size * 0.5) * 0.45 - t));
		} else if (mode < 2.0) {
			col = mix(vec3(0.9, 0.05, 0.4), vec3(0.1, 0.1, 0.8), step(0.5, fract((led.x + led.y) * 0.25 - t * 0.7)));
		} else {
			float bar = 0.5 + 0.5 * sin(floor(led.x * 1.2) * 2.3 + t * 5.0) * cos(floor(led.x * 1.2) * 0.9 - t * 3.0);
			col = mix(vec3(0.03, 0.02, 0.1), rainbow(led.y / size.y * 0.6 + 0.3), step(led.y / size.y, 1.0) * step(1.0 - led.y / size.y, bar));
		}
		vec2 grid = fract(UV * size * 5.0);
		col *= 0.75 + 0.25 * step(0.15, min(grid.x, grid.y));
	} else {
		float rays = step(0.5, fract(atan(p.y, p.x) / 6.2832 * 16.0 + TIME * 0.05));
		col = mix(color * 0.1, color * 0.26, rays) + vec3(0.02, 0.01, 0.06);
	}
	// Bulbs run around the frame.
	if (rim < 0.42) {
		float along = edge.x < edge.y ? p.y * sign(p.x) : -p.x * sign(p.y);
		float bulb = length(vec2(fract(along * 1.6) - 0.5, (rim - 0.21) * 1.6));
		float on = step(0.4, fract(floor(along * 1.6) / 3.0 + 0.01 - floor(TIME * 7.0) / 3.0));
		col = mix(color * 0.45, mix(color, vec3(1.0, 0.95, 0.7), on), 1.0 - smoothstep(0.26, 0.34, bulb));
	}
	ALBEDO = col;
}
