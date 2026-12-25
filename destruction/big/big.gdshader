shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Cars, the train and other painted steel. Everything is worked out in the mesh's own space, so
// the dirt stays where it is while the thing flies.
// COLOR.rgb colour, COLOR.a wear; UV2.x what it is (BigShape's enum), UV2.y glow.

// The numbers keep them apart from the city's own_space (0) and scorch (1) on one and the same mesh.
instance uniform vec3 paint : source_color, instance_index(2) = vec3(1.0);   // the car's own colour, on PAINT that is white
instance uniform float scorch : instance_index(1) = 0.0;                       // 0 new .. 1 burnt out
instance uniform float lights : instance_index(3) = 0.0;                       // LIGHT parts: 0 off, 1 on, more flashes
instance uniform float seed : instance_index(4) = 0.0;

varying vec3 own;
varying vec3 own_n;
varying flat float kind;
varying float glow;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	own = VERTEX;
	own_n = NORMAL;
	kind = UV2.x;
	glow = UV2.y;
}

void fragment() {
	vec3 p = own + seed * 17.0;
	float fine = noise(p * 9.0);
	float broad = noise(p * 1.7);
	vec3 col = COLOR.rgb;
	float rough = 0.6;
	float metal = 0.0;
	float wear = COLOR.a;
	int k = int(kind + 0.5);
	if (k == 0) {
		col *= paint;
		rough = 0.28 + 0.18 * broad;
		CLEARCOAT = 0.5 * (1.0 - scorch);
		CLEARCOAT_ROUGHNESS = 0.12;
		float chip = smoothstep(0.70, 0.76, noise(p * 14.0) * 0.45 + broad * 0.25 + wear * 0.27);
		col = mix(col, vec3(0.33, 0.31, 0.30), chip * 0.8);
		metal = chip * 0.7;
		rough = mix(rough, 0.5, chip);
	} else if (k == 1) {
		rough = 0.42 + 0.25 * fine;
		metal = 0.85;
		float rust = smoothstep(0.55, 0.8, broad * 0.7 + fine * 0.35);
		col = mix(col, vec3(0.30, 0.13, 0.06), rust * 0.6);
		metal *= 1.0 - rust * 0.7;
	} else if (k == 2) {
		rough = 0.92;
	} else if (k == 3) {
		rough = 0.06 + 0.05 * broad;
		metal = 0.0;
		SPECULAR = 0.8;
	} else if (k == 4) {
		rough = 0.2;
		EMISSION = COLOR.rgb * glow * lights * (1.0 - scorch);
	} else if (k == 5) {
		rough = 0.9;
		col *= 0.8 + 0.3 * fine * broad + 0.1 * broad;
	} else if (k == 6) {
		rough = 0.8;
		col *= 0.75 + 0.35 * noise(vec3(p.x * 14.0, p.y * 14.0, p.z * 1.3));
	} else {
		rough = 0.55;
		col *= 0.9 + 0.15 * broad;
	}
	// Street dust: low down and on what faces up.
	float dust = smoothstep(1.0, 0.15, own.y) * (k == 7 || k == 2 ? 0.10 : 0.26) + max(own_n.y, 0.0) * 0.08;
	dust *= 0.5 + 0.7 * broad;
	if (k != 4) {
		col = mix(col, vec3(0.36, 0.30, 0.24), clamp(dust, 0.0, 0.6));
		rough = mix(rough, 0.95, clamp(dust * 1.2, 0.0, 0.8));
	}
	float burn = smoothstep(0.0, 0.7, scorch * (1.2 + 0.5 * broad) - (1.0 - scorch) * fine * 0.6);
	col = mix(col, mix(vec3(0.018), vec3(0.10, 0.055, 0.035), smoothstep(0.5, 0.75, fine)), burn);
	rough = mix(rough, 0.95, burn);
	metal *= 1.0 - burn;
	float ember = smoothstep(0.35, 0.6, scorch) * smoothstep(1.0, 0.75, scorch) * smoothstep(0.62, 0.8, fine);
	EMISSION += vec3(1.0, 0.28, 0.05) * ember * 2.0;
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
}
