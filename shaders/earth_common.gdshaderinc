// Peças comuns dos golpes de Terra (plano 2026-12-05-golpes-terra, T5): paleta, rachaduras, estaca de pedra e osso, em
// células de 2 px. Usado por fx_earth.gdshader e shot_blob.gdshader. Precisa de forms_common.gdshaderinc ANTES (usa
// fm_hash, fm_noise, fm_bayer e fm_seg).
// Paleta (ea_col): 0..5 lama (contorno → brilho molhado), 10..15 areia, 20..25 pedra, 30..34 osso, 40..43 brasa da
// rachadura (fundo → miolo claro), 45 fenda escura, 46/47 ouro (Magnitude 10). As cores fogem do marrom-oliva do chão da
// clareira: a lama é mais escura e brilha, a areia é mais clara e amarela, a pedra é cinza; todas com contorno escuro.

const float EA_PX = 2.0;
const float EA_TAU = 6.2832;

vec3 ea_col(int r) {
	if (r < 10) {
		if (r <= 0) return vec3(0.141, 0.082, 0.039); // #24150a
		if (r == 1) return vec3(0.239, 0.145, 0.075); // #3d2513
		if (r == 2) return vec3(0.353, 0.227, 0.118); // #5a3a1e
		if (r == 3) return vec3(0.478, 0.322, 0.188); // #7a5230
		if (r == 4) return vec3(0.612, 0.439, 0.275); // #9c7046
		return vec3(0.847, 0.706, 0.541);             // #d8b48a
	}
	if (r < 20) {
		if (r == 10) return vec3(0.420, 0.302, 0.133); // #6b4d22
		if (r == 11) return vec3(0.604, 0.451, 0.216); // #9a7337
		if (r == 12) return vec3(0.769, 0.604, 0.322); // #c49a52
		if (r == 13) return vec3(0.863, 0.733, 0.451); // #dcbb73
		if (r == 14) return vec3(0.941, 0.847, 0.612); // #f0d89c
		return vec3(1.0, 0.953, 0.812);                // #fff3cf
	}
	if (r < 30) {
		if (r == 20) return vec3(0.122, 0.110, 0.102); // #1f1c1a
		if (r == 21) return vec3(0.239, 0.220, 0.200); // #3d3833
		if (r == 22) return vec3(0.373, 0.345, 0.314); // #5f5850
		if (r == 23) return vec3(0.522, 0.486, 0.439); // #857c70
		if (r == 24) return vec3(0.675, 0.635, 0.576); // #aca293
		return vec3(0.839, 0.804, 0.741);              // #d6cdbd
	}
	if (r < 40) {
		if (r == 30) return vec3(0.231, 0.184, 0.133); // #3b2f22
		if (r == 31) return vec3(0.549, 0.486, 0.369); // #8c7c5e
		if (r == 32) return vec3(0.784, 0.722, 0.580); // #c8b894
		if (r == 33) return vec3(0.914, 0.875, 0.769); // #e9dfc4
		return vec3(1.0, 0.984, 0.933);                // #fffbee
	}
	if (r == 40) return vec3(0.478, 0.180, 0.039); // #7a2e0a
	if (r == 41) return vec3(0.878, 0.404, 0.110); // #e0671c
	if (r == 42) return vec3(1.0, 0.702, 0.278);   // #ffb347
	if (r == 43) return vec3(1.0, 0.941, 0.722);   // #fff0b8
	if (r == 46) return vec3(1.0, 0.847, 0.290);   // #ffd84a
	if (r == 47) return vec3(1.0, 0.945, 0.659);   // #fff1a8
	return vec3(0.078, 0.047, 0.024);              // 45: #140c06
}

float ea_ease(float x) {
	x = clamp(x, 0.0, 1.0);
	return 1.0 - (1.0 - x) * (1.0 - x);
}

// Rachaduras radiais a partir do centro (`g` em px, círculo de raio R; `grow` 0..1 abre; `n` ≤ 8 braços). Devolve a
// distância ao braço mais perto menos a espessura (< 0 dentro do miolo) e, em `along`, quanto do braço (0 centro, 1 ponta).
float ea_cracks(vec2 g, float R, float grow, float seed, int n, float thick, out float along) {
	float best = 1e5;
	along = 1.0;
	for (int i = 0; i < 8; i++) {
		if (i >= n) break;
		float fi = float(i);
		float a = fi / float(n) * EA_TAU + (fm_hash(fi, seed, 1.0) - 0.5) * 0.7 + seed * 6.0;
		vec2 dir = vec2(cos(a), sin(a));
		vec2 perp = vec2(-dir.y, dir.x);
		float L = R * (0.55 + 0.4 * fm_hash(fi, seed, 2.0)) * grow;
		vec2 p1 = dir * L * 0.35 + perp * (fm_hash(fi, seed, 3.0) - 0.5) * R * 0.16;
		vec2 p2 = dir * L * 0.7 + perp * (fm_hash(fi, seed, 4.0) - 0.5) * R * 0.16;
		vec2 p3 = dir * L;
		float t1;
		float t2;
		float t3;
		float d1 = fm_seg(g, vec2(0.0), p1, t1);
		float d2 = fm_seg(g, p1, p2, t2);
		float d3 = fm_seg(g, p2, p3, t3);
		float al = d1 < d2 && d1 < d3 ? t1 * 0.35 : (d2 < d3 ? 0.35 + t2 * 0.35 : 0.7 + t3 * 0.3);
		float d = min(d1, min(d2, d3)) - mix(thick, 0.6, al);
		if (d < best) {
			best = d;
			along = al;
		}
	}
	return best;
}

// Estaca de pedra em pé, ponta para cima (`p` em px: x de lado, y para cima a partir da base; altura H, meia largura
// W na base). Devolve o índice da paleta ou −1. `tilt` inclina a estaca (px de desvio da ponta).
int ea_stake(vec2 p, float H, float W, float tilt) {
	if (p.y < -1.0 || p.y > H) return -1;
	float k = p.y / H;
	float cx = tilt * k;
	float hw = W * (1.0 - k) + 0.6;
	float x = p.x - cx;
	if (abs(x) > hw + 1.6) return -1;
	if (abs(x) > hw) return 20;
	// Faces: a da esquerda pega a luz, a da direita fica na sombra; um veio escuro a meio.
	float rel = x / max(hw, 0.5);
	if (k > 0.86) return 25;
	if (abs(rel + 0.1 - 0.25 * sin(p.y * 0.35)) < 0.12) return 21;
	return rel < -0.35 ? 24 : (rel < 0.3 ? 23 : 22);
}

// Osso visto de cima ao longo de +x, centrado na origem: haste de comprimento 2·L e espessura T, com dois nós em cada
// ponta. Devolve o índice da paleta (30..34) ou −1.
int ea_bone(vec2 p, float L, float T) {
	float knob = T * 1.05;
	vec2 a = vec2(abs(p.x), p.y);
	float dk = min(length(a - vec2(L, knob * 0.75)), length(a - vec2(L, -knob * 0.75))) - knob;
	float ds = (a.x < L ? abs(p.y) - T * 0.5 : 1e5);
	float d = min(dk, ds);
	if (d > 1.4) return -1;
	if (d > 0.0) return 30;
	if (p.y < -T * 0.15 && d < -0.6) return 34;
	return p.y > T * 0.35 ? 32 : 33;
}
