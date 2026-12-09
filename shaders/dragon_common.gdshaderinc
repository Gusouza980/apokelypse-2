// Peças comuns dos golpes de Dragão (plano 2026-12-06-golpes-dragao, T6): paleta, escamas, raio serpenteante e estilhaço de
// cristal, em células de 2 px. Usado por fx_dragon_type.gdshader e shot_blob.gdshader. Precisa de forms_common.gdshaderinc
// ANTES (fm_hash, fm_noise, fm_bayer, fm_seg).
// Paleta (dr_col): 0..7 energia de Dragão (contorno índigo → violeta → cobalto → ciano-elétrico → branco), 10..13 ouro dos olhos e
// das escamas, 20/21 vazio da fenda (preto-violeta), 30..33 escama azul (Muda, Rajada de Escamas), 40..42 fúria (magenta-violeta
// do Enfado, sem laranja), 50 branco, 60/61 cansaço (cinza-violeta).

const float DR_PX = 2.0;
const float DR_TAU = 6.2832;

vec3 dr_col(int r) {
	if (r < 10) {
		if (r <= 0) return vec3(0.063, 0.035, 0.165); // #10092a
		if (r == 1) return vec3(0.161, 0.086, 0.388); // #291663
		if (r == 2) return vec3(0.267, 0.153, 0.678); // #4427ad
		if (r == 3) return vec3(0.365, 0.318, 0.949); // #5d51f2
		if (r == 4) return vec3(0.247, 0.553, 1.0);   // #3f8dff
		if (r == 5) return vec3(0.396, 0.847, 1.0);   // #65d8ff
		if (r == 6) return vec3(0.820, 0.957, 1.0);   // #d1f4ff
		return vec3(1.0);
	}
	if (r < 20) {
		if (r == 10) return vec3(0.420, 0.290, 0.071); // #6b4a12
		if (r == 11) return vec3(0.784, 0.573, 0.165); // #c8922a
		if (r == 12) return vec3(1.0, 0.831, 0.369);   // #ffd45e
		return vec3(1.0, 0.949, 0.69);                 // #fff2b0
	}
	if (r < 30) {
		if (r == 20) return vec3(0.02, 0.012, 0.047);  // #05030c
		return vec3(0.078, 0.039, 0.165);              // #140a2a
	}
	if (r < 40) {
		if (r == 30) return vec3(0.114, 0.247, 0.561); // #1d3f8f
		if (r == 31) return vec3(0.184, 0.42, 0.839);  // #2f6bd6
		if (r == 32) return vec3(0.388, 0.71, 1.0);    // #63b5ff
		return vec3(0.788, 0.925, 1.0);                // #c9ecff
	}
	if (r < 50) {
		if (r == 40) return vec3(0.353, 0.078, 0.376); // #5a1460
		if (r == 41) return vec3(0.69, 0.173, 0.722);  // #b02cb8
		return vec3(1.0, 0.416, 0.91);                 // #ff6ae8
	}
	if (r == 60) return vec3(0.42, 0.38, 0.52);
	if (r == 61) return vec3(0.66, 0.62, 0.76);
	return vec3(1.0);
}

float dr_ease(float x) {
	x = clamp(x, 0.0, 1.0);
	return 1.0 - (1.0 - x) * (1.0 - x);
}

vec2 dr_rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x + s * p.y, -s * p.x + c * p.y);
}

// Calor 0..1 → rampa de energia (1 índigo ... 7 branco).
int dr_heat(float h) {
	if (h > 0.9) return 7;
	if (h > 0.75) return 6;
	if (h > 0.58) return 5;
	if (h > 0.42) return 4;
	if (h > 0.26) return 3;
	if (h > 0.12) return 2;
	return 1;
}

// Escamas sobrepostas (fileiras de meias-luas) no plano `p`, tamanho `s` px: 1 na borda da escama, 0 dentro.
float dr_scales(vec2 p, float s) {
	vec2 c = vec2(p.x / s, p.y / (s * 0.75));
	float row = floor(c.y);
	c.x += mod(row, 2.0) * 0.5;
	vec2 f = fract(c) - vec2(0.5, 0.0);
	float d = length(vec2(f.x, f.y * 1.3));
	return (abs(d - 0.5) < 0.12 && f.y < 0.62) ? 1.0 : 0.0;
}

// Estilhaço de cristal (losango alongado em +x, girado por `rot`): 0 contorno, 3..7 faces e ponta clara. −1 fora.
int dr_crystal(vec2 p, float L, float W, float rot) {
	vec2 q = dr_rot(p, rot);
	float d = abs(q.x) / L + abs(q.y) / W;
	if (d > 1.0 + 1.6 / max(W, 1.0)) return -1;
	if (d > 1.0) return 0;
	if (q.x > L * 0.4) return 7;
	if (abs(q.y) < W * 0.22) return 6;
	return q.y < 0.0 ? 5 : 3;
}

// Faísca de 4 pontas: 0 fora, 1 borda, 2 miolo.
int dr_star(vec2 p, float S, float rot) {
	vec2 q = dr_rot(p, rot);
	float a = min(abs(q.x) + abs(q.y) * 3.5, abs(q.y) + abs(q.x) * 3.5);
	if (a > S) return 0;
	return a > S * 0.5 ? 1 : 2;
}

// Escama azul (escudo arredondado com ponta para +x), girada por `rot`; `flip` 0..1 é a largura aparente do giro.
// 30..33 ou −1 (33 = brilho). `glow` acende a borda em ciano (Muda completa).
int dr_scale(vec2 p, float R, float rot, float flip, bool glow) {
	vec2 q = dr_rot(p, rot);
	q.y /= max(flip, 0.15);
	float d = q.x < 0.0 ? length(q) / R : (abs(q.y) / R + q.x / (R * 1.6));
	if (d > 1.0 + 1.4 / max(R * flip, 1.0)) return -1;
	if (d > 1.0) return glow ? 5 : 30;
	if (q.y < -R * 0.2 && q.x < R * 0.2) return 33;
	if (abs(q.y) < 0.9 && q.x > -R * 0.6) return 31;
	return d > 0.7 ? 31 : 32;
}
