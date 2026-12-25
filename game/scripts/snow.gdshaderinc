// Snow settles on whatever faces the sky.
global uniform float snow;

vec3 snowed(vec3 paint, vec3 normal, mat4 to_world, float dark) {
	float up = (to_world * vec4(normal, 0.0)).y;
	return mix(paint, vec3(0.44, 0.52, 0.66) * dark, snow * smoothstep(0.35, 0.65, up));
}
