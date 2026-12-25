shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Rain streaks or snowflakes in a box around the camera. Each keeps its place in the world as the camera
// moves, and comes back in on the far side when it leaves the box.
uniform float flakes = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
const vec3 BOX = vec3(36.0, 18.0, 36.0);

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	float own = fract(VERTEX.x * 37.0 + VERTEX.z * 91.0);
	vec3 fall = mix(vec3(1.5, -26.0, 0.5), vec3(0.8, -2.6 - own, 0.4), flakes);
	vec3 at = VERTEX * BOX + fall * TIME;
	at.xz += flakes * 0.6 * vec2(sin(TIME * 1.3 + own * 40.0), cos(TIME * 1.1 + own * 70.0));
	at = mod(at - mid, BOX) - BOX * 0.5;
	vec3 toward = normalize(at);
	vec3 up = mix(normalize(fall), normalize(cross(toward, vec3(0.31, 0.0, 0.95))), flakes);
	vec3 side = normalize(cross(toward, up));
	float size = mix(0.016, 0.055 + 0.045 * own, flakes);
	at += side * UV.x * size + up * (UV.y - 0.5) * mix(1.2, size * 2.0, flakes);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(mid + at, 1.0);
	// Nothing right in front of the eye.
	COLOR.a = smoothstep(1.5, 4.0, length(at));
}

void fragment() {
	float round_edge = 1.0 - smoothstep(0.6, 1.0, length(vec2(UV.x, UV.y * 2.0 - 1.0)));
	ALBEDO = tint.rgb;
	ALPHA = tint.a * COLOR.a * mix(1.0 - abs(UV.x), round_edge, flakes);
}
