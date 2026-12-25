shader_type spatial;
render_mode unshaded;
// A giant LED eyeball that follows the player around and sometimes blinks.
varying vec3 dir;
varying vec3 look;

void vertex() {
	dir = normalize(VERTEX);
	look = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
}

void fragment() {
	vec3 d = normalize(dir);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), look));
	vec3 aim = normalize(look + side * sin(TIME * 0.9) * 0.22 + vec3(0.0, 0.12 * sin(TIME * 0.63), 0.0));
	float a = acos(clamp(dot(d, aim), -1.0, 1.0));
	vec3 up = cross(aim, side);
	float spin = atan(dot(d, up), dot(d, side));
	vec3 col = mix(vec3(1.0, 0.94, 0.9), vec3(0.95, 0.45, 0.55), smoothstep(0.75, 1.7, a));
	col = mix(col, vec3(0.8, 0.1, 0.2), smoothstep(0.05, 0.0, abs(sin(spin * 5.0 + sin(a * 9.0) * 0.6)) * a) * smoothstep(0.7, 1.1, a));
	float fibers = 0.5 + 0.5 * sin(spin * 34.0 + sin(a * 24.0) * 2.0);
	vec3 iris = mix(vec3(0.05, 0.35, 0.95), vec3(0.2, 1.0, 0.85), fibers * smoothstep(0.2, 0.5, a));
	col = mix(iris, col, smoothstep(0.5, 0.52, a));
	col = mix(vec3(0.02, 0.02, 0.08), col, smoothstep(0.46, 0.5, a) * step(0.5, a) + step(a, 0.46));
	col = mix(vec3(0.01, 0.01, 0.04), col, smoothstep(0.2 + 0.03 * sin(TIME * 2.0), 0.23 + 0.03 * sin(TIME * 2.0), a));
	col = mix(vec3(1.0), col, smoothstep(0.08, 0.1, length(vec2(dot(d, side) + 0.16, dot(d, up) - 0.18))));
	// Eyelids.
	float blink = smoothstep(0.93, 0.965, fract(TIME * 0.17)) * (1.0 - smoothstep(0.965, 1.0, fract(TIME * 0.17)));
	float lid = mix(0.95, -0.05, blink);
	float open = abs(dot(d, up));
	col = mix(col, mix(vec3(0.55, 0.12, 0.75), vec3(1.0, 0.35, 0.6), 0.5 + 0.5 * dot(d, up)), step(lid, open));
	vec2 px = fract(vec2(spin * 40.0, a * 60.0));
	ALBEDO = col * (0.8 + 0.2 * step(0.1, px.y));
}
