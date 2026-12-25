shader_type spatial;
// A burning line that always turns its flat side to the camera: turret rounds and the aiming laser.
// The node's Z axis is the line; its length is the scale of Z. x of the quad is across, z along.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, skip_vertex_transform;

uniform vec3 heart : source_color = vec3(1.0, 0.78, 0.55);
uniform vec3 edge : source_color = vec3(1.0, 0.13, 0.04);
uniform float width = 0.16;          // metres
uniform float least = 0.0022;        // never thinner than this share of the distance, so it shows far away
uniform float power = 5.0;
uniform float tail = 1.0;            // 1: fades towards the back (a round), 0: even (a laser)
instance uniform float level = 1.0;

// A round the player sent back is his: his own warm white, not the red of danger.
const vec3 HIS = vec3(1.0, 0.45, 0.14);

varying float v_along;
varying flat float v_his;

void vertex() {
	vec3 axis = MODEL_MATRIX[2].xyz;
	vec3 at = MODEL_MATRIX[3].xyz + axis * VERTEX.z;
	vec3 look = CAMERA_POSITION_WORLD - at;
	vec3 side = normalize(cross(axis, look));
	at += side * VERTEX.x * max(width, length(look) * least);
	v_along = 0.5 - VERTEX.z;
	v_his = INSTANCE_CUSTOM.x;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float core = smoothstep(0.45, 0.95, across);
	float halo = across * across;
	float along = mix(1.0, smoothstep(0.0, 0.75, v_along) * smoothstep(1.0, 0.93, v_along), tail);
	vec3 rim = mix(edge, HIS, v_his);
	vec3 mid = mix(heart, vec3(1.0, 0.9, 0.72), v_his);
	ALBEDO = (rim * halo * 0.6 + mid * core) * power * (1.0 + v_his * 0.6) * level * along;
}
