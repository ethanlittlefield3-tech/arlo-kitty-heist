shader_type canvas_item;
render_mode unshaded, blend_mix;
// Everything a scene lays over the picture: black edges, the suit's visor with its two shutters,
// the display starting up, dust, a bright flash. One full-screen pass, only while a scene runs.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float bars = 0.0;          // black edges top and bottom, 0 to 1
uniform float dark = 0.0;          // all black
uniform float lids = 0.0;          // 1: the visor's shutters are shut, 0: they are gone
uniform float leak = 0.0;          // light through the gaps of the open back
uniform float lamps = 0.0;         // 0 to 5: the check lamps under the shutters
uniform float wake = 0.0;          // 1 to 0: the display is starting: lines, split colours
uniform float glare = 0.0;         // the eye is not used to the light yet
uniform float dust = 0.0;          // dust on the glass
uniform float cut = 0.0;           // a quick wipe between two cameras: smears and darkens
uniform float smear = 0.0;         // sideways blur, in screen widths
uniform float t = 0.0;
uniform float aspect = 1.7778;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.55, 0.16);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float cloud(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 7.3) * 0.28 + noise(p * 4.3 + 2.1) * 0.15 + noise(p * 9.1) * 0.07;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	vec2 look = uv;
	// The display wakes: whole rows of the picture jump sideways, less and less.
	if (wake > 0.001) {
		float row = floor(uv.y * 90.0);
		float jump = step(1.0 - wake * 0.55, hash(vec2(row, floor(t * 24.0))));
		look.x += (hash(vec2(row, floor(t * 30.0) + 3.0)) - 0.5) * 0.10 * wake * jump;
		look.y += (noise(vec2(uv.y * 14.0, t * 9.0)) - 0.5) * 0.012 * wake;
	}
	vec3 col;
	if (wake > 0.001 || cut > 0.001) {
		float s = 0.007 * wake + 0.004 * cut;
		col = vec3(texture(screen, look + vec2(s, 0.0)).r, texture(screen, look).g, texture(screen, look - vec2(s, 0.0)).b);
	} else {
		col = texture(screen, look).rgb;
	}
	if (smear > 0.0005) {
		// Every pixel looks a little aside from its neighbour, or the steps between the looks are stripes.
		float off = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		vec3 sum = vec3(0.0);
		for (int i = 0; i < 16; i++) {
			sum += texture(screen, look + vec2(((float(i) + off) / 16.0 - 0.5) * smear, 0.0)).rgb;
		}
		col = sum / 16.0;
	}
	// Too bright at first.
	col = mix(col, vec3(1.0, 0.93, 0.80), clamp(glare * (0.55 + 0.6 * dot(col, vec3(0.33))), 0.0, 1.0));
	// Dust that the glass wipes off by itself.
	if (dust > 0.001) {
		float d = cloud(uv * vec2(aspect, 1.0) * 3.0 + vec2(t * 0.05, -t * 0.16));
		float e = cloud(uv * vec2(aspect, 1.0) * 11.0 + 4.0);
		float k = smoothstep(1.0 - dust * 1.25, 1.35 - dust * 1.1, d * 0.8 + e * 0.35 + length(c) * 0.25);
		col = mix(col, vec3(0.62, 0.50, 0.38), k * min(dust * 1.6, 1.0));
	}
	if (wake > 0.001) {
		float line = 0.5 + 0.5 * sin(uv.y * 1400.0);
		col *= 1.0 - wake * 0.28 * line;
		col += lamp_color * wake * 0.10 * step(0.985, hash(floor(uv * vec2(320.0, 180.0)) + floor(t * 40.0)));
		float sweep = smoothstep(0.05, 0.0, abs(uv.y - fract(t * 1.7)));
		col += lamp_color * sweep * wake * 0.25;
	}
	// The shutters: two heavy plates with a stepped edge that part in the middle.
	if (lids > 0.0005) {
		// The edge steps down on both sides; the two plates fit into each other.
		float x = abs(c.x) * aspect;
		float mid = smoothstep(0.30, 0.33, x) * 0.045 + smoothstep(0.62, 0.65, x) * 0.035;
		float open = (1.0 - lids) * 0.68 - lids * 0.01;     // shut: they lie over each other a little
		float top_edge = -open - (c.y - mid);        // above zero: on the upper plate (y grows downwards)
		float low_edge = (c.y - mid) - open;
		float inside = max(top_edge, low_edge);
		float on_plate = smoothstep(-0.0012, 0.0012, inside);
		vec3 plate = vec3(0.012, 0.011, 0.011) * (0.8 + 0.5 * noise(vec2(uv.x * 9.0, uv.y * 260.0)));
		// The sun catches the plates' lips and spills round them.
		float lip = smoothstep(0.016, 0.0, inside) * on_plate;
		float gap = clamp(open * 9.0, 0.0, 1.0);
		plate += vec3(1.0, 0.72, 0.42) * lip * gap * 0.85;
		plate += vec3(1.0, 0.62, 0.32) * exp(-max(inside, 0.0) * 16.0) * gap * 0.10;
		// A groove and bolts, so it reads as steel and not as a curtain.
		float groove = smoothstep(0.004, 0.0, abs(inside - 0.085)) * 0.03;
		plate += vec3(1.0, 0.8, 0.6) * groove * (0.25 + gap);
		col = mix(col, plate, on_plate);
		// Light through the seams of the open back.
		float seam = smoothstep(0.42, 0.5, abs(c.x)) + smoothstep(0.36, 0.5, abs(c.y)) * 0.6;
		col += vec3(1.0, 0.66, 0.36) * seam * leak * 0.55 * on_plate;
		// Check lamps, one after the other.
		if (lamps > 0.001) {
			for (int i = 0; i < 5; i++) {
				vec2 at = vec2((float(i) - 2.0) * 0.030, 0.105);
				vec2 q = (vec2(c.x * aspect, c.y) - at);
				float on = clamp(lamps - float(i), 0.0, 1.0);
				float dot_ = smoothstep(0.0075, 0.0045, max(abs(q.x) * 0.62, abs(q.y) * 1.9));
				float halo = exp(-dot(q, q) * 900.0) * 0.30;
				col += lamp_color * (dot_ * (0.06 + on * 1.1) + halo * on) * on_plate;
			}
		}
	}
	col *= 1.0 - 0.9 * cut * cut;
	col *= 1.0 - dark;
	float edge = 0.105 * bars;
	col *= step(edge, uv.y) * step(edge, 1.0 - uv.y);
	COLOR = vec4(col, 1.0);
}
