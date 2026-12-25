shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
#include "res://look/light.gdshaderinc"
#include "res://fx/bank.gdshaderinc"
// The big clouds, all of them in one go over the part of the view they are in. A bell curve gives the mass, a cube of
// noise the billows, and the light comes as it does for the puffs: sun, sky, the shade of the houses, a blast inside.

uniform sampler3D billow : filter_linear, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 frame = vec4(-1.0, -1.0, 1.0, 1.0);        // the part of the view, left, bottom, right, top
uniform vec3 tone = vec3(0.352, 0.326, 0.288);
uniform vec3 sun_to = vec3(-0.82, 0.34, 0.46);
uniform vec3 sun_light = vec3(4.2, 3.0, 1.85);
uniform vec3 sky_light = vec3(0.60, 0.68, 0.86);
uniform vec3 street_light = vec3(0.42, 0.33, 0.25);
uniform sampler2D shade_map : filter_linear, repeat_disable, hint_default_black;
uniform vec4 shade_box = vec4(-200.0, -200.0, 400.0, 400.0);
uniform vec4 blast_at[3];
uniform vec4 blast_light[3];

void vertex() {
	POSITION = vec4(mix(frame.xy, frame.zw, UV * vec2(1.0, -1.0) + vec2(0.0, 1.0)), 1.0, 1.0);
}

// Round heads, big ones with smaller ones on them, as far as they can be told apart.
float heads(vec3 p, float mid) {
	return texture(billow, p * vec3(0.040, 0.052, 0.040)).r * 0.60 + (mid > 0.01 ? mix(0.5, texture(billow, p.zxy * 0.112 + 0.37).r, mid) : 0.5) * 0.40;
}

void fragment() {
	float z = max(texture(depth_tex, SCREEN_UV).r, 0.000001);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 way = v.xyz / v.w;
	float far = length(way);
	vec3 d = mat3(INV_VIEW_MATRIX) * (way / far);
	vec3 eye = CAMERA_POSITION_WORLD;
	float all = 0.0;
	vec3 light = vec3(0.0);
	for (int i = 0; i < banks; i++) {
		float much = bank_way(i, eye, d, far);
		if (much < 0.004) {
			continue;
		}
		// What is seen of a cloud is its near side: that is where the billows and the light are looked up. It is
		// taken as an upright barrel, or a cloud that lies flat would be smeared into streaks.
		vec2 off = eye.xz - bank_at[i].xz;
		float level = max(dot(d.xz, d.xz), 0.03);
		float to_axis = -dot(off, d.xz) / level;
		vec2 by = (off + d.xz * to_axis) / bank_at[i].w;
		float at = to_axis - bank_at[i].w * 0.85 * max(1.0 - 0.32 * dot(by, by), 0.0);
		at = clamp(at, min(5.0, far * 0.75), far);
		vec3 p = eye + d * at;
		// A new cloud is all heads, an old one a soft veil.
		float old = bank_is[i].z;
		float mid = (1.0 - smoothstep(60.0, 130.0, at)) * (1.0 - 0.75 * old);
		float fine = (1.0 - smoothstep(14.0, 45.0, at)) * (1.0 - old);
		vec3 drift = vec3(TIME * 0.35, -TIME * 0.7, -TIME * 0.25);
		float n = heads(p + drift, mid);
		float lee = n - heads(p + drift + sun_to * 1.6, mid);
		if (fine > 0.01) {
			n += (texture(billow, p.yzx * 0.16 + 0.71).g - 0.5) * 0.16 * fine;
		}
		// Its rim is torn into heads, its heart is whole.
		much *= exp((n - 0.50) * mix(2.6, 1.8, old)) * mix(smoothstep(0.20, 0.95, much * 0.55 + (n - 0.42) * 2.2), 0.8, old * 0.8);
		// Light: how much of the cloud lies between this place and the sun, and the open sky.
		float deep = bank_way(i, p, sun_to, 90.0);
		float top = textureLod(shade_map, (p.xz - shade_box.xy) / shade_box.zw, 0.0).r;
		float sun = smoothstep(top - 1.0, top + 3.0, p.y);
		sun *= 0.80 * exp(-deep * 1.1) + 0.20 * exp(-0.25 * deep);
		sun *= clamp(0.55 + lee * 3.6, 0.05, 1.7);                 // each head throws its own shade
		float to = max(dot(d, sun_to), 0.0);
		sun *= 0.37 + 1.1 * pow(to, 5.0) * exp(-much * 0.6);             // a thin rim against the sun glows
		float over = bank_way(i, p, vec3(0.0, 1.0, 0.0), 60.0);
		float open = 0.22 + 0.78 * exp(-0.8 * over);
		// In the shade it is still dust, not smoke: light that has been through a lot of pale dust has lost the sky's blue.
		vec3 sky = mix(sky_light, vec3(dot(sky_light, vec3(0.3, 0.6, 0.1))) * vec3(1.06, 1.0, 0.92), 0.70);
		vec3 l = sun_light * sun + sky * open * (0.22 + 0.72 * n) + street_light * 0.42 * open;
		for (int j = 0; j < 3; j++) {
			vec3 e = blast_at[j].xyz - p;
			float r = blast_at[j].w;
			float s = max(1.0 - dot(e, e) / max(r * r, 0.01), 0.0);
			l += blast_light[j].rgb * s * s;
		}
		light += l * much;
		all += much;
	}
	if (all < 0.004) {
		discard;
	}
	ALBEDO = tone * light / all;
	ALPHA = 1.0 - exp(-all);
}
