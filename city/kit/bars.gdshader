shader_type spatial;
// What the sun sees of a window or a railing (CityShade): one sheet with the bars left standing.
// COLOR: panes across, panes up (below 0: one bar across, at that share of the height), and how
// wide a bar is, as a share of the sheet's width and height. Only near the player: from afar the
// bars are finer than the shadow's own picture.
render_mode world_vertex_coords, unshaded, cull_disabled;
#include "res://destruction/moving.gdshaderinc"
varying vec2 at;
varying flat vec4 grid;

void vertex() {
	at = UV; grid = COLOR;
	MOVING_PIECE
	if (INSTANCE_CUSTOM.y > 0.5 || distance(VERTEX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) > 55.0) VERTEX = vec3(0.0, -1000.0, 0.0);
}

void fragment() {
	vec2 half_bar = grid.zw * 0.5;
	vec2 n = vec2(grid.x, max(grid.y, 1.0));
	vec2 q = clamp((at - half_bar) / (1.0 - grid.zw), 0.0, 1.0) * n;
	vec2 off = abs(q - round(q)) / n * (1.0 - grid.zw);
	if (grid.y < 0.0) off.y = min(off.y, abs(at.y + grid.y));
	if (off.x > half_bar.x && off.y > half_bar.y) discard;
}
