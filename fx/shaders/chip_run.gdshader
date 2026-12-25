shader_type particles;
render_mode keep_data, disable_velocity;
// Chips: hand-sized pieces of concrete, brick, glass and steel that fly, tumble, bounce once or twice and lie still.

vec4 turn(vec4 q, vec3 w, float dt) {
	float a = length(w) * dt * 0.5;
	vec3 n = w / max(length(w), 0.0001);
	vec4 d = vec4(n * sin(a), cos(a));
	return normalize(vec4(d.w * q.xyz + q.w * d.xyz + cross(d.xyz, q.xyz), d.w * q.w - dot(d.xyz, q.xyz)));
}

void start() {
	USERDATA1 = vec4(TRANSFORM[0].xyz, -floor(COLOR.a) * 0.001);   // size on its three sides | age
	USERDATA2 = vec4(TRANSFORM[1].xyz, fract(COLOR.a) * 2.0);      // seconds, bounce, floor | what it is
	USERDATA3 = vec4(TRANSFORM[2].xyz, 0.0);       // spin
	USERDATA4 = normalize(CUSTOM - 0.5 + 0.0001);  // how it is turned
	TRANSFORM[0] = vec4(0.0001, 0.0, 0.0, 0.0);
	TRANSFORM[1] = vec4(0.0, 0.0001, 0.0, 0.0);
	TRANSFORM[2] = vec4(0.0, 0.0, 0.0001, 0.0);
}

void process() {
	USERDATA1.w += DELTA;
	float t = USERDATA1.w / USERDATA2.x;
	if (t >= 1.0) {
		ACTIVE = false;
	} else {
		float rest = USERDATA2.z + min(USERDATA1.x, min(USERDATA1.y, USERDATA1.z)) * 0.5;
		float left = min(DELTA, USERDATA1.w);
		float step_ = max(0.034, left / 48.0);
		for (int i = 0; i < 48 && left > 0.0001; i++) {
			float d = min(left, step_);
			left -= d;
			VELOCITY.y -= 14.0 * d;
			VELOCITY *= exp(-0.25 * d);
			TRANSFORM[3].xyz += VELOCITY * d;
			if (TRANSFORM[3].y <= rest && VELOCITY.y < 0.0) {
				TRANSFORM[3].y = rest;
				if (VELOCITY.y < -1.2) {
					VELOCITY = vec3(VELOCITY.x * 0.62, -VELOCITY.y * USERDATA2.y, VELOCITY.z * 0.62);
					USERDATA3.xyz = USERDATA3.zxy * 0.7;
				} else {
					VELOCITY = VELOCITY * vec3(max(1.0 - d * 7.0, 0.0), 0.0, max(1.0 - d * 7.0, 0.0));
					USERDATA3.xyz *= max(1.0 - d * 9.0, 0.0);
				}
			}
			USERDATA4 = turn(USERDATA4, USERDATA3.xyz, d);
		}
		vec4 q = USERDATA4;
		mat3 m = mat3(
			vec3(1.0 - 2.0 * (q.y * q.y + q.z * q.z), 2.0 * (q.x * q.y + q.z * q.w), 2.0 * (q.x * q.z - q.y * q.w)),
			vec3(2.0 * (q.x * q.y - q.z * q.w), 1.0 - 2.0 * (q.x * q.x + q.z * q.z), 2.0 * (q.y * q.z + q.x * q.w)),
			vec3(2.0 * (q.x * q.z + q.y * q.w), 2.0 * (q.y * q.z - q.x * q.w), 1.0 - 2.0 * (q.x * q.x + q.y * q.y)));
		vec3 s = USERDATA1.xyz * (1.0 - smoothstep(0.85, 1.0, t));
		TRANSFORM[0] = vec4(m[0] * s.x, 0.0);
		TRANSFORM[1] = vec4(m[1] * s.y, 0.0);
		TRANSFORM[2] = vec4(m[2] * s.z, 0.0);
		CUSTOM = vec4(USERDATA2.w, t, 0.0, 0.0);
		COLOR.a = 1.0;
	}
}
