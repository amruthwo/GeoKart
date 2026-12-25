shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never;
// Dancing water. Each jet's height follows a slow choreography.
varying float level;

void vertex() {
	float id = float(INSTANCE_ID);
	float wave = 0.5 + 0.5 * sin(TIME * 1.1 + id * 0.42) * cos(TIME * 0.37 - id * 0.15);
	float burst = pow(max(sin(TIME * 0.5 + id * 0.05), 0.0), 8.0);
	level = 0.18 + 0.6 * wave + 0.5 * burst;
	VERTEX.y *= level;
}

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float up = 1.0 - UV.y;
	float body = 1.0 - smoothstep(0.1 + 0.8 * up * up, 0.25 + 0.85 * up * up, x);
	float streak = 0.6 + 0.4 * sin(UV.x * 38.0 + UV.y * 9.0 + TIME * 14.0);
	ALBEDO = mix(vec3(1.0, 0.75, 0.4), vec3(0.55, 0.85, 1.0), up) * body * streak * (1.0 - up * 0.75);
}
