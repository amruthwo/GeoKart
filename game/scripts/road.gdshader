shader_type spatial;
// UV.x is meters from the centerline, UV.y is meters along the track.
uniform float half_width = 7.5;
uniform float start_line = 1.2;
uniform float finish_line = -100.0;
uniform vec3 verge_dark = vec3(0.07, 0.17, 0.035);
uniform vec3 verge_light = vec3(0.2, 0.32, 0.07);
uniform float lamp_spacing = 0.0;  // 0 turns street lighting off
uniform float lamp_offset = 10.0;
uniform float brick_from = -1.0;   // a stretch paved in red brick
uniform float brick_to = -1.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float yellow = 0.0;         // on country roads, 1 for the double yellow line of the Americas
uniform float country = 0.0;        // 1 for a real road out of town: plain paint, a gravel shoulder and no kerbs
uniform vec3 gravel_dark = vec3(0.23, 0.2, 0.16);
uniform vec3 gravel_light = vec3(0.38, 0.34, 0.28);
uniform float dark = 1.0;           // how bright snow is, less at night
global uniform float wet;
global uniform float snow;

void fragment() {
	float rural = country * step(UV2.y, 0.5);   // UV2.y is 1 where such a road goes through a town
	float x = UV.x;
	float ax = abs(x);
	float aa = fwidth(x) + 0.001;
	float grain = texture(noise_tex, UV * 0.21).r;
	float blotch = texture(noise_tex, UV * 0.017).r;
	float fine = texture(noise_tex, UV * 0.9).r;

	vec3 col = mix(vec3(0.075, 0.075, 0.09), vec3(0.15, 0.145, 0.155), blotch * 0.7 + grain * 0.3);
	col *= 0.8 + 0.4 * fine;
	// Rubber laid down on the driving line, plus tar-filled cracks.
	col *= 1.0 - 0.3 * exp(-pow((ax - 2.0) * 1.1, 2.0));
	col *= 1.0 - 0.45 * smoothstep(0.018, 0.0, abs(texture(noise_tex, UV * 0.045 + 0.3).r - 0.5));
	float rough = 0.85 - 0.2 * blotch;
	if (UV.y > brick_from && UV.y < brick_to) {
		vec2 b = vec2(x * 1.6, UV.y * 0.9);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 gap = min(fract(b), 1.0 - fract(b));
		float mortar = (1.0 - smoothstep(0.04, 0.08, min(gap.x, gap.y))) * (1.0 - smoothstep(0.2, 0.6, fwidth(b.y)));
		col = mix(vec3(0.42, 0.13, 0.08), vec3(0.56, 0.22, 0.13), fract(sin(dot(floor(b), vec2(12.9, 78.2))) * 43758.5)) * (0.75 + 0.5 * fine);
		col = mix(col, vec3(0.5, 0.42, 0.36), mortar);
	}

	// Unpaved: packed earth with wheel ruts and loose stones, and no paint.
	float dirt = smoothstep(0.3, 0.7, UV2.x + (grain - 0.5) * 0.5 * step(0.01, UV2.x));
	if (dirt > 0.0) {
		vec3 earth = mix(vec3(0.24, 0.145, 0.075), vec3(0.42, 0.28, 0.16), blotch * 0.6 + grain * 0.4) * (0.75 + 0.5 * fine);
		earth *= 1.0 - 0.32 * exp(-pow((ax - 2.0) * 1.3, 2.0));
		earth = mix(earth, vec3(0.5, 0.42, 0.33), smoothstep(0.68, 0.78, fine) * 0.6);
		col = mix(col, earth, dirt);
		rough = mix(rough, 1.0, dirt);
	}

	float wear = smoothstep(0.25, 0.6, grain + 0.15) * (1.0 - dirt);
	float dash = step(fract(UV.y / 9.0), 0.4);
	float center = (1.0 - smoothstep(0.09, 0.09 + aa, ax)) * dash;
	float edge = 1.0 - smoothstep(0.08, 0.08 + aa, abs(ax - (half_width - 1.1)));
	col = mix(col, vec3(0.9, 0.62, 0.08), center * wear * (1.0 - rural));
	col = mix(col, vec3(0.8), edge * wear * (1.0 - rural));

	if (abs(UV.y - start_line) < 1.21 || abs(UV.y - finish_line) < 1.21) {
		col = mix(vec3(0.03), vec3(0.9), mod(floor(x / 0.8) + floor(UV.y / 0.8), 2.0));
	}
	if (rural > 0.5) {
		float middle = (1.0 - smoothstep(0.09, 0.09 + aa, ax)) * step(fract(UV.y / 12.0), 0.5);
		float side = 1.0 - smoothstep(0.1, 0.1 + aa, abs(ax - (half_width - 0.45)));
		float pair = 1.0 - smoothstep(0.06, 0.06 + aa, abs(ax - 0.16));
		col = mix(col, vec3(0.86, 0.56, 0.05), pair * yellow * smoothstep(0.2, 0.55, grain + 0.2) * (1.0 - dirt));
		col = mix(col, vec3(0.82), max(middle * (1.0 - yellow), side) * smoothstep(0.2, 0.55, grain + 0.2) * (1.0 - dirt));
	}
	float kerb = (1.0 - rural) * smoothstep(half_width - 0.7, half_width - 0.7 + aa, ax) * (1.0 - dirt);
	col = mix(col, mix(vec3(0.8, 0.05, 0.06), vec3(0.88), step(0.5, fract(UV.y / 3.0))) * (0.8 + 0.25 * grain), kerb);

	if (wet > 0.0) {
		// Soaked asphalt is darker and shines, most of all where water stands.
		float pool = smoothstep(0.5, 0.62, blotch * 0.75 + grain * 0.25);
		col *= mix(0.8, 0.6, pool);
		rough = mix(0.35, 0.06, pool);
		SPECULAR = 0.7;
	}
	if (snow > 0.0) {
		// Packed snow, worn down to the road where everyone drives.
		float ruts = exp(-pow((ax - 2.0) * 1.0, 2.0)) * 0.75 + 0.2 * exp(-pow((ax - 5.2) * 1.2, 2.0));
		float cover = clamp(1.05 - ruts * (0.6 + 0.8 * grain) - 0.15 * fine, 0.12, 1.0);
		col = mix(col, vec3(0.33, 0.4, 0.53) * (0.85 + 0.2 * fine) * dark, cover * (1.0 - 0.75 * kerb));
		rough = 0.7;
	}

	float grass = smoothstep(half_width, half_width + 0.25, ax + (grain - 0.5) * 0.5);
	vec3 turf = mix(mix(verge_dark, gravel_dark, rural), mix(verge_light, gravel_light, rural), grain * 0.6 + blotch * 0.4) * (0.65 + 0.7 * fine);
	turf = mix(turf, vec3(0.43, 0.51, 0.65) * (0.92 + 0.1 * fine) * dark, snow * 0.95);
	ALBEDO = mix(col, turf, grass);
	ROUGHNESS = mix(rough, 1.0, grass);
	if (lamp_spacing > 0.0) {
		// Lamps alternate sides. Painting their light is far cheaper than real lights.
		float slot = floor(UV.y / lamp_spacing);
		float side = mod(slot, 2.0) * 2.0 - 1.0;
		vec2 from = vec2(x - side * (lamp_offset - 3.5), (fract(UV.y / lamp_spacing) - 0.5) * lamp_spacing);
		float pool = exp(-dot(from, from) / 95.0);
		EMISSION = ALBEDO * (vec3(1.0, 0.68, 0.36) * pool * 2.6 + vec3(0.22, 0.12, 0.34));
	}
}
