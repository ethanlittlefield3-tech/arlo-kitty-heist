shader_type spatial;
// The lines of force between the palm and what it holds, bowed like iron filings round a magnet.
// One ribbon an instance: its place holds the start, x the way to the end, y how it bows.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;

uniform vec3 tint : source_color = vec3(0.36, 0.78, 1.0);

varying float along;
varying float across;
varying float power;
varying float own;

vec3 at(vec3 a, vec3 d, vec3 bow, float t) {
	float s = sin(t * 9.0 + TIME * (7.0 + own * 5.0) + own * 40.0) * 0.045;
	return a + d * t + bow * (4.0 * t * (1.0 - t)) * (1.0 + s) + cross(normalize(d), bow) * s * 2.0;
}

void vertex() {
	own = INSTANCE_CUSTOM.x;
	power = INSTANCE_CUSTOM.y;
	vec3 a = MODEL_MATRIX[3].xyz;
	vec3 d = MODEL_MATRIX[0].xyz;
	vec3 bow = MODEL_MATRIX[1].xyz;
	along = UV.y;
	across = UV.x;
	vec3 p = at(a, d, bow, along);
	vec3 way = normalize(at(a, d, bow, along + 0.02) - at(a, d, bow, along - 0.02));
	vec3 side = normalize(cross(way, p - CAMERA_POSITION_WORLD));
	float wide = max(0.012, distance(p, CAMERA_POSITION_WORLD) * 0.0012);
	VERTEX = (VIEW_MATRIX * vec4(p + side * across * wide, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float core = 1.0 - abs(across);
	// Light runs from the thing into the hand.
	float run = pow(0.5 + 0.5 * sin(along * 11.0 + TIME * 19.0 + own * 30.0), 3.0);
	float ends = smoothstep(0.0, 0.12, along) * smoothstep(1.0, 0.88, along);
	ALBEDO = tint * core * core * (0.35 + 1.5 * run) * mix(0.5, 1.0, ends) * power * 2.2;
}
