#[versions]

clear = "#define CLEAR";
splat = "#define SPLAT";
far = "#define FAR";
share = "#define SHARE";
sun = "#define SUN";
blur = "#define BLUR";
light = "#define LIGHT";

#[compute]
#version 450
#VERSION_DEFINES

// The light volume (look/light_volume.gd says what it is for). One file, seven steps:
//   clear  empties blocks of the grid
//   splat  puts the walls and floors that still stand there back in
//   far    how far it is from each empty brick to the next one with something in it
//   share  which sixteen lamps matter most to each block
//   sun    how much of the sun each metre of air sees
//   blur   the same, two metres at a time, for rays that have come a long way
//   light  how bright it is in each metre of air, looking six ways
//
// Three sizes:  cell = 1 m of air, holds light.  bit = 0.5 m, wall or no wall.  brick = 2 m, 4x4x4 bits.
// Places in here are metres from the grid's lowest corner.

const ivec3 CELLS = ivec3(240, 80, 240);
const ivec3 BRICKS = ivec3(120, 40, 120);
const float PI = 3.14159265;

// x, y: its 64 bits. z: bits 0-7 which of its eight cells a wall runs through, the rest is scratch
// for `far`. w: bricks to the nearest brick that is not empty (too small is safe, only slower).
layout(set = 0, binding = 0, std430) restrict buffer Bricks { uvec4 brick[]; };
// Light, six ways (+x -x +y -y +z -z), one below the other in z: rgb = its brightness in stops, a = 1.
// The seventh layer is (sky seen, sun seen, bricks to the next thing * 8 / 255, 1). Where a wall runs
// through all of it is 0: whoever reads it with a filter divides by a, and so mixes only what lies on
// his side of the wall. (The bricks are to be read without a filter: a mirror jumps by them.)
layout(set = 0, binding = 1, rgba8) uniform restrict image3D light;
layout(set = 0, binding = 2, rgba8) uniform restrict image3D paint;      // color of what stands in a cell
struct Box { vec4 at; vec4 x; vec4 y; vec4 z; };                         // at.w: color; x y z: axes, w: half sizes
layout(set = 0, binding = 3, std430) restrict readonly buffer Boxes { Box box[]; };
layout(set = 0, binding = 4, std430) restrict readonly buffer Todo { uvec2 todo[]; };         // a box, and the block it goes into (ALL: everywhere)
const uint ALL = 0xffffffffu;
struct Lamp { vec4 at; vec4 half_size; vec4 color; };                    // at.w: 1 = on; half_size.w: reach
layout(set = 0, binding = 5, std430) restrict readonly buffer Lamps { Lamp lamp[]; };
layout(set = 0, binding = 6, std430) restrict buffer LampsOf { uint lamps_of[]; };            // 16 a block
layout(set = 0, binding = 7, std430) restrict readonly buffer Work { uvec4 work[]; };         // block, how much counts as new
layout(set = 0, binding = 8, std140) uniform World {
	vec4 sun_dir;        // towards the sun
	vec4 sun_color;
	vec4 sky_color;      // w: how strongly lamps shine
	vec4 ground_color;   // w: how much of the light that falls on a wall comes back (1 = as painted)
	vec4 floor_light;    // the least light anywhere
} world;
// The sun's share of each cell (lit, air?), once by the metre and once by two metres. A step may
// write it or look it up, never both.
#ifdef LIGHT
layout(set = 0, binding = 9) uniform sampler2D sky_map;
layout(set = 0, binding = 10) uniform sampler3D sun_box;
#endif
#if defined(SUN) || defined(BLUR)
layout(set = 0, binding = 11, rg8) uniform restrict image3D sun_0;
#endif
#ifdef BLUR
layout(set = 0, binding = 12, rg8) uniform restrict writeonly image3D sun_1;
#endif

layout(push_constant, std430) uniform Push {
	ivec4 lo;            // lo.x: which pass
	ivec4 hi;
	vec4 turn;           // this round's turn of all rays (quaternion)
	uint rays;
	uint seed;
	uint pad0;
	uint pad1;
} push;

int brick_of(ivec3 b) { return b.x + BRICKS.x * (b.y + BRICKS.y * b.z); }

bool in_grid(ivec3 c) { return all(greaterThanEqual(c, ivec3(0))) && all(lessThan(c, CELLS)); }

// Does a wall run through this cell? Then no light is kept there, and light never mixes across it.
bool wall_in(ivec3 c) {
	ivec3 k = c & 1;
	return ((brick[brick_of(c >> 1)].z >> uint(k.x + k.y * 2 + k.z * 4)) & 1u) != 0u;
}

// 11 stops, from 1/360 to 5.6: look/light.gdshaderinc reads the same.
const float STOPS = 11.0, LEAST = -8.5;
vec4 pack_light(vec3 c, float grain) {
	return vec4(clamp((log2(max(c, vec3(1e-6))) - LEAST) / STOPS, vec3(0.0), vec3(1.0)) + (grain - 0.5) / 255.0, 1.0);
}
vec3 unpack_light(vec4 u) { return u.a < 0.5 ? vec3(0.0) : exp2(u.rgb * STOPS + LEAST); }

uint hash(uint x) {
	x ^= x >> 16; x *= 0x7feb352du; x ^= x >> 15; x *= 0x846ca68bu; x ^= x >> 16;
	return x;
}

struct Found { bool hit; float t; ivec3 bit; ivec3 n; };

// Follows a ray through the grid. bit.y < 0: it met the ground. No hit and bit.x == -1: it left
// the grid. Empty space is crossed in as few steps as `far` allows.
Found trace(vec3 p, vec3 d, float most) {
	Found f;
	f.hit = false; f.t = most; f.bit = ivec3(0); f.n = ivec3(0, 1, 0);
	vec3 o = p * 0.5;
	vec3 s = vec3(d.x < 0.0 ? -1.0 : 1.0, d.y < 0.0 ? -1.0 : 1.0, d.z < 0.0 ? -1.0 : 1.0);
	d = s * max(abs(d), vec3(1e-5));
	vec3 inv = 1.0 / d;
	vec3 up = s * 0.5 + 0.5;
	float end = most * 0.5;
	float t = 0.0;
	for (int i = 0; i < 80; i++) {
		vec3 q = o + d * t;
		ivec3 b = ivec3(floor(q));
		if (b.y < 0) { f.hit = true; f.t = t * 2.0; f.bit = ivec3(ivec3(floor((p + d * t * 2.0) * 2.0)).x, -1, ivec3(floor((p + d * t * 2.0) * 2.0)).z); f.n = ivec3(0, 1, 0); return f; }
		if (any(lessThan(b, ivec3(0))) || any(greaterThanEqual(b, BRICKS))) { f.t = t * 2.0; f.bit = ivec3(-1); return f; }
		uvec4 k = brick[brick_of(b)];
		if ((k.x | k.y) == 0u) {
			float r = float(max(k.w, 1u));
			vec3 edge = (vec3(b) + mix(vec3(1.0 - r), vec3(r), up) - o) * inv;
			float tn = min(edge.x, min(edge.y, edge.z));
			f.n = tn == edge.x ? ivec3(-int(s.x), 0, 0) : (tn == edge.y ? ivec3(0, -int(s.y), 0) : ivec3(0, 0, -int(s.z)));
			t = max(t, tn) + 1e-4;
		} else {
			vec3 l = clamp((q - vec3(b)) * 4.0, vec3(0.0), vec3(3.9999));
			ivec3 c = ivec3(l);
			vec3 side = (vec3(c) + up - l) * inv * 0.25;
			vec3 step_ = abs(inv) * 0.25;
			ivec3 go = ivec3(s);
			float a = 0.0;
			for (int j = 0; j < 12; j++) {
				int bit = c.x + c.y * 4 + c.z * 16;
				if ((((bit < 32) ? (k.x >> uint(bit)) : (k.y >> uint(bit - 32))) & 1u) != 0u) {
					f.t = (t + a) * 2.0;
					f.hit = f.t < most;
					f.bit = b * 4 + c;
					return f;
				}
				if (side.x < side.y && side.x < side.z) { a = side.x; side.x += step_.x; c.x += go.x; f.n = ivec3(-go.x, 0, 0); }
				else if (side.y < side.z) { a = side.y; side.y += step_.y; c.y += go.y; f.n = ivec3(0, -go.y, 0); }
				else { a = side.z; side.z += step_.z; c.z += go.z; f.n = ivec3(0, 0, -go.z); }
				if (any(lessThan(c, ivec3(0))) || any(greaterThan(c, ivec3(3)))) break;
			}
			t += a + 1e-4;
		}
		if (t > end) return f;
	}
	return f;
}

bool bit_set(ivec3 v) {
	if (any(lessThan(v, ivec3(0))) || any(greaterThanEqual(v, BRICKS * 4))) return false;
	uvec4 k = brick[brick_of(v >> 2)];
	ivec3 c = v & 3;
	int bit = c.x + c.y * 4 + c.z * 16;
	return (((bit < 32) ? (k.x >> uint(bit)) : (k.y >> uint(bit - 32))) & 1u) != 0u;
}

// ------------------------------------------------------------------------------------------------
#ifdef CLEAR
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;

// One group empties one block of `work` (or, with lo.x = 1, one of all blocks there are).
void main() {
	ivec3 block = push.lo.x == 1 ? ivec3(gl_WorkGroupID) : ivec3(work[gl_WorkGroupID.x].xyz);
	ivec3 b = block * 4 + ivec3(gl_LocalInvocationID);
	if (any(greaterThanEqual(b, BRICKS))) return;
	int i = brick_of(b);
	brick[i].x = 0u;
	brick[i].y = 0u;
	brick[i].z = 0u;
	for (int k = 0; k < 8; k++) imageStore(paint, b * 2 + ivec3(k & 1, (k >> 1) & 1, k >> 2), vec4(0.0));
}
#endif

// ------------------------------------------------------------------------------------------------
#ifdef SPLAT
layout(local_size_x = 64) in;

bool inside(Box b, vec3 p, float least) {
	vec3 d = p - b.at.xyz;
	return abs(dot(d, b.x.xyz)) <= max(b.x.w, least) && abs(dot(d, b.y.xyz)) <= max(b.y.w, least) && abs(dot(d, b.z.xyz)) <= max(b.z.w, least);
}

// One group a box. Anything thinner than a bit (or a cell) still fills one layer of them, so
// neither rays nor light slip through a thin wall.
void main() {
	uvec2 t = todo[gl_WorkGroupID.x];
	Box b = box[t.x];
	ivec3 lo = ivec3(0), hi = CELLS;
	if (t.y != ALL) {
		lo = ivec3(t.y % 30u, (t.y / 30u) % 10u, t.y / 300u) * 8;
		hi = lo + 8;
	}
	vec3 e = abs(b.x.xyz) * max(b.x.w, 0.5) + abs(b.y.xyz) * max(b.y.w, 0.5) + abs(b.z.xyz) * max(b.z.w, 0.5);
	vec3 a0 = max(b.at.xyz - e, vec3(lo));
	vec3 a1 = min(b.at.xyz + e, vec3(hi));
	if (any(greaterThanEqual(a0, a1))) return;
	uint u = uint(b.at.w + 0.5);
	vec4 color = vec4(vec3(u & 255u, (u >> 8) & 255u, (u >> 16) & 255u) / 255.0, 1.0);

	lo = ivec3(floor(a0 * 2.0));
	ivec3 n = ivec3(ceil(a1 * 2.0)) - lo;
	int all_ = n.x * n.y * n.z;
	for (int i = int(gl_LocalInvocationID.x); i < all_; i += 64) {
		ivec3 v = lo + ivec3(i % n.x, (i / n.x) % n.y, i / (n.x * n.y));
		if (!inside(b, (vec3(v) + 0.5) * 0.5, 0.2501)) continue;
		ivec3 c = v & 3;
		int bit = c.x + c.y * 4 + c.z * 16;
		int k = brick_of(v >> 2);
		if (bit < 32) atomicOr(brick[k].x, 1u << uint(bit));
		else atomicOr(brick[k].y, 1u << uint(bit - 32));
		imageStore(paint, v >> 1, color);
	}
	lo = ivec3(floor(a0)); n = ivec3(ceil(a1)) - lo;
	all_ = n.x * n.y * n.z;
	for (int i = int(gl_LocalInvocationID.x); i < all_; i += 64) {
		ivec3 v = lo + ivec3(i % n.x, (i / n.x) % n.y, i / (n.x * n.y));
		if (!inside(b, vec3(v) + 0.5, 0.5001)) continue;
		ivec3 c = v & 1;
		atomicOr(brick[brick_of(v >> 1)].z, 1u << uint(c.x + c.y * 2 + c.z * 4));
	}
}
#endif

// ------------------------------------------------------------------------------------------------
#ifdef FAR
// Three passes, one for each axis: how many bricks to the next one with something in it, counted
// the way a king walks. Bricks with something in them count 0.
layout(local_size_x = 8, local_size_y = 5, local_size_z = 8) in;
const int MOST = 24;

int was(ivec3 b) {
	uvec4 k = brick[brick_of(b)];
	if (push.lo.x == 0) return (k.x | k.y) != 0u ? 0 : MOST;
	return int(push.lo.x == 1 ? (k.z >> 8) & 255u : (k.z >> 16) & 255u);
}

void main() {
	ivec3 b = ivec3(gl_GlobalInvocationID);
	int ax = push.lo.x;
	ivec3 way = ivec3(ax == 0, ax == 1, ax == 2);
	int here = b.x * way.x + b.y * way.y + b.z * way.z;
	int end = BRICKS.x * way.x + BRICKS.y * way.y + BRICKS.z * way.z;
	int best = was(b);
	for (int r = 1; r < best; r++) {
		if (here + r < end) best = min(best, max(r, was(b + way * r)));
		if (here - r >= 0) best = min(best, max(r, was(b - way * r)));
	}
	int i = brick_of(b);
	if (ax == 0) brick[i].z = (brick[i].z & 0xffu) | (uint(best) << 8);
	else if (ax == 1) brick[i].z = (brick[i].z & 0xffffu) | (uint(best) << 16);
	else brick[i].w = uint(best);
}
#endif

// ------------------------------------------------------------------------------------------------
#ifdef SHARE
layout(local_size_x = 6, local_size_y = 5, local_size_z = 6) in;

void main() {
	ivec3 b = ivec3(gl_GlobalInvocationID);
	float best[16]; uint which[16];
	for (int i = 0; i < 16; i++) { best[i] = 0.0; which[i] = 0xffffffffu; }
	vec3 mid = (vec3(b) + 0.5) * 8.0;
	for (uint i = 0u; i < push.rays; i++) {
		Lamp l = lamp[i];
		vec3 q = max(abs(l.at.xyz - mid) - 4.0, vec3(0.0));
		float r2 = dot(q, q);
		if (l.at.w <= 0.0 || r2 > l.half_size.w * l.half_size.w) continue;
		vec3 h = l.half_size.xyz;
		float power = max(l.color.r, max(l.color.g, l.color.b)) * (h.x * h.y + h.y * h.z + h.z * h.x) / max(r2, 4.0);
		if (power <= best[15]) continue;
		int k = 15;
		for (; k > 0 && best[k - 1] < power; k--) { best[k] = best[k - 1]; which[k] = which[k - 1]; }
		best[k] = power; which[k] = i;
	}
	int first = (b.x + 30 * (b.y + 10 * b.z)) * 16;
	for (int i = 0; i < 16; i++) lamps_of[first + i] = which[i];
}
#endif

// ------------------------------------------------------------------------------------------------
#ifdef SUN
layout(local_size_x = 8, local_size_y = 8) in;

void main() {
	uvec4 w = work[gl_WorkGroupID.x];
	ivec3 c = ivec3(w.xyz) * 8 + ivec3(gl_LocalInvocationID.xy, gl_WorkGroupID.y);
	if (wall_in(c)) { imageStore(sun_0, c, vec4(0.0)); return; }
	float lit = 0.0, n = 0.0;
	uint h = hash(push.seed * 7919u + uint(c.x + c.y * 251 + c.z * 60013));
	for (int i = 0; i < 4; i++) {
		// four places in the cell, spread evenly
		vec3 r = fract(vec3(0.8191725, 0.6710436, 0.5497005) * float(i) + vec3(h & 1023u, (h >> 10) & 1023u, (h >> 20) & 1023u) / 1024.0);
		vec3 p = vec3(c) + 0.08 + r * 0.84;
		if (bit_set(ivec3(floor(p * 2.0)))) continue;
		n += 1.0;
		if (!trace(p, world.sun_dir.xyz, 600.0).hit) lit += 1.0;
	}
	float s = n > 0.0 ? lit / n : 0.0;
	float fresh = unpackHalf2x16(w.w).x;
	vec2 old = imageLoad(sun_0, c).rg;
	if (fresh < 1.0 && old.g > 0.5) s = mix(old.r, s, fresh);
	imageStore(sun_0, c, vec4(s, 1.0, 0.0, 0.0));
}
#endif

// ------------------------------------------------------------------------------------------------
#ifdef BLUR
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;

void main() {
	ivec3 c = ivec3(work[gl_WorkGroupID.x].xyz) * 4 + ivec3(gl_LocalInvocationID);
	vec2 s = vec2(0.0);
	for (int k = 0; k < 8; k++) s += imageLoad(sun_0, c * 2 + ivec3(k & 1, (k >> 1) & 1, k >> 2)).rg;
	imageStore(sun_1, c, vec4(s * 0.125, 0.0, 0.0));
}
#endif

// ------------------------------------------------------------------------------------------------
#ifdef LIGHT
layout(local_size_x = 8, local_size_y = 8) in;

vec3 turned(vec4 q, vec3 v) { return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v); }

// The same sky as city/shaders/sky.gdshader draws, without the sun itself, blurred.
vec3 sky(vec3 d) {
	vec3 sun = world.sun_dir.xyz;
	vec2 f = normalize(sun.xz);
	float u = 0.5 + atan(dot(d.xz, vec2(-f.y, f.x)), dot(d.xz, f)) / (2.0 * PI);
	float v = 1.0 - asin(clamp(d.y, 0.0, 1.0)) * 2.0 / PI;
	vec3 c = textureLod(sky_map, vec2(u, clamp(v, 0.02, 0.93)), 6.5).rgb;
	c += vec3(1.0, 0.66, 0.36) * pow(clamp(dot(d, sun), 0.0, 1.0), 40.0) * 0.35;
	return c * world.sky_color.rgb;
}

int face_of(ivec3 n) { return n.x != 0 ? (n.x > 0 ? 0 : 1) : (n.y != 0 ? (n.y > 0 ? 2 : 3) : (n.z > 0 ? 4 : 5)); }

vec3 stored(ivec3 c, int face) { return unpack_light(imageLoad(light, ivec3(c.xy, c.z + face * CELLS.z))); }

// The light that comes back along a ray from what it met.
vec3 coming_back(Found f, vec3 p, vec3 d) {
	vec3 at = p + d * f.t;
	vec3 n = vec3(f.n);
	vec3 color = world.ground_color.rgb;
	if (f.bit.y >= 0) { color = imageLoad(paint, f.bit >> 1).rgb; color *= color; }
	ivec3 c = ivec3(floor(at + n * 0.5));
	if (!in_grid(c)) return color * sky(vec3(0.0, 1.0, 0.0));
	if (wall_in(c)) { c += f.n; if (!in_grid(c) || wall_in(c)) return vec3(0.0); }
	vec3 e = stored(c, face_of(f.n));
	float slant = dot(n, world.sun_dir.xyz);
	if (slant > 0.0) {
		float lod = clamp(log2(max(f.t * 0.4, 1.0)), 0.0, 1.0);
		vec2 s = textureLod(sun_box, (at + n * (0.5 + 0.5 * lod)) / vec3(CELLS), lod).rg;
		e += world.sun_color.rgb * slant * s.r / max(s.g, 0.05);
	}
	return color * e * world.ground_color.w;
}

void main() {
	uvec4 w = work[gl_WorkGroupID.x];
	ivec3 block = ivec3(w.xyz);
	ivec3 c = block * 8 + ivec3(gl_LocalInvocationID.xy, gl_WorkGroupID.y);
	float jump = float(min(brick[brick_of(c >> 1)].w, 31u)) * 8.0 / 255.0;
	if (wall_in(c)) {
		for (int k = 0; k < 7; k++) imageStore(light, ivec3(c.xy, c.z + k * CELLS.z), vec4(0.0));
		return;
	}
	vec2 how = unpackHalf2x16(w.w);            // x: how much of what is found now counts, y: smoothing
	if (imageLoad(light, ivec3(c.xy, c.z + 6 * CELLS.z)).a < 0.5) how.x = 1.0;      // a wall was here, or nothing yet
	vec3 p = vec3(c) + 0.5;
	uint h = hash(uint((c.x & 1) + (c.y & 1) * 2 + (c.z & 1) * 4) + push.seed * 8u);
	float spin = float(h & 1023u) / 1024.0 * 2.0 * PI;
	vec3 plus = vec3(0.0), minus = vec3(0.0);  // weights
	vec3 e[6] = vec3[6](vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0));
	float open = 0.0, up = 0.0;
	for (uint i = 0u; i < push.rays; i++) {
		float z = 1.0 - (2.0 * float(i) + 1.0) / float(push.rays);
		float a = float(i) * 2.39996323 + spin;
		vec3 d = turned(push.turn, vec3(sqrt(1.0 - z * z) * vec2(cos(a), sin(a)), z));
		Found f = trace(p, d, 600.0);
		vec3 l;
		if (f.hit) l = coming_back(f, p, d);
		else if (d.y < 0.0) l = world.ground_color.rgb * (sky(vec3(0.0, 1.0, 0.0)) + world.sun_color.rgb * max(world.sun_dir.y, 0.0)) * 0.8;
		else { l = sky(d); open += d.y; }
		vec3 q = max(d, vec3(0.0)), m = max(-d, vec3(0.0));
		up += q.y;
		plus += q; minus += m;
		e[0] += l * q.x; e[1] += l * m.x;
		e[2] += l * q.y; e[3] += l * m.y;
		e[4] += l * q.z; e[5] += l * m.z;
	}
	plus = max(plus, vec3(0.01)); minus = max(minus, vec3(0.01));
	e[0] /= plus.x; e[1] /= minus.x; e[2] /= plus.y; e[3] /= minus.y; e[4] /= plus.z; e[5] /= minus.z;

	for (int k = 0; k < 6; k++) e[k] += world.floor_light.rgb;

	// lamps are asked one by one: a ray would hardly ever meet one
	uint first = uint(block.x + 30 * (block.y + 10 * block.z)) * 16u;
	for (uint i = 0u; i < 16u; i++) {
		uint id = lamps_of[first + i];
		if (id == 0xffffffffu) break;
		Lamp l = lamp[id];
		if (l.at.w <= 0.0) continue;
		vec3 j = fract(vec3(0.8191725, 0.6710436, 0.5497005) * float(push.seed & 255u) + vec3(h & 255u, (h >> 8) & 255u, (h >> 16) & 255u) / 256.0) * 1.4 - 0.7;
		vec3 to = l.at.xyz + l.half_size.xyz * j - p;
		float r = length(to);
		if (r > l.half_size.w) continue;
		vec3 d = to / max(r, 0.01);
		vec3 s = l.half_size.xyz * 2.0;
		float seen = abs(d.x) * s.y * s.z + abs(d.y) * s.x * s.z + abs(d.z) * s.x * s.y;
		float edge = clamp(1.0 - pow(r / l.half_size.w, 4.0), 0.0, 1.0);
		if (r > 0.9 && trace(p, d, r - 0.8).hit) continue;
		vec3 got = l.color.rgb * world.sky_color.w * l.at.w * edge * edge * seen / (PI * max(r * r, 0.3));
		// a little of it goes everywhere, or a ceiling would stay black beside the lamp that hangs on it
		vec3 q = max(d, vec3(0.0)) + 0.14, m = max(-d, vec3(0.0)) + 0.14;
		e[0] += got * q.x; e[1] += got * m.x;
		e[2] += got * q.y; e[3] += got * m.y;
		e[4] += got * q.z; e[5] += got * m.z;
	}

	// The cells beside it, if no wall runs through them, see nearly the same light: leaning on them
	// takes the grain out. Walls are always at least one cell thick here, so nothing leaks.
	ivec3 near[6]; int many = 0;
	if (how.y > 0.0) for (int k = 0; k < 6; k++) {
		ivec3 g = c + ivec3(k >> 1 == 0, k >> 1 == 1, k >> 1 == 2) * ((k & 1) * 2 - 1);
		if (in_grid(g) && !wall_in(g)) near[many++] = g;
	}
	for (int k = 0; k < 6; k++) {
		vec3 now = e[k];
		if (many > 0) {
			vec3 s = vec3(0.0);
			for (int j = 0; j < many; j++) s += stored(near[j], k);
			now = mix(now, s / float(many), how.y);
		}
		if (how.x < 1.0) now = mix(stored(c, k), now, how.x);
		h = hash(h + uint(k) * 31u + push.seed);
		imageStore(light, ivec3(c.xy, c.z + k * CELLS.z), pack_light(now, float(h & 1023u) / 1023.0));
	}
	float seen_sky = open / max(up, 0.01);
	ivec3 last = ivec3(c.xy, c.z + 6 * CELLS.z);
	if (how.x < 1.0) seen_sky = mix(imageLoad(light, last).r, seen_sky, how.x);
	imageStore(light, last, vec4(seen_sky + (float(h >> 22) / 1023.0 - 0.5) / 255.0, texelFetch(sun_box, c, 0).r, jump, 1.0));
}
#endif
