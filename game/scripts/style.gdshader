shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Full-screen illustrated look: ink outlines from depth, banded light, and optional halftone.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform sampler2D depth : hint_depth_texture, filter_nearest;
uniform float bands = 6.0;
uniform float saturation = 1.25;
uniform float line_width = 1.5;
uniform float pop = 0.0;
uniform vec3 haze = vec3(0.0);      // the color of the air, and how fast it thickens with distance
uniform float haze_density = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// One over the distance, which needs just two numbers of the matrix in a perspective view.
float near_at(vec2 uv, vec2 lens) {
	return max((texture(depth, uv).r * 2.0 - 1.0) * lens.x + lens.y, 1.0 / 900.0);
}

void fragment() {
	vec2 px = line_width * VIEWPORT_SIZE.y / 1080.0 / VIEWPORT_SIZE;
	vec2 lens = vec2(INV_PROJECTION_MATRIX[2].w, INV_PROJECTION_MATRIX[3].w);
	float c = near_at(SCREEN_UV, lens);
	float l = near_at(SCREEN_UV - vec2(px.x, 0.0), lens);
	float r = near_at(SCREEN_UV + vec2(px.x, 0.0), lens);
	float u = near_at(SCREEN_UV - vec2(0.0, px.y), lens);
	float d = near_at(SCREEN_UV + vec2(0.0, px.y), lens);
	// 1/distance is linear across flat surfaces, so only real edges and creases show up.
	float bend = abs(l + r - 2.0 * c) + abs(u + d - 2.0 * c);
	float closest = 1.0 / max(c, max(max(l, r), max(u, d)));
	float ink = smoothstep(0.05, 0.16, bend / c) * (1.0 - smoothstep(90.0, 260.0, closest));

	vec3 col = sqrt(max(texture(screen, SCREEN_UV).rgb, 0.0));
	float light = max(col.r, max(col.g, col.b));
	float scaled = light * bands;
	float band = (floor(scaled) + smoothstep(0.35, 0.65, fract(scaled))) / bands;
	col *= band / max(light, 0.001);
	// The haze comes after the steps. It grows with distance, so its own steps would be rings on the road that
	// travel along with the car.
	float sky = max(min(lens.y - lens.x, lens.y + lens.x), 1.0 / 900.0);
	if (haze_density > 0.0 && c > sky * 1.001) {
		vec2 side = (SCREEN_UV * 2.0 - 1.0) * vec2(INV_PROJECTION_MATRIX[0].x, INV_PROJECTION_MATRIX[1].y);
		float clear = exp(-haze_density * length(vec3(side, 1.0)) / c);
		col = sqrt(mix(haze, col * col, clear));
	}
	float grey = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(vec3(grey), col, saturation);

	vec3 tint = mix(vec3(0.24, 0.08, 0.42), vec3(1.0, 0.93, 0.72), smoothstep(0.05, 0.85, grey));
	col = mix(col, mix(col, tint, 0.38), pop);
	vec2 cell = mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * FRAGCOORD.xy / (VIEWPORT_SIZE.y / 130.0);
	float dot_size = (1.0 - smoothstep(0.12, 0.55, grey)) * 0.62;
	col *= 1.0 - 0.3 * pop * smoothstep(dot_size, dot_size - 0.12, length(fract(cell) - 0.5)) * step(0.02, dot_size);

	col = mix(col, vec3(0.045, 0.025, 0.09), ink);
	ALBEDO = col * col;
}
