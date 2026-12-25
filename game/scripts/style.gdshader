shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Full-screen illustrated look: ink outlines from depth, banded light, and optional halftone.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform sampler2D depth : hint_depth_texture, filter_nearest;
uniform float bands = 6.0;
uniform float saturation = 1.25;
uniform float line_width = 1.5;
uniform float pop = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float dist_at(vec2 uv, mat4 inv) {
	vec4 v = inv * vec4(vec3(uv, texture(depth, uv).r) * 2.0 - 1.0, 1.0);
	return min(-v.z / v.w, 900.0);
}

void fragment() {
	vec2 px = line_width * VIEWPORT_SIZE.y / 1080.0 / VIEWPORT_SIZE;
	float c = dist_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	float l = dist_at(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float r = dist_at(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float u = dist_at(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float d = dist_at(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	// 1/distance is linear across flat surfaces, so only real edges and creases show up.
	float bend = abs(1.0 / l + 1.0 / r - 2.0 / c) + abs(1.0 / u + 1.0 / d - 2.0 / c);
	float ink = smoothstep(0.05, 0.16, bend * c) * (1.0 - smoothstep(90.0, 260.0, min(c, min(min(l, r), min(u, d)))));

	vec3 col = sqrt(max(texture(screen, SCREEN_UV).rgb, 0.0));
	float light = max(col.r, max(col.g, col.b));
	float scaled = light * bands;
	float band = (floor(scaled) + smoothstep(0.35, 0.65, fract(scaled))) / bands;
	col *= band / max(light, 0.001);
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
