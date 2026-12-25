shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/snow.gdshaderinc"
// Generated building fronts at night. UV is meters along the wall and meters up.
// UV2.x is the building height, UV2.y is 1 on roofs. COLOR is the wall tone, COLOR.a a random seed.

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

vec3 neon(float s) {
	return 0.5 + 0.5 * cos(6.2832 * (s + vec3(0.0, 0.33, 0.67)));
}

void fragment() {
	float seed = COLOR.a;
	float tall = UV2.x;
	vec3 wall = COLOR.rgb;
	vec3 glow = vec3(0.0);
	if (UV2.y > 0.5) {
		ALBEDO = wall * 0.25;
		EMISSION = wall * 0.05;
	} else {
		float style = floor(seed * 3.999);
		vec2 cell = style == 1.0 ? vec2(4.6, 2.16) : (style == 2.0 ? vec2(1.9, 2.16) : vec2(2.6, 2.16));
		vec2 at = UV / cell;
		vec2 id = floor(at);
		vec2 f = fract(at);
		vec2 aa = fwidth(at) + 0.0001;
		vec2 low = style == 1.0 ? vec2(0.03, 0.34) : (style == 2.0 ? vec2(0.26, 0.08) : vec2(0.2, 0.26));
		vec2 inside = smoothstep(low - aa, low + aa, f) * (1.0 - smoothstep(1.0 - low * 0.8 - aa, 1.0 - low * 0.8 + aa, f));
		float window = inside.x * inside.y;
		float lit = step(0.5 + 0.25 * fract(seed * 17.0), hash(id + floor(seed * 911.0)));
		float shade = hash(id * 1.7 + 31.0);
		vec3 lamp = mix(vec3(1.0, 0.72, 0.36), vec3(0.62, 0.85, 1.0), step(0.8, shade)) * (0.55 + 0.6 * shade);
		// Blend to an average once windows get smaller than pixels, so towers don't shimmer.
		float far = smoothstep(0.35, 0.9, max(aa.x, aa.y));
		glow += mix(window * lit, 0.1, far) * lamp;
		vec3 glass = vec3(0.03, 0.04, 0.09);
		ALBEDO = mix(wall, glass, window * (1.0 - far));
		// Ledges between floors and between bays.
		ALBEDO *= 1.0 - 0.35 * (1.0 - far) * step(0.93, f.y);

		// Golden uplighting washing over the lower floors, as the big resorts do.
		glow += wall * vec3(1.0, 0.7, 0.34) * (0.95 * exp(-UV.y / (4.0 + tall * 0.12)) + 0.07);
		// Some resorts wash their walls in color instead of gold.
		if (fract(seed * 13.0) > 0.5) {
			glow += neon(floor(fract(seed * 5.0) * 5.0) / 5.0 + 0.08) * wall * (0.75 * exp(-abs(UV.y - tall * 0.7) / (tall * 0.22)));
		}
		// Building-sized LED screens.
		if (fract(seed * 29.0) > 0.74 && tall > 9.0) {
			float bay = floor(UV.x / 26.0);
			vec2 s = vec2(fract(UV.x / 26.0) * 26.0, UV.y);
			float top = min(tall - 1.6, 19.0);
			if (s.x > 3.0 && s.x < 21.0 && s.y > 6.4 && s.y < top) {
				vec2 led = floor(s * 2.5) / 2.5;
				float t = TIME * 0.7 + bay + seed * 20.0;
				float kind = mod(bay + floor(t * 0.16), 3.0);
				vec3 ad = kind < 1.0 ? neon(length(led - vec2(12.0, 11.0)) * 0.09 - t * 0.5) * (0.4 + 0.6 * step(0.5, fract(length(led - vec2(12.0, 11.0)) * 0.24 - t)))
					: (kind < 2.0 ? mix(vec3(1.0, 0.1, 0.45), vec3(1.0, 0.8, 0.1), step(0.5, fract((led.x + led.y) * 0.12 - t * 0.5)))
					: neon(led.y * 0.05 + t * 0.2) * step(0.35, fract(sin(dot(floor(led * 0.8) + floor(t * 3.0), vec2(12.9, 78.2))) * 43758.5)));
				glow = ad * 1.15;
				ALBEDO = vec3(0.02);
			}
		}
		// A canopy of chasing bulbs above the shops.
		if (UV.y > 5.3 && UV.y < 6.1) {
			glow = mix(vec3(1.0, 0.5, 0.1), vec3(1.0, 0.95, 0.65), step(0.5, fract(UV.x * 0.5 - TIME * 2.2))) * 1.1;
		}
		// Bright shopfronts at street level.
		if (UV.y > 2.0 && UV.y < 5.2) {
			float shop = floor(UV.x / 7.0);
			float edge = step(0.06, fract(UV.x / 7.0)) * step(2.35, UV.y) * step(UV.y, 4.7);
			glow = mix(glow, neon(hash(vec2(shop, seed * 53.0))) * 0.9 + 0.25, edge * step(0.35, hash(vec2(shop, seed * 91.0))));
		}
		// Neon crown, with chasing bulbs on some towers.
		float crown = step(tall - 1.1, UV.y) * step(12.0, tall);
		float chase = seed > 0.55 ? step(0.45, fract(UV.x * 0.28 - TIME * 1.4)) : 1.0;
		glow = mix(glow, neon(seed * 7.0) * 1.7, crown * mix(0.35, 1.0, chase));
	}
	EMISSION = glow;
	ROUGHNESS = 0.8;
	ALBEDO = snowed(ALBEDO, NORMAL, INV_VIEW_MATRIX, 0.3);
}
