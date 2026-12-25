shader_type spatial;
// What the sun sees of a house (CityShade): plain cubes that move, fall and vanish with their pieces.
render_mode world_vertex_coords, unshaded, cull_back;
#include "res://destruction/moving.gdshaderinc"

void vertex() {
	if (INSTANCE_CUSTOM.y > 0.2) VERTEX = wreck_less(VERTEX, MODEL_MATRIX);     // torn
	MOVING_PIECE
	if (INSTANCE_CUSTOM.y > 0.5) VERTEX = vec3(0.0, -1000.0, 0.0);     // cut up (its chunks cast by themselves) or gone
}
