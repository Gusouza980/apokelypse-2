shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Efeitos Elétricos em lote (FireFx, camada elétrica; plano golpes-eletrico-normal, T2 e T3b).
// Pixel art em células de 2 px e 5 tons (paleta electric) com contorno escuro: cada fragmento avalia
// a forma no centro da sua célula, em eixos do mundo (o quad pode vir girado).
// INSTANCE_CUSTOM: x = progresso 0..1, y = seed, z = parâmetro, w = modo (0 e 1, cópias do web,
// saíram no T3b): 2 faísca de impacto
//   Animação própria (T3b, pedido do dono: não copiar o desenho do web):
//   3 descarga de raio (como o raio de verdade: o líder desce até o alvo, vem o clarão de retorno,
//     o canal pisca e esfria em brasa; quad de ponta a ponta no eixo x, com 8 px de margem; z = espessura 1..2)
//   4 Onda de Trovão (frentes de estática que correm pelo leque de 0,72 rad e se desfazem; o quad
//     é girado na mira, centro no Pokémon; z sem uso)

#include "res://shaders/electric_common.gdshaderinc"

const float MARGIN = 8.0;
const float PULSE_PAD = 16.0;

varying vec4 fx;
varying vec2 size_px;
varying vec2 axis;

void vertex() {
	fx = INSTANCE_CUSTOM;
	// Quad base de 64 px (FireFx.QUAD_PX); a escala e o giro vêm da instância.
	size_px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy)) * 64.0;
	axis = normalize(MODEL_MATRIX[0].xy);
}

// Alfa em degraus (fx.js: k > 0,66 → 1; > 0,33 → 0,66; senão 0,33).
float step_k(float k) {
	return k > 0.66 ? 1.0 : (k > 0.33 ? 0.66 : 0.33);
}

void fragment() {
	float u = fx.x;
	float seed = fx.y * 997.0;
	float par = fx.z;
	float mode = fx.w;
	// Posição local (x ao longo do quad) e a mesma posição em eixos do mundo, presa à célula de 2 px.
	vec2 q = (UV - 0.5) * size_px;
	vec2 w = vec2(q.x * axis.x - q.y * axis.y, q.x * axis.y + q.y * axis.x);
	w = (floor(w / PX) + 0.5) * PX;
	q = vec2(w.x * axis.x + w.y * axis.y, -w.x * axis.y + w.y * axis.x);
	int rank = 0;
	float alpha = 1.0;

	if (mode > 2.5 && mode < 3.5) {
		// Descarga: 0–0,22 líder (cresce da origem, fino, procurando) · 0,22–0,36 retorno (canal
		// branco e grosso) · 0,36–0,7 o canal pisca · 0,7–1 brasa que se parte.
		float len = max(size_px.x - MARGIN * 2.0, 1.0);
		vec2 a = vec2(-len * 0.5, 0.0);
		vec2 b = vec2(len * 0.5, 0.0);
		float amp = min(16.0, 5.0 + len * 0.07);
		float thick = max(par, 1.0);
		float lead = smoothstep(0.0, 0.22, u);
		float front = a.x + len * lead;
		// O líder tateia: o canal muda a cada quadro até o retorno; depois fica.
		float frame = u < 0.22 ? floor(TIME * 30.0) : 0.0;
		float jit = u < 0.22 ? 1.0 : 0.0;
		float along;
		float side;
		float last;
		vec2 p2;
		float dm = jag(q, a, b, seed, amp, jit, frame, along, side, last, p2);
		float s2 = hash3(3.0, seed, 4.0) < 0.5 ? 1.0 : -1.0;
		vec2 fe = p2 + vec2(cos(s2 * 0.7), sin(s2 * 0.7)) * min(22.0, len * 0.3);
		float fa;
		float fs;
		float fls;
		vec2 fp;
		float df = len >= 40.0 ? jag(q, p2, fe, seed + 9.0, amp * 0.5, jit, frame, fa, fs, fls, fp) : 1e9;
		float d = min(dm, df + 0.5);
		bool lit = q.x <= front + PX;
		if (lit) {
			if (u < 0.22) {
				// Líder: fino e falhado; a ponta é a parte mais clara.
				float tip = 1.0 - smoothstep(0.0, 24.0, front - q.x);
				if (d < 1.0 && hash3(floor(q.x / PX), floor(TIME * 30.0), seed) > 0.25) rank = tip > 0.5 ? 5 : 4;
				else if (d < 2.5 && tip > 0.3) rank = 2;
			} else if (u < 0.36) {
				// Retorno: o canal inteiro acende, branco no meio, largo, com halo.
				float w_core = 1.0 + thick;
				if (d < w_core) rank = 5;
				else if (d < w_core + 2.0) rank = 4;
				else if (d < w_core + 4.0) rank = 1;
			} else if (u < 0.7) {
				bool on = mod(floor(u * 28.0), 3.0) < 1.5;
				if (on) {
					if (d < 1.0 + thick * 0.5) rank = 5;
					else if (d < 3.0) rank = 3;
					else if (d < 5.0) rank = 1;
				} else if (d < 1.0) rank = 3;
			} else {
				// Brasa: pedaços do canal que esfriam e somem.
				float keep = hash3(floor(q.x / 6.0), 5.0, seed);
				float k = (u - 0.7) / 0.3;
				if (d < 1.0 && keep > k) rank = k < 0.5 ? 3 : 2;
			}
		}
		alpha = u < 0.7 ? 1.0 : step_k(1.0 - (u - 0.7) / 0.3);
	} else if (mode > 3.5) {
		// Onda de Trovão: duas frentes de estática que correm até o alcance do leque (que encolhe
		// para as pontas, como a área do golpe) e deixam pontos de estática para trás.
		float R = size_px.x * 0.5 - PULSE_PAD;
		float r = length(q);
		float an = atan(q.y, q.x);
		float half_a = 0.36;
		if (abs(an) <= half_a + 0.04) {
			float uu = clamp(abs(an) / half_a, 0.0, 1.0);
			float reach = R * (0.62 + 0.38 * cos(uu * PI * 0.5));
			float frame = floor(TIME * 24.0);
			float bin = floor(an * r / 3.0);
			for (int k = 0; k < 2; k++) {
				float uk = clamp((u - float(k) * 0.16) / 0.6, 0.0, 1.0);
				if (uk <= 0.0 || uk >= 1.0) continue;
				float rb = 10.0 + (reach - 10.0) * (1.0 - pow(1.0 - uk, 2.0));
				float wob = (hash3(bin, frame, seed + float(k)) - 0.5) * 6.0;
				float dd = abs(r + wob - rb);
				if (dd < 1.5) rank = max(rank, k == 0 ? 5 : 4);
				else if (dd < 3.5) rank = max(rank, 2);
				// Estática atrás da frente.
				if (r < rb - 4.0 && r > 8.0 && hash3(floor(q.x / PX), floor(q.y / PX), frame + float(k) * 7.0) > 0.975 - 0.03 * (1.0 - uk)) rank = max(rank, 4);
			}
			if (r > reach + 3.0) rank = 0;
		}
		alpha = step_k(1.0 - smoothstep(0.55, 1.0, u));
	} else {
		// Faísca de impacto: clarão que encolhe e 6 riscos que saem e somem.
		float R = size_px.x * 0.5 - 4.0;
		float r = length(q);
		float core = 1e9;
		float al_core = 0.0;
		float flash_r = R * 0.35 * (1.0 - u);
		if (r < flash_r) core = 0.0;
		for (int i = 0; i < 6; i++) {
			float ang = (float(i) + hash3(float(i), seed, 3.0) * 0.6) * TAU / 6.0;
			vec2 dir = vec2(cos(ang), sin(ang));
			float r0 = R * (0.15 + 0.45 * u);
			float r1 = R * (0.4 + 0.6 * u) * (0.7 + 0.3 * hash3(float(i), seed, 5.0));
			float al;
			float sd;
			float d = seg_d(q, dir * r0, dir * r1, al, sd);
			if (d < core) { core = d; al_core = al; }
		}
		if (core < 1.0) rank = int(mod(floor(al_core / PX), 2.0)) == 0 ? 5 : 4;
		else if (core < 3.0) rank = 1;
		alpha = step_k(1.0 - u);
	}
	if (rank == 0) discard;
	COLOR = vec4(rank_col(rank), alpha);
	COLOR.a *= attack_alpha;
}
