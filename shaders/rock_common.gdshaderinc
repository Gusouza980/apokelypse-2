// Peças comuns dos golpes de Pedra (plano 2026-12-06-golpes-pedra, T5): paleta, rocha facetada, lasca, gema, poeira e
// estilhaços em arco, em células de 2 px. Usado por fx_rock_type.gdshader e shot_blob.gdshader. Precisa de
// forms_common.gdshaderinc ANTES (fm_hash, fm_noise, fm_bayer, fm_seg).
// Paleta (rk_col): 0..5 rocha (contorno → face clara; cinza-areia quente, mais clara e menos ocre que a terra), 10..14
// poeira de pedra (bege acinzentado), 20..25 cristal da Gema do Poder (rubi rosado), 30..34 diamante (branco-lilás), 40/41
// fenda funda, 45/46 runa antiga (ouro pálido do Poder Ancestral), 50 branco.

const float RK_PX = 2.0;
const float RK_TAU = 6.2832;

vec3 rk_col(int r) {
	if (r < 10) {
		if (r <= 0) return vec3(0.110, 0.090, 0.067); // #1c1711
		if (r == 1) return vec3(0.275, 0.231, 0.180); // #463b2e
		if (r == 2) return vec3(0.420, 0.361, 0.282); // #6b5c48
		if (r == 3) return vec3(0.569, 0.502, 0.404); // #918067
		if (r == 4) return vec3(0.722, 0.655, 0.541); // #b8a78a
		return vec3(0.863, 0.812, 0.698);             // #dccfb2
	}
	if (r < 20) {
		if (r == 10) return vec3(0.369, 0.318, 0.251); // #5e5140
		if (r == 11) return vec3(0.545, 0.482, 0.388); // #8b7b63
		if (r == 12) return vec3(0.698, 0.635, 0.518); // #b2a284
		if (r == 13) return vec3(0.831, 0.780, 0.659); // #d4c7a8
		return vec3(0.929, 0.890, 0.800);              // #ede3cc
	}
	if (r < 30) {
		if (r == 20) return vec3(0.180, 0.039, 0.110); // #2e0a1c
		if (r == 21) return vec3(0.431, 0.102, 0.251); // #6e1a40
		if (r == 22) return vec3(0.722, 0.188, 0.373); // #b8305f
		if (r == 23) return vec3(0.925, 0.416, 0.584); // #ec6a95
		if (r == 24) return vec3(1.0, 0.753, 0.839);   // #ffc0d6
		return vec3(1.0, 0.957, 0.973);                // #fff4f8
	}
	if (r < 40) {
		if (r == 30) return vec3(0.149, 0.125, 0.227); // #26203a
		if (r == 31) return vec3(0.373, 0.337, 0.580); // #5f5694
		if (r == 32) return vec3(0.663, 0.627, 0.863); // #a9a0dc
		if (r == 33) return vec3(0.894, 0.871, 1.0);   // #e4deff
		return vec3(1.0);
	}
	if (r == 40) return vec3(0.055, 0.043, 0.031); // #0e0b08
	if (r == 41) return vec3(0.169, 0.133, 0.098); // #2b2219
	if (r == 45) return vec3(0.914, 0.835, 0.549); // #e9d58c
	if (r == 46) return vec3(0.714, 0.627, 0.353); // #b6a05a
	return vec3(1.0);
}

float rk_ease(float x) {
	x = clamp(x, 0.0, 1.0);
	return 1.0 - (1.0 - x) * (1.0 - x);
}

vec2 rk_rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x + s * p.y, -s * p.x + c * p.y);
}

// Rocha facetada de contorno irregular (7 vértices), centro na origem, raio ~R, girada por `rot`. Luz de cima à esquerda nos
// eixos do mundo; costuras escuras entre as faces e uma racha. Devolve 0..5 (+ `base` para trocar a paleta: 20 rubi, 30
// diamante) ou −1.
int rk_rock(vec2 p, float R, float seed, float rot, int base) {
	vec2 q = rk_rot(p, rot);
	float a = atan(q.y, q.x) + RK_TAU;
	float fa = a / RK_TAU * 7.0;
	float i0 = floor(fa);
	float t = fract(fa);
	float r0 = R * (0.8 + 0.28 * fm_hash(mod(i0, 7.0), seed, 1.0));
	float r1 = R * (0.8 + 0.28 * fm_hash(mod(i0 + 1.0, 7.0), seed, 1.0));
	// corda entre os dois vértices (contorno reto de pedra, não redondo)
	float half_a = 0.5 * RK_TAU / 7.0;
	float chord = mix(r0, r1, t) * cos(half_a) / cos((t - 0.5) * 2.0 * half_a);
	float l = length(p);
	if (l > chord + 1.2) return -1;
	if (l > chord - 0.8) return base;
	float k = l / max(chord, 1.0);
	vec2 nrm = p / max(l, 0.001);
	float lit = dot(nrm, vec2(-0.62, -0.78)) * (0.35 + 0.65 * k);
	int r = lit > 0.42 ? 5 : (lit > 0.08 ? 4 : (lit > -0.32 ? 3 : 2));
	// costura da face no vértice mais perto (do meio para fora)
	float tn = t < 0.5 ? t : 1.0 - t;
	if (tn * 2.0 * half_a * l < 0.9 && k > 0.42) r = max(r - 2, 1);
	// racha fina que cruza a pedra
	vec2 cq = rk_rot(p, seed * 6.0);
	if (abs(cq.y - sin(cq.x * 0.5 + seed * 9.0) * 1.2) < 0.7 && abs(cq.x) < chord * 0.7 && fm_hash(seed, 2.0, 3.0) > 0.35) r = 1;
	return base + r;
}

// Lasca pontuda ao longo de +x (rotacionada por `rot`): losango de meio comprimento L e meia largura W, ponta clara.
int rk_shard(vec2 p, float L, float W, float rot, int base) {
	vec2 q = rk_rot(p, rot);
	float d = abs(q.x) / L + abs(q.y) / W;
	if (d > 1.0 + 1.4 / max(W, 1.0)) return -1;
	if (d > 1.0) return base;
	if (q.x > L * 0.45) return base + 5;
	return q.y < 0.0 ? base + 4 : (q.y < W * 0.4 ? base + 3 : base + 2);
}

// Gema facetada (octógono com mesa no meio e brilho), girada por `rot`. `base` 20 rubi, 30 diamante.
int rk_gem(vec2 p, float R, float rot, int base) {
	vec2 q = rk_rot(p, rot);
	vec2 a = abs(q);
	float oct = max(max(a.x, a.y), (a.x + a.y) * 0.72);
	if (oct > R + 1.2) return -1;
	if (oct > R - 0.6) return base;
	float table = max(max(a.x, a.y * 1.15), (a.x + a.y) * 0.72);
	if (table < R * 0.42) return base + (q.x + q.y < 0.0 ? 5 : 4);
	// facetas: setor do ângulo alterna claro e escuro, luz de cima à esquerda
	float ang = atan(p.y, p.x);
	float sector = floor((ang + 3.14159) / RK_TAU * 8.0);
	float lit = dot(normalize(p + vec2(0.001)), vec2(-0.62, -0.78));
	int r = lit > 0.3 ? 4 : (lit > -0.2 ? 3 : 2);
	if (mod(sector, 2.0) > 0.5) r -= 1;
	return base + max(r, 1);
}

// Diamante em pé (losango alto com coroa clara e aresta no meio) que gira em torno do eixo vertical: `spin` é a fase do
// giro (a largura aparente segue |cos|). `base` 30 diamante, 20 rubi.
int rk_diamond(vec2 p, float R, float spin, int base) {
	float wf = 0.2 + 0.6 * abs(cos(spin));
	float W = R * wf;
	float d = abs(p.x) / max(W, 1.0) + abs(p.y + R * 0.15) / R;
	if (d > 1.0 + 1.6 / max(W, 1.0)) return -1;
	if (d > 1.0) return base;
	float face = p.x / max(W, 1.0) + sin(spin) * 0.6;
	if (p.y < -R * 0.4) return base + (face < 0.0 ? 4 : 3);
	if (abs(face) < 0.18) return base + 4;
	return base + (face < 0.0 ? 3 : 2);
}

// Poeira de pedra em torrões (bege acinzentado), contorno irregular; some por pontilhado com `gone` 0..1. Devolve 10..14 ou −1.
int rk_dust(vec2 g, vec2 c, float r, float seed, float gone, vec2 cell) {
	vec2 d = g - c;
	float an = atan(d.y, d.x);
	float edge = r * (0.7 + 0.42 * fm_noise(vec2(an * 1.7 + seed * 13.0, seed * 7.0))) * (1.0 - 0.7 * gone);
	float l = length(d * vec2(1.0, 1.3));
	if (l > edge || edge < 1.5) return -1;
	if (gone > 0.5 && fm_bayer(cell) < (gone - 0.5) * 2.2) return -1;
	float k = d.y / max(edge, 1.0);
	if (l > edge - 2.0) return k > 0.1 ? 10 : 11;
	if (k < -0.35) return 14;
	if (k < 0.2) return 13;
	return 12;
}

// Estilhaços que saem de um ponto em arco (gravidade de verdade: sobem, caem, quicam no chão em y = 0 do ponto). `g` é o
// ponto do desenho relativo ao estouro, já com o chão achatado; devolve o índice da paleta ou −1. `n` ≤ 12 pedaços,
// alcance `far` px, altura `up` px, tamanho `sz` px; `base` 0 rocha, 20 rubi, 30 diamante.
int rk_debris(vec2 g, float u, int n, float far, float up, float sz, float seed, int base) {
	int rank = -1;
	for (int i = 0; i < 12; i++) {
		if (i >= n) break;
		float fi = float(i);
		float a = (fi + fm_hash(fi, seed, 1.0) * 0.7) / float(n) * RK_TAU;
		float sp = 0.55 + 0.45 * fm_hash(fi, seed, 2.0);
		float t = rk_ease(u * 1.25);
		vec2 h = vec2(cos(a), sin(a) * 0.55) * far * sp * t;
		// arco: sobe e cai até o chão (y relativo à base de cada pedaço)
		float hop = up * (0.5 + 0.5 * fm_hash(fi, seed, 3.0)) * 4.0 * min(u * 1.25, 1.0) * (1.0 - min(u * 1.25, 1.0));
		vec2 c = h - vec2(0.0, hop);
		float s = sz * (0.6 + 0.6 * fm_hash(fi, seed, 4.0)) * (1.0 - 0.35 * u);
		vec2 d = rk_rot(g - c, u * 9.0 * (fm_hash(fi, seed, 5.0) - 0.5) + fi);
		float m = max(abs(d.x) * 1.0 + abs(d.y) * 0.45, abs(d.y) * 1.05 + abs(d.x) * 0.3);
		if (m < s) {
			int r = m > s - 1.1 ? 0 : ((g - c).y < 0.0 ? 4 : ((g - c).x > 0.0 ? 2 : 3));
			rank = base + r;
		}
	}
	return rank;
}
