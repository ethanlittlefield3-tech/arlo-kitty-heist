shader_type spatial;
// The Landlord's paint: one material for the whole robot, so each moving piece is one draw call.
// Vertex colour (from robots/air/models/src/kit.py): r = paint slot / 7, g = glow, b = glow group
// (0 = a weak spot, which beats and dims with `glow`; 1 = a lamp, which burns warm as long as it lives).
// mask: r = ambient occlusion, g = worn edges, b = faces that look up. grime: a tiling noise.
// It is as big as a house, so the small marks come from the piece's own space: dirt in two sizes,
// rain running down its sides, weld seams on the bare hull and brick courses on the red.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://look/light.gdshaderinc"

uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_white;
uniform sampler2D grime : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 glow_color : source_color = vec3(0.435, 0.953, 1.0);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.63, 0.27);
uniform float glow_energy = 2.6;
uniform float lamp_energy = 6.0;
uniform float wear = 1.0;

// Hull, plate, steel, rubber, brick, dark, stripes, light. In linear light.
const vec3 PAINT[8] = {
	vec3(0.031, 0.033, 0.038), vec3(0.092, 0.097, 0.103), vec3(0.34, 0.33, 0.32), vec3(0.0044, 0.0044, 0.005),
	vec3(0.205, 0.036, 0.0145), vec3(0.031, 0.026, 0.029), vec3(0.60, 0.555, 0.435), vec3(0.0024, 0.01, 0.0115) };

instance uniform float glow = 1.0;     // 0 off, 1 lit, 2 and up: wide open, hit me
instance uniform float flash = 0.0;    // a blow just landed
instance uniform float scorch = 0.0;   // 0 clean .. 1 burnt out

varying flat vec3 v_code;
varying vec3 v_at;
varying vec3 v_n;

void vertex() {
	v_code = COLOR.rgb;
	v_at = VERTEX;
	v_n = NORMAL;
}

void fragment() {
	int slot = int(v_code.r * 7.0 + 0.5);
	vec3 m = texture(mask, UV).rgb;
	// The side the surface faces most decides which way the noise is laid on it.
	vec3 n = abs(v_n);
	vec2 at = n.y > max(n.x, n.z) ? v_at.xz : (n.x > n.z ? v_at.zy : v_at.xy);
	float side = 1.0 - smoothstep(0.5, 0.8, n.y);
	vec3 big = texture(grime, at * 0.13).rgb;
	vec3 fine = texture(grime, at * 0.61 + big.rg * 0.05).rgb;
	float rain = texture(grime, vec2(at.x * 0.45, at.y * 0.035)).r;

	vec3 base = PAINT[slot];
	bool soft = slot == 3 || slot == 5;
	bool lit = slot == 7;
	float metal = slot == 2 ? 0.9 : (soft ? 0.0 : 0.22);
	float rough = slot == 2 ? 0.36 : (slot == 3 ? 0.78 : (slot == 5 ? 0.85 : 0.52));
	base *= 0.72 + 0.32 * big.r + 0.26 * fine.r;
	rough = clamp(rough + (fine.g - 0.5) * 0.3 + (big.b - 0.5) * 0.14, 0.14, 0.95);

	// Paint worn off the edges and flaked off in spots, down to primer and then bare metal.
	float hard = soft || lit ? 0.0 : 1.0;
	float flake = hard * smoothstep(0.66, 0.72, fine.r * 0.6 + big.g * 0.5 + m.g * 0.35);
	float bare = hard * smoothstep(0.35, 0.75, m.g * wear * (0.4 + 1.2 * fine.r));
	base = mix(base, base * 0.45 + vec3(0.075, 0.032, 0.018), flake * 0.75);
	rough = mix(rough, 0.85, flake * 0.6);
	base = mix(base, vec3(0.44, 0.42, 0.40), bare * 0.85);
	metal = mix(metal, 0.95, bare);
	rough = mix(rough, 0.38, bare);

	// Rain and rust run down the sides, dust lies on what looks up, dirt sits in the corners.
	float run = side * smoothstep(0.52, 0.82, rain) * hard;
	base = mix(base, vec3(0.095, 0.055, 0.035), run * 0.42);
	rough = mix(rough, 0.8, run * 0.5);
	base = mix(base, vec3(0.34, 0.28, 0.215), m.b * 0.34 * smoothstep(0.3, 0.75, big.g) * (1.0 - bare));
	base *= mix(0.42, 1.0, m.r);

	base = mix(base, vec3(0.012), scorch * (0.55 + 0.45 * fine.r));
	rough = mix(rough, 0.92, scorch);
	metal *= 1.0 - scorch * 0.8;
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.45;
	AO = m.r;
	AO_LIGHT_AFFECT = 0.4;
	// Light behind thick glass: white hot in the middle, its colour at the rim, and slowly turning.
	float swirl = texture(grime, at * 0.33 + vec2(TIME * 0.045, TIME * -0.11)).r;
	float core = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 weak = mix(glow_color * glow_color * 0.55, glow_color * 1.15, clamp(core * 0.8 + (swirl - 0.45) * 1.5, 0.0, 1.3))
			* (glow * glow_energy);
	vec3 lamp = lamp_color * (lamp_energy * step(0.02, glow));
	EMISSION = v_code.g * mix(weak, lamp, v_code.b) + vec3(1.0, 0.82, 0.6) * flash * 1.2;
	LOOK_LIGHT;
}
