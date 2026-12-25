shader_type spatial;
render_mode cull_back, depth_draw_opaque, shadows_disabled, ambient_light_disabled, fog_disabled;
// The helmet's paint and metal, seen from inside (helmet_frame.gd). It is drawn with its own fixed view, so the exo's field of view can kick without
// moving the frame, and with its depth squeezed against the eye, so it never cuts into a wall.
// Vertex colour: paint, alpha: how worn an edge is. UV: roughness, metal. UV2.x: how much sky reaches it.

uniform float view = 1.7320508;          // cotangent of half of 60 degrees
uniform float sun_seen = 1.0;            // 0 when the exo stands in shade
uniform vec3 sky_top : source_color = vec3(0.34, 0.44, 0.60);
uniform vec3 sky_side : source_color = vec3(0.86, 0.66, 0.48);
uniform vec3 sky_low : source_color = vec3(0.30, 0.25, 0.22);
uniform float sky = 0.62;
uniform float alarm = 0.0;               // the red lamp down on the console

varying vec3 obj;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x), f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	obj = VERTEX;
	mat4 p = PROJECTION_MATRIX;
	float aspect = abs(p[1][1] / p[0][0]);
	p[0][0] = sign(p[0][0]) * view / aspect;
	p[1][1] = sign(p[1][1]) * view;
	POSITION = p * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.z = mix(POSITION.w, POSITION.z, 0.06);
}

void fragment() {
	float big = noise(obj * 34.0), mid = noise(obj * 150.0), small = noise(obj * 420.0);
	// paint is gone only on the very edges, in small chips
	float n = mid * 0.55 + small * 0.45;
	float bare = smoothstep(0.80, 0.84, n * 0.55 + COLOR.a * COLOR.a * 0.48);
	float dirt = smoothstep(0.45, 0.85, big) * 0.10 + smoothstep(0.72, 0.9, small) * 0.05;
	vec3 paint = COLOR.rgb * (1.0 - dirt);
	ALBEDO = mix(paint, vec3(0.33, 0.32, 0.30), bare);
	METALLIC = mix(UV.y, 0.85, bare);
	ROUGHNESS = clamp(mix(UV.x, 0.36, bare) + dirt * 0.5, 0.08, 1.0);
	// sky light by hand: cheaper than the probe, and it is always there
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 around = up.y > 0.0 ? mix(sky_side, sky_top, up.y) : mix(sky_side, sky_low, -up.y);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * (1.0 - ROUGHNESS) * 0.6;
	EMISSION = ALBEDO * around * sky * UV2.x * (1.0 - METALLIC * 0.5) + around * rim * sky * UV2.x;
	EMISSION += (ALBEDO * 0.8 + 0.06) * vec3(1.0, 0.05, 0.02) * alarm * (0.45 + 0.55 * clamp(-NORMAL.y + 0.3, 0.0, 1.0));
}

void light() {
	float nl = max(dot(NORMAL, LIGHT), 0.0);
	float free = LIGHT_IS_DIRECTIONAL ? sun_seen : 1.0;
	vec3 c = LIGHT_COLOR / PI * ATTENUATION * free;
	DIFFUSE_LIGHT += c * nl * (1.0 - METALLIC);
	vec3 h = normalize(VIEW + LIGHT);
	float a = max(ROUGHNESS * ROUGHNESS, 0.02);
	float nh = max(dot(NORMAL, h), 0.0);
	float k = nh * nh * (a * a - 1.0) + 1.0;
	float d = a * a / (PI * k * k);
	vec3 f = mix(vec3(0.05), ALBEDO, METALLIC);
	SPECULAR_LIGHT += c * f * min(d, 12.0) * nl * 0.8;
}
