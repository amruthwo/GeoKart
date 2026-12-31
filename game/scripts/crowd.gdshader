shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, diffuse_lambert, cull_disabled;
#include "res://scripts/matte.gdshaderinc"
// Spectators. UV2.x says which part it is: 0 shirt, 1 skin, 2 trousers, 3 hair, 4 flag, 5 eyes and shoes.
// UV2.y is the shoulder an arm swings from: -1 or 1, or 0 for everything else.
varying flat vec4 who;
varying vec3 shirt;

vec3 pick(float t, vec3 a, vec3 b, vec3 c, vec3 d) {
	return t < 0.25 ? a : (t < 0.5 ? b : (t < 0.75 ? c : d));
}

void vertex() {
	who = INSTANCE_CUSTOM;   // skin, trousers, hair, mood
	shirt = COLOR.rgb;
	float mood = who.a;
	float beat = TIME * (5.0 + 3.0 * who.g) + mood * 60.0;
	float lively = step(0.25, mood);
	if (UV2.y != 0.0) {
		// Some wave one arm, some both, and a few just stand there.
		float up = lively * (mood > 0.6 || UV2.y > 0.0 ? 1.0 : 0.0);
		float swing = UV2.y * (0.18 + up * (2.45 + 0.4 * sin(beat * 1.3 + UV2.y)));
		vec3 joint = vec3(UV2.y * 0.27, 1.34, 0.0);
		vec3 v = VERTEX - joint;
		VERTEX = joint + vec3(v.x * cos(swing) - v.y * sin(swing), v.x * sin(swing) + v.y * cos(swing), v.z);
	}
	VERTEX.y += abs(sin(beat)) * 0.26 * step(0.5, mood);
}

void fragment() {
	vec3 c = shirt;
	if (UV2.x > 4.5) {
		c = vec3(0.09, 0.08, 0.1);
	} else if (UV2.x > 3.5) {
		c = shirt.brg;
	} else if (UV2.x > 2.5) {
		c = pick(who.b, vec3(0.13, 0.09, 0.08), vec3(0.4, 0.24, 0.13), vec3(0.85, 0.65, 0.3), vec3(0.9, 0.2, 0.2));
	} else if (UV2.x > 1.5) {
		c = pick(who.g, vec3(0.18, 0.25, 0.45), vec3(0.2, 0.2, 0.24), vec3(0.62, 0.52, 0.38), vec3(0.4, 0.42, 0.48));
	} else if (UV2.x > 0.5) {
		c = pick(who.r, vec3(0.98, 0.82, 0.68), vec3(0.86, 0.64, 0.46), vec3(0.62, 0.42, 0.3), vec3(0.42, 0.28, 0.2));
	}
	ALBEDO = c * c;
	ROUGHNESS = 0.9;
	all_around(ALBEDO, EMISSION, NORMAL, VIEW, INV_VIEW_MATRIX, 0.028);
}
