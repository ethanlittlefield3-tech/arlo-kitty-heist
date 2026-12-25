shader_type spatial;
// Dust and light that fall into a gravity puck, faster and faster, and are thrown out when it
// flips. One small mesh: every ribbon finds its own way in here (COLOR: which way it lies, UV2: its
// moment and its speed).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords, fog_disabled;

instance uniform float reach = 9.0;
instance uniform float power = 1.0;
instance uniform float burst = -1.0;      // 0..1: on their way out; below 0 they fall in
instance uniform vec3 axis = vec3(0.0, 1.0, 0.0);
instance uniform vec3 tint : source_color = vec3(0.36, 0.78, 1.0);

varying float bright;

vec3 turned(vec3 p, vec3 k, float a) {
	return p * cos(a) + cross(k, p) * sin(a) + k * dot(k, p) * (1.0 - cos(a));
}

vec3 place(vec3 way, float t, float own) {
	float r;
	float a;
	if (burst < 0.0) {
		r = reach * (0.55 + 0.45 * own) * (1.0 - t * t) + 0.25;
		a = 2.6 * t * t * t;
	} else {
		r = reach * (0.5 + 0.8 * own) * (1.0 - pow(1.0 - t, 3.0)) + 0.3;
		a = 0.0;
	}
	return turned(way * r, axis, a);
}

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 way = normalize(COLOR.rgb * 2.0 - 1.0);
	float own = UV2.y;
	float t = burst < 0.0 ? fract(TIME * (0.55 + own * 0.5) + UV2.x) : clamp(burst, 0.0, 1.0);
	float tail = burst < 0.0 ? 0.05 + 0.10 * t : 0.16 * (1.0 - t) + 0.02;
	vec3 head = place(way, t, own);
	vec3 back = place(way, max(t - tail, 0.0), own);
	vec3 p = mid + mix(head, back, UV.y);
	vec3 along = normalize(head - back + vec3(0.0001));
	vec3 across = normalize(cross(along, p - CAMERA_POSITION_WORLD));
	float wide = max(0.011 + 0.012 * own, distance(p, CAMERA_POSITION_WORLD) * 0.0007);
	VERTEX = p + across * wide * UV.x;
	NORMAL = vec3(0.0, 1.0, 0.0);
	bright = burst < 0.0 ? smoothstep(0.0, 0.25, t) * smoothstep(1.0, 0.93, t) : pow(1.0 - t, 1.5) * 2.0;
	bright *= power * (1.0 - UV.y);
}

void fragment() {
	ALBEDO = tint * bright * 2.6;
}
