shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// A plate of bronze, silver or gold, turned on a lathe, struck to the title's wall with a rail spike. The light runs
// in two fans over the grooves, as it does on the bottom of a pan, and moves with the eye.

const float SWING = 0.09;

uniform sampler2D concrete : filter_linear_mipmap, repeat_enable;
uniform float radius = 118.0;                              // units of the wall
uniform int grade = 1;
uniform float won = 1.0;
uniform float age = 9.0;                                   // seconds since it began to fall
uniform float seen = 1.0;
uniform float lit = 0.0;
uniform vec2 glance = vec2(0.0);                           // how far the eye has moved, -1 to 1
uniform vec4 metal : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.478, 0.141, 1.0);
uniform float fine = 1.0;                                  // real pixels in a unit
uniform float flashes = 1.0;

varying vec2 at;

void vertex() {
	at = VERTEX / radius - 1.75;                           // MenuMedal.ROOM
}

float hash(float n) {
	return fract(sin(n * 12.9898 + 4.137) * 43758.5453);
}

float box(vec2 p, vec2 half_, float r) {
	vec2 q = abs(p) - half_ + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec2 turned(vec2 p, float a) {
	return vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
}

float spike(vec2 p) {
	p.x /= 1.0 - 0.10 * p.y;
	return box(p, vec2(0.215, 0.175), 0.065);
}

void over(inout vec4 under, vec3 col, float a) {
	under = vec4(mix(under.rgb, col, a), under.a + a * (1.0 - under.a));
}

// A fan of light where the grooves lie across it.
float fan(float turn, float to, float tight) {
	return pow(abs(cos(turn - to)), tight);
}

// Where one would hang: a hole, and the ring somebody drew round it.
void empty(inout vec4 c, vec2 p, float px, vec3 grit, vec3 fleck) {
	float r = length(p);
	float turn = atan(p.y, p.x);
	float line = abs(r - 0.93 - 0.012 * sin(turn * 3.0 + 1.0)) * radius;
	float rub = smoothstep(0.34, 0.60, grit.b * 0.6 + fleck.b * 0.4);
	over(c, vec3(0.80, 0.77, 0.71), smoothstep(2.2, 0.8, line) * mix(0.30, 0.75, rub));
	float hole = max(0.075, 5.0 / radius);
	float crumb = r - hole * 1.5 - 0.06 * (grit.b - 0.45);
	over(c, vec3(0.235, 0.225, 0.215) * (0.45 + 1.1 * fleck.b), smoothstep(0.012, -0.012, crumb) * 0.8);
	over(c, vec3(0.020, 0.021, 0.026), smoothstep(px, -px, r - hole));
}

// The blow ran out into the concrete.
void cracks(inout vec4 c, vec2 p, float px, float t, vec3 grit, vec3 fleck) {
	float grow = 1.0 - exp(-t * 26.0);
	for (int i = 0; i < 5; i++) {
		float to = float(i) * 1.257 + 0.5 + hash(float(i) + 3.0) * 0.8;
		vec2 way = vec2(cos(to), sin(to));
		float along = dot(p, way);
		float off = dot(p, vec2(-way.y, way.x));
		off += 0.030 * sin(along * 17.0 + float(i) * 2.0) + 0.012 * sin(along * 53.0 + float(i));
		float end = 1.0 + (0.24 + 0.42 * hash(float(i) + 8.0)) * grow;
		float wide = 0.017 * (1.0 - smoothstep(0.9, end, along));
		over(c, vec3(0.025), smoothstep(px, -px, abs(off) - wide) * step(0.8, along) * step(along, end) * 0.9);
		over(c, vec3(0.42), smoothstep(px, -px, abs(off - wide - 0.007) - 0.006) * step(0.95, along) * step(along, end) * 0.35);
	}
	float far = 1.05 + 0.60 * (1.0 - exp(-t * 7.0));
	float ragged = length(p) + 0.55 * (grit.b - 0.5) + 0.16 * (fleck.b - 0.5);
	float left = max(0.0, 1.0 - t / 0.7);
	over(c, vec3(0.53, 0.49, 0.44), smoothstep(far, 0.8, ragged) * left * left * smoothstep(0.25, 0.60, fleck.b) * 0.85);
}

void fragment() {
	vec4 c = vec4(0.0);
	float px = 1.0 / (radius * fine);
	vec2 p = at;
	vec3 grit = textureLod(concrete, p * radius / 260.0 + 0.23, 0.0).rgb;
	vec3 fleck = textureLod(concrete, p * radius / 96.0 + 0.61, 0.0).rgb;
	float t = age - SWING;
	float down = clamp(age / SWING, 0.0, 1.0);
	float lift = 1.0 - down * down;
	float hit = t > 0.0 ? exp(-t * 7.0) : 0.0;
	if (won < 0.5) {
		empty(c, p, px, grit, fleck);
	} else if (t > 0.0 && radius > 60.0) {
		cracks(c, p, px, t, grit, fleck);
	}
	// ---- the plate
	float big = mix(1.55, 1.0, down * down);
	float rattle = hit * 0.075 * sin(t * 62.0);
	vec2 q = turned(p, 0.05 + rattle) / big;
	vec2 fall = vec2(-0.02, 0.055) + vec2(-0.10, 0.30) * lift;
	float away = length((p - fall) / big);
	over(c, vec3(0.010, 0.010, 0.014), smoothstep(1.06 + 0.10 * lift, 0.93 - 0.05 * lift, away) * mix(0.35, 0.82, down) * won);
	float rr = length(q);
	float plate = smoothstep(px, -px, (rr - 1.0) * big) * smoothstep(0.0, 0.35, down) * won;
	float holes = 1.0;
	float lip = 0.0;
	for (int i = 0; i < grade; i++) {                      // the holes in the rim that say which it is
		float to = -1.5708 + (float(i) - float(grade - 1) * 0.5) * 0.27;
		vec2 h = q - vec2(cos(to), sin(to)) * 0.865;
		float d = length(h) - 0.058;
		holes *= smoothstep(-px, px, d);
		lip = max(lip, smoothstep(0.030, 0.0, d) * smoothstep(-0.2, 0.9, h.y / max(length(h), 0.001)));
	}
	if (plate > 0.0) {
		float turn = atan(q.y, q.x);
		float groove = textureLod(concrete, vec2(rr * 1.9, 0.21), 0.0).b + 0.6 * textureLod(concrete, vec2(rr * 7.3, 0.57), 0.0).b - 0.8;
		groove *= smoothstep(0.02, 0.10, px * 6.0) > 0.9 ? 0.4 : 1.0;
		vec2 dent = (grit.rg - 0.5) * 0.9 + (fleck.rg - 0.5) * 0.35;
		float look = glance.x * 0.55 + dent.x * 0.35 + rattle * 3.0;
		// the turned middle, a step, and the rim
		float step_ = 0.735;
		float inner = smoothstep(step_ + px * 2.0, step_ - px * 2.0, rr);
		float sky = fan(turn, -1.45 + look, inner > 0.5 ? 9.0 : 5.0);
		float sun = fan(turn, 0.35 + look * 0.8, inner > 0.5 ? 26.0 : 12.0);
		vec3 base = metal.rgb * metal.rgb;
		vec3 col = base * (0.16 + 0.20 * (0.5 - 0.5 * q.y));
		col += base * vec3(0.86, 0.94, 1.08) * sky * 0.95 * (1.0 + groove * 1.3);
		col += mix(base, vec3(1.0, 0.86, 0.66), 0.35) * sun * 0.85 * (1.0 + groove * 1.6);
		// edges: the step and the rim catch the sky above and lie dark below
		float up = -q.y / max(rr, 0.001);
		float edge_in = smoothstep(0.020, 0.0, abs(rr - step_));
		col *= 1.0 - 0.55 * edge_in * smoothstep(-0.6, 0.8, up);
		col += base * edge_in * smoothstep(0.2, 1.0, -up) * 0.9;
		float edge_out = smoothstep(0.955, 0.992, rr);
		col = mix(col, base * (0.22 + 1.5 * smoothstep(-0.1, 1.0, up)), edge_out);
		// wear: scratches, and the dirt that stays in the corner of the step
		float scratch = smoothstep(0.60, 0.72, textureLod(concrete, turned(q, 0.7) * vec2(0.03, 1.9) + 0.4, 0.0).b);
		col += base * scratch * 0.28 * (sky + sun + 0.2);
		col *= 1.0 - 0.45 * smoothstep(0.52, 0.30, grit.b * 0.7 + fleck.b * 0.3) * (0.4 + 0.6 * smoothstep(0.10, 0.0, abs(rr - step_ - 0.03)));
		// a glint that runs across when it is struck, or picked
		float run = t > 0.0 ? t * 2.4 - 0.6 : -9.0;
		float glint = smoothstep(0.20, 0.0, abs(dot(q, vec2(0.80, 0.60)) - (run * 2.0 - 0.6))) * step(t, 1.4);
		glint = max(glint, smoothstep(0.26, 0.0, abs(dot(q, vec2(0.80, 0.60)) - (lit * 3.0 - 1.5))) * step(0.001, lit) * step(lit, 0.999));
		col += mix(base, vec3(1.0), 0.45) * glint * 0.75;
		col += base * lip * 0.9;
		over(c, col, plate * holes);
		// ---- and the spike that holds it
		vec2 s = turned(q, -0.21);
		vec2 under = turned(q - vec2(-0.012, 0.060), -0.21);
		over(c, vec3(0.010, 0.010, 0.014), smoothstep(0.055, -0.05, spike(under)) * 0.75 * plate);
		float d = spike(s);
		float body = smoothstep(px, -px, d) * plate;
		vec2 out_ = normalize(vec2(spike(s + vec2(0.01, 0.0)) - spike(s - vec2(0.01, 0.0)), spike(s + vec2(0.0, 0.01)) - spike(s - vec2(0.0, 0.01))) + 0.0001);
		float bevel = smoothstep(-0.075, -0.008, d);
		vec2 way = turned(out_ * bevel * 0.95 + s * vec2(0.9, 1.2), 0.21) + (fleck.rg - 0.5) * 0.45 + (grit.rg - 0.5) * 0.4;
		float shine = pow(max(0.0, 1.0 - length(way - vec2(0.18, -0.42)) * 1.5), 3.0);
		float worn = smoothstep(0.46, 0.60, fleck.b * 0.65 + grit.b * 0.35 + 0.22 * bevel);
		vec3 paint = mix(hot.rgb * (0.95 + 0.25 * grit.b), vec3(0.60, 0.59, 0.57), worn * 0.6);
		vec3 head = paint * clamp(0.74 - 0.80 * way.y, 0.14, 1.6) + vec3(0.9, 0.93, 1.0) * shine * 0.5;
		head *= 0.55 + 0.45 * smoothstep(0.004, -0.03, d);
		over(c, head, body);
		c.rgb += vec3(1.0, 0.80, 0.52) * hit * hit * 0.9 * flashes * plate * holes;
	}
	COLOR = vec4(c.rgb * c.a, c.a) * seen;
}
