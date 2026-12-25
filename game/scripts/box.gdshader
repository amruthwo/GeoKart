shader_type spatial;
render_mode unshaded, shadows_disabled;
// A spinning item box with a question mark on every side.
varying vec3 spot;

void vertex() {
	float a = TIME * 1.7 + MODEL_MATRIX[3].x;
	mat3 spin = mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a)));
	mat3 tip = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, 0.94, 0.34), vec3(0.0, -0.34, 0.94));
	spot = MODEL_MATRIX[3].xyz;
	VERTEX = spin * tip * VERTEX + vec3(0.0, 0.14 * sin(TIME * 2.6 + spot.z), 0.0);
	NORMAL = spin * tip * NORMAL;
}

float mark(vec2 p) {
	float a = atan(p.y - 0.14, p.x);
	float arc = abs(length(p - vec2(0.0, 0.14)) - 0.17) - 0.055;
	// Open at the lower left, like a question mark.
	if (a < -1.5 || a > 2.9) { arc = 1.0; }
	float stem = max(abs(p.x) - 0.055, abs(p.y + 0.09) - 0.08);
	return min(min(arc, stem), length(p - vec2(0.0, -0.28)) - 0.07);
}

void fragment() {
	// BoxMesh packs its six faces into a 3 by 2 sheet.
	vec2 p = fract(UV * vec2(3.0, 2.0)) - 0.5;
	p.y = -p.y;
	float border = max(abs(p.x), abs(p.y));
	vec3 rainbow = 0.55 + 0.45 * cos(TIME * 1.6 + (p.x + p.y) * 2.4 + spot.x * 0.4 + vec3(0.0, 2.1, 4.2));
	vec3 col = mix(rainbow * 0.95, vec3(1.0), smoothstep(0.38, 0.4, border));
	float q = mark(p);
	col = mix(col, vec3(0.07, 0.04, 0.18), smoothstep(0.06, 0.045, q));
	col = mix(col, vec3(1.0, 0.95, 0.35), smoothstep(0.012, -0.005, q));
	ALBEDO = col * col;
}
