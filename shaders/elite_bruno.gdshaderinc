// Skins da Liga de Bruno (plano 2026-12-12-elite-quatro-ataques §6, fatias E2v e E2w/§17). Incluído por
// shaders/elite_hazard_bruno.gdshader depois de elite_common (EPal, e4_edge, e4_rim, forms_common, earth_common). A
// ordem B_* é a de GymMon.E4_SKINS[1] (n = skin − SK_E4_0 − E4_PER_STAGE).
//
// §17 (pedido do dono: "os ataques estão sem identidade"): cada golpe tem um DESENHO reconhecível, não só geometria. Os
// desenhos vêm do atlas `motifs` (assets/vfx/elite_bruno_motifs.png, feito por tools/make_elite_bruno_motifs.py): luva
// de boxe, punho, perna com pé, pegada, estrela de impacto de quadrinho, nuvem de poeira, pedras, gomo e ponta da cauda
// do Onix, mão aberta, mão em cutelo, lasca, chama, cristal e raio. O atlas guarda o índice de cor; `br_put` troca pela
// rampa do golpe (luva vermelha, pedra, aço, pele do Hitmonlee, pele do Machamp, fogo, gelo, trovão, poeira, impacto) e
// gira o desenho para a direção do golpe, na grade de arte (PX = 2), a 12 quadros por segundo.
// Três tempos por golpe: AVISO (o contorno exato da área que fere, com falhas, e o desenho do que vem: punho armado,
// perna recolhida, pedra no ar com a sombra crescendo); GOLPE (o desenho bate: punho, pé, cauda, pedra, com estrela de
// impacto e linhas de velocidade); e DEPOIS (`aft`, o eco de LegendHazards.echo: poeira em nuvens, cratera, pedras que
// sobram — não fere). Nada de área cheia: o chão e os sprites aparecem entre os motivos.
// Paleta: contorno #1a120a, terra #6b4a2a, poeira #d8c09a, cor #ffae61, impacto #fff2b0, mais as rampas BR_RAMP.

const vec3 BR_O = vec3(0.102, 0.071, 0.039); // #1a120a
const vec3 BR_D = vec3(0.420, 0.290, 0.165); // #6b4a2a terra
const vec3 BR_M = vec3(0.847, 0.753, 0.604); // #d8c09a poeira
const vec3 BR_C = vec3(1.0, 0.682, 0.380); // #ffae61
const vec3 BR_W = vec3(1.0, 0.949, 0.690); // #fff2b0 impacto
const vec3 BR_FIRE = vec3(0.910, 0.290, 0.110); // #e84a1c
const vec3 BR_ICE = vec3(0.620, 0.910, 1.0); // #9ee8ff
const vec3 BR_VOLT = vec3(1.0, 0.910, 0.290); // #ffe84a

const int B_CAGE = 0;
const int B_TOMB = 1;
const int B_DIG = 2;
const int B_TAIL = 3;
const int B_QUAKE = 4;
const int B_JAB = 5;
const int B_FIRE = 6;
const int B_ICE = 7;
const int B_VOLT = 8;
const int B_POOL = 9;
const int B_COUNTER = 10;
const int B_DYNAMIC = 11;
const int B_HJK = 12;
const int B_ROLL = 13;
const int B_STRETCH = 14;
const int B_SWEEP = 15;
const int B_STEALTH = 16;
const int B_BIND = 17;
const int B_SLIDE = 18;
const int B_FAULT = 19;
const int B_CROSS = 20;
const int B_ARMS = 21;
const int B_GRAB = 22;
const int B_PULL = 23;
const int B_SLAM = 24;
const int B_FISTS = 25;
const int B_MARKS = 26;

// Células do atlas (ordem de SPRITES em tools/make_elite_bruno_motifs.py); os desenhos apontam para +x. As variantes
// maiores, desenhadas no tamanho certo (não ampliadas), vêm logo depois da base: `k` 2 soma 1 e `k` 3 (× 2,4) soma 2.
// S_SOLE, S_CHOP e S_CRATER só existem grandes (a base é a célula anterior: use sempre com k ≥ 2).
const int S_GLOVE = 0;
const int S_FIST = 3;
const int S_FOOT = 5;
const int S_SOLE = 6;
const int S_POW_A = 8;
const int S_POW_B = 11;
const int S_DUST0 = 14;
const int S_DUST1 = 15;
const int S_DUST2 = 16;
const int S_ROCK_L = 17;
const int S_ROCK_M = 19;
const int S_ROCK_S = 20;
const int S_TAIL = 21;
const int S_HAND = 22;
const int S_CHOP = 23;
const int S_SPIKE = 25;
const int S_STAR = 26;
const int S_FLAME0 = 27;
const int S_FLAME1 = 28;
const int S_CRYSTAL = 29;
const int S_BOLT = 30;
const int S_SEG = 32;
const int S_CRATER = 32;

// Rampas (sombra, meio, luz) dos índices 2..4 do atlas.
const int R_GLOVE = 0;
const int R_STONE = 1;
const int R_STEEL = 2;
const int R_LEE = 3;
const int R_MACH = 4;
const int R_FIRE = 5;
const int R_ICE = 6;
const int R_VOLT = 7;
const int R_DUST = 8;
const int R_IMPACT = 9;
const int R_EARTH = 10;
const vec3 BR_RAMP[33] = vec3[33](
	vec3(0.54, 0.11, 0.11), vec3(0.85, 0.23, 0.16), vec3(1.0, 0.48, 0.35), // luva
	vec3(0.33, 0.31, 0.30), vec3(0.55, 0.52, 0.49), vec3(0.76, 0.74, 0.68), // pedra (Onix)
	vec3(0.35, 0.39, 0.47), vec3(0.60, 0.65, 0.73), vec3(0.87, 0.91, 0.96), // aço
	vec3(0.48, 0.29, 0.15), vec3(0.73, 0.48, 0.27), vec3(0.89, 0.66, 0.42), // pele do Hitmonlee
	vec3(0.31, 0.38, 0.47), vec3(0.50, 0.59, 0.68), vec3(0.71, 0.78, 0.84), // pele do Machamp
	vec3(0.63, 0.16, 0.06), vec3(0.91, 0.29, 0.11), vec3(1.0, 0.68, 0.38), // fogo
	vec3(0.23, 0.50, 0.69), vec3(0.62, 0.91, 1.0), vec3(0.91, 0.99, 1.0), // gelo
	vec3(0.69, 0.54, 0.06), vec3(1.0, 0.91, 0.29), vec3(1.0, 0.97, 0.75), // trovão
	vec3(0.60, 0.50, 0.36), vec3(0.847, 0.753, 0.604), vec3(0.95, 0.89, 0.77), // poeira
	vec3(1.0, 0.682, 0.38), vec3(1.0, 0.949, 0.69), vec3(1.0, 1.0, 1.0), // impacto
	vec3(0.30, 0.21, 0.13), vec3(0.50, 0.36, 0.22), vec3(0.70, 0.55, 0.36)); // terra

const vec2 BR_E = vec2(1.0, 0.0); // desenho em pé (sem giro)

EPal br_pal() {
	EPal P;
	P.o = BR_O;
	P.d = BR_D;
	P.m = BR_M;
	P.c = BR_C;
	P.w = BR_W;
	P.a1 = BR_FIRE;
	P.a2 = BR_ICE;
	return P;
}

// Números do quadro, comuns a todas as skins: distância à forma, medida ao longo da borda, raio, ângulo, tempo em quadros,
// fração do aviso, s do golpe, quadro, quadro do golpe (`f`), s depois do fim (`aft` ≥ 0 = eco, não fere).
struct BC {
	float sd;
	float m;
	float r;
	float a;
	float tq;
	float u;
	float sq;
	float fr;
	float f;
	float aft;
	bool warn;
	bool live;
};

// Ponto do referencial do perigo (l.x ao longo de ax) no mundo.
vec2 br_w(Hz h, vec2 l) {
	return h.o + h.ax * l.x + h.ay * l.y;
}

vec2 br_rot(vec2 d, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(d.x * c - d.y * s, d.x * s + d.y * c);
}

// --- Motivos do atlas ---

// Índice de cor (0 vazio … 7) do motivo `id` no pixel atual: centro `c` (mundo), apontado para `dir`, no tamanho `k`
// (1; 2; 3 = × 2,4: a variante desenhada nesse tamanho). Com `dir` para a esquerda o desenho é espelhado (luz em cima).
int br_spr(Hz h, vec2 c, vec2 dir, int id, float k) {
	vec2 d = (h.cw - c) / PX;
	if (abs(d.x) > 46.0 || abs(d.y) > 46.0) {
		return 0;
	}
	float n = dot(d, vec2(-dir.y, dir.x));
	vec2 o = floor(vec2(dot(d, dir), dir.x < -0.01 ? -n : n) + 32.0);
	if (o.x < 0.0 || o.x > 63.0 || o.y < 0.0 || o.y > 63.0) {
		return 0;
	}
	int v = id + (k < 1.5 ? 0 : (k < 2.5 ? 1 : 2));
	vec4 t = texelFetch(motifs, ivec2(int(o.x) + (v % 8) * 64, int(o.y) + (v / 8) * 64), 0);
	return t.a < 0.5 ? 0 : int(t.r * 15.94 + 0.5);
}

// Cor do índice `ix` na rampa `rp`. Modo 0 cheio; 1 fantasma (o aviso: contorno na cor do meio e miolo ralo); 2 clarão
// (tudo claro, contorno mantido); 3 sombra no chão (pontilhado escuro).
vec4 br_ink(Hz h, int ix, int rp, int mode) {
	if (ix == 0) {
		return vec4(0.0);
	}
	if (mode == 1) {
		if (ix == 1) {
			return vec4(BR_RAMP[rp * 3 + 1], 1.0);
		}
		return bayer4(h.cell) < 0.25 ? vec4(BR_RAMP[rp * 3], 0.9) : vec4(0.0);
	}
	if (mode == 3) {
		return bayer2(h.cell) < 0.5 ? vec4(BR_O, 0.75) : vec4(0.0);
	}
	if (ix == 1) {
		return vec4(BR_O, 1.0);
	}
	if (mode == 2) {
		return vec4(ix == 2 ? BR_W : vec3(1.0), 1.0);
	}
	if (ix <= 4) {
		return vec4(BR_RAMP[rp * 3 + ix - 2], 1.0);
	}
	return vec4(ix == 5 ? vec3(1.0) : (ix == 6 ? BR_W : BR_M), 1.0);
}

vec4 br_put(Hz h, vec2 c, vec2 dir, int id, float k, int rp, int mode) {
	return br_ink(h, br_spr(h, c, dir, id, k), rp, mode);
}

// Estrela de impacto em `c`, ampliada `k`, `sq` s depois da batida: clarão (1 quadro), coroa com miolo (2), coroa
// aberta (2), some. `rp`: a rampa (impacto, ou a do elemento).
vec4 br_pow(Hz h, vec2 c, float k, float sq, int rp) {
	float f = floor(sq * E4_FPS + 0.001);
	if (sq < 0.0 || f > 4.0) {
		return vec4(0.0);
	}
	return br_put(h, c, BR_E, f < 3.0 ? S_POW_A : S_POW_B, k, rp, f < 1.0 ? 2 : 0);
}

// `n` nuvens de poeira em volta de `c`, do raio r0 ao r1 em `life` s (idade `age`): nasce, incha e desmancha subindo.
vec4 br_puffs(Hz h, vec2 c, float n, float a0, float r0, float r1, float age, float life, int rp) {
	if (age < 0.0 || age >= life) {
		return vec4(0.0);
	}
	float q = age / life;
	vec2 up = vec2(0.0, floor(q * 5.0) * PX);
	vec2 d = h.cw - c + up;
	float sec = TAU / n;
	float an = a0 + floor((ang(d) - a0) / sec + 0.5) * sec;
	float rr = mix(r0, r1, 1.0 - (1.0 - q) * (1.0 - q));
	return br_put(h, c - up + vec2(cos(an), sin(an)) * rr, BR_E, q < 0.3 ? S_DUST0 : (q < 0.62 ? S_DUST1 : S_DUST2), 1.0, rp, 0);
}

// `n` pedras que saltam de `c` para fora até `dist` px em `life` s, num arco (sobem e caem).
vec4 br_debris(Hz h, vec2 c, float n, float a0, float dist, float age, float life, int rp) {
	if (age < 0.0 || age >= life) {
		return vec4(0.0);
	}
	float q = age / life;
	vec2 up = vec2(0.0, floor(sin(q * PI) * 13.0) * PX);
	vec2 d = h.cw - c + up;
	float sec = TAU / n;
	float kk = floor((ang(d) - a0) / sec + 0.5);
	float an = a0 + kk * sec;
	float rr = dist * (0.25 + 0.75 * q) * (0.7 + 0.3 * h21(vec2(kk, a0)));
	return br_put(h, c - up + vec2(cos(an), sin(an)) * rr, BR_E, mod(kk, 2.0) < 1.0 ? S_ROCK_M : S_ROCK_S, 1.0, rp, 0);
}

// Membro (perna ou braço): faixa de meia-largura `hw` pixels de arte, de t0 a t1 px ao longo de `dir` a partir de `o`.
// Luz em cima, sombra embaixo, contorno; `band` > 0: uma faixa clara (atadura) a cada `band` pixels. Modo 1: fantasma.
vec4 br_limb(Hz h, vec2 o, vec2 dir, float t0, float t1, float hw, int rp, int mode, float band) {
	vec2 d = (h.cw - o) / PX;
	float t = floor(dot(d, dir) + 0.5);
	float n = floor(dot(d, vec2(-dir.y, dir.x)) + 0.5);
	if (t < t0 / PX || t > t1 / PX || abs(n) > hw) {
		return vec4(0.0);
	}
	bool edge = abs(n) == hw;
	if (mode == 1) {
		if (edge) {
			return fract(t / 6.0) < 0.67 ? vec4(BR_RAMP[rp * 3 + 1], 1.0) : vec4(0.0);
		}
		return bayer4(h.cell) < 0.2 ? vec4(BR_RAMP[rp * 3], 0.9) : vec4(0.0);
	}
	if (edge) {
		return vec4(BR_O, 1.0);
	}
	if (mode == 2) {
		return vec4(1.0);
	}
	if (band > 0.0 && mod(t, band) < 1.0) {
		return vec4(BR_W, 1.0);
	}
	float up = dir.x < -0.01 ? n : -n;
	return vec4(BR_RAMP[rp * 3 + (up > hw * 0.35 ? 2 : (up < -hw * 0.35 ? 0 : 1))], 1.0);
}

// Sombra no chão: elipse pontilhada de meio-eixo `rx` em `c`.
bool br_shadow(Hz h, vec2 c, float rx, float dens) {
	vec2 d = (h.cw - c) * vec2(1.0, 2.2);
	return dot(d, d) < rx * rx && bayer4(h.cell) < dens;
}

// Onda de choque: anel tracejado de 1 pixel no raio `rr`.
bool br_shock(Hz h, float r, float rr) {
	return abs(r - rr) < PX && rr > 4.0 && fract((h.cell.x + h.cell.y) / 6.0) < 0.67;
}

// Rastro em meia-lua de um golpe que varre o ângulo de `a0` (cauda) a `a1` (cabeça) rente ao raio `r1`: largo (`w` px)
// na cabeça e fino na cauda. Fio branco na borda de fora, riscos em arco e pontilhado na cor `c`; `fade` 1 → 0 some a
// partir da cauda.
vec4 br_swoosh(Hz h, float a, float r, float a0, float a1, float r1, float w, vec3 c, float fade) {
	float q = (a - a0) / (a1 - a0);
	if (q <= 0.0 || q > 1.0 || r > r1 || r < r1 - w * q) {
		return vec4(0.0);
	}
	q *= fade;
	if (r > r1 - 2.0 * PX) {
		return q > 0.2 ? vec4(1.0) : vec4(0.0);
	}
	if (mod(floor((r1 - r) / PX), 5.0) < 1.0) {
		return q > 0.35 ? vec4(BR_W, 1.0) : vec4(0.0);
	}
	return bayer4(h.cell) < q * 0.4 ? vec4(c, 1.0) : vec4(0.0);
}

// --- Peças procedurais (rachaduras, linhas de velocidade, divisas, poeira em grãos, aviso) ---

// Rachadura em zigue-zague ao longo de +t (pixels de arte): nós a cada 3 pixels, alternando de lado (1 a 2 pixels).
float br_zz(float t, float seed) {
	float k = floor(t / 3.0);
	float s = mod(k, 2.0) < 1.0 ? 1.0 : -1.0;
	float a = s * (1.0 + floor(h21(vec2(k, seed)) * 2.0));
	float b = -s * (1.0 + floor(h21(vec2(k + 1.0, seed)) * 2.0));
	return floor(mix(a, b, (t - k * 3.0) / 3.0) + 0.5);
}

bool br_crack(vec2 o, float seed) {
	float y0 = br_zz(o.x, seed);
	float y1 = br_zz(o.x + 1.0, seed);
	return o.y == y0 || (o.y > min(y0, y1) && o.y < max(y0, y1));
}

// Rachaduras em zigue-zague saindo do centro: `nb` braços de até `len` px (cada um 60–100%), crescendo pixel a pixel. 0
// nada, 1 fenda, 2 borda clara (1 pixel de um lado). `skip` > 0: nenhum braço dentro da abertura (|a| < skip).
float br_rays(float r, float a, float nb, float len, float seed, float skip) {
	float sec = TAU / nb;
	float k = floor((a - seed) / sec + 0.5);
	float ak = seed + k * sec;
	float t = floor(r / PX);
	float n = floor((a - ak) * r / PX + 0.5);
	if (abs(n) > 3.0 || t < 3.0 || r > len) {
		return 0.0; // longe de todo braço: sai antes dos sorteios
	}
	if (skip > 0.0 && abs(atan(sin(ak), cos(ak))) < skip) {
		return 0.0;
	}
	if (r > len * (0.6 + 0.4 * h21(vec2(k, seed + 4.0)))) {
		return 0.0;
	}
	if (br_crack(vec2(t, n), seed + k)) {
		return 1.0;
	}
	return br_crack(vec2(t, n - 1.0), seed + k) ? 2.0 : 0.0;
}

// Linhas de velocidade de 1 pixel ao longo de +t: uma faixa a cada `gap` pixels de través, traços de `len` em ciclos de
// `per`, andando `stp` pixels por quadro.
bool br_speed(vec2 o, float fr, float gap, float len, float per, float stp, float seed) {
	if (mod(o.y, gap) != 0.0) {
		return false;
	}
	float ph = floor(h21(vec2(o.y, seed)) * per);
	return mod(o.x - fr * stp + ph, per) < len;
}

// Divisa (>) de meia altura `hh` com a ponta em t = t0, no referencial (t, n) em pixels de arte.
bool br_chev(vec2 o, float t0, float hh) {
	float dy = abs(o.y);
	return dy <= hh && o.x == t0 - dy;
}

// Poeira em grãos de 1 pixel de arte (poeira, terra e uns de impacto).
vec4 br_dust(Hz h, vec2 pg, vec2 flow, float dens, float tq) {
	if (grain(pg, flow, dens, 3.0, false, tq) > 0.0) {
		float v = h21(floor(pg / 6.0) + 1.3);
		return vec4(v > 0.75 ? BR_W : (v > 0.2 ? BR_M : BR_C), 1.0);
	}
	return vec4(0.0);
}

// Pedregulho na borda do aviso: um traço em cada ~5 sai 1 pixel de arte para fora.
float br_jag(float m) {
	return h21(vec2(floor(m / (2.0 * PX)), 3.7)) > 0.8 ? PX : 0.0;
}

// Aviso comum: contorno de pedregulho com falhas, fio tracejado, miolo ralo e a frente do tempo tracejada.
vec4 br_warn(Hz h, EPal P, float sd, float m, float r, float tq, float u, bool locked) {
	vec4 e = e4_edge(P, sd, m, tq, u, locked, sd > -PX && sd < PX * 2.0 ? br_jag(m) : 0.0);
	if (e.a > 0.0 || sd >= 0.0) {
		return e;
	}
	vec4 acc = vec4(0.0);
	if (bayer4(h.cell) < 0.015 + 0.03 * floor(u * 4.0) / 4.0) {
		acc = vec4(P.d, 0.8);
	}
	float fc = 99.0;
	if (h.kind == K_LINE) {
		fc = abs(h.lp.x - h.len * u);
	} else if (h.kind == K_CONE) {
		fc = abs(r - h.reach * u);
	} else if (h.kind == K_CIRCLE) {
		fc = abs(r - h.rad * u);
	}
	if (fc < 1.0 && u < 0.97 && fract((h.cell.x + h.cell.y) / 4.0) < 0.5) {
		acc = vec4(locked ? P.w : P.c, 1.0);
	}
	return acc;
}

// Fim do golpe: some em pontilhado nos últimos `secs` s.
bool br_gone(Hz h, float sq, float secs) {
	float rem = (h.act - sq) / max(secs, 0.01);
	return rem < 1.0 && bayer4(h.cell) > rem;
}

// Divisas claras (>) saindo pela abertura do anel (a abertura fica em a = 0 no referencial do perigo).
bool br_exit(Hz h, float r0, float r1, float fr) {
	vec2 o = vec2(floor(h.lp.x / PX), floor(h.lp.y / PX + 0.5));
	if (h.lp.x < r0 || h.lp.x > r1 || abs(o.y) > 3.0) {
		return false;
	}
	float t0 = floor(r0 / PX) + mod(fr, 4.0);
	for (int k = 0; k < 6; k++) {
		float tk = t0 + float(k) * 4.0;
		if (tk * PX > r1) {
			break;
		}
		if (br_chev(o, tk, 2.0)) {
			return true;
		}
	}
	return false;
}

// Terremoto: o pixel fica vazio? Teste só com o raio e o referencial, antes do ângulo e da distância à forma (os 3 anéis
// do Terremoto cobrem quase a tela: medido em §16, era o golpe mais caro). Desenha só na saída, na borda do anel atual,
// no alcance final, na faixa das rachaduras que correm à frente do tempo (aviso) e na faixa da onda com a poeira atrás.
const float BR_QUAKE_RUN = 64.0; // px de rachadura atrás da frente do tempo

bool br_quake_idle(Hz h, float r) {
	if (h.lp.x > 0.0 && abs(h.lp.y) < 10.0) {
		return false;
	}
	if (h.tm < h.tele) {
		float front = h.reach * clamp(e4_q(h.tm) / max(h.tele, 0.01), 0.0, 1.0);
		return r > h.len + h.thick * 0.5 + 4.0 && abs(r - h.reach) > 2.0 && (r > front + 2.0 || r < front - BR_QUAKE_RUN);
	}
	return r < h.len - h.thick * 0.5 - 32.0 || r > h.len + h.thick * 0.5 + 4.0;
}

// --- Peças compostas ---

// Contorno da área que fere: no aviso o de pedregulho com a frente do tempo; no golpe o tracejado; no eco, nada.
vec4 br_base(Hz h, EPal P, BC b, bool locked) {
	if (b.warn) {
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked);
	}
	if (!b.live) {
		return vec4(0.0);
	}
	return e4_rim(P, b.sd, h.cell, 1.0);
}

// Soco que entra no círculo vindo de `dir`: no aviso o punho (motivo `spr`, rampa `rp`, ampliado `k`) armado na borda,
// recuando em degraus e piscando antes de sair, e a estrela vazada onde vai bater; no golpe o punho atravessa com linhas
// de velocidade e a estrela de impacto abre; no eco, nuvens de poeira.
vec4 br_punch(Hz h, EPal P, BC b, vec2 dir, int spr, float k, int rp, int pow_rp, bool held) {
	vec2 hit = h.o + dir * (held ? 22.0 : 4.0) * k;
	if (b.warn) {
		bool hot = b.u > 0.78;
		vec2 c0 = h.o - dir * (h.rad + 10.0 * k + 4.0 + 12.0 * floor(b.u * 4.0) / 3.0);
		if (held) {
			// na mão de quem corre (Sequência Mach): `reach` é a distância do corpo, que vem vindo
			c0 = h.o - dir * max(h.reach - 26.0 * k + (b.u < 0.6 ? 10.0 * floor(b.u * 5.0) / 3.0 : 0.0), -22.0 * k);
		}
		vec4 f = br_put(h, c0, dir, spr, k, rp, hot && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
		vec4 g = br_put(h, h.o, BR_E, S_POW_B, k, R_IMPACT, 1);
		if (g.a > 0.0) {
			return g;
		}
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	if (b.live || b.aft < 0.09) {
		vec2 c = b.f < 1.0 ? h.o - dir * h.rad * 0.5 : hit;
		vec4 f = br_put(h, c, dir, spr, k, rp, b.f < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
		// linhas de velocidade atrás do punho
		vec2 d = (h.cw - c) / PX;
		vec2 o = floor(vec2(dot(d, dir), dot(d, vec2(-dir.y, dir.x))) + 0.5);
		if (o.x < -12.0 * k && o.x > -12.0 * k - 26.0 - 10.0 * k && abs(o.y) < 7.0 * k
				&& br_speed(o, b.fr, 3.0, 7.0, 13.0, 5.0, 3.0)) {
			return vec4(abs(o.y) < 3.0 * k ? vec3(1.0) : BR_W, 1.0);
		}
	}
	vec4 pw = br_pow(h, hit + dir * 8.0 * k, k, b.sq - 1.0 / E4_FPS, pow_rp);
	if (pw.a > 0.0) {
		return pw;
	}
	vec4 pf = br_puffs(h, h.o, 5.0, h.seed, h.rad * 0.45, h.rad * 1.05, b.sq - 0.1, 0.42, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	return br_base(h, P, b, false);
}

// Objeto que cai do alto no círculo (pedra, punho): no aviso desce de `from` (px, acelera) sobre a sombra que cresce; no
// golpe fica cravado (`rest` = centro pousado). `dir`: para onde aponta. Devolve só o objeto e a sombra.
vec4 br_fall(Hz h, BC b, int spr, float k, int rp, vec2 from, vec2 rest, vec2 dir) {
	if (b.warn) {
		float q = b.u * b.u;
		vec4 s = br_put(h, rest + floor(from * (1.0 - q) / PX) * PX, dir, spr, k, rp, 0);
		if (s.a > 0.0) {
			return s;
		}
		if (br_shadow(h, h.o, h.rad * (0.3 + 0.6 * b.u), 0.22 + 0.33 * b.u)) {
			return vec4(BR_O, 0.75);
		}
		return vec4(0.0);
	}
	return br_put(h, rest, dir, spr, k, rp, b.f < 1.0 ? 2 : 0);
}

// Cratera (decalque do atlas) que fica no eco e some em pontilhado.
vec4 br_crater(Hz h, vec2 c, float k, float aft, float life) {
	if (bayer4(h.cell) > 1.0 - aft / life) {
		return vec4(0.0);
	}
	return br_put(h, c, BR_E, S_CRATER, k, R_EARTH, 0);
}

// --- Onix ---

// Tumba de Rochas, cela (anel parado com abertura): no aviso, as pedras caem uma a uma em volta do jogador e divisas
// claras saem pela abertura; no golpe, a muralha de pedras (treme ao fechar); no fim desaba em nuvens de poeira.
vec4 br_cage(Hz h, EPal P, BC b) {
	if (br_exit(h, h.len - h.thick * 0.5 - 8.0, h.len + h.thick * 0.5 + 8.0, b.fr) && b.aft < 0.0) {
		return vec4(b.warn ? P.c : P.w, 1.0);
	}
	if (abs(b.r - h.len) > h.thick * 0.5 + 36.0) {
		return vec4(0.0);
	}
	float sp = 24.0;
	float kk = floor(b.a * h.len / sp + 0.5);
	float ak = kk * sp / h.len;
	float hv = h21(vec2(kk, 3.0));
	bool slot = abs(ak) > h.extra + 0.1 && abs(ak) < PI - 0.05;
	vec2 wc = br_w(h, (h.len + (mod(kk, 2.0) < 1.0 ? 5.0 : -5.0)) * vec2(cos(ak), sin(ak)));
	if (slot) {
		if (b.warn) {
			float due = hv * 0.8;
			if (b.u > due) {
				float age = floor((b.u - due) * h.tele * E4_FPS);
				vec4 s = br_put(h, wc - vec2(0.0, max(0.0, 3.0 - age) * 10.0), BR_E, hv > 0.5 ? S_ROCK_M : S_ROCK_L, 1.0, R_STONE, age < 3.0 ? 0 : 1);
				if (s.a > 0.0) {
					return s;
				}
			}
		} else {
			float rem = h.act - b.sq;
			if (rem > 0.25) {
				vec2 shake = (b.sq < 0.17 && mod(b.fr + kk, 2.0) < 1.0) ? vec2(0.0, -PX) : vec2(0.0);
				vec4 s = br_put(h, wc + shake, BR_E, hv > 0.5 ? S_ROCK_M : S_ROCK_L, 1.0, R_STONE, 0);
				if (s.a > 0.0) {
					return s;
				}
			} else if (rem > -0.3) {
				vec4 s = br_put(h, wc - vec2(0.0, (0.25 - rem) * 16.0), BR_E, rem > 0.1 ? S_DUST0 : (rem > -0.1 ? S_DUST1 : S_DUST2), 1.0, R_DUST, 0);
				if (s.a > 0.0) {
					return s;
				}
			}
		}
	}
	return br_base(h, P, b, false);
}

// Pedregulho que cai (Tumba: do alto; Deslize: rolando de lado): a pedra grande desce sobre a sombra, crava, racha em
// quatro pedaços que saltam, e ficam a cratera, o entulho e a poeira.
vec4 br_boulder(Hz h, EPal P, BC b, vec2 from, bool roll) {
	vec2 rest = h.o - vec2(0.0, 14.0);
	vec2 dir = BR_E;
	if (roll && b.warn) {
		float q = mod(floor(b.fr / 2.0), 4.0);
		dir = q < 1.0 ? vec2(1.0, 0.0) : (q < 2.0 ? vec2(0.0, 1.0) : (q < 3.0 ? vec2(-1.0, 0.0) : vec2(0.0, -1.0)));
	}
	if (b.warn || b.f < 1.0) {
		vec4 s = br_fall(h, b, S_ROCK_L, 2.0, R_STONE, from, rest, dir);
		if (s.a > 0.0) {
			return s;
		}
		if (roll && b.warn) {
			// riscos da queda atrás da pedra
			vec2 fd = normalize(-from);
			vec2 c = rest + from * (1.0 - b.u * b.u);
			vec2 o = e4_rot_off(h.cw, c, fd);
			if (o.x < -22.0 && o.x > -44.0 && abs(o.y) < 14.0 && br_speed(o, b.fr, 5.0, 6.0, 11.0, 4.0, 5.0)) {
				return vec4(BR_M, 1.0);
			}
		}
		if (b.warn) {
			return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
		}
	}
	vec4 pw = br_pow(h, h.o, 1.0, b.sq, R_IMPACT);
	if (pw.a > 0.0 && b.f >= 1.0) {
		return pw;
	}
	vec4 db = br_debris(h, h.o, 4.0, h.seed, h.rad * 1.25, b.sq - 0.08, 0.4, R_STONE);
	if (db.a > 0.0) {
		return db;
	}
	vec4 pf = br_puffs(h, h.o, 5.0, h.seed + 0.6, h.rad * 0.3, h.rad * 0.95, b.sq - 0.08, 0.5, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	if (b.f >= 1.0) {
		// entulho que sobra
		vec4 r1 = br_put(h, h.o + vec2(-10.0, 2.0), BR_E, S_ROCK_M, 1.0, R_STONE, b.aft > 0.25 ? 1 : 0);
		if (r1.a > 0.0) {
			return r1;
		}
		vec4 r2 = br_put(h, h.o + vec2(12.0, 6.0), BR_E, S_ROCK_S, 1.0, R_STONE, b.aft > 0.25 ? 1 : 0);
		if (r2.a > 0.0) {
			return r2;
		}
		vec4 cr = br_crater(h, h.o, 2.0, max(b.aft, 0.0), 0.45);
		if (cr.a > 0.0) {
			return cr;
		}
	}
	return br_base(h, P, b, false);
}

// Cavar, círculo de saída: no aviso, rachaduras que crescem do centro e pedras que pulam com a terra tremendo; no golpe, a
// erupção: estrela grande, oito pedras para o alto, coluna de poeira e a onda; depois, a cratera.
vec4 br_dig(Hz h, EPal P, BC b) {
	float sd0 = h.seed * 3.0;
	if (b.warn) {
		vec2 d = h.cw - h.o;
		float sec = TAU / 5.0;
		float kk = floor((ang(d) - h.seed) / sec + 0.5);
		float an = h.seed + kk * sec;
		float hop = mod(b.fr + kk * 2.0, 5.0) < 2.0 ? PX * 3.0 : 0.0;
		vec4 s = br_put(h, h.o + vec2(cos(an), sin(an) * 0.7) * h.rad * 0.5 - vec2(0.0, hop), BR_E, S_ROCK_S, 1.0, R_EARTH, 0);
		if (s.a > 0.0 && b.u > 0.15) {
			return s;
		}
		vec4 pf = br_put(h, h.o - vec2(0.0, 6.0), BR_E, mod(b.fr, 6.0) < 3.0 ? S_DUST0 : S_DUST1, 1.0, R_DUST, 0);
		if (pf.a > 0.0 && b.u > 0.4) {
			return pf;
		}
		float c = br_rays(b.r, b.a, 7.0, max(h.rad * b.u, 8.0), sd0, 0.0);
		if (c > 0.5) {
			return c < 1.5 ? vec4(P.o, 1.0) : vec4(P.c, 1.0);
		}
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	vec4 pw = br_pow(h, h.o, 2.0, b.sq, R_IMPACT);
	if (pw.a > 0.0) {
		return pw;
	}
	vec4 db = br_debris(h, h.o, 8.0, h.seed, h.rad * 1.4, b.sq, 0.5, R_STONE);
	if (db.a > 0.0) {
		return db;
	}
	vec4 pf = br_puffs(h, h.o, 6.0, h.seed + 0.4, 12.0, h.rad, b.sq, 0.55, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	if (br_shock(h, b.r, b.sq * 420.0) && b.r < h.rad * 1.3) {
		return vec4(P.w, 1.0);
	}
	if (b.live) {
		float c = br_rays(b.r, b.a, 7.0, h.rad, sd0, 0.0);
		if (c > 0.5) {
			return c < 1.5 ? vec4(P.o, 1.0) : vec4(P.c, 1.0);
		}
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	return br_crater(h, h.o, 3.0, b.aft, 0.45);
}

// Cauda de Ferro (cone largo e curto que empurra): a CAUDA do Onix, gomos de aço e a ponta. No aviso, erguida na borda
// de onde parte a varrida, com o brilho do aço correndo por ela e divisas no arco para o lado em que vai varrer; no
// golpe, a cauda cruza o cone em 4 quadros com o rastro em meia-lua e faíscas na ponta; depois, o risco no chão e a
// poeira empurrada para fora.
vec4 br_tail_at(Hz h, float at, int mode) {
	vec2 dT = h.ax * cos(at) + h.ay * sin(at);
	float tip_t = h.reach - 30.0;
	vec4 tp = br_put(h, h.o + dT * tip_t, dT, S_TAIL, 1.0, R_STEEL, mode);
	if (tp.a > 0.0) {
		return tp;
	}
	float tl = dot(h.rel, dT);
	float kmax = floor((tip_t - 30.0 - 26.0) / 30.0);
	float k = clamp(floor((tl - 26.0) / 30.0 + 0.5), 0.0, kmax);
	return br_put(h, h.o + dT * (26.0 + 30.0 * k), BR_E, S_SEG, 1.0, R_STEEL, mode);
}

vec4 br_tail(Hz h, EPal P, BC b) {
	float half_a = h.rad;
	if (b.warn) {
		bool locked = h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
		vec4 t = br_tail_at(h, -half_a, locked && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
		if (t.a > 0.0) {
			// brilho do aço correndo pela cauda
			float gl = fract(b.tq * 1.4) * h.reach;
			return abs(b.r - gl) < 5.0 && t.rgb != BR_O ? vec4(1.0) : t;
		}
		vec4 acc = br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked);
		if (acc.a > 0.0 || b.sd >= 0.0) {
			return acc;
		}
		// divisas no arco, correndo para o lado da varrida
		vec2 po = vec2(floor(b.a * h.reach * 0.7 / PX), floor((b.r - h.reach * 0.7) / PX));
		if (abs(po.y) <= 3.0 && br_chev(vec2(mod(po.x - b.fr * 2.0, 16.0), po.y), 9.0, 3.0)) {
			return vec4(locked ? P.w : P.c, 1.0);
		}
		return acc;
	}
	float k = b.live ? min(1.0, (b.f + 0.6) / 3.2) : 1.0;
	float at = half_a * (-1.0 + 2.0 * k);
	if (b.live || b.aft < 0.17) {
		vec4 t = br_tail_at(h, at, b.live ? 0 : 1);
		if (t.a > 0.0) {
			return t;
		}
	}
	if (b.r < h.reach + 4.0 && b.r > 20.0) {
		float fade = b.live ? 1.0 : clamp(1.0 - b.aft / 0.3, 0.0, 1.0);
		vec4 sw = br_swoosh(h, b.a, b.r, max(-half_a, at - 1.5), at, h.reach, h.reach * 0.5, BR_RAMP[R_STEEL * 3 + 1], fade);
		if (sw.a > 0.0) {
			return sw;
		}
		// risco no chão
		if (abs(b.r - h.reach + 8.0) < PX && b.a > -half_a && b.a < at && fract(b.a * b.r / 14.0) < 0.6 && fade > 0.0) {
			return vec4(P.o, 0.9);
		}
	}
	// faíscas na ponta
	vec2 tip = br_w(h, br_rot(vec2(h.reach - 8.0, 0.0), at));
	vec4 pw = br_pow(h, tip, 1.0, b.sq - 2.0 / E4_FPS, R_STEEL);
	if (pw.a > 0.0) {
		return pw;
	}
	for (int i = 0; i < 3; i++) {
		float an = half_a * (float(i) - 1.0) * 0.7;
		vec2 c = br_w(h, br_rot(vec2(h.reach * (0.9 + 0.25 * clamp(b.sq / 0.5, 0.0, 1.0)), 0.0), an));
		float age = b.sq - 0.08 * float(i);
		if (age >= 0.0 && age < 0.5) {
			vec4 pf = br_put(h, c, BR_E, age < 0.16 ? S_DUST0 : (age < 0.32 ? S_DUST1 : S_DUST2), 1.0, R_DUST, 0);
			if (pf.a > 0.0) {
				return pf;
			}
		}
	}
	return br_base(h, P, b, false);
}

// Terremoto (anel com abertura que corre para fora): no aviso, rachaduras que correm do centro à frente do tempo, alcance
// final pontilhado e divisas claras na saída; no golpe, a onda de entulho: fenda ao longo do anel, pedras que pulam e
// nuvens de poeira atrás.
vec4 br_quake(Hz h, EPal P, BC b) {
	if (b.r > h.reach + h.thick * 0.5 + PX) {
		return vec4(0.0);
	}
	if (b.aft >= 0.0) {
		return vec4(0.0);
	}
	if (br_exit(h, 30.0, h.reach + h.thick * 0.5, b.fr)) {
		return vec4(b.warn ? P.c : P.w, 1.0);
	}
	if (b.warn) {
		vec4 acc = br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
		if (acc.a > 0.0) {
			return acc;
		}
		if (abs(b.a) > h.extra) {
			if (abs(b.r - h.reach) < 1.0 && fract((h.cell.x + h.cell.y) / 6.0) < 0.5) {
				return vec4(P.d, 0.9);
			}
			float c = b.r > h.reach * b.u - BR_QUAKE_RUN ? br_rays(b.r, b.a, 9.0, h.reach * b.u, 1.3, h.extra + 0.1) : 0.0;
			if (c > 0.5) {
				return c < 1.5 ? vec4(P.o, 0.95) : vec4(P.c, 0.95);
			}
		}
		return acc;
	}
	float behind = h.len - h.thick * 0.5 - b.r;
	if (behind >= 30.0) {
		return vec4(0.0);
	}
	if (abs(b.a) > h.extra + 0.04) {
		float sp = 34.0;
		float kk = floor(b.a * h.len / sp + 0.5);
		float ak = kk * sp / max(h.len, 1.0);
		if (behind > -6.0) {
			// nuvens de poeira atrás da onda
			vec4 pf = br_put(h, br_w(h, (h.len - 22.0) * vec2(cos(ak + 0.5 * sp / max(h.len, 1.0)), sin(ak + 0.5 * sp / max(h.len, 1.0)))), BR_E,
					mod(b.fr + kk, 3.0) < 1.0 ? S_DUST0 : (mod(b.fr + kk, 3.0) < 2.0 ? S_DUST1 : S_DUST2), 1.0, R_DUST, 0);
			if (pf.a > 0.0) {
				return pf;
			}
		}
		float hop = mod(b.fr + kk, 3.0) < 1.0 ? -PX * 3.0 : 0.0;
		vec4 s = br_put(h, br_w(h, h.len * vec2(cos(ak), sin(ak))) + vec2(0.0, hop), BR_E, mod(kk, 2.0) < 1.0 ? S_ROCK_M : S_ROCK_S, 1.0, R_EARTH, 0);
		if (s.a > 0.0) {
			return s;
		}
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0 || b.sd >= 0.0) {
		return rim;
	}
	vec2 po = vec2(floor(b.a * h.len / PX), floor((b.r - h.len) / PX + 0.5));
	if (br_crack(po, 5.0) || br_crack(po + vec2(0.0, 1.0), 5.0)) {
		return vec4(P.o, 1.0);
	}
	if (br_crack(po - vec2(0.0, 1.0), 5.0)) {
		return vec4(P.c, 1.0);
	}
	return vec4(0.0);
}

// --- Hitmonchan ---

// Sequência Mach (soco na ponta da pista): a LUVA. No aviso, armada atrás do alvo, recuando; no golpe atravessa o
// círculo com linhas de velocidade e abre a estrela (o finalizador tem a luva e a estrela em dobro e pedras).
vec4 br_jab(Hz h, EPal P, BC b) {
	float k = h.rad > 60.0 ? 2.0 : 1.0;
	if (k > 1.5 && !b.warn) {
		vec4 db = br_debris(h, h.o + h.ax * 16.0, 5.0, h.seed, h.rad * 1.2, b.sq - 0.08, 0.4, R_EARTH);
		if (db.a > 0.0) {
			return db;
		}
	}
	return br_punch(h, P, b, h.ax, S_GLOVE, k, R_GLOVE, R_IMPACT, true);
}

// Socos Elementais (fogo, gelo, trovão): a luva na cor do elemento, com 5 motivos dele (chama, cristal, raio) girando na
// borda; no golpe a estrela sai na cor do elemento e os motivos voam para fora. Os raios extras do trovão (círculos
// pequenos) são um raio que cai do alto.
vec4 br_elem(Hz h, EPal P, BC b, int el) {
	int rp = R_FIRE + el;
	int ms = el == 0 ? (mod(b.fr, 4.0) < 2.0 ? S_FLAME0 : S_FLAME1) : (el == 1 ? S_CRYSTAL : S_BOLT);
	if (h.rad < 50.0) {
		// raio do trovão: no aviso o raiozinho pisca no alto; no golpe a coluna em zigue-zague desce até o chão
		if (b.warn) {
			vec4 s = br_put(h, h.o - vec2(0.0, 70.0 - 30.0 * b.u), BR_E, S_BOLT, 2.0, R_VOLT, mod(b.fr, 4.0) < 2.0 ? 0 : 1);
			if (s.a > 0.0) {
				return s;
			}
			return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
		}
		vec4 pw = br_pow(h, h.o, 1.0, b.sq, R_VOLT);
		if (pw.a > 0.0) {
			return pw;
		}
		vec2 q = h.rel;
		if (b.live && q.y < 0.0 && q.y > -110.0) {
			float z = zig(vec2(-q.y, q.x), 9.0, 12.0, h.seed + b.fr, 0.0);
			if (z < 4.0) {
				return vec4(z < 1.5 ? vec3(1.0) : BR_VOLT, 1.0);
			}
		}
		return br_base(h, P, b, false);
	}
	vec2 d = h.cw - h.o;
	float sec = TAU / 5.0;
	float rot = b.warn ? floor(b.fr / 2.0) * 0.16 : 0.3;
	float kk = floor((ang(d) - rot) / sec + 0.5);
	float an = rot + kk * sec;
	float rr = b.warn ? h.rad - 6.0 : h.rad * (0.5 + 0.9 * clamp(b.sq / 0.35, 0.0, 1.0));
	if (b.warn || b.sq < 0.45) {
		vec4 mo = br_put(h, h.o + vec2(cos(an), sin(an)) * rr, BR_E, ms, 1.0, rp, b.warn && b.u < 0.5 ? 1 : 0);
		if (mo.a > 0.0) {
			return mo;
		}
	}
	return br_punch(h, P, b, h.ax, S_GLOVE, 2.0, rp, rp, false);
}

// Poça de fogo (Soco de Fogo): borda de pedregulho, fendas em brasa que pulsam e chamas que tremulam; nasce crescendo e
// some em pontilhado.
vec4 br_pool(Hz h, EPal P, BC b) {
	if (b.aft >= 0.0 || br_gone(h, b.sq, 0.5)) {
		return vec4(0.0);
	}
	float grow = clamp(b.sq / 0.15, 0.0, 1.0);
	float rr = h.rad * (0.6 + 0.4 * grow);
	for (int i = 0; i < 3; i++) {
		float an = h.seed + float(i) * 2.1;
		vec2 c = h.o + vec2(cos(an), sin(an) * 0.7) * rr * 0.5 - vec2(0.0, 8.0);
		vec4 f = br_put(h, c, BR_E, mod(b.fr + float(i) * 2.0, 6.0) < 3.0 ? S_FLAME0 : S_FLAME1, 1.0, R_FIRE, 0);
		if (f.a > 0.0) {
			return f;
		}
	}
	float jr = rr - br_jag(b.a * rr);
	float sdp = b.r - jr;
	if (sdp >= PX) {
		return vec4(0.0);
	}
	if (sdp >= 0.0) {
		return vec4(P.o, 0.95);
	}
	if (sdp >= -PX) {
		return fract(b.a * b.r / 10.0) < 0.5 ? vec4(BR_FIRE, 1.0) : vec4(P.d, 0.9);
	}
	if (cracks(floor(h.rel / PX) * PX, 16.0, h.seed) < 1.6) {
		float pulse = mod(b.fr + floor(h21(floor(h.rel / 16.0)) * 6.0), 6.0);
		return vec4(ea_col(pulse < 2.0 ? 43 : (pulse < 4.0 ? 42 : 41)), 1.0);
	}
	if (grain(h.lp, vec2(0.0, -b.sq * 40.0), 0.25, 8.0, false, b.tq) > 0.0) {
		return vec4(bayer4(h.cell) < 0.5 ? BR_FIRE : BR_C, 1.0);
	}
	return vec4(0.0);
}

// Contra-Ataque (pulso no corpo, avisado desde a guarda): no aviso, duas luvas rodam em volta do corpo cada vez mais
// rápido (a guarda carregando o revide); no golpe, quatro luvas disparam para as diagonais até a borda, com a onda de
// choque e uma estrela em cada uma; depois, poeira na borda.
vec4 br_counter(Hz h, EPal P, BC b) {
	vec2 d = h.cw - h.o;
	if (b.warn) {
		float rot = floor(b.fr * (0.5 + 1.5 * b.u)) * 0.35;
		float kk = floor((ang(d) - rot) / PI + 0.5);
		float an = rot + kk * PI;
		vec2 rd = vec2(cos(an), sin(an));
		vec4 f = br_put(h, h.o + rd * 46.0, vec2(-rd.y, rd.x), S_GLOVE, 1.0, R_GLOVE, b.u > 0.8 && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
		if (abs(b.r - h.rad * 0.6) < 1.0 && fract(b.a * b.r / 16.0) < 0.3) {
			return vec4(P.d, 0.9);
		}
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	float sec = PI * 0.5;
	float kk = floor((ang(d) - PI * 0.25) / sec + 0.5);
	float an = PI * 0.25 + kk * sec;
	vec2 rd = vec2(cos(an), sin(an));
	float out_r = h.rad - 26.0;
	if (b.live || b.aft < 0.09) {
		vec4 f = br_put(h, h.o + rd * (b.f < 1.0 ? out_r * 0.55 : out_r), rd, S_GLOVE, 1.0, R_GLOVE, b.f < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
		vec2 o = e4_rot_off(h.cw, h.o, rd);
		if (o.x > 14.0 && o.x < (b.f < 1.0 ? out_r * 0.55 : out_r) / PX - 12.0 && abs(o.y) < 6.0 && br_speed(o, b.fr, 3.0, 6.0, 12.0, 5.0, 7.0)) {
			return vec4(BR_W, 1.0);
		}
	}
	vec4 pw = br_pow(h, h.o + rd * (h.rad - 6.0), 1.0, b.sq - 1.0 / E4_FPS, R_IMPACT);
	if (pw.a > 0.0) {
		return pw;
	}
	if (br_shock(h, b.r, min(h.rad, b.sq * 900.0)) && b.sq < 0.3) {
		return vec4(P.w, 1.0);
	}
	vec4 pf = br_puffs(h, h.o, 8.0, 0.0, h.rad * 0.8, h.rad * 1.08, b.sq - 0.12, 0.45, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	return br_base(h, P, b, false);
}

// Duas estrelinhas girando em volta de `c` (confusão).
vec4 br_dizzy(Hz h, vec2 c, float rad, float fr) {
	vec2 d = h.cw - c;
	float an = TAU * fr / 12.0;
	an += floor((ang(d * vec2(1.0, 2.2)) - an) / PI + 0.5) * PI;
	return br_put(h, c + vec2(cos(an), sin(an) * 0.45) * rad, BR_E, S_STAR, 1.0, R_IMPACT, 0);
}

// Soco Dinâmico (enorme, lento, confunde): a luva gigante cai do alto sobre a sombra que cresce, com as estrelinhas da
// confusão girando; no golpe crava, a estrela 3× abre, pedras saltam e fica a cratera.
vec4 br_dynamic(Hz h, EPal P, BC b) {
	vec2 rest = h.o - vec2(0.0, 62.0);
	if (b.warn || b.live || b.aft < 0.17) {
		vec4 f = br_fall(h, b, S_GLOVE, 3.0, R_GLOVE, vec2(0.0, -150.0), b.warn || b.live ? rest : rest - vec2(0.0, 10.0), vec2(0.0, 1.0));
		if (f.a > 0.0) {
			return f;
		}
	}
	vec4 dz = br_dizzy(h, h.o, h.rad * 0.7, b.fr);
	if (dz.a > 0.0 && (b.u > 0.35) && b.aft < 0.3) {
		return dz;
	}
	if (b.warn) {
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	vec4 pw = br_pow(h, h.o, 3.0, b.sq, R_IMPACT);
	if (pw.a > 0.0) {
		return pw;
	}
	vec4 db = br_debris(h, h.o, 7.0, h.seed, h.rad * 1.2, b.sq, 0.5, R_EARTH);
	if (db.a > 0.0) {
		return db;
	}
	vec4 pf = br_puffs(h, h.o, 7.0, h.seed + 0.4, h.rad * 0.5, h.rad * 1.05, b.sq - 0.08, 0.5, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	if (br_shock(h, b.r, b.sq * 600.0) && b.r < h.rad * 1.2) {
		return vec4(P.w, 1.0);
	}
	if (b.live) {
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	return br_crater(h, h.o, 3.0, b.aft, 0.45);
}

// --- Hitmonlee ---

// Perna do Hitmonlee de `o` até `tip` px ao longo de `dir`: a canela (faixa com ataduras) e o pé de lado na ponta, com a
// sola no alcance.
vec4 br_leg(Hz h, vec2 o, vec2 dir, float tip, int mode, float band) {
	vec4 f = br_put(h, o + dir * (tip - 26.0), dir, S_FOOT, 1.0, R_LEE, mode);
	if (f.a > 0.0) {
		return f;
	}
	return br_limb(h, o, dir, 14.0, tip - 56.0, 4.0, R_LEE, mode, band);
}

// Chute Alto (salto): no aviso, a pegada do pé no alvo (onde ele vai pousar) e, com a mira travada, o pé descendo; no
// golpe o pé crava com a estrela, a cratera abre e pedras saltam; depois, cratera e poeira.
vec4 br_hjk(Hz h, EPal P, BC b) {
	vec2 kd = normalize(h.ax + vec2(0.0, 0.9));
	if (b.warn) {
		bool locked = h.tm >= h.tele - 0.35;
		if (locked) {
			float q = clamp((h.tele - h.tm) / 0.35, 0.0, 1.0);
			vec4 f = br_put(h, h.o - kd * (30.0 + floor(q * 5.0) * 16.0), kd, S_FOOT, 2.0, R_LEE, mod(b.fr, 2.0) < 1.0 ? 2 : 0);
			if (f.a > 0.0) {
				return f;
			}
		}
		vec4 s = br_put(h, h.o, h.ax, S_SOLE, 2.0, R_LEE, locked ? 3 : 1);
		if (s.a > 0.0) {
			return s;
		}
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked);
	}
	if (b.f < 2.0) {
		vec4 f = br_put(h, h.o - kd * 30.0, kd, S_FOOT, 2.0, R_LEE, b.f < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
	}
	vec4 pw = br_pow(h, h.o + kd * 10.0, 2.0, b.sq, R_IMPACT);
	if (pw.a > 0.0) {
		return pw;
	}
	vec4 db = br_debris(h, h.o, 7.0, h.seed, h.rad * 1.35, b.sq, 0.45, R_EARTH);
	if (db.a > 0.0) {
		return db;
	}
	vec4 pf = br_puffs(h, h.o, 6.0, h.seed + 0.5, h.rad * 0.4, h.rad * 1.1, b.sq - 0.08, 0.5, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	if (br_shock(h, b.r, b.sq * 520.0) && b.r < h.rad * 1.25) {
		return vec4(P.w, 1.0);
	}
	if (b.live) {
		vec4 cr = br_put(h, h.o, BR_E, S_CRATER, 3.0, R_EARTH, 0);
		return cr.a > 0.0 ? cr : e4_rim(P, b.sd, h.cell, 1.0);
	}
	return br_crater(h, h.o, 3.0, b.aft, 0.45);
}

// Chute Giratório (dois cones: meia-lua na frente e o calcanhar de volta atrás): a PERNA. No aviso, recolhida na borda
// de onde parte, com divisas no arco para o lado do giro; no golpe, a perna varre o cone em 3 quadros com o rastro em
// meia-lua; depois, o rastro some e a poeira sobe na borda.
vec4 br_roll(Hz h, EPal P, BC b) {
	float half_a = h.rad;
	if (b.warn) {
		bool locked = h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
		vec2 dT = br_rot(h.ax, -half_a);
		vec4 l = br_leg(h, h.o, dT, h.reach * (locked ? 1.0 : 0.72), locked && mod(b.fr, 2.0) < 1.0 ? 2 : 0, 4.0);
		if (l.a > 0.0) {
			return l;
		}
		vec4 acc = br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked);
		if (acc.a > 0.0 || b.sd >= 0.0) {
			return acc;
		}
		vec2 po = vec2(floor(b.a * h.reach * 0.62 / PX), floor((b.r - h.reach * 0.62) / PX));
		if (abs(po.y) <= 3.0 && br_chev(vec2(mod(po.x - b.fr * 2.0, 16.0), po.y), 9.0, 3.0)) {
			return vec4(locked ? P.w : P.c, 1.0);
		}
		// meia-lua tracejada por onde o pé passa
		if (abs(b.r - h.reach + 14.0) < 1.0 && fract(b.a * b.r / 12.0) < 0.5) {
			return vec4(P.m, 0.9);
		}
		return acc;
	}
	float k = b.live ? min(1.0, (b.f + 0.7) / 2.7) : 1.0;
	float at = half_a * (-1.0 + 2.0 * k);
	if (b.live || b.aft < 0.09) {
		vec4 l = br_leg(h, h.o, br_rot(h.ax, at), h.reach, 0, 4.0);
		if (l.a > 0.0) {
			return l;
		}
	}
	if (b.r < h.reach + 2.0 && b.r > 16.0) {
		float fade = b.live ? 1.0 : clamp(1.0 - b.aft / 0.3, 0.0, 1.0);
		vec4 sw = br_swoosh(h, b.a, b.r, max(-half_a, at - 1.7), at, h.reach, h.reach * 0.42, BR_C, fade);
		if (sw.a > 0.0) {
			return sw;
		}
	}
	for (int i = 0; i < 3; i++) {
		float an = half_a * (float(i) - 1.0) * 0.7;
		float age = b.sq - 0.07 * float(i) - 0.05;
		if (age >= 0.0 && age < 0.48) {
			vec2 c = br_w(h, br_rot(vec2(h.reach * (0.95 + 0.15 * age / 0.48), 0.0), an));
			vec4 pf = br_put(h, c, BR_E, age < 0.16 ? S_DUST0 : (age < 0.32 ? S_DUST1 : S_DUST2), 1.0, R_DUST, 0);
			if (pf.a > 0.0) {
				return pf;
			}
		}
	}
	return br_base(h, P, b, false);
}

// Chute Elástico (tesoura de 3 linhas): a perna-mola. No aviso, a perna encolhida em zigue-zague com o pé na ponta, que
// estica um pouco e pisca quando a mira trava; no golpe, a perna dispara reta até o fim da faixa, com ataduras
// esticadas, linhas de velocidade e a estrela na sola; depois recolhe e deixa poeira na ponta.
vec4 br_stretch(Hz h, EPal P, BC b) {
	vec2 o = vec2(floor(h.lp.x / PX + 0.5), floor(h.lp.y / PX + 0.5));
	if (b.warn) {
		bool locked = h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
		float ext = 70.0 + h.len * 0.16 * b.u;
		vec4 f = br_put(h, br_w(h, vec2(ext - 26.0, 0.0)), h.ax, S_FOOT, 1.0, R_LEE, locked && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
		if (o.x > 6.0 && o.x * PX < ext - 54.0) {
			// mola: a canela dobrada em zigue-zague (3 pixels de espessura, contorno dos dois lados)
			float tri = floor((abs(mod(o.x, 10.0) - 5.0) - 2.5) * 2.2 + 0.5);
			float dz = o.y - tri;
			if (abs(dz) <= 1.0) {
				return vec4(BR_RAMP[R_LEE * 3 + (dz < 0.0 ? 2 : (dz > 0.0 ? 0 : 1))], 1.0);
			}
			if (abs(dz) <= 2.0) {
				return vec4(BR_O, 1.0);
			}
		}
		if (h.lock_t > 0.0 && warn_brackets(h.lp, h.rad * 0.5, h.len, b.tq, h.tele, h.lock_t)) {
			return vec4(P.d, 1.0);
		}
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, locked);
	}
	float ext = b.live ? (b.f < 1.0 ? h.len * 0.55 : h.len) : h.len * max(0.0, 1.0 - b.aft / 0.2);
	if (ext > 60.0) {
		vec4 l = br_leg(h, h.o, h.ax, ext, b.live ? (b.f < 1.0 ? 2 : 0) : 1, 9.0);
		if (l.a > 0.0) {
			return l;
		}
	}
	vec4 pw = br_pow(h, br_w(h, vec2(h.len - 2.0, 0.0)), 1.0, b.sq - 1.0 / E4_FPS, R_IMPACT);
	if (pw.a > 0.0) {
		return pw;
	}
	if (b.live && o.x * PX < ext - 50.0 && abs(o.y) > 4.0 && abs(o.y) < 8.0 && br_speed(o, b.fr, 3.0, 8.0, 15.0, 8.0, 9.0)) {
		return vec4(BR_W, 1.0);
	}
	float age = b.sq - 0.12;
	if (age >= 0.0 && age < 0.45) {
		vec4 pf = br_put(h, br_w(h, vec2(h.len + 6.0, 0.0)) - vec2(0.0, age * 14.0), BR_E, age < 0.15 ? S_DUST0 : (age < 0.3 ? S_DUST1 : S_DUST2), 1.0, R_DUST, 0);
		if (pf.a > 0.0) {
			return pf;
		}
	}
	return br_base(h, P, b, false);
}

// Rasteira (anel baixo com saída a 90° do jogador): a perna varre o chão em volta do corpo (uma volta) e levanta a onda
// de poeira que corre para fora. No aviso, a perna recolhida rente ao chão, o alcance final pontilhado e divisas na saída.
vec4 br_sweep(Hz h, EPal P, BC b) {
	if (b.r > h.reach + h.thick * 0.5 + 26.0) {
		return vec4(0.0);
	}
	if (b.aft < 0.0 && br_exit(h, 30.0, h.reach + h.thick * 0.5, b.fr)) {
		return vec4(b.warn ? P.c : P.w, 1.0);
	}
	if (b.warn) {
		float an = h.extra + 0.3 + floor(b.u * 6.0) * 0.12;
		vec4 l = br_leg(h, h.o, br_rot(h.ax, an), 84.0, b.u > 0.8 && mod(b.fr, 2.0) < 1.0 ? 2 : 0, 4.0);
		if (l.a > 0.0) {
			return l;
		}
		vec4 acc = br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
		if (acc.a > 0.0) {
			return acc;
		}
		if (abs(b.a) > h.extra && b.r < h.reach + 2.0) {
			if (abs(b.r - h.reach) < 1.0 && fract((h.cell.x + h.cell.y) / 6.0) < 0.5) {
				return vec4(P.d, 0.9);
			}
			// seta do giro em volta do corpo
			vec2 po = vec2(floor(b.a * 96.0 / PX), floor((b.r - 96.0) / PX));
			if (abs(po.y) <= 3.0 && br_chev(vec2(mod(po.x - b.fr * 2.0, 18.0), po.y), 10.0, 3.0)) {
				return vec4(P.c, 1.0);
			}
		}
		return acc;
	}
	float turn = clamp(b.sq / max(h.act, 0.1), 0.0, 1.0);
	if (b.live) {
		float an = h.extra + 1.0 + floor(turn * 7.0) / 7.0 * TAU;
		vec4 l = br_leg(h, h.o, br_rot(h.ax, an), 88.0, 0, 4.0);
		if (l.a > 0.0) {
			return l;
		}
		// rastro em meia-lua atrás do pé (ângulo medido a partir da perna)
		vec4 sw = br_swoosh(h, -mod(an - b.a, TAU), b.r, -1.8, 0.0, 88.0, 34.0, BR_C, 1.0);
		if (sw.a > 0.0) {
			return sw;
		}
	}
	if (abs(b.a) > h.extra + 0.06 && abs(b.r - h.len) < 26.0) {
		float sp = 40.0;
		float kk = floor(b.a * h.len / sp + 0.5);
		float ak = kk * sp / max(h.len, 1.0);
		float ph = b.live ? mod(b.fr + kk, 2.0) : 2.0;
		if (b.aft < 0.3) {
			vec4 pf = br_put(h, br_w(h, h.len * vec2(cos(ak), sin(ak))) - vec2(0.0, max(b.aft, 0.0) * 20.0), BR_E, ph < 1.0 ? S_DUST0 : (ph < 2.0 ? S_DUST1 : S_DUST2), 1.0, R_DUST, 0);
			if (pf.a > 0.0) {
				return pf;
			}
		}
	}
	if (!b.live) {
		return vec4(0.0);
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0 || b.sd >= 0.0) {
		return rim;
	}
	vec2 po = vec2(floor(b.a * b.r / PX), floor(b.r / PX));
	if (br_speed(po, b.fr, 3.0, 6.0, 12.0, 4.0, 3.0)) {
		return vec4(BR_M, 1.0);
	}
	return vec4(0.0);
}

// --- Onix 2 ---

// Pedras Furtivas (minas que ficam 9 s): a lasca pontuda. No aviso cai do alto sobre a sombra; na zona flutua 1 pixel
// para cima e para baixo com um brilho que corre e duas pedrinhas em órbita; a borda de pedregulho marca a área; no fim
// estilhaça em pedras e poeira.
vec4 br_stealth(Hz h, EPal P, BC b) {
	if (b.aft >= 0.0) {
		vec4 db = br_debris(h, h.o, 4.0, h.seed, h.rad * 1.3, b.aft, 0.35, R_STONE);
		if (db.a > 0.0) {
			return db;
		}
		return br_puffs(h, h.o, 3.0, h.seed, 4.0, h.rad * 0.7, b.aft, 0.45, R_DUST);
	}
	float lift = b.warn ? floor((1.0 - b.u * b.u) * 40.0) * PX : (mod(b.fr, 12.0) < 6.0 ? PX : 0.0);
	bool fading = !b.warn && h.act - b.sq < 0.6 && mod(b.fr, 2.0) < 1.0;
	vec4 s = br_put(h, h.o - vec2(0.0, 18.0 + lift), BR_E, S_SPIKE, 1.0, R_STONE, fading ? 1 : 0);
	if (s.a > 0.0) {
		bool glint = !b.warn && mod(b.fr + h.seed * 3.0, 20.0) < 2.0 && s.rgb != BR_O;
		return glint ? vec4(1.0) : s;
	}
	if (!b.warn) {
		float an = b.fr * 0.2 + h.seed;
		an += floor((ang(h.rel * vec2(1.0, 2.0)) - an) / PI + 0.5) * PI;
		vec4 p = br_put(h, h.o + vec2(cos(an), sin(an) * 0.5) * h.rad * 0.75, BR_E, S_ROCK_S, 1.0, R_STONE, 0);
		if (p.a > 0.0) {
			return p;
		}
	}
	if (br_shadow(h, h.o, h.rad * (b.warn ? 0.2 + 0.3 * b.u : 0.5), b.warn ? 0.3 + 0.3 * b.u : 0.6)) {
		return vec4(P.o, 0.75);
	}
	if (b.warn) {
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	float jr = h.rad - br_jag(b.a * b.r);
	if (abs(b.r - jr) < PX * 0.5 + 0.5) {
		return fract(b.a * b.r / 10.0) < 0.5 ? vec4(P.c, 0.95) : (fract(b.a * b.r / 10.0) < 0.7 ? vec4(P.o, 0.9) : vec4(0.0));
	}
	return vec4(0.0);
}

// Constrição (anel que fecha em volta do Onix, com a abertura girando): o CORPO do Onix, gomos de pedra em corrente com a
// ponta da cauda numa das bordas da abertura. No aviso a corrente fantasma e divisas na abertura; no golpe os gomos
// cheios, que tremem ao apertar, com riscos de aperto para dentro; depois, poeira.
vec4 br_bind(Hz h, EPal P, BC b) {
	float R = h.len;
	float s = h.spin < 0.0 ? -1.0 : 1.0;
	if (abs(b.r - R) > h.thick * 0.5 + 30.0) {
		return b.warn ? br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false) : vec4(0.0);
	}
	if (b.aft >= 0.0) {
		float kk = floor(b.a * R / 44.0 + 0.5);
		float ak = kk * 44.0 / max(R, 1.0);
		return br_put(h, br_w(h, R * vec2(cos(ak), sin(ak))) - vec2(0.0, b.aft * 20.0), BR_E, b.aft < 0.15 ? S_DUST0 : (b.aft < 0.3 ? S_DUST1 : S_DUST2), 1.0, R_DUST, 0);
	}
	for (int e = 0; e < 2; e++) {
		if (abs(abs(b.a) - h.extra) * b.r > 40.0) {
			break;
		}
		float ea = e == 0 ? h.extra : -h.extra;
		vec2 tg = vec2(-sin(ea), cos(ea)) * s;
		vec2 c = br_w(h, R * vec2(cos(ea), sin(ea)));
		vec2 wd = h.ax * tg.x + h.ay * tg.y;
		if ((e == 0) == (s < 0.0)) {
			// a ponta da cauda fecha a corrente do lado de trás do giro
			vec4 tp = br_put(h, c + wd * 6.0, wd, S_TAIL, 1.0, R_STONE, b.warn ? 1 : 0);
			if (tp.a > 0.0) {
				return tp;
			}
		} else {
			vec2 o = e4_rot_off(h.cw, c + wd * 22.0, wd);
			if (br_chev(o, 2.0 + mod(b.fr, 3.0), 4.0) || br_chev(o, -3.0 + mod(b.fr, 3.0), 4.0)) {
				return vec4(b.warn ? P.c : P.w, 1.0);
			}
		}
	}
	float sp = 30.0;
	float kk = floor(b.a * R / sp + 0.5);
	float ak = kk * sp / max(R, 1.0);
	if (abs(ak) > h.extra + 22.0 / max(R, 1.0)) {
		vec2 shake = (!b.warn && mod(b.fr + kk, 4.0) < 1.0) ? vec2(0.0, -PX) : vec2(0.0);
		vec4 ch = br_put(h, br_w(h, R * vec2(cos(ak), sin(ak))) + shake, BR_E, S_SEG, 1.0, R_STONE, b.warn ? 1 : 0);
		if (ch.a > 0.0) {
			return ch;
		}
	}
	if (b.warn) {
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0) {
		return rim;
	}
	vec2 po = vec2(floor(b.a * R / PX), floor((R - b.r) / PX));
	if (b.r < R - h.thick * 0.5 && b.r > R - h.thick * 0.5 - 22.0 && br_speed(vec2(po.y, po.x), b.fr, 6.0, 4.0, 9.0, 1.0, 6.0)) {
		return vec4(P.m, 0.9);
	}
	return vec4(0.0);
}

// Fenda Sísmica (linha do corpo): no aviso, a rachadura em zigue-zague cresce pela faixa até a frente do tempo; no golpe,
// a fenda abre (miolo escuro, bordas em brasa), pedras pulam ao longo dela e sobe poeira; depois, nuvens ao longo da fenda.
vec4 br_fault(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float sd0 = h.seed * 7.0 + 1.0;
	if (b.warn) {
		if (o.x > 1.0 && o.x * PX < h.len * b.u) {
			if (br_crack(o, sd0) || br_crack(o + vec2(0.0, 1.0), sd0)) {
				return vec4(P.o, 1.0);
			}
			if (br_crack(o - vec2(0.0, 1.0), sd0)) {
				return vec4(P.c, 1.0);
			}
		}
		// pedrinhas que pulam na frente da rachadura
		vec4 s = br_put(h, br_w(h, vec2(h.len * b.u, 0.0)) - vec2(0.0, mod(b.fr, 4.0) < 2.0 ? 8.0 : 2.0), BR_E, S_ROCK_S, 1.0, R_EARTH, 0);
		if (s.a > 0.0) {
			return s;
		}
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	float sp = 44.0;
	float kk = floor(lp.x / sp + 0.5);
	if (kk >= 1.0 && kk * sp < h.len - 8.0) {
		float side = mod(kk, 2.0) < 1.0 ? 1.0 : -1.0;
		vec2 c = br_w(h, vec2(kk * sp, side * h.rad * 0.3));
		if (b.live) {
			float hop = mod(b.fr + kk, 4.0) < 2.0 ? -PX * 4.0 : 0.0;
			vec4 s = br_put(h, c + vec2(0.0, hop), BR_E, mod(kk, 3.0) < 1.0 ? S_ROCK_M : S_ROCK_S, 1.0, R_EARTH, 0);
			if (s.a > 0.0) {
				return s;
			}
		} else if (b.aft < 0.42) {
			return br_put(h, c - vec2(0.0, b.aft * 24.0), BR_E, b.aft < 0.14 ? S_DUST0 : (b.aft < 0.28 ? S_DUST1 : S_DUST2), 1.0, R_DUST, 0);
		}
	}
	if (!b.live) {
		return vec4(0.0);
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0 || b.sd >= 0.0) {
		return rim;
	}
	if (o.x > 1.0) {
		if (br_crack(o, sd0) || br_crack(o + vec2(0.0, 1.0), sd0) || br_crack(o - vec2(0.0, 1.0), sd0)) {
			return vec4(P.o, 1.0);
		}
		if (br_crack(o - vec2(0.0, 2.0), sd0) || br_crack(o + vec2(0.0, 2.0), sd0)) {
			return vec4(mod(b.fr + o.x, 6.0) < 3.0 ? P.c : BR_FIRE, 1.0);
		}
	}
	return br_dust(h, lp, vec2(0.0, -b.sq * 60.0), 0.3, b.tq);
}

// --- Machamp ---

// Golpe Cruzado (X no jogador): a MÃO EM CUTELO de cada braço. No aviso, erguida no começo da faixa, com o corte
// tracejado no eixo e o X no cruzamento; no golpe, a mão desce cortando a faixa em 3 quadros e deixa o talho claro, com a
// estrela no cruzamento; depois o talho some e sobe poeira.
vec4 br_cross(Hz h, EPal P, BC b) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	vec2 mid = br_w(h, vec2(h.len * 0.5, 0.0));
	if (b.warn) {
		float bob = mod(b.fr, 6.0) < 3.0 ? 0.0 : 4.0;
		vec4 f = br_put(h, br_w(h, vec2(26.0 - bob, 0.0)), h.ax, S_CHOP, 2.0, R_MACH, b.u > 0.78 && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
		vec2 mo = art_off(h.cw, mid);
		if ((abs(mo.x) == abs(mo.y) || abs(abs(mo.x) - abs(mo.y)) == 1.0) && abs(mo.x) <= 6.0 && abs(mo.y) <= 6.0) {
			return vec4(b.u > 0.72 && mod(b.fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
		}
		if (o.y == 0.0 && o.x > 30.0 && mod(o.x - b.fr * 2.0, 8.0) < 4.0) {
			return vec4(P.c, 1.0);
		}
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	float hx = b.live ? h.len * min(1.0, (b.f + 1.0) / 3.0) - 26.0 : h.len - 26.0;
	if (b.live || b.aft < 0.09) {
		vec4 f = br_put(h, br_w(h, vec2(hx, 0.0)), h.ax, S_CHOP, 2.0, R_MACH, 0);
		if (f.a > 0.0) {
			return f;
		}
	}
	vec4 pw = br_pow(h, mid, 2.0, b.sq - 1.0 / E4_FPS, R_IMPACT);
	if (pw.a > 0.0) {
		return pw;
	}
	// talho: afina para o começo, miolo branco
	float fade = b.live ? 1.0 : clamp(1.0 - b.aft / 0.3, 0.0, 1.0);
	float q = lp.x / max(hx, 1.0);
	if (q > 0.0 && q < 1.0 && abs(o.y) < 7.0 * q) {
		if (abs(o.y) < 2.0 * q + 0.5) {
			return fade > 0.5 || bayer4(h.cell) < fade * 2.0 ? vec4(1.0) : vec4(0.0);
		}
		if (bayer4(h.cell) < q * fade) {
			return vec4(BR_W, 1.0);
		}
	}
	vec4 pf = br_puffs(h, mid, 4.0, 0.8, 10.0, 46.0, b.sq - 0.12, 0.45, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	return br_base(h, P, b, false);
}

// Quatro Braços (soco no jogador, 3 vezes): o PUNHO do Machamp, grande, cada soco vindo de um lado (um braço diferente).
vec4 br_arms(Hz h, EPal P, BC b) {
	float off = (floor(mod(h.seed * 7.0, 4.0)) - 1.5) * 0.55;
	return br_punch(h, P, b, br_rot(h.ax, off), S_FIST, 2.0, R_MACH, R_IMPACT, false);
}

// Submissão (agarrão no fim dos Quatro Braços): a MÃO ABERTA. No aviso, aberta na borda, vindo; no golpe, fecha sobre o
// alvo num clarão e riscos puxam para o Machamp; depois recolhe.
vec4 br_grab(Hz h, EPal P, BC b) {
	vec2 dir = h.ax;
	if (b.warn) {
		bool hot = b.u > 0.78;
		vec2 c0 = h.o - dir * (h.rad * (1.0 - 0.5 * floor(b.u * 4.0) / 4.0) + 20.0);
		vec4 f = br_put(h, c0, dir, S_HAND, 2.0, R_MACH, hot && mod(b.fr, 2.0) < 1.0 ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	if (b.live || b.aft < 0.25) {
		float back = b.live ? 0.0 : b.aft * 400.0;
		vec4 f = br_put(h, h.o - dir * (14.0 + back), dir, b.f < 1.0 ? S_HAND : S_FIST, 2.0, R_MACH, b.f < 1.0 ? 2 : (b.live ? 0 : 1));
		if (f.a > 0.0) {
			return f;
		}
		// riscos do puxão, para o Machamp
		vec2 o = e4_rot_off(h.cw, h.o, dir);
		if (o.x < -30.0 && o.x > -30.0 - h.rad && abs(o.y) < 12.0 && br_speed(o, b.fr, 4.0, 7.0, 13.0, -5.0, 12.0)) {
			return vec4(BR_W, 1.0);
		}
	}
	vec4 pw = br_pow(h, h.o + dir * 14.0, 2.0, b.sq, R_IMPACT);
	if (pw.a > 0.0) {
		return pw;
	}
	return br_base(h, P, b, false);
}

// Arremesso Sísmico, puxão (vórtice no corpo): quatro mãos abertas em volta, viradas para o centro, que avançam e recuam
// puxando, sobre os três braços de espiral que giram em degraus.
vec4 br_pull(Hz h, EPal P, BC b) {
	if (b.aft >= 0.0) {
		return vec4(0.0);
	}
	vec2 d = h.cw - h.o;
	float rot = floor(b.fr / 3.0) * 0.2;
	float sec = PI * 0.5;
	float an = rot + floor((ang(d) - rot) / sec + 0.5) * sec;
	vec2 rd = vec2(cos(an), sin(an));
	float rr = b.warn ? h.rad * (0.95 - 0.15 * b.u) : h.rad * (0.85 - 0.45 * fract(b.sq * 1.6));
	vec4 hd = br_put(h, h.o + rd * rr, -rd, S_HAND, 1.0, R_MACH, b.warn ? (b.u > 0.78 && mod(b.fr, 2.0) < 1.0 ? 2 : 1) : 0);
	if (hd.a > 0.0) {
		return hd;
	}
	float ph = b.a + b.r * 0.018 - b.fr * 0.18;
	float arm = abs(fract(ph * 3.0 / TAU + 0.5) - 0.5) * TAU / 3.0 * b.r;
	if (b.warn) {
		if (arm < 1.0 && b.r > 14.0 && b.r < h.rad * (0.3 + 0.7 * b.u) && fract(b.r / 10.0) < 0.6) {
			return vec4(P.c, 1.0);
		}
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	vec4 rim = e4_rim(P, b.sd, h.cell, 1.0);
	if (rim.a > 0.0 || b.sd >= 0.0) {
		return rim;
	}
	if (arm < 5.0 && b.r > 12.0) {
		vec4 du = br_dust(h, vec2(b.r, b.a * b.r), vec2(-b.sq * 120.0, 0.0), 0.7, b.tq);
		if (du.a > 0.0) {
			return du;
		}
		if (arm < 1.0) {
			return vec4(P.c, 1.0);
		}
	}
	vec2 po = vec2(floor(b.r / PX), floor(b.a * b.r / PX));
	if (b.r > 20.0 && br_speed(po, b.fr, 7.0, 3.0, 15.0, -2.0, 13.0)) {
		return vec4(P.m, 0.9);
	}
	return vec4(0.0);
}

// Arremesso Sísmico, queda (pulso no corpo): os dois punhos do Machamp erguidos dos lados do corpo descem no chão; no
// golpe cravam com uma estrela em cada um, duas ondas de choque, pedras para todo lado; depois, crateras e poeira.
vec4 br_slam(Hz h, EPal P, BC b) {
	float side = h.rel.x < 0.0 ? -1.0 : 1.0;
	vec2 gp = h.o + vec2(side * 50.0, 4.0);
	if (b.warn || b.live || b.aft < 0.12) {
		float lift = b.warn ? floor((1.0 - b.u * b.u) * 26.0) * PX + 8.0 : 0.0;
		vec4 f = br_put(h, gp - vec2(0.0, 26.0 + lift), vec2(0.0, 1.0), S_FIST, 1.0, R_MACH, (b.warn ? b.u > 0.78 && mod(b.fr, 2.0) < 1.0 : b.f < 1.0) ? 2 : 0);
		if (f.a > 0.0) {
			return f;
		}
	}
	if (b.warn) {
		if (br_shadow(h, gp, 10.0 + 12.0 * b.u, 0.3 + 0.3 * b.u)) {
			return vec4(P.o, 0.75);
		}
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	vec4 pw = br_pow(h, gp, 2.0, b.sq, R_IMPACT);
	if (pw.a > 0.0) {
		return pw;
	}
	vec4 db = br_debris(h, h.o, 8.0, h.seed, h.rad * 1.1, b.sq, 0.5, R_EARTH);
	if (db.a > 0.0) {
		return db;
	}
	vec4 pf = br_puffs(h, h.o, 8.0, 0.4, h.rad * 0.6, h.rad * 1.05, b.sq - 0.1, 0.5, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	for (int k = 0; k < 2; k++) {
		if (br_shock(h, b.r, b.sq * 700.0 - float(k) * 18.0) && b.r < h.rad * 1.1) {
			return vec4(k == 0 ? P.w : P.c, 1.0);
		}
	}
	if (b.live) {
		vec4 cr = br_put(h, gp, BR_E, S_CRATER, 2.0, R_EARTH, 0);
		return cr.a > 0.0 ? cr : e4_rim(P, b.sd, h.cell, 1.0);
	}
	return br_crater(h, gp, 2.0, b.aft, 0.45);
}

// Mil Punhos, giro (4 braços): cada linha é um BRAÇO do Machamp com o punho na ponta; atrás do giro, riscos de
// velocidade e estrelas que piscam na ponta. No aviso, os braços fantasmas.
vec4 br_fists(Hz h, EPal P, BC b) {
	if (b.aft >= 0.0) {
		return vec4(0.0);
	}
	vec2 lp = h.lp;
	float s = h.spin < 0.0 ? -1.0 : 1.0;
	int mode = b.warn ? (b.u > 0.78 && mod(b.fr, 2.0) < 1.0 ? 2 : 1) : 0;
	vec4 f = br_put(h, br_w(h, vec2(h.len - 24.0, 0.0)), h.ax, S_FIST, 1.0, R_MACH, mode);
	if (f.a > 0.0) {
		return f;
	}
	vec4 l = br_limb(h, h.o, h.ax, 26.0, h.len - 48.0, 5.0, R_MACH, mode, 0.0);
	if (l.a > 0.0) {
		// músculos: dois gomos mais claros ao longo do braço
		vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
		if (mode == 0 && l.rgb != BR_O && mod(o.x, 34.0) < 2.0) {
			return vec4(BR_RAMP[R_MACH * 3], 1.0);
		}
		return l;
	}
	if (b.warn) {
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float back = -lp.y * s;
	float hw = h.rad * 0.5;
	if (back > hw && back < hw + 10.0 + lp.x * 0.12 && lp.x > 30.0 && lp.x < h.len && br_speed(vec2(o.y * s, o.x), b.fr, 5.0, 4.0, 9.0, 2.0, 21.0)) {
		return vec4(lp.x > h.len - 60.0 ? BR_W : P.m, 1.0);
	}
	return e4_rim(P, b.sd, h.cell, clamp((h.act - b.sq) / 0.2, 0.0, 1.0));
}

// Mil Punhos, marcas: o punho gigante do Machamp cai do alto sobre a sombra; no golpe crava com a estrela, pedras e
// cratera.
vec4 br_marks(Hz h, EPal P, BC b) {
	vec2 rest = h.o - vec2(0.0, 44.0);
	if (b.warn || b.live || b.aft < 0.12) {
		vec4 f = br_fall(h, b, S_FIST, 2.0, R_MACH, vec2(0.0, -150.0), rest, vec2(0.0, 1.0));
		if (f.a > 0.0) {
			return f;
		}
	}
	if (b.warn) {
		return br_warn(h, P, b.sd, b.m, b.r, b.tq, b.u, false);
	}
	vec4 pw = br_pow(h, h.o, 2.0, b.sq, R_IMPACT);
	if (pw.a > 0.0) {
		return pw;
	}
	vec4 db = br_debris(h, h.o, 6.0, h.seed, h.rad * 1.2, b.sq, 0.45, R_EARTH);
	if (db.a > 0.0) {
		return db;
	}
	vec4 pf = br_puffs(h, h.o, 6.0, h.seed + 0.5, h.rad * 0.4, h.rad, b.sq - 0.08, 0.5, R_DUST);
	if (pf.a > 0.0) {
		return pf;
	}
	if (b.live) {
		return e4_rim(P, b.sd, h.cell, 1.0);
	}
	return br_crater(h, h.o, 2.0, b.aft, 0.45);
}

vec4 e4_bruno(Hz h, int n) {
	float r = length(h.lp);
	if (h.kind == K_RING && r > max(h.len, h.reach) + h.thick * 0.5 + 40.0) {
		return vec4(0.0); // anéis: o quad é quadrado e nenhum desenho passa do raio maior (com a saída e os motivos)
	}
	if (n == B_QUAKE && br_quake_idle(h, r)) {
		return vec4(0.0);
	}
	EPal P = br_pal();
	BC b;
	b.r = r;
	b.tq = e4_q(h.tm);
	b.warn = h.tm < h.tele;
	b.sq = max(b.tq - h.tele, 0.0);
	b.u = clamp(b.tq / max(h.tele, 0.01), 0.0, 1.0);
	b.a = ang(h.lp);
	b.sd = hz_sd(h, h.lp);
	b.fr = e4_frame(h.tm);
	b.f = b.warn ? -1.0 : floor(b.sq * E4_FPS + 0.001);
	b.aft = h.tm - h.tele - h.act;
	b.live = !b.warn && b.aft < 0.0;
	if (h.kind == K_LINE) {
		b.m = h.lp.x;
	} else if (h.kind == K_CONE) {
		b.m = abs(b.a) < h.rad - 0.04 ? b.a * h.reach : r;
	} else {
		b.m = b.a * r;
	}
	if (n == B_CAGE) {
		return br_cage(h, P, b);
	}
	if (n == B_TOMB) {
		return br_boulder(h, P, b, vec2(0.0, -190.0), false);
	}
	if (n == B_DIG) {
		return br_dig(h, P, b);
	}
	if (n == B_TAIL) {
		return br_tail(h, P, b);
	}
	if (n == B_QUAKE) {
		return br_quake(h, P, b);
	}
	if (n == B_JAB) {
		return br_jab(h, P, b);
	}
	if (n == B_FIRE || n == B_ICE || n == B_VOLT) {
		return br_elem(h, P, b, n - B_FIRE);
	}
	if (n == B_POOL) {
		return b.warn ? vec4(0.0) : br_pool(h, P, b);
	}
	if (n == B_COUNTER) {
		return br_counter(h, P, b);
	}
	if (n == B_DYNAMIC) {
		return br_dynamic(h, P, b);
	}
	if (n == B_HJK) {
		return br_hjk(h, P, b);
	}
	if (n == B_ROLL) {
		return br_roll(h, P, b);
	}
	if (n == B_STRETCH) {
		return br_stretch(h, P, b);
	}
	if (n == B_SWEEP) {
		return br_sweep(h, P, b);
	}
	if (n == B_STEALTH) {
		return br_stealth(h, P, b);
	}
	if (n == B_BIND) {
		return br_bind(h, P, b);
	}
	if (n == B_SLIDE) {
		return br_boulder(h, P, b, vec2(-90.0, -170.0), true);
	}
	if (n == B_FAULT) {
		return br_fault(h, P, b);
	}
	if (n == B_CROSS) {
		return br_cross(h, P, b);
	}
	if (n == B_ARMS) {
		return br_arms(h, P, b);
	}
	if (n == B_GRAB) {
		return br_grab(h, P, b);
	}
	if (n == B_PULL) {
		return br_pull(h, P, b);
	}
	if (n == B_SLAM) {
		return br_slam(h, P, b);
	}
	if (n == B_FISTS) {
		return br_fists(h, P, b);
	}
	if (n == B_MARKS) {
		return br_marks(h, P, b);
	}
	return sk_basic(h);
}
