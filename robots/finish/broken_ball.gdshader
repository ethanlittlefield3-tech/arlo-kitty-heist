shader_type spatial;
render_mode unshaded, shadows_disabled;
// The dark room inside a robot's glass ball, seen through the hole: ribs and cables on a black
// wall, lit by nothing but what burns in the middle of it.

uniform vec3 light : source_color = vec3(0.435, 0.953, 1.0);
instance uniform vec3 fire = vec3(0.0);
instance uniform float power = 0.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 n = normalize(at);
	float round_it = atan(n.x, n.y);
	// Ribs that run to the back, rings across them, and cables that lie in between.
	float rib = smoothstep(0.80, 0.95, cos(round_it * 9.0));
	float ring = smoothstep(0.86, 0.97, cos(n.z * 21.0));
	float cable = smoothstep(0.75, 0.98, cos(round_it * 5.0 + 1.4 * sin(n.z * 7.0) + 0.6));
	float bump = max(max(rib, ring * 0.7), cable * 0.85);
	vec3 to = fire - at;
	float d = length(to);
	float lit = power * (0.10 + 0.90 * clamp(dot(to / max(d, 0.01), -n), 0.0, 1.0)) / (0.35 + 3.2 * d * d);
	vec3 wall = mix(vec3(0.012, 0.016, 0.018), vec3(0.16, 0.19, 0.20), bump);
	ALBEDO = wall * 0.05 + light * wall * lit * 2.6;
}
