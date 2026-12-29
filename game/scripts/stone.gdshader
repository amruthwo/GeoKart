shader_type spatial;
render_mode cull_disabled;
// Blocks of stone holding up the outside of a mountain road.
#include "res://scripts/snow.gdshaderinc"

global uniform float wet;
uniform float night = 0.0;

float pick(vec2 p) {
	return fract(sin(dot(p, vec2(12.71, 41.17))) * 4371.55);
}

void fragment() {
	// UV is meters along the road and meters up.
	vec2 at = UV / vec2(2.2, 1.1);
	float row = floor(at.y);
	at.x += 0.5 * mod(row, 2.0) + 0.3 * pick(vec2(row, 3.0));
	vec2 block = vec2(floor(at.x), row);
	vec2 in_block = fract(at);
	vec2 soft = fwidth(at) + 0.03;
	vec2 edge = smoothstep(vec2(0.0), soft, in_block) * smoothstep(vec2(0.0), soft, 1.0 - in_block);
	float near = clamp(1.0 - max(soft.x, soft.y) * 1.2, 0.0, 1.0);
	vec3 paint = mix(vec3(0.36, 0.34, 0.32), vec3(0.5, 0.47, 0.42), mix(0.5, pick(block), near));
	paint *= mix(1.0, mix(0.62, 1.0, edge.x * edge.y), near);
	ALBEDO = paint * mix(1.0, 0.7, wet) * mix(1.0, 0.55, night);
	ROUGHNESS = 0.95;
	ALBEDO = snowed(ALBEDO, NORMAL, INV_VIEW_MATRIX, mix(1.0, 0.3, night));
}
