shader_type spatial;
// Paint with a graphic on it. Patterns follow the car's own shape: x is across, y up, and -z the nose.
uniform vec3 base : source_color;
uniform vec3 second : source_color;
uniform int kind = 0;
uniform float metal = 0.2;
varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

float tongue(float along, float up, float seed) {
	// Flames that lick back from the nose.
	float wave = 0.32 * sin(up * 15.0 + seed) + 0.2 * sin(up * 27.0 + seed * 2.0);
	return along + wave;
}

void fragment() {
	vec3 col = base;
	float soft = 0.012;
	bool top = facing.y > 0.6;
	vec2 flat_at = top ? at.xz : vec2(at.y, at.z);
	if (kind == 1) {
		float x = abs(at.x);
		float on = smoothstep(0.07 - soft, 0.07 + soft, x) * (1.0 - smoothstep(0.25 - soft, 0.25 + soft, x));
		col = mix(col, second, on * step(abs(facing.x), 0.75));
	} else if (kind == 2) {
		col = mix(second, col, 1.0 - smoothstep(1.1 - soft, 1.1 + soft, at.y - 0.03 * at.z));
	} else if (kind == 3) {
		vec2 g = flat_at / 0.34;
		g.x += 0.5 * mod(floor(g.y), 2.0);
		col = mix(second, col, smoothstep(0.26, 0.31, length(fract(g) - 0.5)));
	} else if (kind == 4) {
		vec2 g = floor(flat_at / 0.22);
		float back = smoothstep(-0.2, 1.3, at.z);
		col = mix(col, second, mod(g.x + g.y, 2.0) * step(0.15, back));
	} else if (kind == 5) {
		float s = sin(at.z * 11.0 + 2.4 * sin(flat_at.x * 5.0) + 1.3 * sin(at.z * 4.0 + flat_at.x * 3.0));
		col = mix(col, second, smoothstep(-0.05, 0.05, s - 0.15));
	} else if (kind == 6) {
		float zig = 0.86 + 0.13 * (abs(fract(at.z * 0.9) - 0.5) * 4.0 - 1.0) + 0.05 * sign(fract(at.z * 1.8) - 0.5);
		float bolt = 1.0 - smoothstep(0.055 - soft, 0.055 + soft, abs(at.y - zig));
		col = mix(col, vec3(1.0, 0.78, 0.05), bolt * step(0.5, abs(facing.x)));
		float hood = 0.26 * (abs(fract(at.z * 1.3) - 0.5) * 4.0 - 1.0);
		col = mix(col, vec3(1.0, 0.78, 0.05), (1.0 - smoothstep(0.08, 0.1, abs(at.x - hood))) * float(top));
	} else if (kind == 7) {
		float side = top ? at.x * 1.2 : at.y;
		float z = at.z + 1.8;
		float a = tongue(z, side, 0.0);
		col = mix(vec3(0.85, 0.07, 0.01), col, smoothstep(1.72, 1.76, a));
		col = mix(vec3(1.0, 0.35, 0.02), col, smoothstep(1.32, 1.36, tongue(z, side, 1.7)));
		col = mix(vec3(1.0, 0.8, 0.1), col, smoothstep(0.86, 0.9, tongue(z, side, 3.1)));
	}
	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = 0.28;
}
