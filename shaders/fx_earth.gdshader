shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Golpes de Terra (plano 2026-12-05-golpes-terra, T5). Desenho do Godot, não o do web: lama molhada que brilha, areia
// clara que gira, pedra cinza com faces de luz e sombra, osso marfim e brasa nas rachaduras; células de 2 px nos eixos
// do mundo, como os outros efeitos de golpe. O chão fica achatado na vertical (o quad já vem achatado; o shader desfaz
// o achatamento para medir em px de raio), e cada anel desenhado no raio R é o raio que acerta.
// Paleta e peças em earth_common.gdshaderinc. INSTANCE_CUSTOM: x = progresso 0..1 (camadas vivas: idade ou relógio),
// y = seed, z = parâmetro, w = modo.
// FireFx, chão:
//   0 pulso do Tremor (z: 0 pulso, 1 Sacudida, 2 Sacudida evoluída); quad = 2 × (raio + 10), achatado
//   1 cratera de impacto com o anel no raio do acerto (z = força 0..1 + 10 × variante: 0 terra, 1 areia, 2 lama, 3 brasa);
//     quad = 2 × (raio + 8), achatado
//   2 sulco do Cavar (girado; z = fração da vida em que o montinho anda); quad = (comprimento + 16) × 22
//   3 montinho de terra que corre sob o chão (Cavar); quad 40 × 30
//   4 mancha de lama no chão (gota que erra, estouro da Bomba de Lama); quad = 2r × 2r achatado
//   5 elo de rachadura da cadeia dos Espinhos (girado; z = fração da vida do pavio); quad = (comprimento + 16) × 16
// FireFx, ar:
//   10 estouro de terra (z = força + 10 × variante: 0 terra, 1 pedra, 2 areia); quad = 2 × (raio + 16)
//   11 respingo de lama (Bomba de Lama; z = 1 evoluída); quad = 2 × (raio + 12)
//   12 Clava de Osso (girado na mira; z = arco × sentido, |z| ≥ 10 evoluída); quad = 2 × (raio + 14)
//   13 coluna de areia ou poeira do desabamento (z = 0 areia, 1 poeira); quad = (2r + 16) × altura, chão 8 px acima da base
//   14 estaca que fica e se desfaz (Mil Flechas); quad 32 × 64, chão 10 px acima da base
//   15 erupção de pedras da Magnitude (z = magnitude 0..1, 1 = ouro, < 0 linha lateral); quad = lado, chão 8 px acima
//   20 estalo pequeno (camada própria: podem ser dezenas; z = 0 lama, 1 pedra, 2 osso); quad 28
//   30 Ancorado no pé do inimigo (camada própria; z = acúmulos 1..6); quad 36 × 20 centrado nos pés
// Camadas vivas do AreaSystem (x = idade/relógio):
//   40 poço da Tumba de Areia (z = tempo que falta + 100 evoluída); quad = 2 × (raio + 8), achatado
//   41 Espinho armado (z = tempo que falta + 100 pavio aceso + 200 evoluído); quad 36 × 44, chão 8 px acima da base
//   42 estaca caindo (x = queda 0..1; z = 1 evoluída); quad 30 × (ALTURA + 50), chão 10 px acima da base
//   43 sombra e alvo da estaca (x = queda 0..1); quad = 2 × (raio + 6), achatado
//   44 broca da Corrida Perfurante (girada; y = rampa 0..1, z = largura); quad = (ponta + 16) × (largura + 20), a boca
//      8 px depois do começo
// Terreno (TerrainFx; x = idade, y = seed + 2 se desaba, z = tempo que falta):
//   50 lama, 51 rocha, 52 areia (quad = 2 × (raio + 6), achatado), 53 estaca (quad = 2 × (raio + 4) × (raio × 2 × achatado + 58),
//   chão a raio × achatado + 4 px da base do quad)

#include "res://shaders/forms_common.gdshaderinc"
#include "res://shaders/earth_common.gdshaderinc"

const float FALL_H = 110.0; // altura de onde a estaca cai (area_system.gd ARROW_FALL_H)
const float GROUND_FLAT = 0.8; // achatamento do chão (terrain_fx.gd FLAT); só a estaca cravada precisa dele aqui

varying vec4 fx;
varying vec2 size_px;
varying vec2 axis;

void vertex() {
	fx = INSTANCE_CUSTOM;
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
	axis = normalize(MODEL_MATRIX[0].xy);
}

// Pedra pontuda saindo do chão (base em y = 0, para cima = −y na tela). `p` em px. Devolve o índice ou −1.
int spike_rank(vec2 p, float H, float W, float lean, bool dark, bool gold) {
	float up = -p.y;
	if (up < -1.0 || up > H || H < 1.0) return -1;
	float k = up / H;
	float hw = W * (1.0 - k) + 0.5;
	float x = p.x - lean * k;
	if (abs(x) > hw + 1.6) return -1;
	if (abs(x) > hw) return 20;
	float rel = x / max(hw, 0.5);
	if (gold && abs(rel - 0.15 + 0.2 * sin(up * 0.4)) < 0.14) return k > 0.5 ? 47 : 46;
	if (k > 0.82) return dark ? 23 : 25;
	int base = dark ? -1 : 0;
	return (rel < -0.3 ? 24 : (rel < 0.35 ? 23 : 22)) + base;
}

void fragment() {
	float u = fx.x;
	float seed = fx.y;
	float par = fx.z;
	float mode = fx.w;
	vec2 q0 = (UV - 0.5) * size_px;
	// Célula de 2 px nos eixos do mundo, de volta aos eixos do quad.
	vec2 w = vec2(q0.x * axis.x - q0.y * axis.y, q0.x * axis.y + q0.y * axis.x);
	vec2 cell = floor(w / EA_PX);
	w = (cell + 0.5) * EA_PX;
	vec2 q = vec2(w.x * axis.x + w.y * axis.y, -w.x * axis.y + w.y * axis.x);
	float flat_k = size_px.x / max(size_px.y, 1.0);
	vec2 g = vec2(q.x, q.y * flat_k);
	float l = length(g);
	float ang = atan(g.y, g.x);
	int rank = -1;
	float alpha = 1.0;
	float tm = TIME;

	if (mode < 0.5) {
		// Pulso do Tremor: anel de poeira que corre até o raio e fica um instante; a Sacudida tem dois anéis, racha o
		// chão e afunda o centro; evoluída, as rachaduras brilham em brasa.
		float R = size_px.x * 0.5 - 10.0;
		bool big = par > 0.5;
		bool evo = par > 1.5;
		float jag = (fm_noise(vec2(ang * 5.0 + seed * 30.0, seed)) - 0.5) * 3.0;
		for (int k = 0; k < 2; k++) {
			if (k == 1 && !big) break;
			float v = (u - float(k) * 0.14) / 0.38;
			if (v < 0.0) continue;
			float rr = R * (k == 0 ? ea_ease(v) : 0.55 + 0.45 * ea_ease(v));
			float th = (big ? 4.5 : 3.0) * (1.0 - 0.6 * clamp(v - 1.0, 0.0, 1.0)) + 0.8;
			float d = l + jag - rr;
			if (abs(d) < th) {
				rank = g.y < 0.0 ? 14 : 13;
				if (d > th - 1.6) rank = 11;
				alpha = v < 1.0 ? 1.0 : 0.85;
			} else if (d < 0.0 && d > -R * 0.3 && rank < 0 && fm_bayer(cell + float(k)) < 0.35 * (1.0 - clamp(v * 0.8, 0.0, 1.0))) {
				rank = 12;
				alpha = 0.7;
			}
		}
		if (big) {
			float along;
			float c = ea_cracks(g, R * 0.95, ea_ease(u / 0.12), seed, 7, 2.2, along);
			if (c < 0.0) {
				rank = evo && u < 0.55 ? (along < 0.5 ? 43 - int(u * 4.0) : 41) : 45;
			} else if (c < 1.4 && rank < 0) {
				rank = evo ? 40 : 2;
			}
			float crater = R * 0.16;
			if (l < crater) rank = l < crater * 0.6 ? 0 : 1;
			else if (l < crater + 1.6 && rank != 45) rank = 4;
		}
		alpha *= 1.0 - smoothstep(0.65, 1.0, u);
	} else if (mode < 1.5) {
		// Cratera de impacto: onda de choque que chega ao raio do acerto e fica marcada; terra racha, areia afunda, lama
		// espirra, brasa racha acesa.
		float variant = floor(par / 10.0 + 0.001);
		float s = clamp(par - variant * 10.0, 0.0, 1.0);
		float R = size_px.x * 0.5 - 8.0;
		float v = u / 0.28;
		float rr = R * ea_ease(v);
		float jag = (fm_noise(vec2(ang * 6.0 + seed * 20.0, 1.0)) - 0.5) * 2.5;
		float d = l + jag - rr;
		float th = (2.0 + 2.5 * s) * (1.0 - 0.5 * clamp(v - 1.0, 0.0, 1.0)) + 0.6;
		if (u < 0.7 && abs(d) < th) {
			rank = variant > 0.5 && variant < 1.5 ? (g.y < 0.0 ? 15 : 14) : (g.y < 0.0 ? 14 : 12);
			if (d > th - 1.4) rank = variant > 1.5 && variant < 2.5 ? 1 : 11;
		} else if (d < 0.0 && d > -R * 0.2 && u < 0.3 && fm_bayer(cell) < 0.2 * (1.0 - u / 0.3)) {
			rank = variant > 1.5 && variant < 2.5 ? 2 : 13;
			alpha = 0.7;
		}
		if (variant < 0.5 || variant > 2.5) {
			float along;
			int n = 5 + int(s * 3.0);
			float c = ea_cracks(g, R * 0.9, ea_ease(u / 0.1), seed, n, 1.6 + s, along);
			if (c < 0.0) rank = variant > 2.5 && u < 0.5 ? (along < 0.4 ? 43 : 42) : 45;
			else if (c < 1.4 && rank < 0) rank = variant > 2.5 ? 40 : 1;
			float crater = R * (0.14 + 0.08 * s);
			if (l < crater) rank = l < crater * 0.55 ? 0 : (g.y < 0.0 ? 1 : 2);
			else if (l < crater + 1.6 && rank != 45) rank = g.y < 0.0 ? 2 : 4;
		} else if (variant < 1.5) {
			// Areia: o chão afunda em anéis que correm para o centro.
			float pit = R * 0.7;
			if (l < pit) {
				float rings = fract(l / 7.0 + u * 3.0 + seed);
				int r2 = l < pit * 0.25 ? 10 : (rings < 0.4 ? 11 : 12);
				rank = r2;
				alpha = 0.9;
			}
		} else {
			// Lama: mancha molhada de borda irregular e pingos.
			float edge = R * (0.5 + 0.18 * fm_noise(vec2(ang * 3.0 + seed * 9.0, 2.0)));
			if (l < edge) {
				rank = l > edge - 2.0 ? 0 : 1;
				if (g.y < 0.0 && l > edge * 0.45 && l < edge * 0.6 && fm_hash(cell.x, cell.y, seed) > 0.8) rank = 5;
			}
		}
		alpha *= 1.0 - smoothstep(0.6, 1.0, u);
	} else if (mode < 2.5) {
		// Sulco do Cavar: terra revirada aparece atrás do montinho e assenta.
		float L = size_px.x - 16.0;
		float x = q.x + L * 0.5;
		float reveal = L * clamp(u / max(par, 0.01), 0.0, 1.0);
		if (x >= -2.0 && x <= reveal) {
			float wob = (fm_noise(vec2(x * 0.15, seed * 7.0)) - 0.5) * 3.0;
			float y = q.y - wob;
			float side_n = fm_noise(vec2(x * 0.25 + (y < 0.0 ? 0.0 : 17.0), seed * 3.0));
			float rid = abs(abs(y) - 5.0 - side_n * 1.5);
			// sulco escuro no meio, torrões revirados dos lados (com falhas) e terra solta em volta
			if (abs(y) < 2.0) rank = fm_bayer(cell) < 0.75 ? 1 : 2;
			else if (rid < 1.8 && side_n > 0.3) rank = y < 0.0 ? 4 : 3;
			else if (rid < 3.0 && side_n > 0.3) rank = 0;
			if (rank < 0 && abs(y) < 11.0 && fm_hash(cell.x, cell.y, seed) > 0.88) rank = fm_hash(cell.y, cell.x, seed) > 0.5 ? 3 : 2;
		}
		alpha = 1.0 - smoothstep(0.55, 1.0, u);
	} else if (mode < 3.5) {
		// Montinho de terra que corre sob o chão: corcova que treme e solta pedrinhas.
		vec2 p = q - vec2(sin(u * 70.0 + seed * 9.0) * 1.0, 6.0);
		float n = fm_noise(vec2(p.x * 0.3 + u * 20.0, seed * 5.0)) - 0.5;
		float e = length(vec2(p.x / 15.0, p.y / (10.0 + n * 3.0)));
		if (p.y < 3.0 && e < 1.0) {
			rank = e > 0.86 ? 0 : (p.x - p.y * 0.8 < -6.0 ? 4 : (p.x > 5.0 ? 2 : 3));
			if (fm_hash(cell.x, cell.y, 3.0) > 0.88) rank = 1;
		} else if (p.y >= 3.0 && p.y < 6.0 && abs(p.x) < 19.0 && fm_bayer(cell) < 0.5) {
			rank = 1;
			alpha = 0.6;
		}
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float hop = abs(sin(u * 18.0 + fi * 2.1)) * (6.0 + fi * 2.0);
			vec2 c = vec2((fm_hash(fi, seed, 7.0) - 0.5) * 20.0, -8.0 - hop);
			vec2 d = p - c;
			if (abs(d.x) < 1.6 + fi * 0.5 && abs(d.y) < 1.6) rank = d.y < 0.0 ? 24 : 22;
		}
	} else if (mode < 4.5) {
		// Mancha de lama: poça escura e brilhante que seca.
		float R = size_px.x * 0.5;
		float edge = R * (0.62 + 0.2 * fm_noise(vec2(ang * 2.5 + seed * 13.0, 0.5)));
		if (l < edge) {
			rank = l > edge - 2.0 ? 0 : (l > edge - 4.0 ? 2 : 1);
			if (g.y < -edge * 0.2 && g.x < 0.0 && l < edge * 0.55 && fm_hash(cell.x, cell.y, seed) > 0.75) rank = 5;
		}
		for (int i = 0; i < 5; i++) {
			float fi = float(i);
			float a = fm_hash(fi, seed, 3.0) * EA_TAU;
			vec2 c = vec2(cos(a), sin(a)) * R * (0.75 + 0.2 * fm_hash(fi, seed, 4.0));
			if (length(g - c) < 2.2 + fi * 0.3) rank = 1;
		}
		alpha = 0.92 * (1.0 - smoothstep(0.55, 1.0, u));
	} else if (mode < 5.5) {
		// Elo da cadeia dos Espinhos: a rachadura corre de um espinho ao outro com brasa na frente e fica escura.
		float L = size_px.x - 16.0;
		float x = q.x + L * 0.5;
		float head = L * clamp(u / max(par, 0.01), 0.0, 1.0);
		if (x >= 0.0 && x <= head) {
			float y0 = (fm_noise(vec2(x * 0.11, seed * 9.0)) - 0.5) * 7.0 + (fm_noise(vec2(x * 0.4, seed)) - 0.5) * 2.0;
			float d = abs(q.y - y0);
			bool hot = head - x < 18.0 && u < par + 0.05;
			if (d < 1.1) rank = hot ? 43 : (u < par + 0.2 ? 41 : 45);
			else if (d < 2.6) rank = hot ? 41 : 1;
			else if (d < 3.6 && fm_bayer(cell) < 0.5) {
				rank = 2;
				alpha = 0.7;
			}
		}
		alpha *= 1.0 - smoothstep(0.7, 1.0, u);
	} else if (mode < 10.5) {
		// Estouro de terra: torrões em arco, nuvem de poeira e clarão no centro.
		float variant = floor(par / 10.0 + 0.001);
		float s = clamp(par - variant * 10.0, 0.0, 1.0);
		float R = size_px.x * 0.5 - 16.0;
		int dust0 = variant > 1.5 ? 13 : (variant > 0.5 ? 23 : 12);
		// nuvem
		float puff = R * (0.25 + 0.7 * ea_ease(u / 0.6));
		float n = fm_noise(vec2(ang * 4.0 + seed * 11.0, l * 0.08 - u * 2.0));
		vec2 gp = g + vec2(0.0, 6.0 * u);
		float lp = length(gp);
		if (lp < puff * (0.75 + 0.4 * n) && lp > puff * 0.35 * (1.0 - u) && fm_bayer(cell) < 0.7 - u * 1.1 + (n - 0.5) * 0.6) {
			rank = n > 0.6 ? dust0 + 1 : dust0;
			if (variant < 0.5 && n < 0.3) rank = 11;
			alpha = 0.75;
		}
		if (u < 0.18 && l < R * 0.35 * (0.5 + u * 3.0)) {
			rank = l < R * 0.15 ? 15 : 14;
			alpha = 1.0;
		}
		int pieces = 8 + int(s * 6.0);
		for (int i = 0; i < 14; i++) {
			if (i >= pieces) break;
			float fi = float(i);
			float a = (fi + fm_hash(fi, seed, 1.0) * 0.8) / float(pieces) * EA_TAU;
			float far = R * (0.55 + 0.5 * fm_hash(fi, seed, 2.0)) * ea_ease(u * 1.4);
			float up = 4.0 * R * (0.25 + 0.35 * fm_hash(fi, seed, 3.0)) * u * (1.0 - u);
			vec2 c = vec2(cos(a) * far, sin(a) * far * 0.6 - up);
			float sz = 1.8 + 1.8 * fm_hash(fi, seed, 4.0) + s;
			vec2 d = q - c;
			if (abs(d.x) < sz && abs(d.y) < sz * 0.85 && u < 0.92) {
				if (variant > 0.5 && variant < 1.5) rank = d.y < 0.0 ? 24 : (d.x > 0.0 ? 21 : 22);
				else if (variant > 1.5) rank = d.y < 0.0 ? 14 : 12;
				else rank = d.y < 0.0 ? 4 : (d.x > 0.0 ? 1 : 2);
				alpha = 1.0;
			}
		}
		alpha *= 1.0 - smoothstep(0.75, 1.0, u);
	} else if (mode < 11.5) {
		// Respingo de lama: coroa que sobe e gotas grossas que caem em arco, com brilho molhado.
		float R = size_px.x * 0.5 - 12.0;
		bool evo = par > 0.5;
		float crown = R * (0.25 + 0.35 * ea_ease(u / 0.3));
		if (u < 0.4) {
			float e = length(vec2(q.x, q.y * 2.2 - 6.0));
			float rise = (1.0 - u / 0.4) * (8.0 + 6.0 * fm_noise(vec2(ang * 6.0 + seed * 4.0, 0.0)));
			if (abs(e - crown) < 3.5 && q.y < 4.0 && q.y > -rise) rank = q.y < -rise + 2.0 ? 4 : (abs(e - crown) > 2.0 ? 0 : 2);
		}
		int drops = evo ? 18 : 12;
		for (int i = 0; i < 18; i++) {
			if (i >= drops) break;
			float fi = float(i);
			float a = (fi + fm_hash(fi, seed, 1.0)) / float(drops) * EA_TAU;
			float far = R * (0.4 + 0.6 * fm_hash(fi, seed, 2.0)) * ea_ease(u * 1.2);
			float up = 4.0 * R * (0.3 + 0.4 * fm_hash(fi, seed, 3.0)) * u * (1.0 - u);
			vec2 c = vec2(cos(a) * far, sin(a) * far * 0.55 - up);
			float sz = (evo ? 3.6 : 3.0) + 2.0 * fm_hash(fi, seed, 4.0);
			vec2 d = q - c;
			float dl = length(d * vec2(1.0, 1.0 + 0.4 * u));
			if (dl < sz) rank = dl > sz - 1.2 ? 0 : (d.y < -sz * 0.3 && d.x < 0.0 ? 5 : 2);
		}
		alpha = 1.0 - smoothstep(0.7, 1.0, u);
	} else if (mode < 12.5) {
		// Clava de Osso: o osso varre o arco do golpe e deixa um rastro de poeira; a borda do rastro é o raio que acerta.
		float R = size_px.x * 0.5 - 14.0;
		bool evo = abs(par) >= 10.0;
		float arc = abs(par) - (evo ? 10.0 : 0.0);
		float dirs = par < 0.0 ? -1.0 : 1.0;
		float sw = ea_ease(u / 0.38);
		float a0 = -dirs * arc * 0.5;
		float cur = a0 + dirs * arc * sw;
		float la = atan(q.y, q.x);
		float lq = length(q);
		// rastro: entre o começo e o osso, mais forte perto dele
		float behind = (cur - la) * dirs;
		if (behind > 0.0 && behind < arc * sw + 0.02 && lq > R * 0.3 && lq < R + 1.0 && u < 0.7) {
			float k = behind / max(arc * sw, 0.01);
			float fade = (1.0 - k) * (1.0 - u / 0.7);
			if (fm_bayer(cell) < fade * 1.1) {
				rank = lq > R - 2.0 ? (evo ? 41 : 34) : (evo && k < 0.3 ? 42 : (k < 0.35 ? 33 : 32));
				alpha = 0.55 + 0.4 * fade;
			}
		}
		// o osso na ponta do giro
		vec2 dir = vec2(cos(cur), sin(cur));
		vec2 lp = vec2(dot(q, dir), dot(q, vec2(-dir.y, dir.x)));
		float half_len = R * 0.36;
		int b = ea_bone(lp - vec2(R * 0.62, 0.0), half_len, evo ? 6.0 : 5.0);
		if (b >= 0 && u < 0.85) {
			rank = b;
			alpha = 1.0;
			if (evo && b != 30 && fm_noise(lp * 0.5 + seed * 4.0) > 0.68) rank = b == 34 ? 24 : 22;
		}
		alpha *= 1.0 - smoothstep(0.7, 1.0, u);
	} else if (mode < 13.5) {
		// Coluna do desabamento: nuvens de areia ou poeira sobem do chão, abrem e se desfazem.
		float floor_y = size_px.y * 0.5 - 8.0;
		float R = size_px.x * 0.5 - 8.0;
		float H = size_px.y - 16.0;
		bool dust = par > 0.5;
		float best = -1.0;
		for (int i = 0; i < 7; i++) {
			float fi = float(i);
			float hk = 0.1 + 0.8 * fi / 6.0;
			float rise = ea_ease((u - fi * 0.03) / 0.45);
			float rad = R * (0.32 + 0.18 * fm_hash(fi, seed, 1.0)) * (0.55 + 0.6 * rise) * (1.0 - 0.45 * hk);
			float cx = (fm_hash(fi, seed, 2.0) - 0.5) * (R - rad) * 1.4;
			float cy = floor_y - rad * 0.6 - (H - rad * 1.6) * hk * rise;
			vec2 d = q - vec2(cx + sin(tm * 3.0 + fi) * 1.5, cy);
			float n = fm_noise(d * 0.18 + vec2(seed * 7.0 + fi, -tm * 1.5));
			float e = length(d) / max(rad * (0.8 + 0.35 * n), 1.0);
			if (e < 1.0 && rise > 0.0) {
				float dens = (1.0 - smoothstep(0.3, 1.0, u)) * 1.3 - smoothstep(0.55, 1.0, e) * 0.9 - hk * 0.3;
				if (fm_bayer(cell + fi) < dens && 1.0 - e > best) {
					best = 1.0 - e;
					float lit = -d.y / max(rad, 1.0) - d.x / max(rad, 1.0) * 0.4;
					rank = dust ? (lit > 0.35 ? 13 : (lit > -0.3 ? 12 : 11)) : (lit > 0.35 ? 15 : (lit > -0.3 ? 14 : 13));
					if (e > 0.82) rank = dust ? 11 : 12;
					alpha = 0.9;
				}
			}
		}
		// anel na base
		vec2 gb = vec2(q.x, (q.y - floor_y) * 2.6);
		float lb = length(gb);
		float rb = R * (0.6 + 0.4 * ea_ease(u / 0.4));
		if (rank < 0 && abs(lb - rb) < 2.0 && u < 0.6) {
			rank = dust ? 12 : 14;
			alpha = 1.0 - u / 0.6;
		}
	} else if (mode < 14.5) {
		// Estaca que crava e se desfaz em pedaços.
		float floor_y = size_px.y * 0.5 - 10.0;
		vec2 p = vec2(q.x, floor_y - q.y);
		float tilt = (seed - 0.5) * 8.0;
		float br = clamp((u - 0.55) / 0.45, 0.0, 1.0);
		float shake = u < 0.12 ? sin(u * 200.0) * (1.0 - u / 0.12) * 1.5 : 0.0;
		if (br <= 0.0) {
			rank = ea_stake(p - vec2(shake, 0.0), 40.0, 5.0, tilt);
		} else {
			// quatro pedaços que caem e somem
			for (int i = 0; i < 4; i++) {
				float fi = float(i);
				vec2 c = vec2(tilt * (0.2 + 0.2 * fi) + (fi - 1.5) * 5.0 * br, 34.0 - fi * 9.0 - 30.0 * br * br * (1.0 - fi * 0.15));
				vec2 d = p - c;
				if (abs(d.x) < 3.0 - fi * 0.3 && abs(d.y) < 3.5) rank = d.x < 0.0 ? 24 : 22;
			}
			alpha = 1.0 - br;
		}
		vec2 gb = vec2(q.x, (q.y - floor_y) * 2.4);
		float lb = length(gb);
		if (rank < 0 && lb < 10.0 && fm_bayer(cell) < 0.7) rank = lb < 5.0 ? 45 : 1;
	} else if (mode < 15.5) {
		// Erupção da Magnitude: pedras pontudas rompem o chão, ficam um instante e afundam.
		bool side = par < 0.0;
		bool gold = par > 0.99;
		float m = clamp(abs(par), 0.0, 1.0);
		float floor_y = size_px.y * 0.5 - 8.0;
		float R = size_px.x * 0.5 - 4.0;
		float rise = ea_ease(u / 0.14) * (1.0 - smoothstep(0.5, 1.0, u));
		int n = side ? 3 : 3 + int(m * 3.0);
		float best_floor = -1e5;
		for (int i = 0; i < 6; i++) {
			if (i >= n) break;
			float fi = float(i);
			float bx = (fm_hash(fi, seed, 1.0) - 0.5) * R * 1.1;
			float by = floor_y - 4.0 - fm_hash(fi, seed, 2.0) * R * 0.35;
			float H = R * (0.45 + 0.5 * m) * (0.55 + 0.45 * fm_hash(fi, seed, 3.0)) * rise * (side ? 0.6 : 1.0);
			float W = (side ? 3.0 : 4.0) + 3.0 * m * fm_hash(fi, seed, 4.0);
			int r = spike_rank(q - vec2(bx, by), H, W, (fm_hash(fi, seed, 5.0) - 0.5) * 6.0, false, gold);
			if (r >= 0 && by > best_floor) {
				best_floor = by;
				rank = r;
			}
		}
		alpha = side ? 0.85 : 1.0;
	} else if (mode < 20.5) {
		// Estalo pequeno no acerto: gotas de lama, lascas de pedra ou de osso.
		float v = par;
		int pieces = 5;
		for (int i = 0; i < 5; i++) {
			float fi = float(i);
			float a = (fi + fm_hash(fi, seed, 1.0)) / 5.0 * EA_TAU;
			float far = 10.0 * ea_ease(u * 1.3) * (0.6 + 0.4 * fm_hash(fi, seed, 2.0));
			float up = 22.0 * u * (1.0 - u);
			vec2 c = vec2(cos(a) * far, sin(a) * far * 0.6 - up);
			vec2 d = q - c;
			float sz = 1.6 + fm_hash(fi, seed, 3.0);
			if (length(d) < sz) {
				if (v < 0.5) rank = d.y < 0.0 ? 4 : 1;
				else if (v < 1.5) rank = d.y < 0.0 ? 24 : 22;
				else rank = d.y < 0.0 ? 34 : 32;
			}
		}
		if (u < 0.25 && l < 5.0 * (1.0 + u * 4.0) && l > 3.0 * (1.0 + u * 4.0)) rank = v < 0.5 ? 3 : (v < 1.5 ? 25 : 33);
		alpha = 1.0 - smoothstep(0.6, 1.0, u);
	} else if (mode < 30.5) {
		// Ancorado: crosta de terra rachada prende os pés, mais alta e com mais pedras e raízes a cada acúmulo. Os pés ficam
		// 6 px abaixo do centro do quad.
		float st = clamp(par, 1.0, 6.0);
		float k = st / 6.0;
		vec2 p = q - vec2(0.0, 6.0);
		float rx = 17.0;
		float ry = 7.0;
		float hcr = 4.0 + 8.0 * k;
		float ex = p.x / rx;
		float jag = (fm_noise(vec2(p.x * 0.35 + seed * 9.0, 0.0)) - 0.5) * 3.0;
		if (abs(ex) < 1.0) {
			float yf = ry * sqrt(1.0 - ex * ex);
			float top = yf - hcr * (0.5 + 0.5 * (1.0 - abs(ex))) + jag;
			if (p.y <= yf + 1.6 && p.y >= top) {
				// frente: a crosta sobe da borda da elipse e cobre os pés; frestas escuras
				float crack = abs(fract(p.x * 0.11 + seed * 3.0 + p.y * 0.05) - 0.5);
				rank = p.y < top + 2.0 ? 5 : (p.y > yf - 0.4 ? 0 : (crack < 0.06 ? 0 : (ex < -0.2 ? 4 : 3)));
			} else if (p.y < top && p.y >= top - 1.8) {
				rank = 0;
			} else if (p.y > yf + 1.6 && p.y < yf + 3.6) {
				rank = 45;
				alpha = 0.4;
			} else if (abs(ex) > 0.6 && p.y < -yf + 1.0 && p.y > -yf - 2.0 - hcr * 0.4) {
				// trás: só as pontas da crosta aparecem dos lados
				rank = p.y < -yf - hcr * 0.4 ? 0 : 3;
			}
		}
		// pedras na borda da frente
		int rocks = 1 + int(st);
		for (int i = 0; i < 7; i++) {
			if (i >= rocks) break;
			float fi = float(i);
			float a = 0.3 + 2.54 * (fi + 0.5) / float(rocks) + (fm_hash(fi, seed, 1.0) - 0.5) * 0.25;
			float sz = 2.4 + 1.6 * fm_hash(fi, seed, 2.0) + 1.5 * k;
			vec2 c = vec2(cos(a) * rx, sin(a) * ry - hcr * 0.35);
			vec2 d = p - c;
			if (abs(d.x) < sz && abs(d.y) < sz * 0.8) {
				rank = abs(d.x) > sz - 1.2 || abs(d.y) > sz * 0.8 - 1.2 ? 20 : (d.y < -0.5 ? 25 : (d.x < 0.0 ? 24 : 23));
			}
		}
		// raízes que sobem pelos lados (3+ acúmulos)
		if (st > 2.5) {
			for (int j = 0; j < 3; j++) {
				if (j == 2 && st < 4.5) break;
				float fj = float(j);
				float sx = j == 0 ? -1.0 : (j == 1 ? 1.0 : 0.3);
				float hr = 4.0 + 3.0 * (st - 2.0) - fj * 2.0;
				float yy = -p.y + 2.0;
				float x0 = sx * (rx - 4.0 - yy * 0.3) + sin(yy * 0.5 + seed * 6.0 + tm * 2.5 + fj) * 1.3;
				if (yy > 0.0 && yy < hr) {
					float dx = abs(p.x - x0);
					if (dx < 1.4) rank = yy > hr - 2.0 ? 5 : 3;
					else if (dx < 2.8 && rank < 0) rank = 0;
				}
			}
		}
		alpha = smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.88, 1.0, u));
	} else if (mode < 40.5) {
		// Poço da Tumba de Areia: funil côncavo que gira para dentro; no fim a borda desaba. Evoluído: pedras na borda e o
		// fundo mais escuro.
		float age = u;
		bool evo = par >= 100.0;
		float left = par - (evo ? 100.0 : 0.0);
		float R0 = size_px.x * 0.5 - 8.0;
		float open = ea_ease(age / 0.35);
		float close = clamp(left / 0.35, 0.0, 1.0);
		float R = R0 * open * (0.85 + 0.15 * close);
		float jag = (fm_noise(vec2(ang * 7.0 + seed * 20.0, age * 0.5)) - 0.5) * 2.4;
		float lr = l + jag;
		if (lr < R + 3.4) {
			if (lr > R + 1.6) {
				rank = 10;
				alpha = 0.85;
			} else if (lr > R - 2.4) {
				rank = g.y < 0.0 ? 15 : 14;
			} else {
				float d = 1.0 - lr / max(R, 1.0);
				float sp = fract(ang / EA_TAU * 3.0 + log(lr + 2.0) * 1.3 - age * 1.6 + seed);
				float lit = dot(normalize(g + vec2(0.001)), vec2(0.45, 0.89));
				int r = d < 0.25 ? 13 : (d < 0.55 ? 12 : (d < 0.8 ? 11 : 10));
				if (sp < 0.45) r += 1;
				if (lit < -0.3 && r > 10) r -= 1;
				if (d > (evo ? 0.82 : 0.88)) r = evo ? 0 : 1;
				rank = r;
				if (close < 1.0 && d < 0.3 * (1.0 - close) + 0.05 && fm_bayer(cell) < 0.6) rank = 14;
			}
			// grãos que escorrem para o centro
			for (int i = 0; i < 8; i++) {
				float fi = float(i);
				float f = fract(age * 0.7 + fm_hash(fi, seed, 1.0));
				float rr = R * (1.0 - f);
				float aa = fm_hash(fi, seed, 2.0) * EA_TAU + age * 2.2 + f * 2.5;
				vec2 c = vec2(cos(aa), sin(aa)) * rr;
				if (length(g - c) < 1.6) rank = 15;
			}
		}
		if (evo) {
			for (int i = 0; i < 7; i++) {
				float fi = float(i);
				float aa = (fi + fm_hash(fi, seed, 3.0) * 0.6) / 7.0 * EA_TAU;
				vec2 c = vec2(cos(aa), sin(aa)) * R;
				vec2 d = g - c;
				float sz = 4.0 + fm_hash(fi, seed, 4.0) * 2.5;
				if (abs(d.x) < sz && abs(d.y) < sz * 0.8) rank = abs(d.x) > sz - 1.6 || abs(d.y) > sz * 0.8 - 1.6 ? 20 : (d.y < 0.0 ? 24 : 22);
			}
		}
		alpha *= smoothstep(0.0, 0.08, age);
	} else if (mode < 41.5) {
		// Espinho armado: três pedras pontudas saem do chão; com o pavio aceso tremem e as frestas acendem.
		float age = u;
		bool evo = par >= 200.0;
		float rest = par - (evo ? 200.0 : 0.0);
		bool lit = rest >= 100.0;
		float left = rest - (lit ? 100.0 : 0.0);
		float floor_y = size_px.y * 0.5 - 8.0;
		float grow = ea_ease(age / 0.3) * (0.6 + 0.4 * clamp(left / 0.4, 0.0, 1.0));
		float shake = lit ? sin(age * 95.0) * 1.2 : 0.0;
		vec2 p = q - vec2(shake, floor_y);
		int n = evo ? 4 : 3;
		float best_floor = -1e5;
		for (int i = 0; i < 4; i++) {
			if (i >= n) break;
			float fi = float(i);
			float bx = evo ? (fi - 1.5) * 7.0 : (fi - 1.0) * 8.0;
			float by = (i == 1 || i == 2) ? 0.0 : -2.0;
			float H = (i == 1 ? 26.0 : (i == 2 && evo ? 21.0 : 16.0)) * grow;
			float W = i == 1 ? 5.5 : 4.5;
			int r = spike_rank(p - vec2(bx, by), H, W, (fi - float(n - 1) * 0.5) * 3.0, evo, false);
			if (r >= 0 && by >= best_floor) {
				best_floor = by;
				rank = r;
				float up = -(p.y - by);
				if ((evo || lit) && r > 20 && abs(p.x - bx - sin(up * 0.5 + fi) * 1.0) < 0.9 && up > 2.0) rank = lit ? 43 : 41;
			}
		}
		vec2 gb = vec2(p.x, p.y * 2.6);
		float lb = length(gb);
		if (rank < 0 && lb < 13.0 * grow) {
			rank = lb > 13.0 * grow - 2.0 ? 0 : (gb.y < 0.0 ? 3 : 2);
			if (lit && fm_hash(cell.x, cell.y, floor(age * 20.0)) > 0.85) rank = 42;
		}
	} else if (mode < 42.5) {
		// Estaca caindo do alto, ponta para baixo, com riscos de velocidade.
		float floor_y = size_px.y * 0.5 - 10.0;
		float drop = FALL_H * (1.0 - u * u);
		bool evo = par > 0.5;
		// a = px acima da ponta; ea_stake desenha a ponta para cima, então a base dela fica a H acima da ponta.
		float a = (floor_y - drop) - q.y;
		float H = evo ? 40.0 : 34.0;
		int r = ea_stake(vec2(q.x, H - a), H, evo ? 5.5 : 4.5, 0.0);
		if (r >= 0) rank = evo && r == 23 ? 22 : r;
		float above = a - H;
		if (rank < 0 && u > 0.15 && above > 0.0 && above < 26.0 * u && abs(q.x) < 4.0 && abs(fract(q.x * 0.25 + seed) - 0.5) < 0.2) {
			rank = 25;
			alpha = 0.6 * (1.0 - above / (26.0 * u));
		}
	} else if (mode < 43.5) {
		// Sombra e alvo da estaca: a sombra cresce e escurece; o anel tracejado marca o raio do acerto.
		float R = size_px.x * 0.5 - 6.0;
		float sh = R * (0.2 + 0.35 * u);
		if (l < sh) {
			rank = 45;
			alpha = 0.2 + 0.25 * u;
		}
		if (abs(l - R) < 1.2 && fract(ang / EA_TAU * 10.0 + u * 0.8) < 0.6) {
			rank = g.y < 0.0 ? 14 : 12;
			alpha = 0.5 + 0.5 * u;
		}
	} else if (mode < 44.5) {
		// Broca: cone de pedra girando com sulcos em espiral, do tamanho da faixa; poeira em hélice da boca à ponta; a
		// ponta esquenta com a rampa de dano.
		float clock = u;
		float ramp = clamp(seed, 0.0, 1.0);
		float wdt = par;
		float L = size_px.x - 16.0;
		float x = q.x + L * 0.5;
		float hw0 = wdt * 0.5 + 4.0 + ramp * 3.0;
		float head = min(L, 26.0 + wdt * 0.6);
		float hx = x - (L - head);
		if (x >= 0.0 && x <= L) {
			// hélice de poeira e cascalho
			for (int k = 0; k < 2; k++) {
				float ph = float(k) * 3.14159;
				float yy = hw0 * 0.85 * sin(x * 0.22 - clock * 28.0 + ph);
				float front = cos(x * 0.22 - clock * 28.0 + ph);
				if (abs(q.y - yy) < 1.3 && hx < 0.0) {
					rank = front > 0.0 ? 24 : 12;
					alpha = front > 0.0 ? 1.0 : 0.7;
				}
			}
			if (rank < 0 && hx < 0.0 && abs(q.y) < hw0 * 0.9 && fm_hash(cell.x, cell.y, floor(clock * 30.0)) > 0.93) {
				rank = 13;
				alpha = 0.8;
			}
			if (hx >= 0.0) {
				float k = hx / head;
				float hw = hw0 * (1.0 - k) + 0.6;
				if (abs(q.y) < hw + 1.6) {
					float rel = q.y / max(hw, 0.5);
					float groove = fract(k * 3.5 + rel * 0.35 - clock * 9.0);
					if (abs(q.y) > hw) rank = 20;
					else if (groove < 0.28) rank = 21;
					else rank = rel < -0.3 ? 25 : (rel < 0.3 ? 24 : 22);
					alpha = 1.0;
					float heat = ramp * (k * 1.4 - 0.3);
					if (heat > 0.55) rank = 43;
					else if (heat > 0.35 && rank != 20) rank = 42;
					else if (heat > 0.2 && groove < 0.28) rank = 41;
				}
			}
		}
		// brilho na ponta (cresce com a rampa)
		vec2 tip = vec2(L * 0.5, 0.0);
		float dt = length(q - tip);
		float gr = 2.0 + 6.0 * ramp;
		if (rank < 0 && dt < gr && ramp > 0.15 && fm_bayer(cell) < 0.8 * (1.0 - dt / gr)) {
			rank = dt < gr * 0.5 ? 43 : 42;
			alpha = 0.9;
		}
	} else {
		// Terreno no chão (TerrainFx): lama, rocha, areia e estaca. Entra crescendo e sai secando.
		float age = u;
		bool falls = seed >= 2.0;
		float sd = fract(seed);
		float left = par;
		float in_k = ea_ease(age / 0.25);
		float out_k = clamp(left / 0.4, 0.0, 1.0);
		if (mode < 50.5) {
			float R = size_px.x * 0.5 - 6.0;
			float Rr = R * (0.35 + 0.65 * in_k) * (0.9 + 0.1 * out_k);
			float edge = Rr * (0.93 + 0.07 * fm_noise(vec2(ang * 3.0 + sd * 17.0, age * 0.6)));
			if (l < edge + 2.0) {
				if (l > edge) rank = 0;
				else if (l > edge - 2.5) rank = g.y > 0.0 ? 3 : 2;
				else {
					rank = 1;
					// brilho molhado que ondula
					float shine = fm_noise(vec2(g.x * 0.09 + age * 0.4, g.y * 0.14 - age * 0.25) + sd * 7.0);
					if (shine > 0.72 && g.y < edge * 0.3) rank = 4;
					if (shine > 0.8 && g.y < 0.0 && g.x < 0.0) rank = 5;
				}
				// bolhas que crescem e estouram
				for (int i = 0; i < 5; i++) {
					float fi = float(i);
					float per = 0.9 + fm_hash(fi, sd, 1.0) * 0.8;
					float ph = fract(age / per + fm_hash(fi, sd, 2.0));
					vec2 c = (vec2(fm_hash(fi, sd, 3.0), fm_hash(fi, sd, 4.0)) - 0.5) * edge * 1.2;
					float br = 1.0 + ph * 3.5;
					float db = length(g - c);
					if (ph < 0.85) {
						if (db < br && db > br - 1.4) rank = 3;
						else if (db < br - 1.4 && db < br * 0.5 && g.y - c.y < 0.0) rank = 5;
					} else if (db > br && db < br + 1.4 && fm_bayer(cell) < 0.6) {
						rank = 4;
					}
				}
			}
			alpha = out_k < 1.0 ? 0.55 + 0.45 * out_k : 1.0;
		} else if (mode < 51.5) {
			float R = size_px.x * 0.5 - 6.0;
			float along;
			float c = ea_cracks(g, R * 0.98, in_k, sd, 7, 1.8, along);
			float rim = abs(l - R * (0.96 + 0.04 * fm_noise(vec2(ang * 5.0, sd * 9.0))));
			if (c < 0.0) rank = 45;
			else if (c < 1.4) rank = 2;
			else if (rim < 1.3 && fm_noise(vec2(ang * 9.0 + sd * 5.0, 1.0)) > 0.35 && in_k > 0.9) rank = 21;
			// placas de pedra levantadas entre as frestas
			if (rank < 0 && l < R * 0.92) {
				float plate = fm_noise(g * 0.12 + sd * 11.0);
				if (plate > 0.62) {
					float pe = fm_noise((g + vec2(-1.5, -1.5)) * 0.12 + sd * 11.0);
					rank = pe < 0.62 ? 25 : (plate > 0.7 ? 23 : 22);
					alpha = 0.95;
				} else if (plate > 0.58) {
					rank = 20;
				}
			}
			for (int i = 0; i < 4; i++) {
				float fi = float(i);
				vec2 pc = (vec2(fm_hash(fi, sd, 5.0), fm_hash(fi, sd, 6.0)) - 0.5) * R * 1.5;
				vec2 d = g - pc;
				if (length(pc) < R * 0.85 && abs(d.x) < 2.2 && abs(d.y) < 1.8) rank = d.y < 0.0 ? 24 : 21;
			}
			alpha *= out_k;
			if (in_k < 1.0 && l > R * in_k) alpha = 0.0;
		} else if (mode < 52.5) {
			float R = size_px.x * 0.5 - 6.0;
			float pulse = 0.0;
			if (falls && left < 0.7) pulse = 0.5 + 0.5 * sin((0.7 - left) * 28.0);
			float Rr = R * (0.4 + 0.6 * in_k);
			float edge = Rr * (0.95 + 0.05 * fm_noise(vec2(ang * 6.0 + sd * 13.0, age * 0.8)));
			if (l < edge + 2.2) {
				if (l > edge) {
					rank = pulse > 0.5 ? 41 : 10;
				} else if (l > edge - 2.6) {
					rank = pulse > 0.5 ? 15 : (g.y < 0.0 ? 14 : 13);
				} else {
					float d = 1.0 - l / max(edge, 1.0);
					float spin = falls ? 1.4 + 2.0 * (1.0 - clamp(left / 0.7, 0.0, 1.0)) : 0.8;
					float sp = fract(ang / EA_TAU * 2.0 + log(l + 3.0) * 1.1 - age * spin + sd);
					int r = d > 0.8 ? 11 : 12;
					if (sp < 0.3) r += 1;
					else if (sp > 0.8) r -= 1;
					rank = r;
					if (fm_hash(cell.x, cell.y, floor(age * 6.0)) > 0.95) rank = 15;
				}
			}
			alpha = 0.92 * out_k;
		} else {
			// Estaca cravada: lança de pedra em pé no centro e o chão rachado em volta, até o raio que prende.
			float R = size_px.x * 0.5 - 4.0;
			float floor_y = size_px.y * 0.5 - R * GROUND_FLAT - 4.0;
			vec2 gb = vec2(q.x, (q.y - floor_y) / GROUND_FLAT);
			float lb = length(gb);
			float along;
			float c = ea_cracks(gb, R * 0.95, in_k, sd, 5, 1.4, along);
			if (lb < R && c < 0.0) rank = 45;
			else if (lb < R && c < 1.2) rank = 2;
			else if (abs(lb - R) < 1.0 && fm_bayer(cell) < 0.5) rank = 1;
			float sink = 1.0 - out_k;
			vec2 p = vec2(q.x, floor_y - q.y + sink * 30.0);
			int r = ea_stake(p, 40.0, 5.5, (sd - 0.5) * 8.0);
			if (r >= 0 && p.y >= sink * 30.0) rank = r;
			alpha = out_k;
		}
		alpha *= smoothstep(0.0, 0.06, age);
	}
	if (rank < 0 || alpha <= 0.01) discard;
	COLOR = vec4(ea_col(rank), alpha);
	COLOR.a *= attack_alpha;
}
