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
const int SLAB = 21;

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
	vec3 orm = texture(t_orm, layer.xyz).rgb;
	vec2 nxy = texture(t_nrm, layer.xyz).rg * 2.0 - 1.0;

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

	// cracks run through a part that is about to go
	float crack = 0.0;
	if (piece_crack > 0.01) {
		vec2 cu = uv * TILE[l] * 0.55 + piece_rand * 7.0;
		float c1 = texture(t_grime, cu * 0.5).r - 0.5 + 0.35 * (texture(t_grime, cu * 1.7).b - 0.5);
		float c2 = texture(t_grime, cu.yx * 0.33 + 0.4).r - 0.5 + 0.3 * (texture(t_grime, cu * 2.3).b - 0.5);
		float w = 0.012 + 0.05 * piece_crack;
		crack = max(1.0 - smoothstep(w * 0.4, w, abs(c1)), 1.0 - smoothstep(w * 0.3, w * 0.8, abs(c2) + 0.10 * (1.0 - piece_crack)));
		alb *= 1.0 - 0.82 * crack * smoothstep(0.0, 0.15, piece_crack);
	}
	alb = mix(alb, vec3(0.018, 0.016, 0.015) + alb * 0.12, scorch * smoothstep(0.15, 0.75, scorch * 0.9 + blot * 0.5));

	float metal = METAL[l] * orm.b * (1.0 - scorch);
	if (l == 6 || l == 19) metal = METAL[l] * (1.0 - scorch);

	ALBEDO = alb;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = clamp(orm.g + k * 0.12 * (blot - 0.4), 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = 0.45;
	EMISSION = alb * v_glow * 2.2;

	// bumps, without tangents in the mesh
	vec3 flat_n = NORMAL;
	vec3 px = dFdx(VERTEX), py = dFdy(VERTEX);
	vec2 ux = dFdx(uv), uy = dFdy(uv);
	vec3 qx = cross(py, NORMAL), qy = cross(NORMAL, px);
	vec3 t = qx * ux.x + qy * uy.x;
	vec3 b = qx * ux.y + qy * uy.y;
	float s = sign(dot(cross(px, py), NORMAL)) * inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-20));
	float nz = sqrt(max(0.0, 1.0 - dot(nxy, nxy)));
	NORMAL = normalize(t * (s * nxy.x * bump) - b * (s * nxy.y * bump) + NORMAL * nz);
	LOOK_LIGHT_N(flat_n);
}
