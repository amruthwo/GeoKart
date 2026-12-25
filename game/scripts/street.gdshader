shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/snow.gdshaderinc"
// Side streets. UV.x is meters from the middle, UV.y meters along, UV2.x half the width.
// UV2.y is 1 on plain concrete, such as the sides of bridges.
uniform float night = 0.0;
void fragment() {
	vec3 col = vec3(0.3, 0.3, 0.34);
	float edge = UV2.x - abs(UV.x);
	float soft = fwidth(UV.x) + 0.01;
	col = mix(vec3(0.62, 0.6, 0.57), col, smoothstep(0.7 - soft, 0.7 + soft, edge));
	if (UV2.x > 2.4) {
		col = mix(col, vec3(0.93, 0.9, 0.8), step(fract(UV.y / 6.0), 0.5) * (1.0 - smoothstep(0.1, 0.1 + soft, abs(UV.x))));
	}
	col = mix(col, vec3(0.6, 0.58, 0.56), step(0.5, UV2.y));
	ALBEDO = col * col * mix(1.0, 0.45, night);
	ALBEDO = snowed(ALBEDO, NORMAL, INV_VIEW_MATRIX, mix(1.0, 0.3, night));
	ROUGHNESS = 0.92;
}
