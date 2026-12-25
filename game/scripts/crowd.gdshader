shader_type spatial;
// Spectators hop, each in their own time.
void vertex() {
	vec3 spot = MODEL_MATRIX[3].xyz;
	float mine = fract(sin(dot(floor(spot.xz * 7.0), vec2(12.9898, 78.233))) * 43758.5);
	VERTEX.y += abs(sin(TIME * (5.0 + 2.5 * mine) + mine * 40.0)) * 0.34 * step(0.3, mine);
}
void fragment() {
	ALBEDO = COLOR.rgb * COLOR.rgb;
	ROUGHNESS = 0.9;
}
