shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://look/light.gdshaderinc"
// Cars, the train and other painted steel. Everything is worked out in the mesh's own space, so
// the dirt stays where it is while the thing flies.
// COLOR.rgb colour, COLOR.a wear; UV2.x what it is (BigShape's enum), UV2.y glow, below 0 inside a car.
// The windows of a car are drawn by pane.gdshader; here they are only what lies behind them.

// The numbers keep them apart from the city's own_space (0) and scorch (1) on one and the same mesh.
instance uniform vec3 paint : source_color, instance_index(2) = vec3(1.0);   // the car's own colour, on PAINT that is white
instance uniform float scorch : instance_index(1) = 0.0;                       // 0 new .. 1 burnt out
instance uniform float lights : instance_index(3) = 0.0;                       // LIGHT parts: 0 off, 1 on, more flashes
instance uniform float seed : instance_index(4) = 0.0;
instance uniform float gloss : instance_index(5) = 0.0;                        // 1 = a car: polished, not worked steel
// A car under a roller: pressed flat from one end to the other (car.gd, `flatten`). `press`: which way
// is up in its own space, and how low its lowest point is; `roll`: the way the roller goes, and how
// far it is. Zero: nothing.
instance uniform vec4 press : instance_index(6) = vec4(0.0);
instance uniform vec4 roll : instance_index(7) = vec4(0.0);

// Grey dust of a house that came down next to it: 0 none .. 1 it can hardly be told what colour it had.
instance uniform float dusty : instance_index(8) = 0.0;

varying vec3 own;
varying vec3 own_n;
varying flat float kind;
varying float glow;
varying flat float inside;
varying float pressed;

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
	inside = step(UV2.y, -0.5);
	glow = inside > 0.5 ? -1.0 - UV2.y : UV2.y;
	pressed = 0.0;
	// Panels are pressed a little round: a flat one would mirror one single spot of the sky.
	if (gloss > 0.5 && (kind < 0.5 || abs(kind - 3.0) < 0.5)) {
		NORMAL = normalize(NORMAL + vec3(clamp(VERTEX.x * 0.22, -0.3, 0.3), 0.0, clamp(VERTEX.z * 0.10, -0.3, 0.3)));
	}
	if (dot(press.xyz, press.xyz) > 0.5) {
		float k = smoothstep(0.5, -0.4, dot(VERTEX, roll.xyz) - roll.w);
		float h = max(dot(VERTEX, press.xyz) - press.w, 0.0);
		// Folds: the same point is moved the same way on every face that shares it.
		float fold = sin(VERTEX.x * 6.1 + VERTEX.z * 3.3) * sin(VERTEX.z * 5.3 - VERTEX.x * 2.1);
		float low = 0.32 * (1.0 - exp(-h * 1.7)) + 0.045 * fold * smoothstep(0.1, 0.6, h);
		// What is dark inside goes under the skin, not through it.
		low *= UV2.y < -0.5 ? 0.3 : abs(UV2.x - 7.0) < 0.5 ? 0.5 : 1.0;
		vec3 side = VERTEX - press.xyz * dot(VERTEX, press.xyz);
		VERTEX += press.xyz * (low - h) * k + side * 0.07 * k * smoothstep(0.0, 0.8, h);
		vec3 flat_n = normalize(press.xyz * (dot(NORMAL, press.xyz) * 3.0 + 0.6) + NORMAL + vec3(fold, 0.0, -fold) * 0.35);
		NORMAL = normalize(mix(NORMAL, flat_n, k));
		COLOR.a = max(COLOR.a, k * (abs(UV2.x - 3.0) < 0.5 ? 0.6 : 0.08));
		pressed = k;
	} else if (gloss > 0.5 && abs(kind - 3.0) < 0.5) {
		VERTEX = vec3(0.0);      // a window: folded away
	}
}

// White cracks in glass that took a blow: the borders between random cells.
float cracks(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float a = 9.0;
	float b = 9.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec3 c = vec3(0.0, float(x), float(y));
			vec3 q = i + c;
			float d = distance(f.yz, c.yz + vec2(hash(vec3(1.7, q.yz)), hash(vec3(5.3, q.yz))));
			if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
		}
	}
	return smoothstep(0.10, 0.02, b - a);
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
	// A dent wears the paint by less than an edge, which has 1 from the start.
	float hurt = wear < 0.95 ? smoothstep(0.1, 0.65, wear) : 0.0;
	if (k == 0 && gloss > 0.5) {
		col *= paint;
		float bright = dot(col, vec3(0.3, 0.5, 0.2));
		// Dark colours are metallic, white is not. Seen along the skin all of them mirror the street:
		// a clear coat by itself mirrors too little to be seen in this light.
		metal = 0.45 * smoothstep(0.7, 0.2, bright);
		metal = mix(metal, 0.9, pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.6);
		rough = 0.17;
		SPECULAR = 0.8;
		CLEARCOAT = (1.0 - scorch) * (1.0 - hurt * 0.7);
		CLEARCOAT_ROUGHNESS = 0.03;
		// Scraped: primer in long scratches where something hit it.
		float scratch = smoothstep(0.62, 0.70, noise(vec3(p.x * 40.0, p.y * 60.0, p.z * 5.0)) * 0.55 + broad * 0.15 + hurt * 0.38);
		scratch *= smoothstep(0.02, 0.2, hurt);
		col = mix(col * (1.0 - 0.35 * hurt), vec3(0.42, 0.40, 0.38), scratch * 0.85);
		rough = mix(rough + 0.25 * hurt, 0.55, scratch);
		metal = mix(metal, 0.5, scratch);
	} else if (k == 0) {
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
		rough = 0.04 + 0.04 * broad;
		metal = 0.0;
		SPECULAR = 1.0;
		if (hurt > 0.02) {
			float white = max(cracks(p * 9.0), cracks(p * 26.0) * 0.6) * smoothstep(0.02, 0.4, hurt);
			col = mix(col, vec3(0.72, 0.76, 0.78), white * 0.8 + hurt * 0.12);
			rough = mix(rough, 0.7, white);
		}
	} else if (k == 4) {
		// A lens: fine flutes that fade out where they would shimmer.
		float flute = own.x * 90.0;
		col *= 0.78 + 0.22 * sin(flute) * smoothstep(1.6, 0.6, fwidth(flute));
		rough = 0.08;
		SPECULAR = 0.8;
		EMISSION = COLOR.rgb * glow * lights * (1.0 - scorch);
	} else if (k == 5) {
		rough = 0.9;
		col *= 0.8 + 0.3 * fine * broad + 0.1 * broad;
	} else if (k == 6) {
		rough = 0.8;
		col *= 0.75 + 0.35 * noise(vec3(p.x * 14.0, p.y * 14.0, p.z * 1.3));
	} else if (k == 8) {
		rough = 0.16 + 0.1 * broad + 0.4 * hurt;
		metal = 1.0;
	} else {
		rough = 0.55;
		col *= 0.9 + 0.15 * broad;
	}
	// Street dust: low down and on what faces up.
	float dust = smoothstep(1.0, 0.15, own.y) * (k == 7 || k == 2 ? 0.10 : 0.26) + max(own_n.y, 0.0) * 0.08;
	if (gloss > 0.5) {
		// A soft band along the sills, and a breath of it on the roof.
		dust = smoothstep(0.75, 0.25, own.y) * (k == 7 || k == 2 || k == 8 ? 0.05 : 0.22) + max(own_n.y, 0.0) * 0.02;
	}
	dust *= (0.5 + 0.7 * broad) * (1.0 - inside);
	if (k != 4) {
		col = mix(col, vec3(0.36, 0.30, 0.24), clamp(dust, 0.0, 0.6));
		rough = mix(rough, 0.95, clamp(dust * 1.2, 0.0, 0.8));
	}
	if (pressed > 0.01) {
		// The roller drew grit over it: thin scrapes all one way, and the dust of the street.
		float along = dot(own, roll.xyz);
		float across = dot(own, cross(press.xyz, roll.xyz));
		float scrape = noise(vec3(across * 34.0, along * 1.1, 3.0)) * 0.6 + noise(vec3(across * 95.0, along * 2.6, 9.0)) * 0.4;
		scrape = smoothstep(0.58, 0.78, scrape) * pressed * (k == 0 || k == 8 ? 0.65 : 0.25);
		col = mix(col * (1.0 - 0.3 * pressed), vec3(0.40, 0.38, 0.36), scrape);
		col = mix(col, vec3(0.20, 0.18, 0.16), pressed * (0.12 + 0.35 * broad));
		rough = mix(rough, 0.7, pressed * 0.7);
		CLEARCOAT *= 1.0 - pressed * 0.75;
	}
	col *= 1.0 - 0.4 * inside;
	float burn = smoothstep(0.0, 0.7, scorch * (1.2 + 0.5 * broad) - (1.0 - scorch) * fine * 0.6);
	if (burn > 0.0) {
		// Everything is black with soot. Where the fire was hottest, low on the skin, it burnt the soot
		// off again: bare steel, grey, then orange with rust along the edge of it. Pale ash lies on top.
		float grain = noise(p * 55.0);
		float cloud = noise(p * vec3(1.6, 0.9, 1.6)) * 0.55 + noise(p * vec3(6.0, 2.5, 6.0)) * 0.36 + noise(p * 21.0) * 0.09;
		vec3 burnt = vec3(0.016, 0.015, 0.014) * (0.7 + 0.6 * grain);
		if (k == 0 && inside < 0.5) {
			float bare = smoothstep(1.25, 0.35, own.y) * 0.40 + cloud - 0.60;
			burnt = mix(burnt, mix(vec3(0.060, 0.026, 0.013), vec3(0.105, 0.045, 0.019), grain), smoothstep(0.0, 0.16, bare) * 0.9);
			burnt = mix(burnt, vec3(0.115, 0.108, 0.104) * (0.8 + 0.4 * grain), smoothstep(0.13, 0.30, bare) * 0.8);
		} else if (k == 1 || k == 8) {
			burnt = mix(burnt, vec3(0.13, 0.11, 0.10), 0.5 + 0.5 * cloud);
		}
		float ash = smoothstep(0.5, 0.95, own_n.y) * smoothstep(0.45, 0.7, noise(p * 3.1) * 0.6 + grain * 0.4);
		burnt = mix(burnt, vec3(0.19, 0.18, 0.17), ash * 0.45);
		SPECULAR = mix(SPECULAR, 0.3, burn);
		col = mix(col, burnt, burn);
		rough = mix(rough, 0.95, burn);
	}
	metal *= 1.0 - burn;
	if (dusty > 0.01) {
		// Thick on what faces the sky, whichever side that is now; thin and streaky on the rest.
		float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		float lies = mix(0.30, 1.0, smoothstep(0.0, 0.75, up)) * dusty * (1.0 - inside * 0.7);
		lies = smoothstep(0.0, 0.55, lies * (0.75 + 0.5 * broad) - 0.22 * fine * (1.0 - dusty * 0.6));
		lies *= k == 4 ? 0.5 : 0.93;
		col = mix(col, vec3(0.40, 0.375, 0.345) * (0.85 + 0.3 * fine), lies);
		rough = mix(rough, 0.97, lies);
		metal *= 1.0 - lies;
		SPECULAR = mix(SPECULAR, 0.2, lies);
		CLEARCOAT *= 1.0 - lies;
	}
	float ember = smoothstep(0.35, 0.6, scorch) * smoothstep(1.0, 0.75, scorch) * smoothstep(0.62, 0.8, fine);
	EMISSION += vec3(1.0, 0.28, 0.05) * ember * 2.0;
	ALBEDO = col;
	ROUGHNESS = rough;
	AO = 1.0 - 0.45 * inside;
	METALLIC = metal;
	LOOK_LIGHT;
}
