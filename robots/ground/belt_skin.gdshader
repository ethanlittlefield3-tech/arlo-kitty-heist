shader_type spatial;
// The shoes of a track: one MultiMesh for a whole belt. The graphics card lays them round the two
// sprockets, `run` metres on; the processor only says how far it has run.
// Each shoe's own number is in INSTANCE_CUSTOM.r, 0..1 round the belt. Across is x, up y, back z.
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://robots/ground/vehicle_paint.gdshaderinc"
#include "res://look/light.gdshaderinc"

uniform float bend = 0.80;             // metres from the middle of a sprocket to the shoes
uniform float straight = 4.2;          // metres between the two sprockets
instance uniform float run = 0.0;

varying flat vec3 v_code;
varying vec3 v_at;
varying vec3 v_n;

void vertex() {
	v_code = COLOR.rgb;
	float number = INSTANCE_CUSTOM.r;
	v_at = VERTEX + vec3(0.0, 0.0, number * 23.0);
	v_n = NORMAL;
	float turn = PI * bend;
	float whole = 2.0 * (straight + turn);
	float s = fract(number + run / whole) * whole;
	// Along the street from the front to the back, up round the back, forwards on top, down in front.
	vec2 at;
	float a;
	if (s < straight) {
		at = vec2(-bend, s - straight * 0.5);
		a = 0.0;
	} else if (s < straight + turn) {
		a = (s - straight) / bend;
		at = vec2(-bend * cos(a), straight * 0.5 + bend * sin(a));
	} else if (s < 2.0 * straight + turn) {
		a = PI;
		at = vec2(bend, straight * 0.5 - (s - straight - turn));
	} else {
		a = PI + (s - 2.0 * straight - turn) / bend;
		at = vec2(-bend * cos(a), -straight * 0.5 + bend * sin(a));
	}
	float k = cos(a);
	float w = sin(a);
	VERTEX = vec3(VERTEX.x, at.x + VERTEX.y * k + VERTEX.z * w, at.y + VERTEX.z * k - VERTEX.y * w);
	NORMAL = vec3(NORMAL.x, NORMAL.y * k + NORMAL.z * w, NORMAL.z * k - NORMAL.y * w);
}

void fragment() {
	Coat c = paint(v_code, stands, v_at, v_n, UV, clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.0);
	ALBEDO = c.albedo;
	METALLIC = c.metal;
	ROUGHNESS = c.rough;
	SPECULAR = 0.45;
	AO = c.ao;
	AO_LIGHT_AFFECT = 0.4;
	EMISSION = c.light;
	LOOK_LIGHT;
}
