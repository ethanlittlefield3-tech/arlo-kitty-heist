// Pieces of a building move and break here, in the vertex step: one draw call per kind of piece,
// however much of it is flying. A material for a kit piece includes this file, uses
// `render_mode world_vertex_coords`, and writes MOVING_PIECE as the first line of vertex().
//
// INSTANCE_CUSTOM of a whole piece:  x = body it hangs on (0 = stands still), y = 0, z = cracks, w = shaking
// INSTANCE_CUSTOM of a cut-up piece: x = its first texel in wreck_chunks,     y = 1, w = shaking
// INSTANCE_CUSTOM of a torn piece:   x = first texel of its pattern there,    y = 1.25, z = body, w = shaking
//   (a cut-up mesh too, but all of it goes one way: the pattern, which many share, says what is missing)
// y = 2: not drawn.
// CUSTOM0 of a cut-up mesh: xyz = middle of the chunk in the piece's space, w = number of the chunk.
//
// wreck_bodies has four texels a body: three rows with its place, and what it went through:
// x = how broken it is (0 to 1), z = its lamps (0 they burn, 0.5 they flicker, 1 they are out).
// Body 1 is nobody: its first number is the clock.
//
// After MOVING_PIECE a vertex() also has `piece_lit`: how much light the lamps on it still give.

global uniform sampler2D wreck_bodies;
global uniform sampler2D wreck_chunks;

varying vec3 rest_pos;      // where this point was in the whole building: stays glued to the piece
varying vec3 rest_normal;
varying float piece_crack;  // 0 sound .. 1 about to go
varying float piece_rand;   // one random number per piece

vec3 wreck_rotate(vec3 v, vec4 a, vec4 b, vec4 c) {
	return vec3(dot(a.xyz, v), dot(b.xyz, v), dot(c.xyz, v));
}

// Answers x = how cracked this point is, y = how much light its lamps give. (Varyings can only be set
// in vertex() itself: the macro does that.)
vec2 wreck_move(inout vec3 v, inout vec3 n, inout vec3 tg, inout vec3 bn, mat4 model, vec4 ic, vec4 c0, float rnd) {
	vec3 was = v;
	if (ic.y > 1.5) {
		v = vec3(0.0, -1000.0, 0.0);
		return vec2(0.0);
	}
	int slot = int(ic.x + 0.5);
	float crack = ic.z;
	float shake = ic.w;
	float dark = 0.0;
	if (ic.y > 0.5) {
		bool torn = ic.y > 1.1;
		int i = slot + int(c0.w + 0.5);
		vec4 st = texelFetch(wreck_chunks, ivec2(i & 255, i >> 8), 0);
		vec3 mid = (model * vec4(c0.xyz, 1.0)).xyz;
		crack = st.z;
		shake = max(shake, st.w);
		dark = 1.0;                  // the wires are cut too
		float size = 1.0 - 0.018 * clamp(st.z, 0.0, 1.0);
		if (st.y != 0.0) {
			float now = texelFetch(wreck_bodies, ivec2(4, 0), 0).x;
			size *= 1.0 - smoothstep(0.0, 0.6, now - st.y);
			if (st.y < 0.0) size = 0.0;
		}
		v = mid + (v - mid) * size;
		slot = int((torn ? ic.z : st.x) + 0.5);
	}
	if (shake > 0.001) {
		float now2 = texelFetch(wreck_bodies, ivec2(4, 0), 0).x;
		vec3 w = sin(vec3(97.0, 113.0, 89.0) * now2 + was.yzx * 2.1 + rnd * 6.28);
		v += w * 0.035 * shake;
	}
	if (slot > 0) {
		ivec2 at = ivec2((slot & 255) * 4, slot >> 8);
		vec4 a = texelFetch(wreck_bodies, at, 0);
		vec4 b = texelFetch(wreck_bodies, at + ivec2(1, 0), 0);
		vec4 c = texelFetch(wreck_bodies, at + ivec2(2, 0), 0);
		vec4 did = texelFetch(wreck_bodies, at + ivec2(3, 0), 0);
		v = wreck_rotate(v, a, b, c) + vec3(a.w, b.w, c.w);
		n = wreck_rotate(n, a, b, c);
		tg = wreck_rotate(tg, a, b, c);
		bn = wreck_rotate(bn, a, b, c);
		crack = max(crack, clamp(did.x * 1.8 - rnd, 0.0, 1.0));       // one piece has much of it, the next one little
		dark = max(dark, did.z);
	}
	if (dark < 0.9 && max(max(dark, shake), crack) > 0.02) {
		float beat = floor(texelFetch(wreck_bodies, ivec2(4, 0), 0).x * 19.0 + rnd * 31.0);
		dark = max(dark, 0.9 * step(fract(sin(beat * 12.9898 + rnd * 78.233) * 43758.5453), 0.5));
	}
	return vec2(crack, 1.0 - dark);
}

// A torn piece throws the shadow of a smaller one: what is missing at its sides does not lie in it.
// v: a corner of a plain block that stands for it, before MOVING_PIECE.
vec3 wreck_less(vec3 v, mat4 block) {
	vec3 size = vec3(length(block[0].xyz), length(block[1].xyz), length(block[2].xyz));
	vec3 less = mix(vec3(1.0), max(1.0 - 1.6 / size, vec3(0.3)), step(vec3(1.6), size));
	vec3 away = v - block[3].xyz;
	vec3 p = vec3(dot(away, block[0].xyz), dot(away, block[1].xyz), dot(away, block[2].xyz)) / (size * size);
	return block[3].xyz + mat3(block) * (p * less);
}

#define MOVING_PIECE rest_pos = VERTEX; rest_normal = NORMAL; piece_rand = fract(sin(dot(MODEL_MATRIX[3].xyz, vec3(12.9898, 78.233, 37.719))) * 43758.5453); vec2 piece_state = wreck_move(VERTEX, NORMAL, TANGENT, BINORMAL, MODEL_MATRIX, INSTANCE_CUSTOM, CUSTOM0, piece_rand); piece_crack = piece_state.x; float piece_lit = piece_state.y;
