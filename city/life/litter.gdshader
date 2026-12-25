shader_type spatial;
// Fallen leaves and a few sheets of paper that the wind pushes along the streets, in gusts: between
// two of them everything lies still. The whole way of a leaf is worked out here from the time, so it
// costs the processor nothing. They stay in a square round the camera, over open ground only.
render_mode world_vertex_coords, cull_disabled, specular_disabled, shadows_disabled;
#include "res://city/life/wind.gdshaderinc"
#include "res://look/light.gdshaderinc"

const float SIDE = 46.0;                          // of the square they are in
const vec2 WIND = vec2(0.93, 0.36);
uniform vec3 who = vec3(0.0, -100.0, 0.0);        // the exo's feet
uniform float rush = 0.0;                         // how fast it goes, 0 to 1
uniform vec4 houses[12];                          // x and z of two corners: nothing lies in there
uniform int house_n = 0;
varying vec3 tone;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	vec2 home = NODE_POSITION_WORLD.xz;           // 0..SIDE, given by its place in the list
	float paper = step(0.93, r.w);
	// gusts: the speed goes up and down between 0 and twice the middle one, and this is the way so far
	float pace = 0.42 * (1.0 + home.x * 0.008), t = TIME * pace + home.y * 0.05;
	float way = (t - sin(t)) / pace * mix(0.9, 1.6, r.x);
	float gust = 0.5 - 0.5 * cos(t);              // 0 lying .. 1 flying
	vec2 p = home + WIND * way + vec2(-WIND.y, WIND.x) * sin(way * 0.5 + r.y * 6.28) * 0.7;
	vec3 cam = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	p = mod(p - cam.xz, SIDE) - SIDE * 0.5 + cam.xz;
	float hop = abs(sin(way * mix(0.7, 1.5, r.z) + r.y * 20.0));
	float y = 0.15 + gust * hop * hop * mix(0.35, 1.5, r.x * r.x);
	vec3 at = vec3(p.x, y, p.y);
	vec2 off = p - who.xz; float near = 1.0 - smoothstep(0.6, 2.6, length(off));
	at += vec3(off.x, 0.0, off.y) / max(length(off), 0.3) * near * rush * 0.9 * step(abs(who.y), 1.5);
	at.y += near * rush * mix(0.3, 1.1, r.z) * step(abs(who.y), 1.5);
	at += shaken(at) * mix(1.5, 3.5, r.x);
	at.y = max(at.y, 0.15);
	float size = mix(mix(0.075, 0.13, r.z), 0.26, paper) * (1.0 - smoothstep(SIDE * 0.40, SIDE * 0.49, distance(p, cam.xz)));
	for (int i = 0; i < house_n; i++) if (p.x > houses[i].x && p.x < houses[i].z && p.y > houses[i].y && p.y < houses[i].w) size = 0.0;
	// turning: only as much as it moves, and flat when it lies
	float a = way * mix(2.0, 4.5, r.y) + r.z * 6.28, b = (gust * 0.9 + near * rush) * sin(way * 3.1 + r.x * 9.0) * 1.4;
	mat3 turn = mat3(vec3(cos(a), 0.0, sin(a)), vec3(0.0, 1.0, 0.0), vec3(-sin(a), 0.0, cos(a))) * mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(b), sin(b)), vec3(0.0, -sin(b), cos(b)));
	vec3 leaf = VERTEX - NODE_POSITION_WORLD;
	leaf = mix(leaf, vec3(sign(leaf.x) * 0.72, leaf.y * 0.25, sign(leaf.z)), paper);      // the same four corners make a sheet
	VERTEX = at + turn * (leaf * size);
	NORMAL = turn * NORMAL;
	tone = mix(COLOR.rgb, vec3(0.66, 0.64, 0.58), paper);
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = tone;
	BACKLIGHT = tone * 0.5;
	ROUGHNESS = 0.85;
	LOOK_LIGHT;
}
