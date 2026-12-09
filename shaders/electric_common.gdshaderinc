// Peças comuns dos desenhos Elétricos (plano golpes-eletrico-normal, T2): paleta electric do web
// (js/entities/vfx.js), hash, distância a segmento e o ziguezague jagWorld. Usado por
// fx_electric.gdshader e shot_blob.gdshader.

const float PX = 2.0;
const vec3 C1 = vec3(0.420, 0.263, 0.0);   // #6b4300 contorno
const vec3 C2 = vec3(0.769, 0.541, 0.0);   // #c48a00
const vec3 C3 = vec3(1.0, 0.824, 0.102);   // #ffd21a
const vec3 C4 = vec3(1.0, 0.953, 0.416);   // #fff36a
const vec3 C5 = vec3(1.0, 1.0, 1.0);

float hash3(float a, float b, float c) {
	return fract(sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453);
}

vec3 rank_col(int r) {
	if (r <= 1) return C1;
	if (r == 2) return C2;
	if (r == 3) return C3;
	if (r == 4) return C4;
	return C5;
}

float seg_d(vec2 p, vec2 a, vec2 b, out float along, out float side) {
	vec2 ab = b - a;
	float l2 = max(dot(ab, ab), 0.0001);
	float t = clamp(dot(p - a, ab) / l2, 0.0, 1.0);
	along = t * sqrt(l2);
	side = ab.x * (p.y - a.y) - ab.y * (p.x - a.x);
	return length(p - (a + ab * t));
}

// jagWorld: ziguezague de a até b, n = 5 trechos acima de 70 px (senão 4), desvio alternado que
// some nas pontas. `jit` > 0 treme os pontos do meio a cada quadro (arcBolt). Devolve a distância;
// `along` = px desde o começo do trecho mais perto; `side` > 0 do lado da normal; `last` = 1 se o
// trecho mais perto é o último; `p2` = o 2º ponto (de onde sai o galho).
float jag(vec2 p, vec2 a, vec2 b, float seed, float amp, float jit, float frame,
		out float along, out float side, out float last, out vec2 p2) {
	vec2 d = b - a;
	float len = max(length(d), 0.001);
	vec2 nrm = vec2(-d.y, d.x) / len;
	int n = len > 70.0 ? 5 : 4;
	float sgn = hash3(0.0, seed, 1.0) < 0.5 ? -1.0 : 1.0;
	vec2 prev = a;
	float best = 1e9;
	along = 0.0;
	side = 0.0;
	last = 0.0;
	p2 = a;
	for (int k = 1; k <= 5; k++) {
		if (k > n) break;
		float t = float(k) / float(n);
		vec2 cur = b;
		if (k < n) {
			float off = sgn * amp * (0.45 + hash3(float(k), seed, 2.0)) * sin(PI * t);
			off += (hash3(float(k), frame, seed) - 0.5) * PX * 2.0 * jit;
			cur = a + d * t + nrm * off;
			sgn = -sgn;
		}
		if (k == 2) p2 = cur;
		float al;
		float sd;
		float dd = seg_d(p, prev, cur, al, sd);
		if (dd < best) {
			best = dd;
			along = al;
			side = sd;
			last = k == n ? 1.0 : 0.0;
		}
		prev = cur;
	}
	return best;
}

