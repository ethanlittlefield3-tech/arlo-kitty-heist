shader_type spatial;
// One material for a whole vehicle, so each moving piece is one draw call. See vehicle_paint.gdshaderinc.
// Wheels, rollers and shafts are turned here, round their own x: `turn` radians, so nothing moves in the
// scene and a MultiMesh of six wheels costs one number.
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://robots/ground/vehicle_paint.gdshaderinc"
#include "res://look/light.gdshaderinc"

instance uniform float turn = 0.0;
instance uniform float even = 0.0;     // 1: it turns, so it is as dirty all round
instance uniform float swell = 0.0;    // 0 .. 1: something inside wants out
uniform vec4 swells = vec4(0.0);       // metres it can grow, height and place along of its middle, half its length

varying flat vec3 v_code;
varying float v_high;
varying vec3 v_at;
varying vec3 v_n;
varying float v_middle;

void vertex() {
	v_code = COLOR.rgb;
	v_high = stands + VERTEX.y * (1.0 - even);
	v_at = VERTEX;
	v_n = NORMAL;
	v_middle = 1.0;
	if (swell > 0.0) {
		// Most in its middle, nothing at its floor and at its two ends, which are frames.
		float along = clamp((VERTEX.z - swells.z) / swells.w, -1.0, 1.0);
		float most = (1.0 - along * along) * smoothstep(-0.9, 0.3, (VERTEX.y - swells.y) / max(swells.y, 0.1));
		v_middle = most;
		float throb = 1.0 + 0.35 * swell * sin(TIME * (6.0 + 22.0 * swell) + VERTEX.z * 2.3 + VERTEX.y * 1.7);
		VERTEX.xy += normalize(vec2(VERTEX.x, max(VERTEX.y - swells.y, 0.0) + 0.001)) * (swell * swells.x * most * throb);
	}
	float k = cos(turn);
	float w = sin(turn);
	VERTEX = vec3(VERTEX.x, VERTEX.y * k - VERTEX.z * w, VERTEX.y * w + VERTEX.z * k);
	NORMAL = vec3(NORMAL.x, NORMAL.y * k - NORMAL.z * w, NORMAL.y * w + NORMAL.z * k);
}

void fragment() {
	Coat c = paint(v_code, v_high, v_at, v_n, UV, clamp(dot(NORMAL, VIEW), 0.0, 1.0), v_middle);
	ALBEDO = c.albedo;
	METALLIC = c.metal;
	ROUGHNESS = c.rough;
	SPECULAR = 0.45;
	AO = c.ao;
	AO_LIGHT_AFFECT = 0.4;
	EMISSION = c.light;
	LOOK_LIGHT;
}
