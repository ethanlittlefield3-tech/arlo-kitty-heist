shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;
#include "res://look/light.gdshaderinc"
// A puff of simulated smoke that takes light. The sheets hold how the cloud looks lit from six sides
// (fx/make/README.md), so the low sun gilds one flank, the far side stays blue, and a blast lights it from within.

uniform sampler2DArray sheet_a : filter_linear_mipmap, repeat_disable;
uniform sampler2DArray sheet_b : filter_linear_mipmap, repeat_disable;
uniform sampler2D heat_ramp : filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 sun_to = vec3(-0.82, 0.34, 0.46);     // towards the sun
uniform vec3 sun_light = vec3(4.2, 3.0, 1.85);
uniform vec3 sky_light = vec3(0.60, 0.68, 0.86);       // where the light volume has nothing to say
uniform vec3 street_light = vec3(0.42, 0.33, 0.25);
uniform float heat_light = 9.0;
// How high the shade of the buildings reaches over every place of the block (fx/sunlight.gd).
uniform sampler2D shade_map : filter_linear, repeat_disable, hint_default_black;
uniform vec4 shade_box = vec4(-200.0, -200.0, 400.0, 400.0);
uniform vec4 blast_at[3];
uniform vec4 blast_light[3];
#include "res://fx/bank.gdshaderinc"

varying flat vec3 sheet;      // layer, first frame, second frame
varying flat float between;
varying flat float heat;
varying vec3 lit_a;
varying vec3 lit_b;
varying vec3 sky;
varying vec3 above;           // what falls on it from above and from below
varying vec3 below;
varying float near_fade;
varying float soft;
varying float seen;           // through the big cloud in front of it

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 to_eye = CAMERA_POSITION_WORLD - mid;
	float dist = length(to_eye);
	vec3 f = to_eye / max(dist, 0.001);
	vec3 r = normalize(cross(INV_VIEW_MATRIX[1].xyz, f));
	vec3 u = cross(f, r);
	float c = cos(INSTANCE_CUSTOM.w);
	float s = sin(INSTANCE_CUSTOM.w);
	vec3 pr = r * c + u * s;          // the picture's own right and up
	vec3 pu = u * c - r * s;
	float frame = INSTANCE_CUSTOM.x;
	sheet = vec3(INSTANCE_CUSTOM.y, floor(frame), 0.0);
	sheet.z = mod(sheet.y + 1.0, 64.0);
	between = fract(frame);
	heat = INSTANCE_CUSTOM.z;
	// The octagon: 0.5 is the edge of a frame.
	vec2 q = (UV - 0.5) * vec2(1.0, -1.0);
	vec2 wide = sheet.x > 2.5 && sheet.x < 3.5 ? vec2(1.64, 1.0) : (sheet.x > 4.5 ? vec2(0.73, 1.0) : vec2(1.0));
	VERTEX = mid + (pr * q.x * wide.x + pu * q.y * wide.y) * size;
	NORMAL = f;

	// Light. A cloud lets some light through to its far side, so all six sides keep a little.
	float shade_top = textureLod(shade_map, (VERTEX.xz - shade_box.xy) / shade_box.zw, 0.0).r;
	float sun = smoothstep(shade_top - 0.5, shade_top + 2.0, VERTEX.y + size * 0.1);
	// In a street the light volume knows the shade of the houses, in a room it knows how dark it is.
	above = sky_light;
	below = street_light;
	vec3 at = mix(mid, VERTEX, 0.7) - LIGHT_CORNER;
	float here = light_here(at);
	if (here > 0.0) {
		vec4 air = light_face(at, 6.0);
		if (air.a < 0.15) {           // this corner is in a wall: what the middle gets
			at = mid - LIGHT_CORNER;
			air = light_face(at, 6.0);
		}
		here *= smoothstep(0.05, 0.15, air.a);
		above = mix(above, light_from(at, vec3(0.0, 1.0, 0.0)), here);
		below = mix(below, light_from(at, vec3(0.0, -1.0, 0.0)), here);
		sun = mix(sun, min(sun, smoothstep(0.05, 0.5, air.g / max(air.a, 0.05))), here);
	}
	seen = 1.0;
	if (banks > 0) {
		// A puff alone knows only its own light and dark. Inside a big cloud the sun has that to go through too,
		// and deep enough in it, one sees the cloud and no longer the puff.
		float deep = bank_all(VERTEX, sun_to, 90.0);
		sun *= 0.82 * exp(-deep) + 0.18 * exp(-0.22 * deep);      // some of it finds its way through
		deep = bank_all(VERTEX, vec3(0.0, 1.0, 0.0), 60.0);
		above *= 0.25 + 0.75 * exp(-0.7 * deep);
		below *= 0.15 + 0.85 * exp(-0.9 * deep);
		vec3 way = VERTEX - CAMERA_POSITION_WORLD;
		float len = length(way);
		seen = exp(-0.8 * bank_all(CAMERA_POSITION_WORLD, way / max(len, 0.001), len));
	}
	vec3 l = vec3(dot(sun_to, pr), dot(sun_to, pu), dot(sun_to, f));
	vec3 w = l * l;
	vec3 plus = step(vec3(0.0), l);
	// a: right, top, back   b: left, bottom, front
	lit_a = vec3(w.x * plus.x, w.y * plus.y, w.z * (1.0 - plus.z)) * sun;
	lit_b = vec3(w.x * (1.0 - plus.x), w.y * (1.0 - plus.y), w.z * plus.z) * sun;
	sky = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		vec3 d = blast_at[i].xyz - VERTEX;
		float reach = blast_at[i].w;
		float k = max(1.0 - dot(d, d) / max(reach * reach, 0.01), 0.0);
		sky += blast_light[i].rgb * k * k;
	}
	near_fade = smoothstep(0.35, 1.0, dist / (size * 0.62 + 0.4));
	if (near_fade < 0.01) {
		VERTEX = mid;                 // nothing of it is seen: do not draw a full screen of it
	}
	soft = size * 0.16 + 0.05;
}

void fragment() {
	vec2 cell = vec2(0.125);
	vec2 at = clamp(UV, vec2(0.004), vec2(0.996));
	vec2 uv0 = (vec2(mod(sheet.y, 8.0), floor(sheet.y / 8.0)) + at) * cell;
	vec2 uv1 = (vec2(mod(sheet.z, 8.0), floor(sheet.z / 8.0)) + at) * cell;
	vec4 a = mix(texture(sheet_a, vec3(uv0, sheet.x)), texture(sheet_a, vec3(uv1, sheet.x)), between);
	float alpha = a.a * COLOR.a * near_fade * seen;
	if (alpha < 0.004) {
		discard;
	}
	vec4 b = mix(texture(sheet_b, vec3(uv0, sheet.x)), texture(sheet_b, vec3(uv1, sheet.x)), between);
	// Where it touches the street or a wall it fades instead of being cut.
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	alpha *= clamp((VERTEX.z - behind.z / behind.w) / soft, 0.0, 1.0);

	float round_ = (a.r + b.r + a.g + b.b) * 0.25;
	vec3 light = sun_light * 0.66 * (dot(a.rgb, lit_a) + dot(b.rgb, lit_b));       // dust in the sun is no lighter than the wall it was
	light += above * (0.45 * a.g + 0.55 * round_) + below * b.g * 0.5;
	light += sky * (0.35 + 0.65 * round_);
	vec3 color = COLOR.rgb * light;
	float h = b.a * heat;
	if (h > 0.01) {
		vec3 fire = texture(heat_ramp, vec2(clamp(h, 0.0, 1.0), 0.5)).rgb;
		color = mix(color, color * 0.35, clamp(h * 1.5, 0.0, 1.0)) + fire * h * h * heat_light;
	}
	ALBEDO = color;
	ALPHA = alpha;
}
