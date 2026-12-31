shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, diffuse_lambert;
#include "res://scripts/matte.gdshaderinc"
#include "res://scripts/snow.gdshaderinc"
// Desert rock: level bands of color that show on slopes and fade into sand where it is flat.
uniform vec3 bands[6] : source_color;
uniform float night = 1.0;
varying vec3 world;
varying vec3 up;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
}

void fragment() {
	float level = world.y / 2.6 + 0.35 * sin(world.x * 0.05) + 0.3 * sin(world.z * 0.043 + 1.7);
	int i = int(floor(level));
	int k = ((i * 7 + 3) % 6 + 6) % 6;
	vec3 rock = bands[k] * (0.9 + 0.1 * step(0.16, fract(level)));
	vec3 sand = mix(bands[1], bands[3], 0.35) * 0.72;
	ALBEDO = mix(rock, sand, smoothstep(0.93, 0.985, normalize(up).y)) * night;
	ROUGHNESS = 1.0;
	ALBEDO = snowed(ALBEDO, NORMAL, INV_VIEW_MATRIX, night);
	all_around(ALBEDO, EMISSION, NORMAL, VIEW, INV_VIEW_MATRIX, 0.028);
}
