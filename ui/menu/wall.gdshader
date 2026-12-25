shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// The title and the loading picture: a cast concrete wall with BREACH cut through it, and the low sun behind.
// The holes are real holes (alpha 0): the block stands behind them. The saw cuts, the letters fall out, the
// wall cracks and breaks: one shader does it all, so nothing jumps when one turns into the next.
// Wall units are pixels of a 1920 x 1080 picture; `cam` is the point of the wall straight ahead of the eye.
// Every other page of the menu lies further down the wall, beside a hole somebody broke through it.
// Made by the effects thread; here with our own letters, and beams that are as bright as what is behind them.

#include "wall_word.gdshaderinc"

uniform sampler2D word_soft : filter_linear, repeat_disable;
uniform sampler2D word_raw : filter_nearest, repeat_disable;
uniform sampler2D broken : filter_linear, repeat_disable;
uniform sampler2D concrete : filter_linear_mipmap, repeat_enable;
uniform sampler2D behind : hint_screen_texture, filter_linear_mipmap, repeat_disable;

uniform vec2 view = vec2(1920.0, 1080.0);                  // the picture, in canvas units
uniform float k = 1.0;                                     // canvas units in a wall unit
uniform float fine = 1.0;                                  // real pixels in a canvas unit
uniform vec2 cam = vec2(960.0, 540.0);
uniform vec4 word = vec4(30.9, 8.9, 1858.2, 613.3);        // where the word's picture lies on the wall
uniform vec2 sun = vec2(1130.0, 330.0);                    // canvas units
uniform float light = 1.0;
uniform float cut = 1.0;                                   // how much of the saw's way is done
uniform float saw = 0.0;                                   // is it running
uniform vec2 head = vec2(0.0);                             // where it is, wall units
uniform float fallen[6];                                   // seconds since each letter came loose, below 0: still in
uniform float burst = -1.0;                                // seconds since the wall gave way
uniform vec2 hit = vec2(960.0, 700.0);                     // canvas units
uniform float cracked = 0.0;                               // 0 to 1, the cracks before it goes
uniform float pieces = 0.0;                                // 1: drawn as the mesh of its own pieces
uniform float t = 0.0;

uniform float gap_at = -10.0;                              // the page beside which half the wall has broken away

const vec4 HOLE = vec4(1004.0, 86.0, 900.0, 900.0);        // on its page: from the left, from the top, how big
const vec4 GAP = vec4(880.0, -80.0, 1240.0, 1240.0);       // and the big one
const float PAGE = 1080.0;
const float BELOW = 1000.0;                                // further down than this there is no word any more
const float DEEP = 120.0;                                  // how thick the wall is
const float EYE = 1500.0;                                  // how far away we stand
const vec3 SUNNY = vec3(1.0, 0.75, 0.46);                  // sun in dust
const vec3 SUNLIT = vec3(1.0, 0.83, 0.62);                 // sun on concrete

varying vec2 orig;
varying float gone;
varying float facing;
varying float rim;                                         // how far from the edge of its piece
varying vec2 out_way;                                      // the way out from the middle of its piece

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void vertex() {
	orig = VERTEX;
	gone = 0.0;
	facing = 1.0;
	rim = 1000.0;
	out_way = vec2(0.0, 1.0);
	if (pieces > 0.5) {
		rim = CUSTOM0.x;
		out_way = CUSTOM0.yz;
	}
	if (burst >= 0.0) {                                    // each piece turns, comes at us, and falls
		vec2 c = UV;
		vec4 r = COLOR;
		float d = distance(c, hit) / view.y;
		float u = max(0.0, burst - d * 0.34 - r.x * 0.05);
		float push = mix(5.5, 0.7, smoothstep(0.0, 0.8, d)) * (0.65 + 0.7 * r.y);
		vec3 ax = normalize(vec3(r.zw * 2.0 - 1.0, 0.35 * (r.x - 0.5)) + 0.001);
		float ang = u * (1.2 + 5.0 * r.y) * (1.2 - 0.6 * smoothstep(0.0, 1.0, d));
		vec3 v = vec3(VERTEX - c, 0.0);
		vec3 p = v * cos(ang) + cross(ax, v) * sin(ang) + ax * dot(ax, v) * (1.0 - cos(ang));
		vec2 way = normalize(c - hit + vec2(0.01, 0.0));
		vec2 at = c + way * view.y * 0.55 * exp(-d * 2.4) * (1.0 - exp(-u * 3.0)) + vec2(0.0, view.y * 1.15 * u * u);
		float s = 1.0 / (1.0 + push * u + p.z / view.y * 0.9);
		VERTEX = hit + (at + p.xy - hit) * s;
		gone = u;
		facing = abs(cos(ang * length(ax.xy)));
	}
}

vec2 word_uv(vec2 w) {
	return (w - word.xy) / word.zw;
}

bool by_gap(vec2 w) {
	return abs(w.y / PAGE - gap_at - 0.5) < 0.56;
}

// How big the broken hole near a point is, against the picture of it.
float hole_big(vec2 w) {
	return (by_gap(w) ? GAP.z : HOLE.z) / 880.0;
}

// Where a point lies in it; on every second page it is turned round.
vec2 hole_uv(vec2 w) {
	if (by_gap(w)) {
		return (w - GAP.xy - vec2(0.0, gap_at * PAGE)) / GAP.zw;
	}
	float page = floor(w.y / PAGE);
	vec2 uv = (vec2(w.x, w.y - page * PAGE) - HOLE.xy) / HOLE.zw;
	return mod(page, 2.0) < 0.5 ? 1.0 - uv : uv;
}

// How far inside a letter's hole a point of the wall lies, in wall units; below 0 is concrete.
float edge(vec2 w) {
	if (w.y > BELOW) {
		vec2 b = hole_uv(w);
		float big = hole_big(w);
		vec2 off = max(max(-b, b - 1.0), 0.0) * 880.0 * big;
		return (textureLod(broken, clamp(b, 0.0, 1.0), 0.0).r - 0.5) * 2.0 * REACH * big - length(off);
	}
	vec2 uv = word_uv(w);
	vec2 far = max(max(-uv, uv - 1.0), 0.0) * word.zw;
	return (textureLod(word_soft, clamp(uv, 0.0, 1.0), 0.0).r - 0.5) * 2.0 * REACH * word.z / TEX.x - length(far);
}

// The same further back in the wall, z from 0 to 1: a saw goes straight through, broken stone does not.
float edge_in(vec2 w, float z) {
	if (w.y > BELOW) {
		w += z * 24.0 * vec2(sin(w.y * 0.027 + z * 4.1) + sin(w.x * 0.016 + w.y * 0.011 + 1.7 + z * 2.3),
				sin(w.x * 0.031 - z * 3.7) + sin(w.y * 0.014 - w.x * 0.019 + 0.6 + z * 2.9));
	}
	return edge(w);
}

vec4 raw(vec2 w) {
	return texelFetch(word_raw, ivec2(clamp(word_uv(w), 0.0, 0.9999) * TEX), 0);
}

int letter(vec4 q) {
	return clamp(int(q.a * 6.0), 0, 5);
}

float drop_of(float u) {
	return u > 0.0 ? 900.0 * u * u : 0.0;
}

// Is the hole open here: the letter slides down, so the top opens first.
float open_at(vec2 w, vec4 q) {
	if (w.y > BELOW) {
		return 1.0;
	}
	float u = fallen[letter(q)];
	return u < 0.0 ? 0.0 : step(w.y, word.y + PAD / TEX.y * word.w + drop_of(u));
}

// How open the nearest letter is, for the light that leaks round its edge.
float opened_near(vec2 w) {
	if (w.y > BELOW) {
		return 1.0;
	}
	float u = fallen[letter(raw(w))];
	return u < 0.0 ? 0.0 : smoothstep(0.0, 0.55, u);
}

// The concrete itself: tone, and how the surface leans.
vec3 face(vec2 w, out vec2 slope) {
	vec2 size = vec2(1000.0, 560.0);
	vec2 corner = vec2(4.0, 6.0);
	vec2 id = floor((w - corner) / size);
	vec2 f = w - corner - id * size;
	float h = hash(id + 7.0);
	float flip = h > 0.5 ? 1.0 : -1.0;
	float lod = max(0.0, -log2(k * fine));
	vec3 c = textureLod(concrete, vec2(f.x * flip, f.y) / 1024.0 + vec2(h, fract(h * 7.31)), lod).rgb;
	slope = (c.rg * 2.0 - 1.0) * vec2(flip, 1.0);
	float tone = c.b + (h - 0.5) * 0.10;
	float big = textureLod(concrete, w * vec2(0.00023, 0.00007) + 0.31, 2.0).b - 0.5;
	float runs = textureLod(concrete, vec2(w.x * 0.0011, w.y * 0.00006) + 0.6, 1.0).b - 0.5;
	tone += big * 0.55 + runs * 0.30;
	// the joint between two panels: a lip that stands a little proud
	vec2 e = min(f, size - f);
	float j = min(e.x, e.y);
	tone *= 1.0 - 0.62 * smoothstep(2.6, 0.6, j);
	tone += 0.05 * smoothstep(7.0, 3.0, j) * smoothstep(2.0, 3.0, j);
	// the holes where bolts held the formwork, but none behind words that have to be read
	if (w.x > 1004.0 || w.y < 566.0) {
		vec2 g = mod(f, size * 0.5) - size * 0.25;
		float r = length(g);
		tone *= mix(1.0, 0.34 + 0.25 * smoothstep(-9.0, 9.0, g.y), smoothstep(12.5, 11.0, r));
		slope += normalize(g + 0.001) * 0.7 * smoothstep(2.0, 0.0, abs(r - 12.0));
	}
	return vec3(0.98, 0.965, 0.93) * tone;
}

vec3 hot(float h) {
	return vec3(1.0, 0.36, 0.08) * smoothstep(0.0, 0.45, h) + vec3(0.6, 0.55, 0.3) * smoothstep(0.35, 0.8, h) + vec3(0.1, 0.3, 0.5) * smoothstep(0.75, 1.0, h);
}

void fragment() {
	vec2 px = orig;
	float unit = 1.0 / k;                                                // a canvas unit, in wall units
	float kp = k * fine;                                                 // real pixels in a wall unit
	vec2 w = cam + (px - view * 0.5) * unit;
	vec2 sun_w = cam + (sun - view * 0.5) * unit;
	vec2 lean = (sun_w - cam) / EYE;
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));

	vec2 slope;
	vec3 skin = face(w, slope);
	bool low = w.y > BELOW;
	if (low) {                                                           // round a broken hole the face has come off as well
		vec3 rough = textureLod(concrete, w / 390.0 + 0.37, 1.0).rgb;
		vec3 lumps = textureLod(concrete, w / 1500.0 + 0.71, 2.0).rgb;
		float came_off = edge(w) + 58.0 + 210.0 * (lumps.b - 0.5) + 60.0 * (rough.b - 0.5);
		float bare = smoothstep(0.0, 5.0, came_off);
		skin = mix(skin, vec3(1.02, 0.97, 0.90) * (0.60 + 1.3 * (rough.b - 0.45)), bare);
		slope = mix(slope, (rough.rg * 2.0 - 1.0) * 1.9 + (lumps.rg * 2.0 - 1.0) * 1.6, bare);
		skin *= 1.0 - 0.45 * smoothstep(5.0, 0.0, abs(came_off - 3.0));
	}
	vec2 chip = slope * 3.2;
	float d = edge(w + chip);
	vec4 q = raw(w);
	float u = low ? 9.0 : fallen[letter(q)];
	vec2 dir = vec2(edge(w + vec2(6.0, 0.0)) - edge(w - vec2(6.0, 0.0)), edge(w + vec2(0.0, 6.0)) - edge(w - vec2(0.0, 6.0)));
	dir = normalize(dir + 0.0001);
	float hole = u >= 0.0 ? clamp(d * kp + 0.5, 0.0, 1.0) : 0.0;

	// ---- the front of the wall, in its own shadow
	vec3 lit = vec3(0.205, 0.235, 0.290) * (1.0 - 0.55 * slope.y) * (1.12 - 0.30 * clamp(w.y / 1080.0, 0.0, 1.0));
	float sun_far = distance(w, sun_w);
	float near = exp(min(d, 0.0) / 30.0) * 0.42 + exp(min(d, 0.0) / 170.0) * 0.10;
	lit += SUNNY * near * light * opened_near(w) * (0.45 + 1.1 * exp(-sun_far / 520.0)) * (1.0 + 1.5 * dot(slope, -dir));
	vec2 to_head = head - w;
	float saw_near = saw / (1.0 + dot(to_head, to_head) / 5200.0);
	lit += vec3(1.0, 0.50, 0.20) * saw_near * 1.8 * (1.0 + 1.3 * dot(slope, -normalize(to_head + 0.001)));
	vec3 col = skin * lit;
	float a = 1.0;

	// ---- what the surveyor drew: the two lines the letters stand between, and the outline to cut along
	if (!low) {
	float wear = smoothstep(0.30, 0.52, skin.g + 0.10);
	float top_y = word.y + PAD / TEX.y * word.w;
	float low_y = word.y + LOW / TEX.y * word.w;
	float chalk = max(smoothstep(1.5, 0.5, abs(w.y - top_y)), smoothstep(1.5, 0.5, abs(w.y - low_y))) * 0.42;
	chalk *= smoothstep(-160.0, 40.0, w.x) * smoothstep(2060.0, 1860.0, w.x);
	float clean = edge(w);
	chalk = max(chalk, smoothstep(1.7, 0.5, abs(clean)) * 0.75 * step(u, 0.0));
	col = mix(col, vec3(0.95, 0.92, 0.86) * (0.42 + lit * 0.9), chalk * wear);

	// ---- the saw's groove, hot behind the blade
	float done = (q.g * 65280.0 + q.b * 255.0) / 65535.0;
	float groove = smoothstep(2.6, 1.2, abs(clean)) * step(done, cut) * step(u, 0.0);
	float after = (cut - done) * 60.0;
	col = mix(col, vec3(0.012), groove);
	col += hot(exp(-after * 1.1) * saw) * groove * 1.4;
	col += vec3(1.0, 0.35, 0.10) * exp(-abs(clean) / 9.0) * exp(-after * 1.4) * step(done, cut) * saw * 0.55 * step(u, 0.0);
	}

	// ---- cracks, just before it goes: they run along the edges of the pieces, and the sun comes through
	if (cracked > 0.0) {
		float away = distance(px, hit) / view.y;
		float reach = smoothstep(0.0, 0.16, cracked * 1.75 - away);
		float width = (0.6 + 2.6 * exp(-away * 3.2)) * reach * k;
		float line = smoothstep(width + 0.9, width, rim);
		col *= 1.0 - 0.55 * reach * smoothstep(12.0 * k, 0.0, rim);
		col = mix(col, vec3(1.0, 0.83, 0.55) * (0.20 + 1.5 * exp(-away * 2.6)), line * reach);
	}

	// ---- the hole: its sides, then what is behind
	if (hole > 0.0) {
		vec2 v = w + dir * max(0.0, 0.8 * unit - d);                     // surely inside, for a clean edge
		vec3 deepc = vec3(0.0);
		float deepa = 1.0;
		bool blocked = open_at(w, q) < 0.5;
		if (blocked) {
			deepc = skin * vec3(0.10, 0.11, 0.13);
		}
		// the letter that is falling away
		if (u < 1.4) {
			int i = letter(q);
			vec2 c = word.xy + MID[i] / TEX * word.zw;
			float turn = (hash(vec2(float(i), 2.0)) - 0.5) * 0.9 * u * u;
			vec2 rel = (w - c) * (1.0 + 0.55 * u) - vec2(0.0, drop_of(u));
			rel = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * rel;
			vec2 back = c + rel;
			if (edge(back) > 0.5 && letter(raw(back)) == i) {
				vec2 s2;
				vec3 s = face(back, s2);
				float lip = smoothstep(14.0, 0.0, edge(back));
				deepc = s * (vec3(0.20, 0.22, 0.27) + SUNNY * lip * 0.8 * light);
				blocked = true;
			}
		}
		if (!blocked) {
			float was = max(d, 0.5);
			float deep = -1.0;
			float e = was;
			// only near the edge can the eye meet a side at all; a broken one is rough, so it takes smaller steps
			float stride = low ? 0.05 : 0.1;
			if (was < length(v - cam) * DEEP / EYE + (low ? 70.0 : 8.0)) {
				for (float z = low ? stride * (0.2 + 0.8 * grain) : stride; z < 1.0 + stride * 0.5; z += stride) {
					vec2 at = cam + (v - cam) * (1.0 + z * DEEP / EYE);
					e = edge_in(at + chip * (1.0 - z) * 0.6, z);
					if (e < 0.0) {
						deep = z - stride * (-e / max(was - e, 0.001));
						break;
					}
					was = e;
				}
			}
			float solid = deep >= 0.0 && deep < 0.9 ? 1.0 : clamp(0.5 - e * kp, 0.0, 1.0);
			vec3 stone = vec3(0.0);
			if (solid > 0.0) {
				deep = deep < 0.0 ? 1.0 : deep;
				vec2 at = cam + (v - cam) * (1.0 + deep * DEEP / EYE);
				vec2 n = vec2(edge_in(at + vec2(5.0, 0.0), deep) - edge_in(at - vec2(5.0, 0.0), deep), edge_in(at + vec2(0.0, 5.0), deep) - edge_in(at - vec2(0.0, 5.0), deep));
				n = normalize(n + 0.0001);
				vec3 c;
				float marks;
				if (low) {                                               // broken stone: lumps of any size, and layers
					vec2 on = at + vec2(0.35, -0.80) * deep * DEEP;
					c = textureLod(concrete, on / 420.0 + 0.13, max(0.0, -log2(kp)) + 0.5).rgb;
					vec3 lumps = textureLod(concrete, on / 1300.0 + 0.47, 1.5).rgb;
					n = normalize(n + (c.rg - 0.5) * 1.1 + (lumps.rg - 0.5) * 1.6);
					marks = 1.5 * (lumps.b - 0.5);
				} else {                                                 // the saw's marks: long arcs across the cut
					c = textureLod(concrete, vec2(dot(at, vec2(-n.y, n.x)), deep * DEEP) / 420.0 + 0.13, max(0.0, -log2(kp)) + 0.5).rgb;
					marks = textureLod(concrete, vec2(dot(at, vec2(-n.y, n.x)) + deep * deep * 60.0, 40.0) / vec2(260.0, 900.0), 1.0).b - 0.5;
				}
				float tone = 0.58 * (0.62 + 1.0 * (c.b - 0.35) + 0.9 * dot(c.rg - 0.5, vec2(0.7, 0.7)) + 0.55 * marks);
				// straight sun, unless the far edge of the hole is in its way
				vec2 out_at = at + lean * (1.0 - deep) * DEEP;
				float sunlit = max(dot(n, lean), 0.0) * 4.4 * smoothstep(-4.0, 4.0, edge(out_at));
				vec3 sky_in = vec3(0.30, 0.31, 0.36) * (0.16 + 0.84 * deep * deep) + SUNNY * 0.16 * deep;
				stone = tone * (sky_in * (0.35 + 0.65 * light) + SUNLIT * sunlit * light);
				stone *= 0.55 + 0.45 * smoothstep(0.0, 0.12, deep);     // the front edge is chipped and dusty
			}
			deepc = stone * solid;
			deepa = solid;
			if (low) {                                                   // the steel that held it
				vec2 at = cam + (v - cam) * (1.0 + 0.45 * DEEP / EYE);
				vec3 b = textureLod(broken, clamp(hole_uv(at), 0.0, 1.0), 0.0).rgb;
				float big = hole_big(at) / 1.023;
				float off = (1.0 - b.g) * 40.0 * big;                    // from the bar's middle
				float bar = clamp((6.6 - off) * kp + 0.5, 0.0, 1.0) * step(0.04, b.g) * (deep >= 0.0 && deep < 0.45 ? 0.0 : 1.0);
				float round_ = clamp((b.b - 0.5) * 80.0 * big / 6.6, -1.0, 1.0);
				float ribs = 0.70 + 0.30 * sin((at.x + at.y) * 0.55 + round_ * 1.2);
				vec3 steel = vec3(0.23, 0.15, 0.11) * ribs * (0.42 + 1.5 * light * pow(abs(round_), 3.0)) + SUNNY * 0.30 * light * pow(abs(round_), 6.0);
				deepc = mix(deepc, steel, bar);
				deepa = max(deepa, bar);
			}
		}
		col = mix(col, deepc, hole);
		a = mix(1.0, deepa, hole);
	}

	// ---- sun in the dust on our side of the wall: as bright as what stands behind each letter
	float air = light * (1.0 - smoothstep(0.0, 0.22, burst));
	if (air > 0.0) {
		float sum = 0.0;
		float all = 0.0;
		float reach = clamp(sun_far * 0.86 / 28.0 * 0.6, 1.5, 12.0);
		for (int i = 0; i < 28; i++) {
			float f = (float(i) + grain) / 28.0;
			vec2 at = mix(w, sun_w, f * 0.86);
			vec2 uv = at.y > BELOW ? hole_uv(at) : word_uv(at);
			float weight = exp(-f * 2.3);
			all += weight;
			if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
				vec4 m = texelFetch(word_raw, ivec2(uv * TEX), 0);
				float e = at.y > BELOW ? edge(at) : (m.r - 0.5) * 2.0 * REACH * word.z / TEX.x;
				float c = clamp(e / reach + 0.5, 0.0, 1.0) * open_at(at, m);
				if (c > 0.0) {
					vec3 far = textureLod(behind, ((at - cam) * k + view * 0.5) / view, 4.0).rgb;
					sum += weight * c * smoothstep(0.10, 0.75, dot(far, vec3(0.35, 0.45, 0.20)));
				}
			}
		}
		float dust = 0.55 + 1.0 * textureLod(concrete, w * 0.00042 + vec2(t * 0.004, -t * 0.0026), 2.0).b
				+ 0.6 * (textureLod(concrete, w * 0.0011 + vec2(-t * 0.006, t * 0.003), 1.0).b - 0.5);
		float power = sum / all * air * dust * (0.52 + 0.90 * exp(-sun_far / 560.0));
		power = 1.0 - exp(-power * (0.45 + 1.0 * power));                // thin dust stays dark, so the beams stand apart
		col += SUNNY * power * (low ? mix(0.13, 0.80, a) : mix(0.42, 0.92, a));      // a big hole is not filled with haze
		// motes
		for (int i = 0; i < 2; i++) {
			float size = i == 0 ? 46.0 : 83.0;
			vec2 p = w / size + vec2(t * 0.05, -t * 0.03) * (float(i) + 1.0);
			vec2 id = floor(p);
			vec2 o = vec2(hash(id), hash(id + 17.0));
			o = 0.5 + 0.38 * sin(t * (0.3 + 0.5 * o) + o * 6.283);
			float big = hash(id + 5.0);
			float m = smoothstep(1.0 + 1.6 * big * big, 0.0, length((fract(p) - o) * size)) * step(0.45, hash(id + 9.0));
			col += SUNNY * m * power * (0.7 + big);
		}
	}

	// a shoulder, so the brightest concrete goes to warm white instead of flat yellow
	col = mix(col, col * (1.0 + col * 0.10) / (1.0 + col * 0.42), a);
	if (burst >= 0.0) {
		// a piece shows its broken edge: fresh stone, lit where it turns to the sun
		float edge_w = 11.0 * k * (0.6 + 0.8 * skin.g);
		float fresh = smoothstep(edge_w, edge_w * 0.55, rim) * smoothstep(0.0, 0.05, gone);
		float turned = 0.5 + 0.5 * dot(out_way, normalize(sun - px + 0.01));
		col = mix(col, vec3(0.62, 0.58, 0.53) * skin.g * mix(0.35, 2.3, turned * turned), fresh * a);
		col *= mix(0.55, 1.30, facing);
		float left = 1.0 - smoothstep(0.75, 1.15, gone);
		col *= left;
		a *= left;
	}
	COLOR = vec4(col + (grain - 0.5) / 255.0 * a, a);
}
