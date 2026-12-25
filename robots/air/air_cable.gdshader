shader_type spatial;
// A cable between two or more points: one straight tube mesh (along z, 0..1) bent here, so the script only
// hands over the ends and the bends. `heat` turns dark steel into glowing wire with pulses running along it.
render_mode cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;

instance uniform vec3 p0 = vec3(0.0);
instance uniform vec3 p1 = vec3(0.0);
instance uniform vec3 p2 = vec3(0.0);
instance uniform vec3 p3 = vec3(0.0);
instance uniform vec4 bend = vec4(1.0, 1.0, 1.0, 0.0); // where p1 and p2 sit along the cable (0..1), total length, sag in metres
instance uniform float heat = 0.0;
instance uniform float thick = 0.03;
instance uniform float ring = 0.0; // 0..1: it hums like a string
instance uniform float low = -1000000.0; // the street: it lies on it

uniform vec3 steel : source_color = vec3(0.16, 0.165, 0.175);
uniform vec3 hot : source_color = vec3(1.0, 0.15, 0.035);
uniform vec3 white_hot : source_color = vec3(1.0, 0.56, 0.24);

varying float v_t;

vec3 along(float t) {
	float a = bend.x;
	float b = bend.y;
	vec3 p;
	float s;
	if (t <= a) {
		s = t / max(a, 0.0001);
		p = mix(p0, p1, s);
		p.y -= bend.w * 4.0 * s * (1.0 - s) * a;
	} else if (t <= b) {
		s = (t - a) / max(b - a, 0.0001);
		p = mix(p1, p2, s);
		p.y -= bend.w * 4.0 * s * (1.0 - s) * (b - a);
	} else {
		s = (t - b) / max(1.0 - b, 0.0001);
		p = mix(p2, p3, s);
		p.y -= bend.w * 4.0 * s * (1.0 - s) * (1.0 - b);
	}
	p.y = max(p.y, min(low, min(p0.y, p3.y)));
	return p;
}

void vertex() {
	// VERTEX.z is how far along; x and y are the ring, radius 1.
	float t = VERTEX.z;
	v_t = t;
	vec3 c = along(t);
	vec3 d = normalize(along(min(t + 0.01, 1.0)) - along(max(t - 0.01, 0.0)) + vec3(0.00001, 0.0, 0.0));
	vec3 side = normalize(cross(d, abs(d.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(side, d);
	c += (side * sin(TIME * 61.0) + up * cos(TIME * 47.0)) * sin(t * 9.42478) * ring * 0.16;
	// Never thinner than about a pixel, so it does not break into dots far away.
	float away = length(CAMERA_POSITION_WORLD - c);
	// Hot, it is wrapped in glowing air: thicker, and never thinner than two or three pixels.
	float r = max(thick * (1.0 + heat * 0.9), away * (0.00085 + 0.0011 * heat));
	vec3 n = side * VERTEX.x + up * VERTEX.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(c + n * r, 1.0)).xyz;
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(n, 0.0)).xyz);
}

void fragment() {
	float metres = v_t * bend.z;
	// Twisted strands.
	float strand = 0.75 + 0.25 * sin(metres * 55.0 + atan(NORMAL.y, NORMAL.x) * 2.0);
	float pulse = pow(0.5 + 0.5 * sin(metres * 2.6 - TIME * 17.0), 8.0);
	float flick = 0.88 + 0.12 * sin(TIME * 61.0 + metres * 9.0);
	ALBEDO = mix(steel * strand, vec3(0.02), heat);
	METALLIC = 0.6 * (1.0 - heat);
	ROUGHNESS = 0.45;
	// Red all the way round, white only where a pulse runs: in the sun anything brighter turns pink.
	float core = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 fire = hot * (1.7 + 0.8 * core) + white_hot * pulse * core * 4.5;
	EMISSION = fire * heat * heat * flick;
	SPECULAR = 0.5 * (1.0 - heat);
}
