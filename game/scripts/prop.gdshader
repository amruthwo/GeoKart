shader_type spatial;
// Baked models: color in the vertices, glow in UV2.x, and sway in the wind in UV2.y.
void vertex() {
	vec3 spot = MODEL_MATRIX[3].xyz;
	VERTEX.x += sin(TIME * 1.7 + spot.x * 0.13 + spot.z * 0.09) * UV2.y;
}
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	EMISSION = c * UV2.x;
	ROUGHNESS = 0.6;
}
