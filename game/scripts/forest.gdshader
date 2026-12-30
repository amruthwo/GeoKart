shader_type spatial;
render_mode specular_disabled;
#include "res://scripts/snow.gdshaderinc"
// Leaves: matte, and never black in the shade, because light comes through them.
void vertex() {
	vec3 spot = MODEL_MATRIX[3].xyz;
	VERTEX.x += sin(TIME * 1.4 + spot.x * 0.13 + spot.z * 0.09) * max(VERTEX.y, 0.0) * UV2.y;
}
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = snowed(c, NORMAL, INV_VIEW_MATRIX, 1.0);
	EMISSION = c * vec3(0.85, 0.72, 0.5);
	ROUGHNESS = 1.0;
}
