shader_type spatial;
render_mode cull_disabled;
// A chip: rough stone, or bare steel, or glass that flashes when it turns into the sun.

uniform vec3 sun_to = vec3(-0.82, 0.34, 0.46);
uniform vec3 sun_light = vec3(4.2, 3.0, 1.85);
varying flat float kind;       // 0 stone, 0.5 steel, 1 glass

void vertex() {
	kind = INSTANCE_CUSTOM.x;
	COLOR = COLOR * vec4(vec3(0.82 + 0.36 * fract(float(INSTANCE_ID) * 0.618)), 1.0);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	float steel = step(0.25, kind) * step(kind, 0.75);
	float glass = step(0.75, kind);
	ROUGHNESS = mix(mix(0.95, 0.38, steel), 0.06, glass);
	METALLIC = steel * 0.9;
	SPECULAR = mix(0.35, 0.9, glass);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float g = pow(max(dot(reflect(-v, n), sun_to), 0.0), 24.0);
	EMISSION = sun_light * g * (glass * 5.0 + steel * 1.2);
}
