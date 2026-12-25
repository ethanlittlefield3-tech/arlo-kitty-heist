shader_type spatial;
// Rings of light that run over whatever stands round a point: walls, street, cars, robots. It looks
// up how far away each spot of the picture is and lights those that lie on a shell round the point.
render_mode unshaded, blend_premul_alpha, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;

uniform sampler2D depths : hint_depth_texture, repeat_disable, filter_nearest;

instance uniform vec3 middle = vec3(0.0);
instance uniform float reach = 5.0;
instance uniform float gap = 1.1;         // metres from one ring to the next
instance uniform float run = 0.0;         // how far they have come; growing is outwards
instance uniform float inward = 0.0;
instance uniform float tail = 0.35;       // how much light trails behind each ring
instance uniform float power = 1.0;
instance uniform vec3 tint : source_color = vec3(1.0, 0.45, 0.12);

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depths, SCREEN_UV).x, 1.0);
	vec3 at = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float d = distance(at, middle);
	if (d > reach) {
		discard;
	}
	float f = fract((d - run) / gap);
	f = mix(f, 1.0 - f, inward);
	// A sharp front with a soft tail behind it.
	float line = pow(f, 22.0) * 2.4 + pow(f, 5.0) * tail;
	float fade = pow(1.0 - d / reach, 1.6) * smoothstep(0.12, 0.5, d);
	float much = line * fade * power;
	// Laid over the wall, not only added to it: orange light on blue shade would come out pink.
	ALBEDO = tint * much * 3.0;
	ALPHA = clamp(much * 0.9, 0.0, 0.85);
	PREMUL_ALPHA_FACTOR = 1.0;
}
