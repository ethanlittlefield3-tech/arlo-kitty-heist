shader_type spatial;
// A light screen: a wall of small lamps that shows one picture after the other (screens.png, eight
// of them). Cracks tear the picture and put blocks of lamps out, so does falling; a piece that broke
// off is dark but for a few lamps.
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx;
#include "res://destruction/moving.gdshaderinc"
#include "res://look/light.gdshaderinc"

uniform sampler2D pictures : source_color, filter_linear_mipmap, repeat_disable;
const vec2 LAMPS = vec2(160.0, 80.0);
varying flat float fall;
varying flat float loose;

float rnd(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

vec3 picture(float i, vec2 uv) {
	i = mod(i, 8.0);
	vec2 q = clamp(uv, vec2(0.004, 0.008), vec2(0.996, 0.992));
	return textureLod(pictures, (vec2(mod(i, 2.0), floor(i * 0.5)) + q) / vec2(2.0, 4.0), 0.0).rgb;
}

void vertex() {
	loose = step(0.5, INSTANCE_CUSTOM.y);
	fall = step(0.5, INSTANCE_CUSTOM.x) * (1.0 - loose);
	MOVING_PIECE;
}

void fragment() {
	vec2 cell = floor(UV * LAMPS);
	vec2 uv = (cell + 0.5) / LAMPS;
	float bad = clamp(piece_crack * 1.1 + fall * 0.55, 0.0, 1.0), beat = floor(TIME * 14.0);
	// torn: bands of lines slip sideways
	float band = floor(cell.y / 5.0);
	uv.x = fract(uv.x + (rnd(vec2(band, beat)) - 0.5) * 0.35 * step(rnd(vec2(band, floor(TIME * 5.0))), bad * 0.7));
	// one picture after the other: the lines turn over one by one
	float t = TIME / 5.5 + piece_rand * 8.0, turn = smoothstep(0.90, 1.0, fract(t));
	vec3 c = picture(floor(t) + step(rnd(vec2(cell.y, 3.0)), turn) * step(0.001, turn), uv);
	// blocks of 16 lamps have one supply each
	vec2 block = floor(cell / 16.0);
	float dead = step(rnd(block + 7.0), bad * 0.6) * step(0.25, rnd(vec2(block.x + block.y * 9.0, floor(TIME * 9.0))));
	c = mix(c * (1.0 - dead), vec3(0.2, 0.9, 0.5) * step(0.995, rnd(cell + beat)), loose);
	// near: single round lamps; from afar the even light of all of them
	vec2 q = fract(UV * LAMPS) - 0.5;
	float fine = clamp(fwidth(UV.x * LAMPS.x) * 2.2 - 0.2, 0.0, 1.0);
	c *= mix(smoothstep(0.50, 0.22, length(q)) * 2.1, 1.0, fine);
	ALBEDO = vec3(0.018);
	ROUGHNESS = 0.42;
	SPECULAR = 0.35;
	EMISSION = c * 1.7;
	LOOK_LIGHT;
}
