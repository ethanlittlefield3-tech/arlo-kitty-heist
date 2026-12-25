shader_type spatial;
// Every solid thing in the city: one texture array, one material. What a corner of a mesh is made
// of comes from the mesh (see city/kit/mesher.gd). Textures are laid on by where the piece stood
// when it was built, so bricks and formwork run on from one part to the next.
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx, cull_back;
#include "res://destruction/moving.gdshaderinc"
#include "res://look/light.gdshaderinc"

uniform sampler2DArray t_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray t_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray t_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_grime : filter_linear_mipmap, repeat_enable;
uniform sampler2D t_cracks : filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://city/shaders/wet.gdshaderinc"
uniform float bump = 1.0;
uniform float dirt = 1.0;
// For things that move by themselves (cars, train, crates): textures stick to the mesh.
instance uniform float own_space : hint_range(0.0, 1.0) = 0.0;
instance uniform float scorch : hint_range(0.0, 1.0) = 0.0;

//                             concrete board plaster brick stone metal steel rust corrug asphalt paving gravel tiles wood carpet rubble dirt roof leaves tread
//                             broken brick, slab, panels, cracked asphalt, old plaster, grass, herringbone, linoleum
const float TILE[28] = float[28](3.6, 2.4, 2.0, 3.0, 2.4, 2.0, 1.5, 2.0, 1.6, 3.0, 2.4, 2.0, 2.4, 2.4, 1.0, 1.2, 3.0, 3.0, 1.0, 1.0,
	1.4, 3.0, 2.4, 3.6, 2.8, 4.0, 2.4, 2.0);
const float METAL[28] = float[28](0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 0.6, 0.6, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0,
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0);
const float DIRT[28] = float[28](1.0, 1.0, 0.25, 0.8, 0.9, 0.35, 0.4, 0.3, 0.6, 0.6, 0.7, 0.5, 0.15, 0.3, 0.1, 0.3, 0.0, 0.6, 0.0, 0.4,
	0.3, 0.8, 0.8, 0.6, 0.5, 0.0, 0.7, 0.3);
const float WORN[28] = float[28](0.30, 0.26, 0.10, 0.10, 0.24, 0.20, 0.25, 0.15, 0.15, 0.1, 0.2, 0.0, 0.1, 0.2, 0.0, 0.1, 0.0, 0.1, 0.0, 0.3,
	0.1, 0.3, 0.25, 0.1, 0.1, 0.0, 0.2, 0.1);
// What shows where a crack's lips chip off: the layer inside each surface, or -1 where nothing chips.
const float INSIDE[28] = float[28](15.0, 15.0, 15.0, 20.0, 15.0, -1.0, -1.0, -1.0, -1.0, 11.0, 11.0, -1.0, 15.0, -1.0, -1.0, -1.0, -1.0, 15.0, -1.0, -1.0,
	-1.0, 15.0, 15.0, 11.0, 15.0, -1.0, 11.0, 15.0);
// How much of its color is taken out: under this sun wood and brick outshone the exo's orange.
const float PALE[28] = float[28](0.0, 0.0, 0.0, 0.14, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.42, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
	0.14, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0);
// What rain runs off, or into: no puddles on it.
const float DRY[28] = float[28](0.0, 0.0, 1.0, 0.0, 0.0, 0.4, 0.4, 0.4, 0.4, 0.0, 0.0, 0.1, 0.0, 1.0, 1.0, 0.3, 0.0, 0.0, 1.0, 0.4,
	0.3, 0.0, 0.0, 0.0, 1.0, 1.0, 0.0, 1.0);
const int SLAB = 21;
const int LACQUER = 28;                     // smooth paint: a tint and a shine, no picture

varying flat float v_code;
varying flat float v_glow;

void vertex() {
	MOVING_PIECE;
	if (own_space > 0.5) {
		mat4 back = inverse(MODEL_MATRIX);
		rest_pos = (back * vec4(rest_pos, 1.0)).xyz;
		rest_normal = mat3(back) * rest_normal;
	}
	v_code = UV2.x;
	v_glow = UV2.y * piece_lit;
}

void fragment() {
	float code = floor(v_code + 0.5);
	bool own = code > 63.5;
	if (own) code -= 64.0;
	bool turn = code > 31.5;
	if (turn) code -= 32.0;
	int l = int(code);
	bool smooth_ = l == LACQUER;
	if (smooth_) l = 2;

	vec3 n = normalize(rest_normal);
	if (l < 2 && n.y > 0.7) l = SLAB;       // formwork leaves its marks on walls; a floor is troweled
	vec3 a = abs(n);
	vec2 uv;
	if (own) uv = UV * TILE[l];
	else if (a.y > a.x && a.y > a.z) uv = vec2(rest_pos.x, rest_pos.z * sign(n.y));
	else if (a.x > a.z) uv = vec2(-rest_pos.z * sign(n.x), -rest_pos.y);
	else uv = vec2(rest_pos.x * sign(n.z), -rest_pos.y);
	if (turn) uv = uv.yx;
	uv /= TILE[l];

	vec4 layer = vec4(uv, float(l), 0.0);
	vec3 alb = texture(t_alb, layer.xyz).rgb;
	alb = mix(alb, vec3(dot(alb, vec3(0.30, 0.59, 0.11))), PALE[l]);
	vec3 orm = texture(t_orm, layer.xyz).rgb;
	vec2 nxy = texture(t_nrm, layer.xyz).rg * 2.0 - 1.0;
	if (smooth_) {
		alb = vec3(0.80);
		orm = vec3(1.0, 0.36, 0.0);
		nxy = vec2(0.0);
	}

	// large, slow changes of tone, and rain streaks down the walls
	float wall = 1.0 - smoothstep(0.5, 0.8, a.y);
	vec2 along = vec2(rest_pos.x + rest_pos.z, rest_pos.y);
	float blot = texture(t_grime, vec2(rest_pos.x + rest_pos.y * 0.37, rest_pos.z - rest_pos.y * 0.61) * 0.031).r;
	float rain = texture(t_grime, vec2(along.x * 0.085, along.y * 0.012)).g;
	float foot = wall * smoothstep(1.6, 0.0, rest_pos.y) * (0.35 + 0.65 * blot);
	float k = dirt * DIRT[l];
	float shade = 1.0 - k * (0.30 * (blot - 0.42) + 0.34 * wall * smoothstep(0.48, 0.9, rain) + 0.30 * foot);
	alb *= COLOR.rgb * shade;

	// worn edges
	float wear = COLOR.a * WORN[l] * (0.55 + 0.9 * texture(t_grime, rest_pos.xz * 0.23 + rest_pos.y * 0.31).b);
	alb = mix(alb, alb * 1.35 + 0.03, clamp(wear * 2.0, 0.0, 1.0));

	// Cracks run through a part that is about to go: one first, that grows, forks and gapes; then
	// its lips chip off and show what the wall is made of; hairlines everywhere at the end.
	// t_cracks (city/make/cracks.py): r how far to the nearest crack (1 = 6 cm), g when it opens, b hairlines.
	float crack = 0.0;
	vec2 lip = vec2(0.0);
	if (piece_crack > 0.01) {
		vec2 cu = uv * TILE[l] * 0.5 + piece_rand * vec2(7.0, 13.0);          // 2 m a tile, every piece its own place
		vec3 ck = texture(t_cracks, cu).rgb;
		vec3 weak = texture(t_grime, cu * 2.5).rgb;                          // where the wall is weak the crack gapes and the lips chip
		float dist = ck.r + 0.05 * (weak.b - 0.5);                           // ragged, not ruled
		float age = piece_crack - ck.g;
		float opened = smoothstep(0.0, 0.05, age);
		float aged = clamp(age * 1.1, 0.0, 1.0);
		float wide = (0.05 + 0.25 * aged) * (0.45 + 1.1 * weak.r) * opened;   // half the width: the root gapes, the tip is a hair
		float gap = (1.0 - smoothstep(wide * 0.7, wide + 0.012, dist)) * opened;
		float late = smoothstep(0.55, 0.95, piece_crack - 0.25 * ck.g);
		float hair = (1.0 - smoothstep(0.004 + 0.011 * late, 0.016 + 0.022 * late, ck.b)) * late;
		crack = max(gap, hair * 0.75);
		float reach = aged * clamp(1.5 * (weak.r - 0.30), 0.0, 0.8) * step(0.0, INSIDE[l]);
		float chip = (1.0 - smoothstep(reach * 0.8, reach + 0.012, dist)) * opened * step(0.02, reach);
		alb *= 1.0 - 0.42 * smoothstep(0.0, 0.5, age) * (1.0 - ck.r);          // dust beside it: what is left of a crack from far away
		float in_l = max(INSIDE[l], 0.0);                                     // (no `if` round these: a texture read in a branch that
		vec3 in_uv = vec3(uv * TILE[l] / TILE[int(in_l)], in_l);              //  changes from pixel to pixel picks a wrong size)
		vec3 fresh = in_l > 19.5 ? vec3(0.95, 0.84, 0.80) : vec3(1.08, 1.06, 1.02);
		alb = mix(alb, texture(t_alb, in_uv).rgb * fresh, chip);
		nxy = mix(nxy, texture(t_nrm, in_uv).rg * 2.0 - 1.0, chip);
		orm = mix(orm, vec3(0.8, 0.95, 0.0), chip);
		alb *= 1.0 - 0.92 * crack;
		vec2 e = vec2(1.5 / 1024.0, 0.0);                                    // the lips lean into the crack and catch the sun
		vec2 away = vec2(texture(t_cracks, cu + e.xy).r, texture(t_cracks, cu + e.yx).r) - ck.r;
		float rim = max(1.0 - smoothstep(wide * 0.8, wide * 1.8 + 0.02, dist), 2.4 * chip * (1.0 - chip));
		lip = vec2(-away.x, away.y) * 9.0 * opened * rim;
	}
	alb = mix(alb, vec3(0.018, 0.016, 0.015) + alb * 0.12, scorch * smoothstep(0.15, 0.75, scorch * 0.9 + blot * 0.5));

	// what lies flat under the open sky, where it was built: rain, damp, mud
	vec3 where = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 w = vec3(0.0);
	vec2 run_x = dFdx(rest_pos.xz), run_y = dFdy(rest_pos.xz);
	if (n.y > 0.97 && DRY[l] < 0.9 && !smooth_ && dot(where - rest_pos, where - rest_pos) < 0.02) {
		w = wet_here(rest_pos, run_x, run_y, (blot - 0.42) * 0.06 - (orm.r - 0.85) * 0.16 - DRY[l] * 0.2);
		alb = wet_color(alb, w, blot);
		orm.g = mix(mix(mix(orm.g, 0.92, w.z), 0.42, w.y * 0.8), 0.035, w.x);
		orm.r = mix(orm.r, 1.0, w.x);
		nxy *= 1.0 - w.x;
	}

	float metal = METAL[l] * orm.b * (1.0 - scorch);
	if (l == 6 || l == 19) metal = METAL[l] * (1.0 - scorch);

	ALBEDO = alb;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = clamp(orm.g + k * 0.12 * (blot - 0.4) * (1.0 - w.x), 0.035, 1.0);
	METALLIC = metal;
	SPECULAR = mix(0.45, 0.65, w.x);
	EMISSION = alb * v_glow * 2.2;

	// bumps, without tangents in the mesh
	vec3 flat_n = NORMAL;
	vec3 px = dFdx(VERTEX), py = dFdy(VERTEX);
	vec2 ux = dFdx(uv), uy = dFdy(uv);
	vec3 qx = cross(py, NORMAL), qy = cross(NORMAL, px);
	vec3 t = qx * ux.x + qy * uy.x;
	vec3 b = qx * ux.y + qy * uy.y;
	float s = sign(dot(cross(px, py), NORMAL)) * inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-20));
	nxy = clamp(nxy + lip, vec2(-0.85), vec2(0.85));
	float nz = sqrt(max(0.0, 1.0 - dot(nxy, nxy)));
	NORMAL = normalize(t * (s * nxy.x * bump) - b * (s * nxy.y * bump) + NORMAL * nz);
	if (w.x > 0.02) {
		vec2 waves = wet_waves(where.xz, length(VERTEX)) * w.x;
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(waves.x, 0.0, waves.y));
		LOOK_WATER_N(flat_n);
	} else {
		LOOK_LIGHT_N(flat_n);
	}
}
