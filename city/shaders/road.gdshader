shader_type spatial;
// The streets: one flat sheet of asphalt. Paint, tar, patches and tyre marks come from a drawing of
// the whole block seen from above (city/make/ground.py), the grain from the asphalt surface.
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx;
#include "res://look/light.gdshaderinc"

uniform sampler2DArray t_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray t_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray t_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_grime : filter_linear_mipmap, repeat_enable;
uniform sampler2D t_marks : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_kind : filter_linear_mipmap, repeat_disable;
uniform float wet : hint_range(0.0, 1.0) = 1.0;

const float SIDE = 260.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
	NORMAL = vec3(0.0, 1.0, 0.0);
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 p = at.xz;
	vec2 on = p / SIDE + 0.5;
	float inside = step(max(abs(on.x - 0.5), abs(on.y - 0.5)), 0.499);
	vec3 marks = texture(t_marks, on).rgb * inside;
	vec3 kind = texture(t_kind, on).rgb;
	vec3 g1 = texture(t_grime, p * 0.041).rgb;
	vec3 g2 = texture(t_grime, p * 0.33).rgb;

	// two sheets of asphalt that take turns, so that no pattern repeats
	vec3 ua = vec3(p / 3.0, 9.0);
	vec3 ub = vec3(vec2(-p.y, p.x) / 3.9 + 0.37, 23.0);
	float t = smoothstep(0.40, 0.60, g1.r + (g2.r - 0.5) * 0.3);
	vec3 alb = mix(texture(t_alb, ua).rgb, texture(t_alb, ub).rgb, t);
	vec3 orm = mix(texture(t_orm, ua).rgb, texture(t_orm, ub).rgb, t);
	vec2 nb = texture(t_nrm, ub).rg * 2.0 - 1.0;
	vec2 n = mix(texture(t_nrm, ua).rg * 2.0 - 1.0, vec2(nb.y, -nb.x), t);

	alb *= (0.80 + 0.42 * g1.r) * 1.7;          // the photograph is of fresh asphalt; these streets are old
	alb = mix(alb, vec3(0.045, 0.043, 0.045), clamp(marks.b * 1.1, 0.0, 0.85));
	float rough = mix(orm.g, 0.58, clamp(marks.b, 0.0, 1.0));

	float worn = (g2.b - 0.5) * 0.40 + (orm.r - 0.8) * 0.5;
	float white = smoothstep(0.34, 0.52, marks.r + worn * step(0.03, marks.r));
	float yellow = smoothstep(0.34, 0.52, marks.g + worn * step(0.03, marks.g));
	alb = mix(alb, vec3(0.62, 0.61, 0.58) * (0.8 + 0.3 * g1.r), white * 0.90);
	alb = mix(alb, vec3(0.62, 0.40, 0.09) * (0.8 + 0.3 * g1.r), yellow * 0.90);
	rough = mix(rough, 0.62, max(white, yellow));

	float pool = wet * smoothstep(0.42, 0.62, kind.g + (g2.r - 0.5) * 0.35 - (orm.r - 0.8) * 0.4) * inside;
	float damp = wet * smoothstep(0.12, 0.55, kind.g + (g2.r - 0.5) * 0.35) * inside;
	alb *= 1.0 - 0.42 * damp;
	rough = mix(mix(rough, 0.48, damp * 0.7), 0.035, pool);

	ALBEDO = alb;
	AO = mix(orm.r, 1.0, pool);
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = rough;
	SPECULAR = mix(0.42, 0.5, pool);
	NORMAL_MAP = vec3(n * mix(1.0, 0.03, pool) * mix(1.0, 0.35, max(max(white, yellow), marks.b)) * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	LOOK_LIGHT;
}
