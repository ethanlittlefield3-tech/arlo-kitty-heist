shader_type spatial;
// The paint of every air robot: one material for a whole robot, so each moving piece is one draw call.
// Vertex colour (from models/src/kit.py): r = paint slot / 7, g = glow, b = glow group.
// mask: r = ambient occlusion, g = worn edges, b = faces that look up. grime: a tiling noise.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://look/light.gdshaderinc"

uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_white;
uniform sampler2D grime : filter_linear_mipmap, repeat_enable, hint_default_white;
// Linear colours of the eight paint slots (Godot takes no default values for uniform arrays).
const vec3 PAINT[8] = vec3[](
	vec3(0.0144, 0.0160, 0.0194), vec3(0.0561, 0.0615, 0.0685), vec3(0.342, 0.331, 0.319), vec3(0.0044, 0.0044, 0.0051),
	vec3(0.107, 0.0153, 0.0068), vec3(0.0245, 0.0209, 0.0233), vec3(0.571, 0.539, 0.448), vec3(0.0023, 0.0100, 0.0115));
uniform vec3 glow_color : source_color = vec3(0.12, 0.80, 1.0);
uniform float glow_energy = 2.4;
uniform float grime_scale = 5.0;
uniform float wear = 1.0;

instance uniform float glow = 1.0;     // 0 off, 1 lit, 2 and up: wide open, hit me
instance uniform float flash = 0.0;    // a blow just landed
instance uniform float scorch = 0.0;   // 0 clean .. 1 burnt out

varying flat vec3 v_code;

void vertex() {
	v_code = COLOR.rgb;
}

void fragment() {
	int slot = int(v_code.r * 7.0 + 0.5);
	vec3 m = texture(mask, UV).rgb;
	vec3 g = texture(grime, UV * grime_scale).rgb;
	vec3 base = PAINT[slot];
	float metal = slot == 2 ? 0.9 : (slot == 3 || slot == 5 ? 0.0 : 0.25);
	float rough = slot == 2 ? 0.34 : (slot == 3 ? 0.78 : (slot == 5 ? 0.85 : 0.46));
	base *= 0.82 + 0.36 * g.r;
	rough = clamp(rough + (g.g - 0.5) * 0.28, 0.12, 0.95);
	// Paint worn off the edges, down to bare metal.
	float bare = slot == 3 || slot == 5 || slot == 7 ? 0.0 : smoothstep(0.35, 0.75, m.g * wear * (0.45 + 1.1 * g.r));
	base = mix(base, vec3(0.44, 0.42, 0.40), bare * 0.85);
	metal = mix(metal, 0.95, bare);
	rough = mix(rough, 0.36, bare);
	// City dust on everything that looks up, dirt in the corners.
	base = mix(base, vec3(0.30, 0.25, 0.20), m.b * 0.22 * g.g * (1.0 - bare));
	base *= mix(0.55, 1.0, m.r);
	base = mix(base, vec3(0.012), scorch * (0.55 + 0.45 * g.r));
	rough = mix(rough, 0.92, scorch);
	metal *= 1.0 - scorch * 0.8;
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.45;
	AO = m.r;
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = glow_color * (v_code.g * glow * glow_energy * (0.85 + 0.15 * g.b)) + vec3(1.0, 0.82, 0.6) * flash * 1.6;
	LOOK_LIGHT;
}
