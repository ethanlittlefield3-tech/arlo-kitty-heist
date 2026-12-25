shader_type spatial;
// Paving that a wave throws up. `age` is the wave's own clock: a slab leaps as the front gets to it,
// tumbles once, lies crooked, and sinks when the street is mended.
render_mode diffuse_burley;
#include "res://look/light.gdshaderinc"

instance uniform float age = 0.0;
instance uniform float power = 1.0;
instance uniform float sink = 0.0;

varying vec3 tint;

mat3 turn(vec3 axis, float a) {
	float c = cos(a);
	float s = sin(a);
	vec3 t = axis * (1.0 - c);
	return mat3(t.x * axis + vec3(c, s * axis.z, -s * axis.y), t.y * axis + vec3(-s * axis.z, c, s * axis.x), t.z * axis + vec3(s * axis.y, -s * axis.x, c));
}

void vertex() {
	float far_ = INSTANCE_CUSTOM.x * 64.0;
	float t = age - max(far_ - 2.0, 0.0) / 27.0;
	float v = power * (2.2 + 3.0 * INSTANCE_CUSTOM.y);
	float land = v / 6.0;                                   // gravity is 12
	float air = clamp(t, 0.0, land);
	float hop = v * air - 6.0 * air * air;
	float go = land > 0.0 ? air / land : 1.0;
	vec3 axis = normalize(vec3(INSTANCE_CUSTOM.z - 0.5, 0.02, INSTANCE_CUSTOM.w - 0.5));
	// Whole turns on the way, and at rest a slab leans on its neighbour.
	float spin = go * (TAU * floor(INSTANCE_CUSTOM.y * 2.0) + 0.16 + 0.3 * INSTANCE_CUSTOM.z);
	mat3 m = turn(axis, spin);
	VERTEX = m * VERTEX;
	NORMAL = m * NORMAL;
	VERTEX.y += hop / length(MODEL_MATRIX[1].xyz) + 0.05 - sink * 0.6;
	VERTEX *= step(0.0, t);
	tint = COLOR.rgb * (0.8 + 0.4 * INSTANCE_CUSTOM.w);
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	LOOK_LIGHT;
}
