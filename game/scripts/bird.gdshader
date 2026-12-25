shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex() { VERTEX.y += abs(VERTEX.x) * sin(TIME * 9.0 + MODEL_MATRIX[3].x) * 0.7; }
void fragment() { ALBEDO = vec3(0.96, 0.97, 1.0); }
