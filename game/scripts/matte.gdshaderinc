// All light but the sun's, for shaders that leave out Godot's own shine and reflections. Those take slow graphics chips
// several milliseconds a frame. On rough things they come down to a small, even share of the sky's color, added here.
// The numbers were measured against Godot's own light on test surfaces facing every way.
global uniform vec3 light_above;
global uniform vec3 light_below;
global uniform vec3 sky_above;
global uniform vec3 sky_below;

// ALBEDO and EMISSION are screen colors, light is not.
vec3 to_light(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

vec3 to_screen(vec3 c) {
	return max(1.055 * pow(c, vec3(0.416666667)) - 0.055, vec3(0.0));
}

// The last thing in a fragment shader. Sheen is how much of the sky shows: 0.028 on rough things.
void all_around(inout vec3 paint, inout vec3 glow, vec3 normal, vec3 view, mat4 to_world, float sheen) {
	float up = (to_world * vec4(normal, 0.0)).y * 0.5 + 0.5;
	float mirrored = (to_world * vec4(reflect(-view, normal), 0.0)).y * 0.5 + 0.5;
	vec3 plain = to_light(paint);
	glow = to_screen(to_light(glow) + plain * mix(light_below, light_above, up) + mix(sky_below, sky_above, mirrored) * sheen);
	// What rough things reflect of the sun: more when seen at a low angle, like the road ahead.
	float low = 1.0 - abs(dot(normal, view));
	paint = to_screen(plain + 0.021 + 0.03 * low * low * low);
}
