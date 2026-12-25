// BREACH effect textures: a small smoke, dust and fire solver that bakes six-way lit flipbooks.
//   g++ -Ofast -march=native -fopenmp smoke.cpp -o smoke && ./smoke dust_burst out/dust_burst.raw [n=128] [seed=1]
// Velocity lives on a coarse staggered grid; density and heat live on a grid R times finer, so edges stay crisp.
// Output: float32, frames x height x width x 8 (right, left, top, bottom, back, front, opacity, heat); see pack.py.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <functional>
#include <immintrin.h>
#include <map>
#include <omp.h>
#include <random>
#include <string>
#include <vector>
using std::max; using std::min; using std::vector;

static inline float sat(float x) { return x < 0 ? 0 : x > 1 ? 1 : x; }
static inline float mix(float a, float b, float t) { return a + (b - a) * t; }
static inline float smooth(float a, float b, float x) { float t = sat((x - a) / (b - a)); return t * t * (3 - 2 * t); }

// ---------------------------------------------------------------- tiling noises, 64^3 and 128^3
struct Tile { int n; vector<float> d; int c;
	Tile(int n_ = 1, int c_ = 1) : n(n_), d(size_t(n_) * n_ * n_ * c_), c(c_) {}
	inline float at(int x, int y, int z, int k = 0) const { int m = n - 1; return d[((size_t(z & m) * n + (y & m)) * n + (x & m)) * c + k]; }
	inline float s(float x, float y, float z, int k = 0) const {   // x in tiles
		x *= n; y *= n; z *= n; float fx = floorf(x), fy = floorf(y), fz = floorf(z); int i = int(fx), j = int(fy), l = int(fz); x -= fx; y -= fy; z -= fz;
		float a = mix(mix(at(i, j, l, k), at(i + 1, j, l, k), x), mix(at(i, j + 1, l, k), at(i + 1, j + 1, l, k), x), y);
		float b = mix(mix(at(i, j, l + 1, k), at(i + 1, j, l + 1, k), x), mix(at(i, j + 1, l + 1, k), at(i + 1, j + 1, l + 1, k), x), y);
		return mix(a, b, z);
	}
	inline __m128 v4(float x, float y, float z) const {   // c == 4
		x *= n; y *= n; z *= n; float fx = floorf(x), fy = floorf(y), fz = floorf(z); int m = n - 1; int i = int(fx), j = int(fy), l = int(fz); x -= fx; y -= fy; z -= fz;
		int i0 = i & m, i1 = (i + 1) & m, j0 = (j & m) * n, j1 = ((j + 1) & m) * n, l0 = (l & m) * n * n, l1 = ((l + 1) & m) * n * n; const float* p = d.data();
		__m128 X = _mm_set1_ps(x), Y = _mm_set1_ps(y), Z = _mm_set1_ps(z);
		auto L = [&](int o0, int o1) { __m128 a = _mm_loadu_ps(p + 4 * size_t(o0)), b = _mm_loadu_ps(p + 4 * size_t(o1)); return _mm_add_ps(a, _mm_mul_ps(_mm_sub_ps(b, a), X)); };
		__m128 a = L(l0 + j0 + i0, l0 + j0 + i1), b = L(l0 + j1 + i0, l0 + j1 + i1), c_ = L(l1 + j0 + i0, l1 + j0 + i1), e = L(l1 + j1 + i0, l1 + j1 + i1);
		a = _mm_add_ps(a, _mm_mul_ps(_mm_sub_ps(b, a), Y)); c_ = _mm_add_ps(c_, _mm_mul_ps(_mm_sub_ps(e, c_), Y));
		return _mm_add_ps(a, _mm_mul_ps(_mm_sub_ps(c_, a), Z));
	}
};
static uint32_t hash(int x, int y, int z, int s) { uint32_t h = uint32_t(x) * 374761393u + uint32_t(y) * 668265263u + uint32_t(z) * 2147483647u + uint32_t(s) * 1274126177u; h = (h ^ (h >> 13)) * 1274126177u; h ^= h >> 16; h *= 2246822519u; return h ^ (h >> 13); }
static float hf(int x, int y, int z, int s) { return (hash(x, y, z, s) & 0xffffff) / float(0x1000000); }
static float gnoise(float x, float y, float z, int per, int s) {   // tiling gradient noise, period per
	int i = int(floorf(x)), j = int(floorf(y)), k = int(floorf(z)); float fx = x - i, fy = y - j, fz = z - k;
	auto w = [&](int a) { return ((a % per) + per) % per; };
	auto g = [&](int a, int b, int c) { uint32_t h = hash(w(i + a), w(j + b), w(k + c), s); float t = (h & 0xffff) / 65536.f * 6.2831853f, u = ((h >> 16) & 0xffff) / 32768.f - 1, r = sqrtf(max(0.f, 1 - u * u)); return r * cosf(t) * (fx - a) + r * sinf(t) * (fy - b) + u * (fz - c); };
	auto q = [](float t) { return t * t * t * (t * (t * 6 - 15) + 10); }; float u = q(fx), v = q(fy), o = q(fz);
	return mix(mix(mix(g(0, 0, 0), g(1, 0, 0), u), mix(g(0, 1, 0), g(1, 1, 0), u), v), mix(mix(g(0, 0, 1), g(1, 0, 1), u), mix(g(0, 1, 1), g(1, 1, 1), u), v), o);
}
static float worley(float x, float y, float z, int per, int s) {   // 1 at a feature point, 0 far away: round bumps
	int i = int(floorf(x)), j = int(floorf(y)), k = int(floorf(z)); float best = 9;
	for (int c = -1; c < 2; c++) for (int b = -1; b < 2; b++) for (int a = -1; a < 2; a++) {
		int p = i + a, q = j + b, r = k + c; auto w = [&](int v) { return ((v % per) + per) % per; }; int P = w(p), Q = w(q), O = w(r);
		float dx = p + hf(P, Q, O, s) - x, dy = q + hf(P, Q, O, s + 1) - y, dz = r + hf(P, Q, O, s + 2) - z; best = min(best, dx * dx + dy * dy + dz * dz);
	}
	return 1 - min(1.f, sqrtf(best));
}
static Tile CURL(64, 4), FBM(64, 1), BILLOW(128, 1);
static void make_tiles(int seed) {
	int n = 64; Tile pot(n, 3);
	#pragma omp parallel for
	for (int z = 0; z < n; z++) for (int y = 0; y < n; y++) for (int x = 0; x < n; x++) for (int k = 0; k < 3; k++) {
		float X = x / float(n), Y = y / float(n), Z = z / float(n);
		pot.d[((size_t(z) * n + y) * n + x) * 3 + k] = gnoise(X * 4, Y * 4, Z * 4, 4, seed + 11 * k) + 0.45f * gnoise(X * 8, Y * 8, Z * 8, 8, seed + 11 * k + 5) + 0.2f * gnoise(X * 16, Y * 16, Z * 16, 16, seed + 11 * k + 7);
	}
	double sum = 0;
	#pragma omp parallel for reduction(+ : sum)
	for (int z = 0; z < n; z++) for (int y = 0; y < n; y++) for (int x = 0; x < n; x++) {
		auto D = [&](int k, int ax) { return ax == 0 ? pot.at(x + 1, y, z, k) - pot.at(x - 1, y, z, k) : ax == 1 ? pot.at(x, y + 1, z, k) - pot.at(x, y - 1, z, k) : pot.at(x, y, z + 1, k) - pot.at(x, y, z - 1, k); };
		float* o = &CURL.d[((size_t(z) * n + y) * n + x) * 4]; o[0] = D(2, 1) - D(1, 2); o[1] = D(0, 2) - D(2, 0); o[2] = D(1, 0) - D(0, 1); o[3] = 0; sum += o[0] * o[0] + o[1] * o[1] + o[2] * o[2];
	}
	float k = 1 / sqrtf(float(sum / (double(n) * n * n))); for (auto& v : CURL.d) v *= k;   // mean speed about 1
	#pragma omp parallel for
	for (int z = 0; z < n; z++) for (int y = 0; y < n; y++) for (int x = 0; x < n; x++) {
		float X = x / float(n), Y = y / float(n), Z = z / float(n);
		FBM.d[(size_t(z) * n + y) * n + x] = 1.1f * (gnoise(X * 4, Y * 4, Z * 4, 4, seed + 91) + 0.5f * gnoise(X * 8, Y * 8, Z * 8, 8, seed + 92) + 0.25f * gnoise(X * 16, Y * 16, Z * 16, 16, seed + 93));
	}
	n = 128;
	#pragma omp parallel for
	for (int z = 0; z < n; z++) for (int y = 0; y < n; y++) for (int x = 0; x < n; x++) {
		float X = x / float(n), Y = y / float(n), Z = z / float(n);
		float w = 0.56f * worley(X * 6, Y * 6, Z * 6, 6, seed + 31) + 0.28f * worley(X * 12, Y * 12, Z * 12, 12, seed + 41) + 0.16f * worley(X * 24, Y * 24, Z * 24, 24, seed + 51);
		BILLOW.d[(size_t(z) * n + y) * n + x] = sat((w - 0.25f) / 0.55f);
	}
}

// ---------------------------------------------------------------- the solver
struct Sim {
	int nx, ny, nz, R, fx, fy, fz; bool floor_ = false; float K;   // K: size against a grid 128 wide, so numbers in scenes read the same at every resolution
	vector<float> U, V, W, U1, V1, W1, DIV, P;                     // staggered velocity (cells a frame), wanted divergence, pressure
	vector<float> C;                                               // cell centred velocity and vorticity size, 4 floats
	vector<float> D, H, T1, T2;                                    // fine: density, heat
	vector<float> Q[2];                                            // coarse: where the stuff was, for detail that travels with it (3 floats)
	vector<uint8_t> M;                                             // coarse cells that hold anything
	float time = 0, confine = 0.3f, fine_noise = 0.5f, drag = 0.02f;
	Sim(int a, int b, int c, int r) : nx(a), ny(b), nz(c), R(r), fx(a * r), fy(b * r), fz(c * r), K(a / 128.f) {
		U.assign(size_t(nx + 1) * ny * nz, 0); V.assign(size_t(nx) * (ny + 1) * nz, 0); W.assign(size_t(nx) * ny * (nz + 1), 0); U1 = U; V1 = V; W1 = W;
		size_t n = size_t(nx) * ny * nz; DIV.assign(n, 0); P.assign(n, 0); C.assign(n * 4, 0); M.assign(n, 0);
		size_t f = size_t(fx) * fy * fz; D.assign(f, 0); H.assign(f, 0); T1.assign(f, 0); T2.assign(f, 0);
		for (auto& q : Q) { q.assign(n * 3, 0); } reset(0); reset(1);
	}
	inline size_t ci(int i, int j, int k) const { return (size_t(k) * ny + j) * nx + i; }
	void reset(int w) {
		#pragma omp parallel for
		for (int k = 0; k < nz; k++) for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) { float* q = &Q[w][ci(i, j, k) * 3]; q[0] = i + 0.5f; q[1] = j + 0.5f; q[2] = k + 0.5f; }
	}
	static inline float tri(const float* f, int nx, int ny, int nz, float x, float y, float z, float& mn, float& mx) {
		x = min(max(x, 0.f), nx - 1.001f); y = min(max(y, 0.f), ny - 1.001f); z = min(max(z, 0.f), nz - 1.001f);
		int i = int(x), j = int(y), k = int(z); x -= i; y -= j; z -= k; const float* p = f + (size_t(k) * ny + j) * nx + i; size_t sy = nx, sz = size_t(nx) * ny;
		float a = p[0], b = p[1], c = p[sy], d = p[sy + 1], e = p[sz], g = p[sz + 1], h = p[sz + sy], o = p[sz + sy + 1];
		mn = min(min(min(a, b), min(c, d)), min(min(e, g), min(h, o))); mx = max(max(max(a, b), max(c, d)), max(max(e, g), max(h, o)));
		return mix(mix(mix(a, b, x), mix(c, d, x), y), mix(mix(e, g, x), mix(h, o, x), y), z);
	}
	static inline float tri(const float* f, int nx, int ny, int nz, float x, float y, float z) {
		x = min(max(x, 0.f), nx - 1.001f); y = min(max(y, 0.f), ny - 1.001f); z = min(max(z, 0.f), nz - 1.001f);
		int i = int(x), j = int(y), k = int(z); x -= i; y -= j; z -= k; const float* p = f + (size_t(k) * ny + j) * nx + i; size_t sy = nx, sz = size_t(nx) * ny;
		return mix(mix(mix(p[0], p[1], x), mix(p[sy], p[sy + 1], x), y), mix(mix(p[sz], p[sz + 1], x), mix(p[sz + sy], p[sz + sy + 1], x), y), z);
	}
	inline __m128 vel(float x, float y, float z) const {   // at a place in coarse cells; w = vorticity
		x = min(max(x - 0.5f, 0.f), nx - 1.001f); y = min(max(y - 0.5f, 0.f), ny - 1.001f); z = min(max(z - 0.5f, 0.f), nz - 1.001f);
		int i = int(x), j = int(y), k = int(z); const float* p = &C[ci(i, j, k) * 4]; size_t sy = size_t(nx) * 4, sz = sy * ny;
		__m128 X = _mm_set1_ps(x - i), Y = _mm_set1_ps(y - j), Z = _mm_set1_ps(z - k);
		auto L = [&](const float* q) { __m128 a = _mm_loadu_ps(q), b = _mm_loadu_ps(q + 4); return _mm_add_ps(a, _mm_mul_ps(_mm_sub_ps(b, a), X)); };
		__m128 a = L(p), b = L(p + sy), c = L(p + sz), e = L(p + sz + sy);
		a = _mm_add_ps(a, _mm_mul_ps(_mm_sub_ps(b, a), Y)); c = _mm_add_ps(c, _mm_mul_ps(_mm_sub_ps(e, c), Y)); return _mm_add_ps(a, _mm_mul_ps(_mm_sub_ps(c, a), Z));
	}
	void centre() {
		#pragma omp parallel for
		for (int k = 0; k < nz; k++) for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) {
			float* c = &C[ci(i, j, k) * 4]; size_t u = (size_t(k) * ny + j) * (nx + 1) + i, v = (size_t(k) * (ny + 1) + j) * nx + i, w = (size_t(k) * ny + j) * nx + i;
			c[0] = 0.5f * (U[u] + U[u + 1]); c[1] = 0.5f * (V[v] + V[v + nx]); c[2] = 0.5f * (W[w] + W[w + size_t(nx) * ny]);
		}
	}
	// add an acceleration given at cell centres to the faces
	template <class F> void push(float dt, F f) {
		vector<float>& A = tmp4; A.resize(C.size());
		#pragma omp parallel for
		for (int k = 0; k < nz; k++) for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) { float* a = &A[ci(i, j, k) * 4]; f(i, j, k, a); }
		#pragma omp parallel for
		for (int k = 0; k < nz; k++) for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) {
			const float* a = &A[ci(i, j, k) * 4]; float h = 0.5f * dt;
			// each face takes half from both of its cells; written so that threads never touch the same face in z
			U[(size_t(k) * ny + j) * (nx + 1) + i] += h * (a[0] + (i ? a[-4] : a[0])); if (i == nx - 1) U[(size_t(k) * ny + j) * (nx + 1) + nx] += dt * a[0];
			V[(size_t(k) * (ny + 1) + j) * nx + i] += h * (a[1] + (j ? a[1 - 4 * nx] : a[1])); if (j == ny - 1) V[(size_t(k) * (ny + 1) + ny) * nx + i] += dt * a[1];
			W[(size_t(k) * ny + j) * nx + i] += h * (a[2] + (k ? a[2 - 4 * (long)nx * ny] : a[2])); if (k == nz - 1) W[(size_t(nz) * ny + j) * nx + i] += dt * a[2];
		}
	}
	vector<float> tmp4;
	void vorticity(float dt) {
		centre(); vector<float>& O = om; O.resize(C.size());
		auto c = [&](int i, int j, int k, int a) { i = min(max(i, 0), nx - 1); j = min(max(j, 0), ny - 1); k = min(max(k, 0), nz - 1); return C[ci(i, j, k) * 4 + a]; };
		#pragma omp parallel for
		for (int k = 0; k < nz; k++) for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) {
			float* o = &O[ci(i, j, k) * 4];
			o[0] = 0.5f * (c(i, j + 1, k, 2) - c(i, j - 1, k, 2) - c(i, j, k + 1, 1) + c(i, j, k - 1, 1));
			o[1] = 0.5f * (c(i, j, k + 1, 0) - c(i, j, k - 1, 0) - c(i + 1, j, k, 2) + c(i - 1, j, k, 2));
			o[2] = 0.5f * (c(i + 1, j, k, 1) - c(i - 1, j, k, 1) - c(i, j + 1, k, 0) + c(i, j - 1, k, 0));
			o[3] = sqrtf(o[0] * o[0] + o[1] * o[1] + o[2] * o[2]);
		}
		auto m = [&](int i, int j, int k) { i = min(max(i, 0), nx - 1); j = min(max(j, 0), ny - 1); k = min(max(k, 0), nz - 1); return O[ci(i, j, k) * 4 + 3]; };
		if (confine > 0) push(dt, [&](int i, int j, int k, float* a) {
			float gx = m(i + 1, j, k) - m(i - 1, j, k), gy = m(i, j + 1, k) - m(i, j - 1, k), gz = m(i, j, k + 1) - m(i, j, k - 1), l = confine / (sqrtf(gx * gx + gy * gy + gz * gz) + 1e-4f); gx *= l; gy *= l; gz *= l;
			const float* o = &O[ci(i, j, k) * 4]; float lim = min(1.f, 0.9f / (o[3] + 1e-5f)); gx *= lim; gy *= lim; gz *= lim; a[0] = gy * o[2] - gz * o[1]; a[1] = gz * o[0] - gx * o[2]; a[2] = gx * o[1] - gy * o[0]; });
		#pragma omp parallel for
		for (size_t n = 0; n < size_t(nx) * ny * nz; n++) C[n * 4 + 3] = O[n * 4 + 3];
	}
	vector<float> om;
	// ---- pressure: multigrid, red-black sweeps
	struct Level { int nx, ny, nz; vector<float> p, b, r; }; vector<Level> L;
	void sweep(Level& l, int n) {
		int X = l.nx, Y = l.ny, Z = l.nz; long sy = X, sz = long(X) * Y;
		for (int it = 0; it < n * 2; it++) {
			#pragma omp parallel for
			for (int k = 0; k < Z; k++) for (int j = 0; j < Y; j++) {
				float* p = &l.p[(size_t(k) * Y + j) * X]; const float* b = &l.b[(size_t(k) * Y + j) * X]; float row = 6 + (j == 0 ? (floor_ ? -1 : 1) : 0) + (j == Y - 1) + (k == 0) + (k == Z - 1);
				for (int i = (j + k + it) & 1; i < X; i += 2) { float cnt = row + (i == 0) + (i == X - 1);
					float s = (i ? p[i - 1] : 0) + (i < X - 1 ? p[i + 1] : 0) + (j ? p[i - sy] : 0) + (j < Y - 1 ? p[i + sy] : 0) + (k ? p[i - sz] : 0) + (k < Z - 1 ? p[i + sz] : 0);
					p[i] = (s - b[i]) / cnt;
				}
			}
		}
	}
	void cycle(size_t n) {
		Level& l = L[n]; if (n + 1 == L.size()) { sweep(l, 24); return; }
		sweep(l, 2); Level& c = L[n + 1]; int X = l.nx, Y = l.ny, Z = l.nz; long sy = X, sz = long(X) * Y;
		#pragma omp parallel for
		for (int k = 0; k < Z; k++) for (int j = 0; j < Y; j++) { const float* p = &l.p[(size_t(k) * Y + j) * X]; const float* b = &l.b[(size_t(k) * Y + j) * X]; float* r = &l.r[(size_t(k) * Y + j) * X]; float row = 6 + (j == 0 ? (floor_ ? -1 : 1) : 0) + (j == Y - 1) + (k == 0) + (k == Z - 1);
			for (int i = 0; i < X; i++) { float cnt = row + (i == 0) + (i == X - 1); float s = (i ? p[i - 1] : 0) + (i < X - 1 ? p[i + 1] : 0) + (j ? p[i - sy] : 0) + (j < Y - 1 ? p[i + sy] : 0) + (k ? p[i - sz] : 0) + (k < Z - 1 ? p[i + sz] : 0); r[i] = b[i] - (s - cnt * p[i]); } }
		#pragma omp parallel for
		for (int k = 0; k < c.nz; k++) for (int j = 0; j < c.ny; j++) for (int i = 0; i < c.nx; i++) {
			const float* r = &l.r[(size_t(2 * k) * Y + 2 * j) * X + 2 * i]; size_t o = (size_t(k) * c.ny + j) * c.nx + i;
			c.b[o] = 0.5f * (r[0] + r[1] + r[sy] + r[sy + 1] + r[sz] + r[sz + 1] + r[sz + sy] + r[sz + sy + 1]); c.p[o] = 0;
		}
		cycle(n + 1);
		#pragma omp parallel for
		for (int k = 0; k < Z; k++) for (int j = 0; j < Y; j++) for (int i = 0; i < X; i++) { float e = (i == 0 || i == X - 1 ? 0.5f : 1) * ((j == 0 && !floor_) || j == Y - 1 ? 0.5f : 1) * (k == 0 || k == Z - 1 ? 0.5f : 1); l.p[(size_t(k) * Y + j) * X + i] += e * tri(c.p.data(), c.nx, c.ny, c.nz, i * 0.5f - 0.25f, j * 0.5f - 0.25f, k * 0.5f - 0.25f); }
		sweep(l, 2);
	}
	void project() {
		if (L.empty()) { int a = nx, b = ny, c = nz; while (true) { size_t n = size_t(a) * b * c; L.push_back({a, b, c, vector<float>(n, 0), vector<float>(n, 0), vector<float>(n, 0)}); if ((a | b | c) & 1 || min(a, min(b, c)) <= 4) break; a /= 2; b /= 2; c /= 2; } }
		if (floor_) for (int k = 0; k < nz; k++) for (int i = 0; i < nx; i++) V[size_t(k) * (ny + 1) * nx + i] = 0;
		#pragma omp parallel for
		for (int k = 0; k < nz; k++) for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) {
			size_t u = (size_t(k) * ny + j) * (nx + 1) + i, v = (size_t(k) * (ny + 1) + j) * nx + i, w = (size_t(k) * ny + j) * nx + i;
			L[0].b[w] = U[u + 1] - U[u] + V[v + nx] - V[v] + W[w + size_t(nx) * ny] - W[w] - DIV[w];
		}
		for (int i = 0; i < 4; i++) cycle(0);
		if (getenv("CHECK")) { double r = 0, b = 0; Level& l = L[0]; for (int k = 1; k < nz - 1; k++) for (int j = 1; j < ny - 1; j++) for (int i = 1; i < nx - 1; i++) { size_t n = ci(i, j, k); float e = l.b[n] - (l.p[n - 1] + l.p[n + 1] + l.p[n - nx] + l.p[n + nx] + l.p[n - size_t(nx) * ny] + l.p[n + size_t(nx) * ny] - 6 * l.p[n]); r += e * e; b += l.b[n] * l.b[n]; } fprintf(stderr, "left over %.4f of %.3g\n", sqrt(r / (b + 1e-20)), sqrt(b)); }
		const vector<float>& p = L[0].p;
		#pragma omp parallel for
		for (int k = 0; k <= nz; k++) for (int j = 0; j <= ny; j++) for (int i = 0; i <= nx; i++) {
			auto q = [&](int a, int b, int c) { return a < 0 ? -p[ci(0, b, c)] : a >= nx ? -p[ci(nx - 1, b, c)] : b < 0 ? -p[ci(a, 0, c)] : b >= ny ? -p[ci(a, ny - 1, c)] : c < 0 ? -p[ci(a, b, 0)] : c >= nz ? -p[ci(a, b, nz - 1)] : p[ci(a, b, c)]; };
			if (j < ny && k < nz) U[(size_t(k) * ny + j) * (nx + 1) + i] -= q(i, j, k) - q(i - 1, j, k);
			if (i < nx && k < nz && !(floor_ && j == 0)) V[(size_t(k) * (ny + 1) + j) * nx + i] -= q(i, j, k) - q(i, j - 1, k);
			if (i < nx && j < ny) W[(size_t(k) * ny + j) * nx + i] -= q(i, j, k) - q(i, j, k - 1);
		}
	}
	void advect_velocity(float dt) {
		centre(); float s = expf(-drag * dt);
		auto one = [&](const vector<float>& A, vector<float>& B, vector<float>& E, int X, int Y, int Z, float ox, float oy, float oz) {
			auto back = [&](float x, float y, float z, float h, float* o) { alignas(16) float v[4]; _mm_store_ps(v, vel(x, y, z)); _mm_store_ps(v, vel(x - 0.5f * h * v[0], y - 0.5f * h * v[1], z - 0.5f * h * v[2])); o[0] = x - h * v[0] - ox; o[1] = y - h * v[1] - oy; o[2] = z - h * v[2] - oz; };
			E.resize(A.size());
			#pragma omp parallel for
			for (int k = 0; k < Z; k++) for (int j = 0; j < Y; j++) for (int i = 0; i < X; i++) { float q[3]; back(i + ox, j + oy, k + oz, dt, q); E[(size_t(k) * Y + j) * X + i] = tri(A.data(), X, Y, Z, q[0], q[1], q[2]); }
			#pragma omp parallel for
			for (int k = 0; k < Z; k++) for (int j = 0; j < Y; j++) for (int i = 0; i < X; i++) { size_t n = (size_t(k) * Y + j) * X + i; float q[3], mn, mx; back(i + ox, j + oy, k + oz, -dt, q); float r = tri(E.data(), X, Y, Z, q[0], q[1], q[2]);
				back(i + ox, j + oy, k + oz, dt, q); tri(A.data(), X, Y, Z, q[0], q[1], q[2], mn, mx); B[n] = s * min(max(E[n] + 0.5f * (A[n] - r), mn), mx); }
		};
		one(U, U1, e1, nx + 1, ny, nz, 0, 0.5f, 0.5f); one(V, V1, e1, nx, ny + 1, nz, 0.5f, 0, 0.5f); one(W, W1, e1, nx, ny, nz + 1, 0.5f, 0.5f, 0);
		U.swap(U1); V.swap(V1); W.swap(W1); float top = 30 * K; for (auto* a : {&U, &V, &W}) { float* p = a->data(); size_t n = a->size();
			#pragma omp parallel for simd
			for (size_t i = 0; i < n; i++) p[i] = min(max(p[i], -top), top); }
	}
	vector<float> e1;
	void mask(float reach) {   // which coarse cells can hold anything after this step
		vector<uint8_t> a(M.size());
		#pragma omp parallel for
		for (int k = 0; k < nz; k++) for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) { float m = 0; for (int c = 0; c < R; c++) for (int b = 0; b < R; b++) for (int e = 0; e < R; e++) { size_t n = (size_t(k * R + c) * fy + j * R + b) * fx + i * R + e; m = max(m, max(D[n], H[n])); } a[ci(i, j, k)] = m > 2e-3f; }
		int r = int(ceilf(reach)) + 1; vector<uint8_t> b(a.size());
		auto pass = [&](const vector<uint8_t>& s, vector<uint8_t>& d, int ax) {
			#pragma omp parallel for
			for (int k = 0; k < nz; k++) for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) { uint8_t v = 0; int c = ax == 0 ? i : ax == 1 ? j : k, n = ax == 0 ? nx : ax == 1 ? ny : nz; for (int q = max(0, c - r); q <= min(n - 1, c + r) && !v; q++) v |= s[ax == 0 ? ci(q, j, k) : ax == 1 ? ci(i, q, k) : ci(i, j, q)]; d[ci(i, j, k)] = v; }
		};
		pass(a, b, 0); pass(b, a, 1); pass(a, M, 2);
	}
	void advect_stuff(float dt, bool heat) {
		centre(); { float m = 0; // vorticity in C.w is from the forces step, one step old: good enough for the small noise
			#pragma omp parallel for reduction(max : m)
			for (size_t n = 0; n < M.size(); n++) m = max(m, max(fabsf(C[n * 4]), max(fabsf(C[n * 4 + 1]), fabsf(C[n * 4 + 2])))); mask(min(m * dt, 14.f)); vmax = m; }
		float iR = 1.f / R, tt = time * 0.013f, f1 = 1 / (22.f * K), f2 = 1 / (9.5f * K);
		auto at = [&](float x, float y, float z, float h, float* o) {
			alignas(16) float v[4]; _mm_store_ps(v, vel(x, y, z)); _mm_store_ps(v, vel(x - 0.5f * h * v[0], y - 0.5f * h * v[1], z - 0.5f * h * v[2]));
			alignas(16) float a[4], b[4]; float s = fine_noise * min(v[3], 1.6f) * K; _mm_store_ps(a, CURL.v4(x * f1 + tt, y * f1, z * f1 - tt)); _mm_store_ps(b, CURL.v4(x * f2 - tt, y * f2 + tt * 1.7f, z * f2));
			for (int c = 0; c < 3; c++) v[c] += s * (0.8f * a[c] + 0.45f * b[c]);
			o[0] = (x - h * v[0]) * R - 0.5f; o[1] = (y - h * v[1]) * R - 0.5f; o[2] = (z - h * v[2]) * R - 0.5f; };
		for (int w = 0; w < (heat ? 2 : 1); w++) {
			vector<float>& A = w ? H : D;
			#pragma omp parallel for schedule(dynamic, 2)
			for (int k = 0; k < fz; k++) for (int j = 0; j < fy; j++) for (int i = 0; i < fx; i++) { size_t n = (size_t(k) * fy + j) * fx + i; if (!M[ci(i / R, j / R, k / R)]) { T1[n] = 0; continue; } float q[3]; at((i + 0.5f) * iR, (j + 0.5f) * iR, (k + 0.5f) * iR, dt, q); T1[n] = tri(A.data(), fx, fy, fz, q[0], q[1], q[2]); }
			#pragma omp parallel for schedule(dynamic, 2)
			for (int k = 0; k < fz; k++) for (int j = 0; j < fy; j++) for (int i = 0; i < fx; i++) { size_t n = (size_t(k) * fy + j) * fx + i; if (!M[ci(i / R, j / R, k / R)]) { T2[n] = 0; continue; } float q[3], mn, mx; float x = (i + 0.5f) * iR, y = (j + 0.5f) * iR, z = (k + 0.5f) * iR;
				at(x, y, z, -dt, q); float r = tri(T1.data(), fx, fy, fz, q[0], q[1], q[2]); at(x, y, z, dt, q); tri(A.data(), fx, fy, fz, q[0], q[1], q[2], mn, mx); T2[n] = min(max(T1[n] + 0.5f * (A[n] - r), mn), mx); }
			A.swap(T2);
		}
		for (auto& q : Q) { vector<float> q1(q.size());
			#pragma omp parallel for
			for (int k = 0; k < nz; k++) for (int j = 0; j < ny; j++) for (int i = 0; i < nx; i++) {
				float x = i + 0.5f, y = j + 0.5f, z = k + 0.5f; alignas(16) float v[4]; _mm_store_ps(v, vel(x, y, z)); _mm_store_ps(v, vel(x - 0.5f * dt * v[0], y - 0.5f * dt * v[1], z - 0.5f * dt * v[2]));
				float X = min(max(i - dt * v[0], 0.f), nx - 1.001f), Y = min(max(j - dt * v[1], 0.f), ny - 1.001f), Z = min(max(k - dt * v[2], 0.f), nz - 1.001f); int a = int(X), b = int(Y), c = int(Z); X -= a; Y -= b; Z -= c;
				for (int e = 0; e < 3; e++) { auto g = [&](int da, int db, int dc) { return q[ci(a + da, b + db, c + dc) * 3 + e]; }; q1[ci(i, j, k) * 3 + e] = mix(mix(mix(g(0, 0, 0), g(1, 0, 0), X), mix(g(0, 1, 0), g(1, 1, 0), X), Y), mix(mix(g(0, 0, 1), g(1, 0, 1), X), mix(g(0, 1, 1), g(1, 1, 1), X), Y), Z); }
			}
			q.swap(q1); }
	}
	float vmax = 0;
	template <class F> void fine(F f, bool all = false) {   // f(x, y, z in coarse cells, density, heat)
		float iR = 1.f / R;
		#pragma omp parallel for schedule(dynamic, 2)
		for (int k = 0; k < fz; k++) for (int j = 0; j < fy; j++) for (int i = 0; i < fx; i++) { if (!all && !M[ci(i / R, j / R, k / R)]) continue; size_t n = (size_t(k) * fy + j) * fx + i; f((i + 0.5f) * iR, (j + 0.5f) * iR, (k + 0.5f) * iR, D[n], H[n]); }
	}
	inline float dens(int i, int j, int k) const { size_t n = (size_t(k * R) * fy + j * R) * fx + i * R; return D[n]; }
	inline float heat(int i, int j, int k) const { size_t n = (size_t(k * R) * fy + j * R) * fx + i * R; return H[n]; }
};

// ---------------------------------------------------------------- the renderer
struct Look { float sigma = 0.30f, light = 0.34f, soft = 0.11f, erode = 0.45f, freq = 1 / 30.f, flame = 0, lo = 0.05f, hi = 0.9f, haze = 0.10f, hole = 0; int x0 = 0, x1 = 0, y0 = 0, y1 = 0; };
struct Render {
	int X, Y, Z; vector<float> d, h, t, S[6];
	Render(int a, int b, int c) : X(a), Y(b), Z(c), d(size_t(a) * b * c), h(d.size()), t(d.size()) { for (auto& s : S) s.resize(d.size()); }
	static void shade(const float* tau, float* s, size_t n, float k, float soft) {
		#pragma omp simd
		for (size_t i = 0; i < n; i++) s[i] = 0.50f * expf(-k * tau[i]) + 0.32f * expf(-k * 0.36f * tau[i]) + 0.18f * expf(-soft * 0.36f * tau[i]);
	}
	// light travels through the planes one after the other; the shadow it carries spreads a little at every step
	static void carry(const float* prev, const float* dp, const float* dn, float* tau, int w, int hgt, long sx, long sy) {
		const float a = 0.085f;
		for (int j = 0; j < hgt; j++) { long up = j ? -sy : 0, dw = j < hgt - 1 ? sy : 0; const float* p = prev + j * sy; const float *e = dp + j * sy, *q = dn + j * sy; float* o = tau + j * sy;
			if (sx == 1) {
				o[0] = (1 - 2 * a) * p[0] + a * (p[up] + p[dw]) + 0.5f * (e[0] + q[0]);
				#pragma omp simd
				for (int i = 1; i < w - 1; i++) o[i] = (1 - 4 * a) * p[i] + a * (p[i - 1] + p[i + 1] + p[i + up] + p[i + dw]) + 0.5f * (e[i] + q[i]);
				o[w - 1] = (1 - 2 * a) * p[w - 1] + a * (p[w - 1 + up] + p[w - 1 + dw]) + 0.5f * (e[w - 1] + q[w - 1]);
			}
		}
	}
	void light(const Look& lk) {
		size_t A = size_t(X) * Y; vector<float> dt(d.size());   // dt: x outermost
		#pragma omp parallel for
		for (int z = 0; z < Z; z += 8) for (int x = 0; x < X; x += 8) for (int zz = z; zz < min(Z, z + 8); zz++) for (int xx = x; xx < min(X, x + 8); xx++) { float* o = &dt[(size_t(xx) * Z + zz) * Y]; const float* i = &d[size_t(zz) * A + xx]; for (int y = 0; y < Y; y++) o[y] = i[size_t(y) * X]; }
		#pragma omp parallel for schedule(dynamic, 1)
		for (int w = 0; w < 6; w++) {
			vector<float> tau(d.size()); bool neg = w & 1;
			if (w < 2) {   // right, left: planes of (y, z)
				size_t B = size_t(Y) * Z; vector<float> zero(B, 0.f); vector<float> s(d.size());
				for (int q = 0; q < X; q++) { int x = neg ? q : X - 1 - q, pr = neg ? x - 1 : x + 1; bool ed = pr < 0 || pr >= X; carry(ed ? zero.data() : &tau[size_t(pr) * B], &dt[size_t(x) * B], ed ? zero.data() : &dt[size_t(pr) * B], &tau[size_t(x) * B], Y, Z, 1, Y); }
				shade(tau.data(), s.data(), s.size(), lk.light, lk.soft);
				for (int x = 0; x < X; x += 8) for (int z = 0; z < Z; z++) for (int xx = x; xx < min(X, x + 8); xx++) { const float* i = &s[(size_t(xx) * Z + z) * Y]; float* o = &S[w][size_t(z) * A + xx]; for (int y = 0; y < Y; y++) o[size_t(y) * X] = i[y]; }
			} else if (w < 4) {   // top, bottom: planes of (x, z), rows of x, A apart
				vector<float> zero(d.size() / Y + X, 0.f);
				for (int q = 0; q < Y; q++) { int y = neg ? q : Y - 1 - q, pr = neg ? y - 1 : y + 1; bool ed = pr < 0 || pr >= Y; const float a = 0.085f;
					for (int z = 0; z < Z; z++) { float* o = &tau[size_t(z) * A + size_t(y) * X]; const float* e = &d[size_t(z) * A + size_t(y) * X]; if (ed) { for (int i = 0; i < X; i++) o[i] = 0.5f * e[i]; continue; }
						const float* p = &tau[size_t(z) * A + size_t(pr) * X]; const float* q2 = &d[size_t(z) * A + size_t(pr) * X]; long up = z ? -long(A) : 0, dw = z < Z - 1 ? long(A) : 0;
						#pragma omp simd
						for (int i = 1; i < X - 1; i++) o[i] = (1 - 4 * a) * p[i] + a * (p[i - 1] + p[i + 1] + p[i + up] + p[i + dw]) + 0.5f * (e[i] + q2[i]);
						o[0] = p[0] + e[0]; o[X - 1] = p[X - 1] + e[X - 1]; } }
				shade(tau.data(), S[w].data(), tau.size(), lk.light, lk.soft);
			} else {   // back (z = 0 side), front (viewer's side, z = Z)
				vector<float> zero(A, 0.f);
				for (int q = 0; q < Z; q++) { int z = neg ? Z - 1 - q : q, pr = neg ? z + 1 : z - 1; bool ed = pr < 0 || pr >= Z; carry(ed ? zero.data() : &tau[size_t(pr) * A], &d[size_t(z) * A], ed ? zero.data() : &d[size_t(pr) * A], &tau[size_t(z) * A], X, Y, 1, X); }
				shade(tau.data(), S[w].data(), tau.size(), lk.light, lk.soft);
			}
		}
	}
	// density of the picture: the sim's, with round bumps cut into its edges (they travel with the flow), then sharpened
	void take(Sim& s, const Look& lk, float age) {
		const float per = 14; float pa = fmodf(age / per, 1.f), pb = fmodf(age / per + 0.5f, 1.f), wa = 1 - fabsf(2 * pa - 1), wb = 1 - fabsf(2 * pb - 1); float n = 1 / (wa + wb + 1e-5f); wa *= n; wb *= n;
		float iR = 1.f / s.R, f = lk.freq / s.K;
		#pragma omp parallel for schedule(dynamic, 2)
		for (int z = 0; z < Z; z++) for (int y = 0; y < Y; y++) for (int x = 0; x < X; x++) {
			size_t i = (size_t(z) * Y + y) * X + x; float v = s.D[i], ht = s.H[i]; if (v < 1e-3f && ht < 1e-3f) { d[i] = h[i] = 0; continue; }
			float px = min(max((x + 0.5f) * iR - 0.5f, 0.f), s.nx - 1.001f), py = min(max((y + 0.5f) * iR - 0.5f, 0.f), s.ny - 1.001f), pz = min(max((z + 0.5f) * iR - 0.5f, 0.f), s.nz - 1.001f); int a = int(px), b = int(py), c = int(pz); px -= a; py -= b; pz -= c;
			float e = 0, big = 0;
			for (int w = 0; w < 2; w++) { float q[3]; const float* p = &s.Q[w][s.ci(a, b, c) * 3]; size_t sy = size_t(s.nx) * 3, sz = sy * s.ny;
				for (int o = 0; o < 3; o++) q[o] = mix(mix(mix(p[o], p[o + 3], px), mix(p[o + sy], p[o + sy + 3], px), py), mix(mix(p[o + sz], p[o + sz + 3], px), mix(p[o + sz + sy], p[o + sz + sy + 3], px), py), pz);
				float off = w * 0.37f; e += (w ? wb : wa) * BILLOW.s(q[0] * f + off, q[1] * f + off, q[2] * f); if (lk.hole > 0) big += (w ? wb : wa) * FBM.s(q[0] * f * 0.36f + off, q[1] * f * 0.36f, q[2] * f * 0.36f + off); }
			float cut = lk.erode * (1 - e), raw = v; v = sat((v - cut * (1 - 0.55f * v)) / (1 - cut)); if (lk.hole > 0) v = sat(v - lk.hole * sat(0.5f + 0.8f * big)); d[i] = max(smooth(lk.lo, lk.hi, v), lk.haze * raw * raw); h[i] = sat(ht - 0.35f * cut * (1 - ht));
		}
	}
	void view(const Look& lk, float* out, int stride) {   // out: Y rows (top first), X columns, 8 floats
		#pragma omp parallel for
		for (int y = 0; y < Y; y++) {
			vector<float> T(X, 1.f), acc(size_t(X) * 8, 0.f);
			for (int z = Z - 1; z >= 0; z--) { size_t o = (size_t(z) * Y + y) * X;
				for (int x = 0; x < X; x++) { float dd = d[o + x] * lk.sigma + h[o + x] * lk.flame; if (dd < 1e-4f || T[x] < 1e-3f) continue; float a = 1 - expf(-dd), w = T[x] * a; T[x] -= w; float* c = &acc[size_t(x) * 8]; for (int q = 0; q < 6; q++) c[q] += w * S[q][o + x]; c[6] += w; c[7] += w * h[o + x]; } }
			float* r = out + size_t(Y - 1 - y) * stride * 8; for (int x = 0; x < X; x++) for (int q = 0; q < 8; q++) r[x * 8 + q] = acc[size_t(x) * 8 + q];   // premultiplied; pack.py divides
		}
	}
};

#include "scenes.h"

int main(int argc, char** argv) {
	std::string name = argc > 1 ? argv[1] : "dust_burst", path = argc > 2 ? argv[2] : "out.raw"; int n = 128, seed = 1; std::map<std::string, float> o;
	for (int i = 3; i < argc; i++) { char* e = strchr(argv[i], '='); if (!e) continue; std::string k(argv[i], e - argv[i]); float v = atof(e + 1); if (k == "n") n = int(v); else if (k == "seed") seed = int(v); else o[k] = v; }
	make_tiles(seed * 100); run_scene(name, path, n, seed, o); return 0;
}
