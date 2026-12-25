shader_type spatial;
render_mode cull_back;
#include "res://look/light.gdshaderinc"
// A chip: rough stone, or bare steel, or glass that flashes when it turns into the sun.

uniform vec3 sun_to = vec3(-0.82, 0.34, 0.46);
uniform vec3 sun_light = vec3(4.2, 3.0, 1.85);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying flat float kind;       // 0 stone, 0.5 steel, 1 glass
varying vec3 place;

void vertex() {
	kind = INSTANCE_CUSTOM.x;
	place = VERTEX + vec3(float(INSTANCE_ID) * 0.37);
	COLOR = COLOR * vec4(vec3(0.82 + 0.36 * fract(float(INSTANCE_ID) * 0.618)), 1.0);
}

void fragment() {
	float steel = step(0.25, kind) * step(kind, 0.75);
	float glass = step(0.75, kind);
	// Broken stone is never one colour: pale dust on the high places, dark grit in the low ones.
	vec4 a = texture(noise, place.xy * 0.9);
	vec4 b = texture(noise, place.zy * 0.9 + 0.31);
	float grit = (a.r + b.g) * 0.55 + (a.a + b.a) * 0.35;
	ALBEDO = COLOR.rgb * mix(0.40 + 0.60 * grit, 1.0, max(steel, glass));
	ROUGHNESS = mix(mix(0.97, 0.30 + 0.25 * a.r, steel), 0.06, glass);
	METALLIC = steel * 0.9;
	SPECULAR = 0.03 + 0.5 * steel + 0.9 * glass;       // stone has no shine: the sky would paint it blue
	AO = mix(0.6 + 0.4 * b.r, 1.0, glass);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float g = pow(max(dot(reflect(-v, n), sun_to), 0.0), 24.0);
	EMISSION = sun_light * g * (glass * 5.0 + steel * 1.2);
	LOOK_LIGHT;
}
