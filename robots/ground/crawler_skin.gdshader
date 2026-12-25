shader_type spatial;
// The paint of the crawlers: the robots' shared paint (robots/air/robot_skin.gdshader), and it moves the legs.
// All six are part of one mesh, so a crawler is one draw call and its legs cost no code.
// CUSTOM0: where the hip of this leg is, w = 0 the body, 1 the thigh, 2 the shin. CUSTOM1: the knee, w = its step.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_white;
uniform sampler2D grime : filter_linear_mipmap, repeat_enable, hint_default_white;
const vec3 PAINT[8] = vec3[](
	vec3(0.0144, 0.0160, 0.0194), vec3(0.0561, 0.0615, 0.0685), vec3(0.342, 0.331, 0.319), vec3(0.0044, 0.0044, 0.0051),
	vec3(0.107, 0.0153, 0.0068), vec3(0.0245, 0.0209, 0.0233), vec3(0.571, 0.539, 0.448), vec3(0.0023, 0.0100, 0.0115));
uniform vec3 glow_color : source_color = vec3(0.12, 0.80, 1.0);
uniform float glow_energy = 2.4;
uniform float grime_scale = 2.0;
uniform float wear = 1.0;

instance uniform float glow = 1.0;
instance uniform float flash = 0.0;
instance uniform float scorch = 0.0;
// x: where it is in its step (radians). y: how far it steps, 0 stands, 1 runs. z: 1 squats, -1 stretches.
// w: its legs are drawn in under it, as on a dead one.
instance uniform vec4 gait = vec4(0.0);

varying flat vec3 v_code;

mat3 turn(vec3 a, float r) {
	float s = sin(r), c = cos(r), d = 1.0 - c;
	return mat3(
		vec3(c + a.x * a.x * d, a.y * a.x * d + a.z * s, a.z * a.x * d - a.y * s),
		vec3(a.x * a.y * d - a.z * s, c + a.y * a.y * d, a.z * a.y * d + a.x * s),
		vec3(a.x * a.z * d + a.y * s, a.y * a.z * d - a.x * s, c + a.z * a.z * d));
}

void vertex() {
	v_code = COLOR.rgb;
	if (CUSTOM0.w > 0.5) {
		vec3 hip = CUSTOM0.xyz, knee = CUSTOM1.xyz;
		vec3 out_ = normalize(vec3(knee.x - hip.x, 0.0, knee.z - hip.z));
		vec3 axis = vec3(-out_.z, 0.0, out_.x);       // turning about it lifts the leg
		float step_ = gait.x + CUSTOM1.w;
		float lifts = max(cos(step_), 0.0) * gait.y;
		float swings = sin(step_) * gait.y * 0.44 * sign(hip.x);
		vec3 p = VERTEX, n = NORMAL;
		if (CUSTOM0.w > 1.5) {
			mat3 k = turn(axis, lifts * 0.35 - gait.z * 0.62 - gait.w * 1.55);
			p = knee + k * (p - knee);
			n = k * n;
		}
		mat3 h = turn(vec3(0.0, 1.0, 0.0), swings) * turn(axis, lifts * 0.42 + gait.z * 0.42 + gait.w * 0.75);
		VERTEX = hip + h * (p - hip);
		NORMAL = h * n;
	} else {
		VERTEX.y += sin(gait.x * 2.0) * 0.018 * gait.y;
	}
}

void fragment() {
	int slot = int(v_code.r * 7.0 + 0.5);
	vec3 m = texture(mask, UV).rgb;
	vec3 g = texture(grime, UV * grime_scale).rgb;
	vec3 base = PAINT[slot];
	float metal = slot == 2 ? 0.9 : (slot == 3 || slot == 5 ? 0.0 : 0.25);
	float rough = slot == 2 ? 0.34 : (slot == 3 ? 0.78 : (slot == 5 ? 0.85 : 0.46));
	base *= 0.82 + 0.36 * g.r;
	rough = clamp(rough + (g.g - 0.5) * 0.28, 0.12, 0.95);
	float bare = slot == 3 || slot == 5 || slot == 7 ? 0.0 : smoothstep(0.35, 0.75, m.g * wear * (0.45 + 1.1 * g.r));
	base = mix(base, vec3(0.44, 0.42, 0.40), bare * 0.85);
	metal = mix(metal, 0.95, bare);
	rough = mix(rough, 0.36, bare);
	base = mix(base, vec3(0.30, 0.25, 0.20), m.b * 0.22 * g.g * (1.0 - bare));
	base *= mix(0.55, 1.0, m.r);
	base = mix(base, vec3(0.012), scorch * (0.55 + 0.45 * g.r));
	rough = mix(rough, 0.92, scorch);
	metal *= 1.0 - scorch * 0.8;
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.45;
	AO = m.r;
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = glow_color * (v_code.g * glow * glow_energy * (0.85 + 0.15 * g.b)) + vec3(1.0, 0.82, 0.6) * flash * 1.6;
}
