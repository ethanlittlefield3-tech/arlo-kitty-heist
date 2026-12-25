shader_type spatial;
// What the sun sees of whatever is cut up (ChunkShade): one plain box for each chunk. It moves,
// shrinks and vanishes with its chunk, by the same table (moving.gdshaderinc).
// Only the far sides are drawn: the rough inside of a break lies within the box of its chunk, and
// would lie in its own shadow.
render_mode world_vertex_coords, unshaded, cull_front;
#include "res://destruction/moving.gdshaderinc"

void vertex() {
	rest_pos = VERTEX;
	rest_normal = NORMAL;
	piece_rand = 0.0;
	piece_crack = wreck_move(VERTEX, NORMAL, TANGENT, BINORMAL, MODEL_MATRIX, INSTANCE_CUSTOM, vec4(0.0), 0.0).x;
}
