// What is simulated. Lengths are in cells of a grid 128 wide, time in frames of the sheet.
struct Jet { float x, y, z, dx, dy, dz, v, r, tau, heat; };

struct Stage {
	Sim s; Render rd; FILE* out; vector<float> img; std::mt19937 rng; float K; double t0 = omp_get_wtime(); int sub_max = 5;
	Stage(int a, int b, int c, int r, const std::string& path, int seed) : s(a, b, c, r), rd(s.fx, s.fy, s.fz), out(fopen(path.c_str(), "wb")), img(size_t(s.fx) * s.fy * 8), rng(seed), K(a / 128.f) {}
	~Stage() { if (out) fclose(out); }
	float rnd(float a = 0, float b = 1) { return a + (b - a) * (rng() & 0xffffff) / float(0x1000000); }
	// move the air in a ball towards a velocity
	void drive(float x, float y, float z, float r, float vx, float vy, float vz, float w) {
		x *= K; y *= K; z *= K; r *= K; vx *= K; vy *= K; vz *= K;
		auto one = [&](vector<float>& A, int X, int Y, int Z, float ox, float oy, float oz, float v) {
			int k0 = max(0, int(z - r - 1)), k1 = min(Z, int(z + r + 2)), j0 = max(0, int(y - r - 1)), j1 = min(Y, int(y + r + 2)), i0 = max(0, int(x - r - 1)), i1 = min(X, int(x + r + 2));
			#pragma omp parallel for
			for (int k = k0; k < k1; k++) for (int j = j0; j < j1; j++) for (int i = i0; i < i1; i++) { float dx = i + ox - x, dy = j + oy - y, dz = k + oz - z, d = sqrtf(dx * dx + dy * dy + dz * dz) / r; float q = w * smooth(1.f, 0.55f, d); float& u = A[(size_t(k) * Y + j) * X + i]; u += (v - u) * q; }
		};
		one(s.U, s.nx + 1, s.ny, s.nz, 0, 0.5f, 0.5f, vx); one(s.V, s.nx, s.ny + 1, s.nz, 0.5f, 0, 0.5f, vy); one(s.W, s.nx, s.ny, s.nz + 1, 0.5f, 0.5f, 0, vz);
	}
	// fill a lumpy ball with dust (and heat)
	void puff(float x, float y, float z, float r, float dens, float heat, float lump, float seed, float sx = 1, float sy = 1, float sz = 1) {
		x *= K; y *= K; z *= K; r *= K; float R = r * 1.5f, iR = 1.f / s.R; float f = 1 / (40.f * K);
		int k0 = max(0, int((z - R * sz) * s.R)), k1 = min(s.fz, int((z + R * sz) * s.R) + 1), j0 = max(0, int((y - R * sy) * s.R)), j1 = min(s.fy, int((y + R * sy) * s.R) + 1), i0 = max(0, int((x - R * sx) * s.R)), i1 = min(s.fx, int((x + R * sx) * s.R) + 1);
		#pragma omp parallel for
		for (int k = k0; k < k1; k++) for (int j = j0; j < j1; j++) for (int i = i0; i < i1; i++) {
			float X = (i + 0.5f) * iR, Y = (j + 0.5f) * iR, Z = (k + 0.5f) * iR, dx = (X - x) / sx, dy = (Y - y) / sy, dz = (Z - z) / sz, d = sqrtf(dx * dx + dy * dy + dz * dz) / r;
			d += lump * FBM.s(X * f + seed, Y * f + seed * 0.7f, Z * f - seed); float a = smooth(1.0f, 0.82f, d); if (a <= 0) continue; size_t n = (size_t(k) * s.fy + j) * s.fx + i; s.D[n] = max(s.D[n], dens * a); if (heat > 0) s.H[n] = max(s.H[n], heat * a); }
	}
	void swell(float x, float y, float z, float r, float amount) {   // air made out of nothing: an expansion
		x *= K; y *= K; z *= K; r *= K;
		#pragma omp parallel for
		for (int k = 0; k < s.nz; k++) for (int j = 0; j < s.ny; j++) for (int i = 0; i < s.nx; i++) { float dx = i + 0.5f - x, dy = j + 0.5f - y, dz = k + 0.5f - z; s.DIV[s.ci(i, j, k)] += amount * smooth(1.f, 0.5f, sqrtf(dx * dx + dy * dy + dz * dz) / r); }
	}
	void step(float dt, float gust, float gust_len, bool heat, const std::function<void(int, int, int, float*)>& more) {
		float K = this->K, f1 = 1 / (gust_len * 4 * K), f2 = 1 / (gust_len * 1.7f * K), t = s.time * 0.021f;
		s.vorticity(dt);
		s.push(dt, [&](int i, int j, int k, float* a) {
			a[0] = a[1] = a[2] = 0; float d = s.dens(i, j, k); float g = gust * K * sat(d * 3 + 0.05f);
			if (g > 0) { alignas(16) float u[4], v[4]; _mm_store_ps(u, CURL.v4(i * f1 + t, j * f1 - t, k * f1)); _mm_store_ps(v, CURL.v4(i * f2, j * f2 + t * 2, k * f2 - t)); for (int c = 0; c < 3; c++) a[c] = g * (u[c] + 0.6f * v[c]); }
			more(i, j, k, a); });
		s.project(); s.advect_stuff(dt, heat); s.advect_velocity(dt); s.time += dt; std::fill(s.DIV.begin(), s.DIV.end(), 0.f);
	}
	int substeps() { return min(sub_max, max(1, int(ceilf(s.vmax / (7.f * K))))); }
	void shoot(const Look& lk, float age, int f, int total) {
		rd.take(s, lk, age); rd.light(lk); std::fill(img.begin(), img.end(), 0.f); rd.view(lk, img.data(), rd.X); fwrite(img.data(), 4, img.size(), out);
		if (f % 8 == 0) { fprintf(stderr, "%d/%d  %.0fs  fastest %.1f\n", f, total, omp_get_wtime() - t0, s.vmax); }
	}
	void reset_detail(float age) { const float per = 14; static int la = -1, lb = -1; int a = int(floorf(age / per)), b = int(floorf(age / per + 0.5f)); if (a != la) { s.reset(0); la = a; } if (b != lb) { s.reset(1); lb = b; } }
};

static vector<Jet> burst(Stage& g, int n, float cx, float cy, float cz, float reach0, float reach1, float r0, float r1, float up, float flat) {
	vector<Jet> v;
	for (int i = 0; i < n; i++) {   // even directions, then shaken
		float u = 1 - 2 * (i + 0.5f) / n, a = 2.39996f * i + g.rnd(-0.5f, 0.5f), q = sqrtf(1 - u * u); float dx = q * cosf(a) + g.rnd(-.25f, .25f), dy = u + g.rnd(-.25f, .25f) + up, dz = q * sinf(a) + g.rnd(-.25f, .25f); float l = 1 / sqrtf(dx * dx + dy * dy + dz * dz);
		Jet j; j.dx = dx * l; j.dy = dy * l; j.dz = dz * l * flat; j.tau = g.rnd(1.4f, 2.6f); float e = g.rnd(); j.v = mix(reach0, reach1, e * e * 0.6f + e * 0.4f) / j.tau; j.r = mix(r1, r0, e * 0.8f) * g.rnd(0.85f, 1.15f); j.x = cx + j.dx * 3; j.y = cy + j.dy * 3; j.z = cz + j.dz * 3; j.heat = g.rnd(0.62f, 1.f); v.push_back(j);
	}
	return v;
}

static void run_scene(const std::string& name, const std::string& path, int n, int seed, std::map<std::string, float>& o) {
	auto opt = [&](const char* k, float d) { auto i = o.find(k); return i == o.end() ? d : i->second; };
	int frames = int(opt("frames", 64)); Look lk;
	lk.sigma = opt("sigma", 0.32f) * 128 / n; lk.light = opt("light", 0.20f) * 128 / n; lk.soft = opt("soft", 0.07f) * 128 / n; lk.erode = opt("erode", 0.5f); lk.freq = opt("freq", 1 / 34.f);
	int z = n * 5 / 8;

	if (name == "dust_burst") {
		Stage g(n, n, z, 2, path, seed); Sim& s = g.s; float cx = 64, cy = 61, cz = 40; s.fine_noise = opt("fine", 0.55f);
		vector<Jet> jets = burst(g, 30, cx, cy, cz, opt("near", 12), opt("far", 40), 4.2f, 9.5f, 0.12f, 0.72f);
		g.puff(cx, cy, cz, 11, 1, 0, 1.2f, 0.3f);
		for (int f = 0; f < frames; f++) {
			int sub = f < 3 ? 5 : g.substeps(); float dt = 1.f / sub;
			for (int q = 0; q < sub; q++) {
				float t = s.time; g.reset_detail(t);
				if (t < 5) for (auto& j : jets) { float e = expf(-t / j.tau), p = j.v * j.tau * (1 - e); if (t > j.tau * 2.4f) continue; float x = j.x + j.dx * p, y = j.y + j.dy * p, zz = j.z + j.dz * p, r = j.r * (0.75f + 0.12f * t); g.puff(x, y, zz, r, 1, 0, 1.0f, j.heat * 7); g.drive(x, y, zz, r * 1.15f, j.dx * j.v * e, j.dy * j.v * e, j.dz * j.v * e, 0.85f); }
				if (t < 3) g.swell(cx, cy, cz, 15, 0.55f * (1 - t / 3)); if (t > 2 && t < 40) { float a = opt("grow", 0.018f) * (1 - t / 40);
					#pragma omp parallel for
					for (int k = 0; k < s.nz; k++) for (int j = 0; j < s.ny; j++) for (int i = 0; i < s.nx; i++) s.DIV[s.ci(i, j, k)] += a * sat(s.dens(i, j, k) * 2); }
				s.confine = mix(opt("confine", 0.30f), 0.14f, smooth(2, 26, t)); s.drag = mix(0.10f, 0.05f, smooth(4, 30, t));
				float gust = mix(opt("gust", 0.9f), 0.10f, smooth(1, 16, t)); g.step(dt, gust, 11, false, [&](int i, int j, int k, float* a) { a[1] += 0.004f * g.K * s.dens(i, j, k); });
				float fade = expf(-dt * mix(0.f, opt("fade", 0.013f), smooth(14, 60, t))), cut = dt * mix(0.f, opt("wear", 0.0016f), smooth(18, 60, t)); s.fine([&](float, float, float, float& d, float&) { d = max(0.f, d * fade - cut); });
			}
			Look l = lk; float a = f / float(frames - 1); l.lo = 0.04f; l.hi = mix(0.95f, 0.80f, a); l.erode = lk.erode * mix(1.f, 0.35f, smooth(0.25f, 0.8f, a)); l.haze = mix(0.14f, 0.05f, smooth(0.2f, 0.9f, a)); l.hole = opt("hole", 0.72f) * smooth(0.28f, 1.12f, a); l.sigma = lk.sigma * mix(1.f, 0.26f, smooth(0.18f, 0.95f, a)) * (1 - smooth(0.80f, 1.0f, a)); g.shoot(l, s.time, f, frames);
		}
	} else if (name == "fireball") {
		Stage g(n, n, z, 2, path, seed); Sim& s = g.s; float cx = 64, cy = 50, cz = 40; s.fine_noise = opt("fine", 0.6f);
		vector<Jet> jets = burst(g, 34, cx, cy, cz, opt("near", 12), opt("far", 45), 3.8f, 10.5f, 0.18f, 0.70f);
		g.puff(cx, cy, cz, 13, 1, 1, 1.2f, 0.3f);
		for (int f = 0; f < frames; f++) {
			int sub = f < 3 ? 5 : g.substeps(); float dt = 1.f / sub;
			for (int q = 0; q < sub; q++) {
				float t = s.time; g.reset_detail(t);
				if (t < 5) for (auto& j : jets) { float e = expf(-t / j.tau), p = j.v * j.tau * (1 - e); if (t > j.tau * 2.2f) continue; float x = j.x + j.dx * p, y = j.y + j.dy * p, zz = j.z + j.dz * p, r = j.r * (0.75f + 0.13f * t); g.puff(x, y, zz, r, 1, j.heat, 1.0f, j.heat * 7); g.drive(x, y, zz, r * 1.15f, j.dx * j.v * e, j.dy * j.v * e, j.dz * j.v * e, 0.85f); }
				if (t < 4) g.swell(cx, cy, cz, 17, 0.6f * (1 - t / 4));
				if (t > 1.5f && t < 30) { float a = opt("grow", 0.030f) * (1 - t / 30);
					#pragma omp parallel for
					for (int k = 0; k < s.nz; k++) for (int j = 0; j < s.ny; j++) for (int i = 0; i < s.nx; i++) s.DIV[s.ci(i, j, k)] += a * (0.3f * sat(s.dens(i, j, k) * 2) + s.heat(i, j, k)); }
				s.confine = mix(opt("confine", 0.32f), 0.14f, smooth(4, 34, t)); s.drag = mix(0.10f, 0.045f, smooth(4, 30, t));
				float gust = mix(opt("gust", 1.0f), 0.12f, smooth(2, 22, t)), lift = opt("lift", 0.10f); g.step(dt, gust, 11, true, [&](int i, int j, int k, float* a) { a[1] += g.K * (lift * s.heat(i, j, k) + 0.006f * s.dens(i, j, k)); });
				float fade = expf(-dt * mix(0.f, opt("fade", 0.014f), smooth(20, 60, t))), cut = dt * mix(0.f, opt("wear", 0.0017f), smooth(24, 60, t)), c0 = opt("cool", 0.022f), c1 = opt("cool2", 0.030f), ff = 1 / (46.f * g.K);
				s.fine([&](float x, float y, float zz, float& d, float& h) { d = max(0.f, d * fade - cut); if (h > 0) { float v = 1 + 0.9f * FBM.s(x * ff, y * ff - t * 0.004f, zz * ff); h = max(0.f, h - dt * v * (c0 + c1 * h * h) * (1 + 2.2f * (1 - sat(d)))); } });
			}
			Look l = lk; float a = f / float(frames - 1); l.lo = 0.04f; l.hi = mix(0.9f, 0.8f, a); l.erode = lk.erode * mix(1.f, 0.35f, smooth(0.40f, 0.85f, a)); l.haze = mix(0.14f, 0.05f, smooth(0.3f, 0.9f, a)); l.hole = opt("hole", 0.72f) * smooth(0.40f, 1.12f, a); l.sigma = lk.sigma * mix(1.f, 0.28f, smooth(0.36f, 0.97f, a)) * (1 - smooth(0.80f, 1.0f, a)); l.flame = 0.25f * lk.sigma; g.shoot(l, s.time, f, frames);
		}
	} else if (name == "smoke_loop" || name == "flame_loop" || name == "dust_wall") {
		bool flame = name == "flame_loop", wall = name == "dust_wall"; int ny = wall ? n * 5 / 8 : flame ? n * 3 / 2 : n, nzz = flame ? n / 2 : z; int nxx = n; int fold = int(opt("fold", 2)); lk.sigma *= 2.f / fold; lk.light *= 2.f / fold; lk.soft *= 2.f / fold; Stage g(nxx, ny, nzz, fold, path, seed); Sim& s = g.s; s.fine_noise = opt("fine", flame ? 0.5f : 0.22f); g.sub_max = 3; s.floor_ = wall; float cz = nzz * 64.f / n;
		int warm = int(opt("warm", flame ? 30 : wall ? 40 : 44)); size_t V = g.rd.d.size(); vector<uint8_t> keep(V * frames * 2 * (flame ? 2 : 1));
		for (int f = 0; f < warm + 2 * frames; f++) {
			int sub = max(flame ? 2 : 1, g.substeps()); float dt = 1.f / sub;
			for (int q = 0; q < sub; q++) {
				float t = s.time; g.reset_detail(t);
				if (flame) {
					// four burning patches that wander and swell; the gas speeds up as it rises and is pulled in towards the middle
					const int patches = 6; float low = opt("low", 8), wide = opt("wide", 5.2f);
					for (int i = 0; i < patches; i++) { float u = i - (patches - 1) * 0.5f, w = 1 + opt("pulse", 0.8f) * FBM.s(0.37f * i, t * 0.026f, 0.5f), x = 64 + u * wide + 5 * FBM.s(t * 0.017f, 0.2f * i, 0.1f), zz = cz + 9 * FBM.s(0.7f, t * 0.015f, 0.21f * i), y = low + 2 * FBM.s(0.33f * i, 0.2f, t * 0.02f), r = 7.0f * max(0.35f, w) * (1 - 0.06f * u * u); g.puff(x, y, zz, r, 1, 1, 1.6f, t * 0.035f + i * 0.31f, 1, 0.55f, 1); g.drive(x, y, zz, r, 0, opt("rise", 1.7f), 0, 0.25f); }
					s.confine = opt("confine", 0.20f); s.drag = 0.02f; float lift = opt("lift", 0.62f);
					g.step(dt, opt("gust", 0.55f), 10, true, [&](int i, int j, int k, float* a) { float h = s.heat(i, j, k), x = (i + 0.5f) / g.K - 64, zz = (k + 0.5f) / g.K - cz, y = (j + 0.5f) / g.K; a[1] += g.K * lift * h; a[0] -= g.K * opt("pinch", 0.010f) * x * smooth(6, 50, y) * sat(h * 3); a[2] -= g.K * 0.012f * zz * sat(h * 2); });
					float c0 = opt("cool", 0.016f), c1 = opt("cool2", 0.035f), ff = 1 / (34.f * g.K); s.fine([&](float x, float y, float zz, float& d, float& h) { float v = 1 + 1.3f * FBM.s(x * ff, (y - t * 3.0f * g.K) * ff, zz * ff); h = max(0.f, h - dt * v * (c0 + c1 * h * h) * (1 + 1.6f * sat(y / (170 * g.K)) + 1.2f * (1 - sat(d * 1.3f)))); d = min(d, sat(h * 1.5f)); });
				} else if (wall) {
					// the front of a heavy cloud coming at the viewer (+z), seen by somebody backing away at the same speed: new dust is
					// pushed in low at the back, runs forward along the street, climbs up the front and falls back over the top
					for (int i = 0; i < 9; i++) { float u = (i - 4) / 4.f, x = 64 + u * 41 + 7 * FBM.s(t * 0.010f, 0.17f * i, 0.3f), h = (19 - 9 * u * u) * (1 + 0.8f * FBM.s(0.3f, t * 0.013f, 0.23f * i)), zz = 14 + 6 * FBM.s(0.2f * i, 0.5f, t * 0.011f), r = (14.5f - 5 * u * u) * (1 + 0.6f * FBM.s(t * 0.017f, 0.4f, 0.31f * i)); g.puff(x, h, zz, r, 1, 0, 1.2f, t * 0.010f + i * 0.21f); g.drive(x, h, zz, r, 0, 0.9f, 2.0f, 0.35f); g.swell(x, h, zz, r, 0.07f * max(0.f, 0.6f + 1.4f * FBM.s(t * 0.02f, 0.29f * i, 0.77f))); }
					s.confine = opt("confine", 0.12f); s.drag = 0.04f; float spin = opt("spin", 0.0042f);
					g.step(dt, opt("gust", 0.20f), opt("glen", 17), false, [&](int i, int j, int k, float* a) { float d = s.dens(i, j, k), y = (j + 0.5f) / g.K, zz = (k + 0.5f) / g.K, dy = y - 32, dz = zz - 42, q = smooth(46, 14, sqrtf(dy * dy + dz * dz)) * (0.2f + d); a[2] += g.K * (-dy * spin * q - 0.05f * smooth(56, 74, zz)); a[1] += g.K * (dz * spin * 1.2f * q - 0.030f * smooth(46, 72, y)); });
					float kk = g.K, wear = opt("wear", 0.045f), h1 = 1 / 120.f, h2 = 1 / 50.f; s.fine([&](float x, float y, float zz, float& d, float&) { x = (x / kk - 64) / 61; y /= kk; zz /= kk; float r = sqrtf(x * x * (0.55f + 0.45f * x * x) + (y / 68) * (y / 68) + max(0.f, zz - 36) * max(0.f, zz - 36) / (34 * 34)) + 0.42f * FBM.s(x * 0.55f, y * h1 - t * 0.004f, zz * h1 + t * 0.003f) + 0.16f * FBM.s(x * 1.3f, y * h2 - t * 0.006f, zz * h2), q = smooth(0.60f, 1.02f, r); d = max(0.f, d * expf(-dt * (0.003f + 0.12f * q)) - dt * wear * q); });
				} else {
					// a puff that rolls in place, as a rising one looks to somebody rising with it: up through the middle, out at the
					// top, down the sides; new smoke comes in low, the outside wears away along a lumpy, moving edge
					float cx = 64, cy = 60, low = opt("low", 12), lump = opt("lump", 17); for (int i = 0; i < 5; i++) { float a = t * 0.040f + i * 1.2566f, r = 9 + 8 * FBM.s(t * 0.006f, 0.27f * i, 0.4f), x = cx + r * cosf(a), y = cy - low + 13 * FBM.s(0.21f * i, t * 0.008f, 0.8f), zz = cz + r * sinf(a) * 0.75f, pulse = 0.5f + 1.3f * FBM.s(t * 0.015f, 0.31f * i, 0.13f); g.puff(x, y, zz, 9.5f, 1, 0, 1.2f, t * 0.006f + i * 0.37f); g.swell(x, y, zz, 13, opt("well", 0.075f) * max(0.f, pulse)); }
					s.confine = opt("confine", 0.14f); s.drag = 0.05f; float roll = opt("roll", 0.050f), sway = 7 * sinf(t * 0.05f);
					g.step(dt, opt("gust", 0.13f), opt("glen", 19), false, [&](int i, int j, int k, float* a) { float d = s.dens(i, j, k), x = (i + 0.5f) / g.K - cx - sway, y = (j + 0.5f) / g.K - cy, zz = (k + 0.5f) / g.K - cz, q = sqrtf(x * x + zz * zz * 1.5f); a[1] += g.K * roll * (exp(-q * q / 300) - 0.42f * exp(-(q - 36) * (q - 36) / 160)) * smooth(52, 30, fabsf(y)) * (0.25f + d); });
					float kk = g.K, wear = opt("wear", 0.045f), h1 = 1 / 150.f, h2 = 1 / 62.f; s.fine([&](float x, float y, float zz, float& d, float&) { x = x / kk - cx; y = y / kk - cy; zz = zz / kk - cz; float r = sqrtf(x * x + y * y + zz * zz * 1.7f) - 3 + lump * FBM.s(x * h1 + t * 0.005f, y * h1 - t * 0.006f, zz * h1 + t * 0.003f) + 10 * FBM.s(x * h2, y * h2 - t * 0.006f, zz * h2 + t * 0.004f), q = smooth(30, 58, r); d = max(0.f, d * expf(-dt * (0.004f + 0.13f * q)) - dt * wear * q); });
				}
			}
			if (f >= warm) { Look l = lk; if (flame) { l.erode *= opt("er", 0.55f); l.lo = 0.03f; l.hi = 0.7f; } g.rd.take(s, l, s.time); size_t b = size_t(f - warm) * V * (flame ? 2 : 1); const float *d = g.rd.d.data(), *h = g.rd.h.data();
				#pragma omp parallel for
				for (size_t i = 0; i < V; i++) { keep[b + i] = uint8_t(d[i] * 255 + 0.5f); if (flame) keep[b + V + i] = uint8_t(sat(h[i]) * 255 + 0.5f); } }
			if (f % 16 == 0) fprintf(stderr, "sim %d/%d  %.0fs  fastest %.1f\n", f, warm + 2 * frames, omp_get_wtime() - g.t0, s.vmax);
		}
		Look l = lk; if (flame) { l.flame = opt("thick", 0.10f) * 128 / n * 2 / fold; l.sigma *= opt("soot", 0.10f); }
		for (int f = 0; f < frames; f++) {   // frame f = the second half fading into the first, so the last frame leads into frame 0
			float w = f / float(frames); w = w * w * (3 - 2 * w); float b = 4 * w * (1 - w); size_t st = V * (flame ? 2 : 1); const uint8_t *A = &keep[size_t(f) * st], *B = &keep[size_t(f + frames) * st];
			#pragma omp parallel for
			for (size_t i = 0; i < V; i++) { float v = (w * A[i] + (1 - w) * B[i]) / 255.f; g.rd.d[i] = sat((v - 0.22f * b) / (1 - 0.44f * b)); if (flame) { v = (w * A[V + i] + (1 - w) * B[V + i]) / 255.f; g.rd.h[i] = sat((v - 0.15f * b) / (1 - 0.30f * b)); } else g.rd.h[i] = 0; }
			g.rd.light(l); std::fill(g.img.begin(), g.img.end(), 0.f); g.rd.view(l, g.img.data(), g.rd.X); fwrite(g.img.data(), 4, g.img.size(), g.out); if (f % 16 == 0) fprintf(stderr, "bake %d/%d %.0fs\n", f, frames, omp_get_wtime() - g.t0);
		}
	}
	else if (name == "splash") {   // drops, not gas: a crown thrown up by something heavy, a jet out of the middle, spray
		int X = n * 2, Y = n * 2, Z = n * 5 / 4; Render rd(X, Y, Z); float K = X / 128.f; FILE* out = fopen(path.c_str(), "wb"); vector<float> img(size_t(X) * Y * 8); std::mt19937 rng(seed); auto rnd = [&](float a, float b) { return a + (b - a) * (rng() & 0xffffff) / float(0x1000000); };
		struct Drop { float x, y, z, vx, vy, vz, r, born, drag, w; }; vector<Drop> D; float cz = Z / K / 2, floor_y = 7, grav = opt("grav", 0.235f);
		float fing[64]; { for (auto& f : fing) f = rnd(0, 1); } auto fringe = [&](float a) { float t = a / 6.2831853f * 13; int i = int(floorf(t)); float f = t - i; f = f * f * (3 - 2 * f); return mix(fing[(i % 13 + 13) % 13], fing[((i + 1) % 13 + 13) % 13], f); };
		int strands = int(opt("strands", 620)), spray = int(opt("spray", 20000)), jet = int(opt("jet", 7000)); const float go = opt("go", 1.05f); grav *= go * go;   // go: how fast it all happens
		auto add = [&](float a, float r0, float o, float up, float born, float r, float drag, float w) { D.push_back({64 + cosf(a) * r0, floor_y, cz + sinf(a) * r0 * 0.8f, go * (cosf(a) * o), go * up, go * (sinf(a) * o * 0.8f), r, born, drag, w}); };
		for (int i = 0; i < strands; i++) {   // the crown is made of strands: each is thrown as one, stretches into a thread and tears into beads
			float a = rnd(0, 6.2831853f), b = rnd(0, 1), f = powf(fringe(a), 1.4f), born = 4.2f * b * b, pw = rnd(0.72f, 1.10f) * (1 - 0.55f * b), up = (2.4f + 4.3f * f) * pw, o = (0.75f + 1.15f * rnd(0.6f, 1.2f) * (0.5f + 0.6f * f)) * (1 - 0.30f * b), sp = rnd(0.12f, 0.50f), th = rnd(0.34f, 0.62f), cl = rnd(0.010f, 0.05f); int c = 90 + int(70 * f);
			for (int q = 0; q < c; q++) { float s = q / float(c), bead = 0.75f + 0.45f * sinf(s * rnd(24, 25) + i); add(a + rnd(-cl, cl) * (0.4f + s), 10 + 6 * b, o * (1 - 0.20f * s) + rnd(-.03f, .03f), up * (1 - sp * s) + rnd(-.04f, .04f), born + 0.8f * s, th * bead * (1.25f - 0.5f * s), 0.006f, 1); } }
		for (int i = 0; i < spray; i++) { float a = rnd(0, 6.2831853f), e = rnd(0, 1), f = powf(fringe(a), 1.4f); add(a + rnd(-.1f, .1f), 11, rnd(0.3f, 2.9f) * (0.45f + 0.75f * f), rnd(0.8f, 7.6f) * (0.45f + 0.65f * f), rnd(0, 3.0f), e < 0.06f ? rnd(0.5f, 0.85f) : rnd(0.15f, 0.34f), rnd(0.012f, 0.05f), 0.8f); }
		for (int i = 0; i < jet; i++) { float b = rnd(0, 1), a = rnd(0, 6.2831853f), q = 3.2f * sqrtf(rnd(0, 1)) * (1 - 0.6f * b) * (0.8f + 0.3f * sinf(b * 23)); add(a, q, rnd(-.05f, .09f), 4.4f * (1 - 0.72f * b) * rnd(0.94f, 1.05f), 9 + 8 * b, rnd(0.35f, 0.6f), 0.004f, 1); }
		auto splat = [&](float x, float y, float z, float r, float w) { x *= K; y *= K; z *= K; r = max(r * K, 0.75f); int i0 = max(0, int(x - r * 1.6f)), i1 = min(X - 1, int(x + r * 1.6f)), j0 = max(0, int(y - r * 1.6f)), j1 = min(Y - 1, int(y + r * 1.6f)), k0 = max(0, int(z - r * 1.6f)), k1 = min(Z - 1, int(z + r * 1.6f)); float ir = 1 / (r * r * 0.55f);
			for (int k = k0; k <= k1; k++) for (int j = j0; j <= j1; j++) for (int i = i0; i <= i1; i++) { float dx = i + 0.5f - x, dy = j + 0.5f - y, dz = k + 0.5f - z; rd.d[(size_t(k) * Y + j) * X + i] += w * expf(-(dx * dx + dy * dy + dz * dz) * ir); } };
		for (int f = 0; f < frames; f++) {
			std::fill(rd.d.begin(), rd.d.end(), 0.f); std::fill(rd.h.begin(), rd.h.end(), 0.f); const int sub = 4;
			for (int q = 0; q < sub; q++) { float dt = 1.f / sub, t = f + q * dt;
				for (auto& p : D) { if (t < p.born || p.y < floor_y - 0.5f) continue; float dr = expf(-p.drag * dt * (1 + 2 * sqrtf(p.vx * p.vx + p.vz * p.vz))); p.vx *= dr; p.vz *= dr; p.vy = p.vy * expf(-p.drag * dt) - grav * dt; float s = t * 0.012f; alignas(16) float c[4]; _mm_store_ps(c, CURL.v4(p.x / 90 + s, p.y / 90, p.z / 90)); float g = 0.012f; p.vx += c[0] * g * dt; p.vz += c[2] * g * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt; if (p.y < floor_y && p.vy < 0) p.y = -99;
					float age = t - p.born, thin = p.r * (1 - 0.35f * smooth(10, 50, age)); splat(p.x, p.y, p.z, thin, p.w * 0.30f); } }
			// what fell back: a low skirt of mist at the foot
			float m = smooth(1, 7, f) * (1 - smooth(20, 58, f)), rad = 16 + 0.85f * f; if (m > 0) {
				#pragma omp parallel for
				for (int k = 0; k < Z; k++) for (int j = 0; j < int(26 * K); j++) for (int i = 0; i < X; i++) { float x = (i + 0.5f) / K - 64, y = (j + 0.5f) / K - floor_y, z_ = ((k + 0.5f) / K - cz) * 1.25f, r = sqrtf(x * x + z_ * z_), v = 0.5f + 0.9f * FBM.s(x / 60 - 0.004f * f * x / (r + 4), y / 46 - 0.006f * f, z_ / 60) - fabsf(r - rad * 0.72f) / (rad * 0.62f) - y / (9 + 0.10f * f); if (y > -1 && v > 0) rd.d[(size_t(k) * Y + j) * X + i] += 0.24f * m * v; } }
			#pragma omp parallel for simd
			for (size_t i = 0; i < rd.d.size(); i++) rd.d[i] = min(1.f, rd.d[i]) * (1 - smooth(0.86f, 1.f, f / float(frames - 1)));
			Look l = lk; l.sigma *= opt("thick", 1.5f); rd.light(l); std::fill(img.begin(), img.end(), 0.f); rd.view(l, img.data(), X); fwrite(img.data(), 4, img.size(), out); if (f % 16 == 0) fprintf(stderr, "%d/%d\n", f, frames);
		}
		fclose(out);
	}
}
