// Pieces of a building move and break here, in the vertex step: one draw call per kind of piece,
// however much of it is flying. A material for a kit piece includes this file, uses
// `render_mode world_vertex_coords`, and writes MOVING_PIECE as the first line of vertex().
//
// INSTANCE_CUSTOM of a whole piece:  x = body it hangs on (0 = stands still), y = 0, z = cracks, w = shaking
// INSTANCE_CUSTOM of a cut-up piece: x = its first texel in wreck_chunks,     y = 1, w = shaking
// y = 2: not drawn.
// CUSTOM0 of a cut-up mesh: xyz = middle of the chunk in the piece's space, w = number of the chunk.

global uniform sampler2D wreck_bodies;
global uniform sampler2D wreck_chunks;

varying vec3 rest_pos;      // where this point was in the whole building: stays glued to the piece
varying vec3 rest_normal;
varying float piece_crack;  // 0 sound .. 1 about to go
varying float piece_rand;   // one random number per piece

vec3 wreck_rotate(vec3 v, vec4 a, vec4 b, vec4 c) {
	return vec3(dot(a.xyz, v), dot(b.xyz, v), dot(c.xyz, v));
}

// Returns how cracked this point is. (Varyings can only be set in vertex() itself: the macro does that.)
float wreck_move(inout vec3 v, inout vec3 n, inout vec3 tg, inout vec3 bn, mat4 model, vec4 ic, vec4 c0, float rnd) {
	vec3 was = v;
	float crack = ic.z;
	if (ic.y > 1.5) {
		v = vec3(0.0, -1000.0, 0.0);
		return crack;
	}
	int slot = int(ic.x + 0.5);
	float shake = ic.w;
	if (ic.y > 0.5) {
		int i = slot + int(c0.w + 0.5);
		vec4 st = texelFetch(wreck_chunks, ivec2(i & 255, i >> 8), 0);
		vec3 mid = (model * vec4(c0.xyz, 1.0)).xyz;
		crack = st.z;
		shake = max(shake, st.w);
		float size = 1.0 - 0.018 * clamp(st.z, 0.0, 1.0);
		if (st.y != 0.0) {
			float now = texelFetch(wreck_bodies, ivec2(3, 0), 0).x;
			size *= 1.0 - smoothstep(0.0, 0.6, now - st.y);
			if (st.y < 0.0) size = 0.0;
		}
		v = mid + (v - mid) * size;
		slot = int(st.x + 0.5);
	}
	if (shake > 0.001) {
		float now2 = texelFetch(wreck_bodies, ivec2(3, 0), 0).x;
		vec3 w = sin(vec3(97.0, 113.0, 89.0) * now2 + was.yzx * 2.1 + rnd * 6.28);
		v += w * 0.035 * shake;
	}
	if (slot > 0) {
		ivec2 at = ivec2((slot & 255) * 3, slot >> 8);
		vec4 a = texelFetch(wreck_bodies, at, 0);
		vec4 b = texelFetch(wreck_bodies, at + ivec2(1, 0), 0);
		vec4 c = texelFetch(wreck_bodies, at + ivec2(2, 0), 0);
		v = wreck_rotate(v, a, b, c) + vec3(a.w, b.w, c.w);
		n = wreck_rotate(n, a, b, c);
		tg = wreck_rotate(tg, a, b, c);
		bn = wreck_rotate(bn, a, b, c);
	}
	return crack;
}

#define MOVING_PIECE rest_pos = VERTEX; rest_normal = NORMAL; piece_rand = fract(sin(dot(MODEL_MATRIX[3].xyz, vec3(12.9898, 78.233, 37.719))) * 43758.5453); piece_crack = wreck_move(VERTEX, NORMAL, TANGENT, BINORMAL, MODEL_MATRIX, INSTANCE_CUSTOM, CUSTOM0, piece_rand);
