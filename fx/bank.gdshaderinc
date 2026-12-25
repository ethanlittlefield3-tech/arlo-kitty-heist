// The big clouds in the air now (fx/banks.gd). Each is a heap: thick in the middle of its foot, thinner upwards and
// outwards, as a bell curve. So how much of it lies on any way through it is one short sum, without walking along it.
uniform vec4 bank_at[8];          // the middle of its foot, how wide
uniform vec4 bank_is[8];          // how tall, what a metre of its heart takes from the light, how old (0 to 1)
uniform int banks = 0;

float bank_part(float x) {        // the bell curve summed up from the middle to x, -1 to 1
	x = clamp(x, -3.0, 3.0);
	return tanh(x * (1.1284 + 0.101 * x * x));
}

// From p along d, `far` metres of it.
float bank_way(int i, vec3 p, vec3 d, float far) {
	vec3 k = vec3(1.0 / bank_at[i].w, 1.0 / bank_is[i].x, 1.0 / bank_at[i].w);
	vec3 o = (p - bank_at[i].xyz) * k;
	vec3 v = d * k;
	float a = dot(v, v);
	float b = dot(o, v);
	float by = dot(o, o) - b * b / a;          // how close it passes the middle
	if (by > 6.5) {
		return 0.0;
	}
	float s = sqrt(a);
	return bank_is[i].y * exp(-by) * 0.8862 / s * (bank_part(s * far + b / s) - bank_part(b / s));
}

float bank_all(vec3 p, vec3 d, float far) {
	float sum = 0.0;
	for (int i = 0; i < banks; i++) {
		sum += bank_way(i, p, d, far);
	}
	return sum;
}
