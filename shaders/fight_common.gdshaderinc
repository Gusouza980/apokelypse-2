// Peças comuns dos golpes de Lutador (plano 2026-12-06-golpes-lutador, T5): paleta, punho, estrela de impacto, poeira e
// riscos de velocidade, em células de 2 px. Usado por fx_fight.gdshader e shot_blob.gdshader. Precisa de
// forms_common.gdshaderinc ANTES (fm_hash, fm_noise, fm_bayer, fm_seg).
// Paleta (ft_col): 0..6 Lutador (contorno → branco, com o #e0533d do tipo no 3), 10..15 aura (azul-claro da Esfera de
// Aura), 20..24 poeira de chão (mais clara e amarelada que o chão da clareira, com sombra embaixo), 30..34 ki dourado
// (Explosão Focal, crítico), 40/41 fenda do chão. 100 + n = pedra de earth_common (ea_col).

const float FT_PX = 2.0;
const float FT_TAU = 6.2832;

vec3 ft_col(int r) {
	if (r < 10) {
		if (r <= 0) return vec3(0.165, 0.031, 0.024); // #2a0806
		if (r == 1) return vec3(0.431, 0.102, 0.071); // #6e1a12
		if (r == 2) return vec3(0.722, 0.188, 0.122); // #b8301f
		if (r == 3) return vec3(0.878, 0.325, 0.239); // #e0533d
		if (r == 4) return vec3(1.0, 0.604, 0.420);   // #ff9a6b
		if (r == 5) return vec3(1.0, 0.886, 0.784);   // #ffe2c8
		return vec3(1.0);
	}
	if (r < 20) {
		if (r == 10) return vec3(0.043, 0.122, 0.290); // #0b1f4a
		if (r == 11) return vec3(0.114, 0.310, 0.659); // #1d4fa8
		if (r == 12) return vec3(0.227, 0.549, 0.941); // #3a8cf0
		if (r == 13) return vec3(0.486, 0.784, 1.0);   // #7cc8ff
		if (r == 14) return vec3(0.784, 0.941, 1.0);   // #c8f0ff
		return vec3(1.0);
	}
	if (r < 30) {
		if (r == 20) return vec3(0.231, 0.173, 0.110); // #3b2c1c
		if (r == 21) return vec3(0.420, 0.333, 0.220); // #6b5538
		if (r == 22) return vec3(0.604, 0.502, 0.376); // #9a8060
		if (r == 23) return vec3(0.769, 0.678, 0.525); // #c4ad86
		return vec3(0.902, 0.847, 0.714);              // #e6d8b6
	}
	if (r < 40) {
		if (r == 30) return vec3(0.353, 0.165, 0.016); // #5a2a04
		if (r == 31) return vec3(0.753, 0.384, 0.055); // #c0620e
		if (r == 32) return vec3(0.961, 0.651, 0.137); // #f5a623
		if (r == 33) return vec3(1.0, 0.839, 0.353);   // #ffd65a
		return vec3(1.0, 0.957, 0.753);                // #fff4c0
	}
	if (r == 40) return vec3(0.071, 0.039, 0.020); // #120a05
	return vec3(0.227, 0.141, 0.078);              // 41: #3a2414
}

float ft_ease(float x) {
	x = clamp(x, 0.0, 1.0);
	return 1.0 - (1.0 - x) * (1.0 - x);
}

float ft_box(vec2 p, vec2 b, float r) {
	vec2 d = abs(p) - b + vec2(r);
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - r;
}

// Punho fechado de lado, apontado para +x (`p` em px, centro no meio da mão; `s` = meia largura). Luva de energia na cor do
// tipo: contorno escuro, luz em cima, sombra embaixo, sulcos dos nós dos dedos na frente, polegar dobrado e faixa branca no
// pulso. Devolve o índice da paleta ou −1; `glow` > 0 pinta o halo pontilhado em volta.
int ft_fist(vec2 p, float s, float glow, vec2 cell) {
	float body = ft_box(p - vec2(s * 0.08, 0.0), vec2(s * 0.62, s * 0.56), s * 0.3);
	float wrist = ft_box(p - vec2(-s * 0.78, s * 0.04), vec2(s * 0.34, s * 0.36), s * 0.1);
	float d = min(body, wrist);
	if (d > 2.0) {
		if (glow > 0.0 && d < 2.0 + glow && fm_bayer(cell) < 0.55 * (1.0 - (d - 2.0) / glow)) return 4;
		return -1;
	}
	if (d > 0.0) return 0;
	if (wrist < 0.0 && body > -0.5) {
		// faixa do pulso
		return abs(fract(p.x / 4.0) - 0.5) < 0.2 ? 4 : 5;
	}
	float x = p.x - s * 0.08;
	// nós dos dedos: sulcos curtos na frente
	if (x > s * 0.18 && (abs(p.y + s * 0.2) < 1.0 || abs(p.y - s * 0.16) < 1.0)) return 1;
	// polegar dobrado por baixo dos dedos
	if (abs(p.y - s * 0.3) < 1.0 && x < s * 0.25 && x > -s * 0.45) return 1;
	if (x > s * 0.42 && p.y < 0.0) return 6;
	if (p.y < -s * 0.22) return 5;
	if (p.y > s * 0.3) return 2;
	return p.y < 0.05 * s ? 4 : 3;
}

// Estrela de impacto de 4 pontas (`k` = afinamento das pontas, 3 a 5), girada por `rot`. Devolve 0 fora; 1 borda; 2 miolo.
int ft_star4(vec2 p, float S, float rot, float k) {
	float c = cos(rot);
	float s = sin(rot);
	vec2 q = vec2(c * p.x + s * p.y, -s * p.x + c * p.y);
	float a = min(abs(q.x) + abs(q.y) * k, abs(q.y) + abs(q.x) * k);
	if (a > S) return 0;
	return a > S * 0.55 ? 1 : 2;
}

// Riscos de velocidade atrás de algo que anda para +x: faixas horizontais de `lane` px, cada uma com início próprio. `x0`
// = onde os riscos terminam (a frente); devolve 0..1 (1 = perto da frente) ou −1.
float ft_streak(vec2 p, float x0, float len, float lane, float seed) {
	float ln = floor(p.y / lane);
	float h = fm_hash(ln, seed, 3.0);
	if (h < 0.35) return -1.0;
	float back = x0 - p.x;
	float L = len * (0.45 + 0.55 * fm_hash(ln, seed, 4.0));
	float st = len * 0.15 * fm_hash(ln, seed, 5.0);
	if (back < st || back > st + L) return -1.0;
	if (abs(fract(p.y / lane) - 0.5) > 0.3) return -1.0;
	return 1.0 - (back - st) / L;
}

// Nuvem de poeira em torrões (não algodão): contorno irregular por ruído, luz em cima, sombra embaixo e base escura; some
// por pontilhado (`gone` 0..1). `g` e `c` em px; devolve 20..24 ou −1.
int ft_dust(vec2 g, vec2 c, float r, float seed, float gone, vec2 cell) {
	vec2 d = g - c;
	float an = atan(d.y, d.x);
	float edge = r * (0.72 + 0.4 * fm_noise(vec2(an * 1.6 + seed * 13.0, seed * 7.0))) * (1.0 - 0.75 * gone);
	float l = length(d * vec2(1.0, 1.25));
	if (l > edge || edge < 1.5) return -1;
	if (gone > 0.6 && fm_bayer(cell) < (gone - 0.6) * 2.5) return -1;
	float k = d.y / max(edge, 1.0);
	if (l > edge - 2.0) return k > 0.1 ? 21 : 22;
	if (k < -0.35) return 24;
	if (k < 0.2) return 23;
	return 22;
}
