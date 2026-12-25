shader_type spatial;
// The Balloonist's gas bag: the robots' paint (robot_skin.gdshader), and cloth that breathes, wobbles where it is
// struck, tears, and falls in on itself as the gas goes out. Everything is in the bag's own space.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_white;
uniform sampler2D grime : filter_linear_mipmap, repeat_enable, hint_default_white;
const vec3 PAINT[8] = vec3[8](
	vec3(0.0143, 0.0159, 0.0196),
	vec3(0.0558, 0.0615, 0.0684),
	vec3(0.3424, 0.3303, 0.3185),
	vec3(0.0044, 0.0044, 0.0049),
	vec3(0.1065, 0.0153, 0.0066),
	vec3(0.0245, 0.0208, 0.0232),
	vec3(0.5705, 0.5382, 0.4480),
	vec3(0.0023, 0.0100, 0.0116));  // linear
uniform float grime_scale = 5.0;
uniform float wear = 1.0;

uniform float sag = 0.0;                      // 0 full .. 1 empty
uniform float flutter = 0.0;                  // 0 calm .. 1 gas roaring out
uniform vec4 blow = vec4(0.0, 0.0, 0.0, 0.0); // where it was struck, and how hard (metres)
uniform float blow_age = 9.0;
uniform vec4 holes[6];                        // place and radius
uniform int hole_count = 0;
uniform float burn = 0.0;                     // the burner under it: its fire shines through the cloth
const vec3 HALF = vec3(3.1, 2.9, 4.75);

instance uniform float glow = 1.0;
instance uniform float flash = 0.0;
instance uniform float scorch = 0.0;

varying flat vec3 v_code;
varying vec3 v_at;

float wave(vec3 p, vec3 k, float w, float a, inout vec3 g) {
	float f = dot(p, k) + w;
	g += k * (cos(f) * a);
	return sin(f) * a;
}

void vertex() {
	v_code = COLOR.rgb;
	vec3 p = VERTEX;
	v_at = p;
	vec3 n = NORMAL;
	// Cloth moves, steel does not (much).
	float cloth = int(COLOR.r * 7.0 + 0.5) == 2 ? 0.35 : 1.0;
	vec3 g = vec3(0.0);
	float t = TIME;
	float d = wave(p, vec3(0.5, 0.35, 0.8), t * 0.9, 0.030, g) + wave(p, vec3(-0.9, 0.6, 0.45), t * 1.3, 0.020, g);
	float slack = sag * (0.35 + 0.65 * smoothstep(-1.0, 0.8, p.y / HALF.y));
	float a = slack * 0.30 + flutter * 0.05;
	float fast = t * (2.0 + 16.0 * flutter);
	d += wave(p, vec3(2.3, 0.7, 1.1), fast, a * 0.5, g) + wave(p, vec3(-1.4, 1.9, 2.0), -fast * 0.8, a * 0.42, g)
		+ wave(p, vec3(0.8, -0.9, 3.1), fast * 1.2, a * 0.30, g);
	float far = distance(p, blow.xyz);
	float ring = blow.w * exp(-3.2 * blow_age) * exp(-0.45 * far);
	d -= ring * cos(11.0 * blow_age - 1.9 * far);
	p += n * d * cloth;
	n = normalize(n - (g - n * dot(g, n)) * cloth);
	// Empty: the top comes down on the ropes, the sides spread a little.
	float down = sag * sag * (3.0 - 2.0 * sag);
	float low = -HALF.y * 0.86;
	p.y = mix(p.y, low + (p.y - low) * 0.20, down);
	p.x *= 1.0 - 0.10 * sin(sag * 3.14159) + 0.10 * down;
	p.z *= 1.0 - 0.10 * sag;
	n = normalize(vec3(n.x * (1.0 - 0.6 * down), n.y * (1.0 + 1.4 * down), n.z * (1.0 - 0.6 * down)));
	VERTEX = p;
	NORMAL = n;
}

void fragment() {
	int slot = int(v_code.r * 7.0 + 0.5);
	vec3 m = texture(mask, UV).rgb;
	vec3 g = texture(grime, UV * grime_scale).rgb;
	vec3 base = PAINT[slot];
	float metal = slot == 2 ? 0.9 : (slot == 0 || slot == 1 ? 0.25 : 0.0);
	float rough = slot == 2 ? 0.34 : (slot == 5 || slot == 4 ? 0.62 : (slot == 3 ? 0.78 : 0.5));
	base *= 0.80 + 0.40 * g.r;
	rough = clamp(rough + (g.g - 0.5) * 0.28, 0.12, 0.95);
	bool cloth = slot == 5 || slot == 4 || slot == 3;
	float bare = cloth || slot == 6 ? 0.0 : smoothstep(0.35, 0.75, m.g * wear * (0.45 + 1.1 * g.r));
	base = mix(base, vec3(0.44, 0.42, 0.40), bare * 0.85);
	metal = mix(metal, 0.95, bare);
	rough = mix(rough, 0.36, bare);
	// Seams and folds hold soot, the top is bleached by the sun and dusty.
	base = mix(base, base * 1.25 + vec3(0.035, 0.028, 0.020), m.b * 0.5 * g.g);
	base *= mix(0.50, 1.0, m.r);
	float edge = 1.0;
	for (int i = 0; i < hole_count; i++) {
		float d = distance(v_at, holes[i].xyz) / max(holes[i].w, 0.01) + (g.r - 0.5) * 0.9;
		edge = min(edge, d);
	}
	if (hole_count > 0) {
		float torn = 1.0 - smoothstep(0.55, 0.70, edge);
		float fray = smoothstep(0.55, 0.72, edge) * (1.0 - smoothstep(0.75, 1.0, edge));
		base = mix(base, vec3(0.62, 0.52, 0.40), fray * 0.55);
		base = mix(base, vec3(0.004), torn);
		rough = mix(rough, 1.0, torn);
		metal *= 1.0 - torn;
	}
	base = mix(base, vec3(0.012), scorch * (0.45 + 0.40 * g.r));
	rough = mix(rough, 0.92, scorch);
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = cloth ? 0.30 : 0.45;
	AO = m.r;
	AO_LIGHT_AFFECT = 0.35;
	vec3 from_fire = v_at - vec3(0.0, -2.6, 0.0);
	float warm = burn * exp(-dot(from_fire, from_fire) * 0.16) * (cloth ? 1.0 : 0.15) * (0.25 + 0.75 * m.r) * (0.7 + 0.6 * g.r) * (1.0 - scorch);
	EMISSION = vec3(1.0, 0.36, 0.09) * warm * 0.9 + vec3(1.0, 0.82, 0.6) * flash * 0.8 + vec3(0.435, 0.953, 1.0) * v_code.g * glow * 5.0;
}
