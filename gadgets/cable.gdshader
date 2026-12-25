shader_type spatial;
// A cable drawn between two points of the world. The mesh is a tube of unit size: x and y are
// the ring, z runs 0 to 1 along it. The ends, the sag and the shake come in per instance, so a
// cable costs one small mesh and no rebuilding.
render_mode world_vertex_coords, cull_back, diffuse_burley, specular_schlick_ggx;

instance uniform vec3 end_a = vec3(0.0);
instance uniform vec3 end_b = vec3(0.0, 0.0, 1.0);
instance uniform float sag = 0.0;
instance uniform float radius = 0.03;
instance uniform float shake = 0.0;
instance uniform float coil = 0.0;
instance uniform float heat = 0.0;
instance uniform float flow = 0.0;
instance uniform vec3 flow_tint : source_color = vec3(1.0, 0.45, 0.12);
instance uniform float fray = 0.0;

uniform vec3 steel : source_color = vec3(0.30, 0.30, 0.32);
uniform vec3 glow : source_color = vec3(1.0, 0.42, 0.1);

varying float along;
varying float around;
varying float span;
varying vec3 sideways;       // round the cable, as the eye sees it

vec3 at(float t, vec3 side, vec3 up_) {
	vec3 p = mix(end_a, end_b, t);
	float env = sin(PI * clamp(t, 0.0, 1.0));
	p.y -= sag * 4.0 * t * (1.0 - t);
	p += (side * sin(t * 21.0 + TIME * 61.0) + up_ * cos(t * 15.0 - TIME * 53.0)) * shake * env;
	float turn = t * 26.0 - TIME * 9.0;
	p += (side * cos(turn) + up_ * sin(turn)) * coil * env;
	return p;
}

void vertex() {
	vec3 dir = end_b - end_a;
	span = max(length(dir), 0.001);
	dir /= span;
	vec3 ref = abs(dir.y) > 0.98 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(dir, ref));
	vec3 up_ = cross(side, dir);
	float t = UV.y;
	along = t;
	around = UV.x;
	vec3 here = at(t, side, up_);
	vec3 fwd = normalize(at(t + 0.004, side, up_) - at(t - 0.004, side, up_));
	vec3 s2 = normalize(cross(fwd, up_));
	vec3 u2 = cross(s2, fwd);
	float a = UV.x * TAU;
	vec3 n = s2 * cos(a) + u2 * sin(a);
	// Never thinner than about a pixel, so a far cable does not flicker.
	float dist = length(here - CAMERA_POSITION_WORLD);
	float r = max(radius, dist * 0.00075);
	// Worn through: thin in the middle, with strands standing off.
	// (No pow() here: of a number below zero it is no number at all, and half the cable was gone.)
	float off = (t - 0.5) * span / 0.35;
	float worn = fray * exp(-off * off);
	r *= 1.0 - worn * 0.65 + worn * 0.9 * step(0.8, fract(sin(floor(UV.x * 6.0) * 41.7) * 437.5));
	VERTEX = here + n * r;
	NORMAL = n;
	sideways = mat3(VIEW_MATRIX) * (u2 * cos(a) - s2 * sin(a));
}

void fragment() {
	// Six strands laid round each other, one turn in half a metre. One of them carries light: that is what
	// shows a thin dark line against a dark street, and it runs hot while the cable pulls.
	float lay = around * 6.0 + along * span * 12.0;
	float f = fract(lay);
	float far = smoothstep(0.35, 1.0, fwidth(lay));          // too small to see: one plain grey
	float back = mix(4.0 * f * (1.0 - f), 0.66, far);
	float lit = step(mod(floor(lay), 6.0), 0.5) * smoothstep(0.35, 0.8, back);
	lit = mix(lit, 0.05, far);
	float pulse = pow(0.5 + 0.5 * sin(along * span * 1.6 - TIME * 14.0 * flow), 6.0) * abs(flow);
	NORMAL = normalize(NORMAL + sideways * (f - 0.5) * 1.5 * (1.0 - far));
	ALBEDO = mix(steel * (0.15 + 0.85 * back), glow * 0.5, lit);
	METALLIC = 0.8 * (1.0 - lit);
	ROUGHNESS = 0.36;
	AO = 0.35 + 0.65 * back;
	EMISSION = glow * lit * (1.6 + heat * 7.0) + glow * heat * heat * (1.0 - back) * 5.0 + flow_tint * pulse * 5.0;
}
