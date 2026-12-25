shader_type spatial;
// One cable: a straight unit tube (x, y round it, z along it) laid along a bow through three points
// of the world. The script only says where the points are, the graphics card does the rest.
instance uniform vec3 from_at;
instance uniform vec3 via_at;
instance uniform vec3 to_at;
instance uniform float thick = 0.02;
// 1: its far end is torn. It thins out into bare wire there, still hot.
instance uniform float torn = 0.0;
instance uniform vec3 tint : source_color = vec3(0.035, 0.034, 0.036);

varying float hot;

void vertex() {
	float k = VERTEX.z;
	vec3 a = via_at - from_at;
	vec3 b = to_at - via_at;
	vec3 at = mix(mix(from_at, via_at, k), mix(via_at, to_at, k), k);
	vec3 way = normalize(mix(a, b, k) + vec3(0.00001, 0.0, 0.0));
	// The bow lies in one plane: what stands on that plane is square to the cable everywhere.
	vec3 side = cross(a, b);
	if (dot(side, side) < 0.0000001) {
		vec3 all = normalize(to_at - from_at + vec3(0.00001, 0.0, 0.0));
		side = cross(all, abs(all.y) > 0.8 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0));
	}
	side = normalize(side);
	vec3 up = cross(way, side);
	vec3 n = side * VERTEX.x + up * VERTEX.y;
	hot = torn * smoothstep(0.72, 0.86, k);
	VERTEX = at + n * thick * mix(1.0, 0.35, hot);
	NORMAL = n;
}

void fragment() {
	ALBEDO = mix(tint, vec3(0.9, 0.35, 0.1), hot);
	ROUGHNESS = mix(0.5, 0.3, hot);
	METALLIC = hot * 0.6;
	EMISSION = vec3(1.0, 0.3, 0.05) * hot * 1.6;
}
