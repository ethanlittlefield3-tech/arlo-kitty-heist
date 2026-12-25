// The paint of the Paver and the Hive Truck, for everything they are made of (vehicle_skin, belt_skin).
// Vertex colour (robots/air/models/src/kit.py): r = paint slot / 7, g = glow, b = glow group (0: a weak
// spot, it beats and dims with `glow`; 1: a lamp, warm as long as it lives).
// mask: r = ambient occlusion, g = worn edges, b = faces that look up. grime: a tiling noise.

uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_white;
uniform sampler2D grime : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 glow_color : source_color = vec3(0.435, 0.953, 1.0);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.63, 0.27);
uniform float glow_energy = 2.6;
uniform float lamp_energy = 5.0;
uniform float wear = 1.0;
uniform float splash = 1.0;            // how much wet concrete or mud it has driven through
uniform vec3 splash_color : source_color = vec3(0.60, 0.58, 0.54);

// Hull, plate, steel, rubber, red, set concrete, stripes, light. In linear light.
const vec3 PAINT[8] = {
	vec3(0.034, 0.036, 0.041), vec3(0.088, 0.093, 0.100), vec3(0.30, 0.295, 0.285), vec3(0.0044, 0.0044, 0.005),
	vec3(0.235, 0.040, 0.0135), vec3(0.315, 0.300, 0.272), vec3(0.62, 0.575, 0.44), vec3(0.0024, 0.01, 0.0115) };

instance uniform float glow = 1.0;     // 0 off, 1 lit, 2 and up: wide open, hit me
instance uniform float flash = 0.0;    // a blow just landed
instance uniform float scorch = 0.0;   // 0 clean .. 1 burnt out
instance uniform float heat = 0.0;     // 0 cold .. 1 red hot
instance uniform float alarm = 0.0;    // 0 .. 1: thrown out of step, its lamps stutter
instance uniform float stands = 1.0;   // metres its origin is over the street: near the street it is dirty

struct Coat {
	vec3 albedo;
	float metal;
	float rough;
	float ao;
	vec3 light;
};

// high: metres over the street. middle: 1 where it would bulge most, 0 at its ends.
Coat paint(vec3 code, float high, vec3 at3, vec3 n3, vec2 uv, float facing, float middle) {
	int slot = int(code.r * 7.0 + 0.5);
	vec3 m = texture(mask, uv).rgb;
	// The side the surface faces most decides which way the noise is laid on it.
	vec3 n = abs(n3);
	vec2 at = n.y > max(n.x, n.z) ? at3.xz : (n.x > n.z ? at3.zy : at3.xy);
	float side = 1.0 - smoothstep(0.5, 0.8, n.y);
	vec3 big = texture(grime, at * 0.21).rgb;
	vec3 fine = texture(grime, at * 0.93 + big.rg * 0.05).rgb;
	float rain = texture(grime, vec2(at.x * 0.7, at.y * 0.05)).r;

	vec3 base = PAINT[slot];
	bool soft = slot == 3 || slot == 5;
	bool lit = slot == 7;
	float metal = slot == 2 ? 0.9 : (soft ? 0.0 : 0.22);
	float rough = slot == 2 ? 0.36 : (slot == 3 ? 0.78 : (slot == 5 ? 0.92 : 0.5));
	base *= 0.72 + 0.32 * big.r + 0.26 * fine.r;
	rough = clamp(rough + (fine.g - 0.5) * 0.3 + (big.b - 0.5) * 0.14, 0.14, 0.95);

	// Paint worn off the edges and flaked off in spots, down to primer and then bare metal.
	float hard = soft || lit ? 0.0 : 1.0;
	float flake = hard * smoothstep(0.67, 0.73, fine.r * 0.6 + big.g * 0.5 + m.g * 0.35);
	float bare = hard * smoothstep(0.35, 0.75, m.g * wear * (0.4 + 1.2 * fine.r));
	base = mix(base, base * 0.45 + vec3(0.075, 0.032, 0.018), flake * 0.75);
	rough = mix(rough, 0.85, flake * 0.6);
	base = mix(base, vec3(0.44, 0.42, 0.40), bare * 0.85);
	metal = mix(metal, 0.95, bare);
	rough = mix(rough, 0.36, bare);

	// Rain and rust run down its sides, dust lies on what looks up.
	float run = side * smoothstep(0.52, 0.82, rain) * hard;
	base = mix(base, vec3(0.095, 0.055, 0.035), run * 0.42);
	rough = mix(rough, 0.8, run * 0.5);
	base = mix(base, vec3(0.34, 0.285, 0.22), m.b * 0.30 * smoothstep(0.3, 0.75, big.g) * (1.0 - bare));

	// What it drove through: a crust near the street that breaks up into splashes further up.
	float reach = 1.25 - high * 0.62 + (big.g - 0.5) * 1.5 + (fine.b - 0.5) * 0.9;
	float crust = splash * (lit ? 0.0 : 1.0) * smoothstep(0.42, 0.60, reach) * (1.0 - bare * 0.75);
	base = mix(base, splash_color * splash_color * (0.62 + 0.5 * fine.r), crust * 0.82);
	metal *= 1.0 - crust;
	rough = mix(rough, 0.93, crust);
	base *= mix(0.42, 1.0, m.r);

	base = mix(base, vec3(0.012), scorch * (0.55 + 0.45 * fine.r));
	rough = mix(rough, 0.92, scorch);
	metal *= 1.0 - scorch * 0.8;

	Coat c;
	c.albedo = base;
	c.metal = metal;
	c.rough = rough;
	c.ao = m.r;
	// Light behind thick glass: white hot in the middle, its colour at the rim, and slowly turning.
	float swirl = texture(grime, at * 0.45 + vec2(TIME * 0.05, TIME * -0.13)).r;
	vec3 weak = mix(glow_color * glow_color * 0.55, glow_color * 1.15, clamp(pow(facing, 2.5) * 0.8 + (swirl - 0.45) * 1.5, 0.0, 1.3)) * (glow * glow_energy);
	// Thrown out of step its lamps burn much too bright, and stutter.
	float beat = fract(sin(floor(TIME * 19.0) * 12.9898) * 43758.5453);
	float burn = mix(1.0, beat > 0.42 ? 3.0 + 2.0 * beat : 0.08, alarm);
	vec3 lamp = mix(lamp_color, vec3(1.0, 0.93, 0.80), alarm * 0.7) * (lamp_energy * burn * step(0.02, glow));
	c.light = code.g * mix(weak, lamp, code.b) + vec3(1.0, 0.82, 0.6) * flash * 1.2;
	// Red hot, first where it is thin; a box that swells where it bulges, and along its ribs.
	float hot = heat * heat * middle * (middle * (0.25 + 0.9 * big.r + 0.5 * fine.r) + m.g * 2.2);
	c.light += vec3(1.0, 0.16 + 0.10 * clamp(hot - 0.8, 0.0, 1.0), 0.025) * hot;
	return c;
}
