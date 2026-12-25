shader_type spatial;
render_mode unshaded;
// A calm bay with drifting glints.
varying vec3 spot;
void vertex() { spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	// Two crossing swells break the glints into short streaks.
	float a = sin(spot.x * 0.045 + 3.0 * sin(spot.z * 0.021) + TIME * 0.4) * sin(spot.z * 0.31 + 1.6 * sin(spot.x * 0.037) - TIME * 0.6) * (0.75 + 0.25 * sin(spot.x * 0.13 - spot.z * 0.07));
	float near = exp(-length(spot - CAMERA_POSITION_WORLD) / 260.0);
	vec3 col = mix(vec3(0.09, 0.3, 0.42), vec3(0.2, 0.48, 0.58), 0.5 + 0.5 * sin(spot.x * 0.02 + spot.z * 0.03));
	ALBEDO = mix(col, vec3(0.85, 0.97, 1.0), step(0.84, a) * near);
}
