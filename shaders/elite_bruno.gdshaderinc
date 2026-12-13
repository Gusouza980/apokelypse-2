// Skins da Liga de Bruno (plano 2026-12-12-elite-quatro-ataques §6, fatia E2v). Incluído por
// shaders/elite_hazard_bruno.gdshader depois de elite_common (EPal, e4_edge, e4_rim, e4_cell, e4_rot_off, forms_common,
// earth_common com ea_cracks e ea_col da brasa). A ordem B_* é a de GymMon.E4_SKINS[1]
// (n = skin − SK_E4_0 − E4_PER_STAGE).
// Paleta: contorno #1a120a, terra #6b4a2a, poeira #d8c09a, cor #ffae61, impacto #fff2b0; só os Socos Elementais e a poça
// de fogo têm acento (fogo #e84a1c, gelo #9ee8ff, trovão #ffe84a). Motivos (grade de arte, 12 quadros por segundo):
// estrela de impacto 7×7 de 8 pontas em 3 quadros (abre, pisca, some), rachadura em zigue-zague que cresce pixel a pixel,
// pedra 4×4 com 1 pixel de brilho, laje da Tumba, lasca pontuda (Pedras Furtivas), punho 6×5, linhas de velocidade
// de 1 pixel e poeira em grãos. Aviso: contorno de pedregulho com falhas, fio tracejado, frente do tempo tracejada e
// motivos ralos; a saída segura é marcada por divisas claras (>) apontando para fora. Golpe: motivos e grãos com o chão
// visível entre eles.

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

// Código de cor dos motivos: 1 contorno, 2 terra, 3 poeira, 4 cor, 5 impacto. No aviso desce um degrau (motivo ralo).
vec4 br_map(int c, bool warn) {
	if (c <= 0) {
		return vec4(0.0);
	}
	int k = (warn && c > 2) ? c - 1 : c;
	if (k == 1) {
		return vec4(BR_O, 1.0);
	}
	if (k == 2) {
		return vec4(BR_D, 1.0);
	}
	if (k == 3) {
		return vec4(BR_M, 1.0);
	}
	if (k == 4) {
		return vec4(BR_C, 1.0);
	}
	return vec4(BR_W, 1.0);
}

// Ponto do referencial do perigo (l.x ao longo de ax) no mundo.
vec2 br_w(Hz h, vec2 l) {
	return h.o + h.ax * l.x + h.ay * l.y;
}

// Deslocamento inteiro até `c` num motivo ampliado `k` vezes (cada pixel do motivo = k pixels de arte).
vec2 br_off(Hz h, vec2 c, float k) {
	return floor(art_off(h.cw, c) / k + 0.5);
}

// --- Motivos ---

// Estrela de impacto de 8 pontas (7×7): quadro 0 abre (5×5), 1 pisca (7×7 cheia), 2 some (só as pontas).
int br_star_px(vec2 o, float f) {
	vec2 q = abs(o);
	float big = max(q.x, q.y);
	bool axis = min(q.x, q.y) == 0.0;
	bool diag = q.x == q.y;
	if (f < 0.5) {
		if (big == 0.0) {
			return 5;
		}
		if (axis && big <= 2.0) {
			return big == 1.0 ? 5 : 4;
		}
		return (diag && big == 1.0) ? 4 : 0;
	}
	if (f < 1.5) {
		if (big <= 1.0) {
			return (axis || big == 0.0) ? 5 : 4;
		}
		if (axis && big <= 3.0) {
			return big == 3.0 ? 5 : 4;
		}
		return (diag && big == 2.0) ? 4 : 0;
	}
	if (axis && big == 3.0) {
		return 4;
	}
	return ((diag && big == 2.0) || (axis && big == 2.0)) ? 3 : 0;
}

int br_star(vec2 o, float f) {
	int c = br_star_px(o, f);
	if (c > 0 || f > 1.5) {
		return c;
	}
	if (br_star_px(o + vec2(1.0, 0.0), f) > 0 || br_star_px(o - vec2(1.0, 0.0), f) > 0
			|| br_star_px(o + vec2(0.0, 1.0), f) > 0 || br_star_px(o - vec2(0.0, 1.0), f) > 0) {
		return 1;
	}
	return 0;
}

// Estrela no ponto `c`, ampliada `k` vezes, no quadro `f` (fora de 0..2: nada).
vec4 br_star_at(Hz h, vec2 c, float k, float f, bool warn) {
	if (f < 0.0 || f > 2.5) {
		return vec4(0.0);
	}
	return br_map(br_star(br_off(h, c, k), f), warn);
}

// Pedra de 4×4 (−2..1) de cantos cortados: brilho de 1 pixel em cima à esquerda, terra embaixo à direita, contorno.
bool br_rock_in(vec2 o) {
	if (o.x < -2.0 || o.x > 1.0 || o.y < -2.0 || o.y > 1.0) {
		return false;
	}
	return !((o.x == -2.0 || o.x == 1.0) && (o.y == -2.0 || o.y == 1.0));
}

int br_rock(vec2 o) {
	if (br_rock_in(o)) {
		if (o.x == -1.0 && o.y == -1.0) {
			return 5;
		}
		return (o.x == 1.0 || o.y == 1.0) ? 2 : 3;
	}
	if (br_rock_in(o + vec2(1.0, 0.0)) || br_rock_in(o - vec2(1.0, 0.0)) || br_rock_in(o + vec2(0.0, 1.0))
			|| br_rock_in(o - vec2(0.0, 1.0))) {
		return 1;
	}
	return 0;
}

vec4 br_rock_at(Hz h, vec2 c, float k, bool warn) {
	return br_map(br_rock(br_off(h, c, k)), warn);
}

// Laje da Tumba (6×8, base em y = 0): topo claro, face direita em terra, uma trinca e contorno.
bool br_slab_in(vec2 o) {
	if (o.x < -3.0 || o.x > 2.0 || o.y < -7.0 || o.y > 0.0) {
		return false;
	}
	return !(o.y == -7.0 && (o.x == -3.0 || o.x == 2.0));
}

int br_slab(vec2 o) {
	if (br_slab_in(o)) {
		if ((o.x == -1.0 && o.y == -4.0) || (o.x == 0.0 && o.y == -3.0) || (o.x == 0.0 && o.y == -2.0)) {
			return 1;
		}
		if (o.y <= -6.0) {
			return 5;
		}
		return o.x == 2.0 ? 2 : 3;
	}
	if (br_slab_in(o + vec2(1.0, 0.0)) || br_slab_in(o - vec2(1.0, 0.0)) || br_slab_in(o + vec2(0.0, 1.0))
			|| br_slab_in(o - vec2(0.0, 1.0))) {
		return 1;
	}
	return 0;
}

// Lasca pontuda de 3×5 (Pedras Furtivas): brilho à esquerda, terra à direita, contorno.
bool br_shard_in(vec2 o) {
	if (abs(o.y) > 2.0 || abs(o.x) > 1.0) {
		return false;
	}
	return abs(o.y) < 2.0 || o.x == 0.0;
}

int br_shard(vec2 o) {
	if (br_shard_in(o)) {
		if (o.x == -1.0 || (o.x == 0.0 && o.y == -2.0)) {
			return 5;
		}
		return o.x == 1.0 ? 2 : 3;
	}
	if (br_shard_in(o + vec2(1.0, 0.0)) || br_shard_in(o - vec2(1.0, 0.0)) || br_shard_in(o + vec2(0.0, 1.0))
			|| br_shard_in(o - vec2(0.0, 1.0))) {
		return 1;
	}
	return 0;
}

// Chama de 3×5 (ponta para cima) com a ponta balançando por quadro; base escura.
vec4 br_flame(vec2 o, float f) {
	float y = -o.y;
	float sw = f < 0.5 ? 0.0 : (f < 1.5 ? 1.0 : -1.0);
	if (y == -1.0 && abs(o.x) <= 1.0) {
		return vec4(BR_O, 1.0);
	}
	if (y >= 0.0 && y <= 2.0 && abs(o.x) <= 1.0) {
		if (abs(o.x) == 1.0) {
			return vec4(BR_FIRE, 1.0);
		}
		return vec4(y == 1.0 ? BR_W : BR_C, 1.0);
	}
	if (y == 3.0 && o.x == 0.0) {
		return vec4(BR_C, 1.0);
	}
	if (y == 4.0 && o.x == sw) {
		return vec4(BR_FIRE, 1.0);
	}
	return vec4(0.0);
}

// Cristal de gelo em losango 3×3 com contorno (Soco de Gelo do Hitmonchan).
vec4 br_frost(vec2 o) {
	float s = abs(o.x) + abs(o.y);
	if (s == 0.0) {
		return vec4(BR_W, 1.0);
	}
	if (s == 1.0) {
		return vec4(BR_ICE, 1.0);
	}
	return s == 2.0 && abs(o.x) < 2.0 && abs(o.y) < 2.0 ? vec4(BR_O, 1.0) : vec4(0.0);
}

// Raiozinho de 3×5 em degrau (Soco de Trovão).
vec4 br_bolt(vec2 o) {
	bool on = (o.y == -2.0 && o.x == 1.0) || (o.y == -1.0 && (o.x == 0.0 || o.x == 1.0)) || (o.y == 0.0 && o.x == 0.0)
			|| (o.y == 1.0 && (o.x == -1.0 || o.x == 0.0)) || (o.y == 2.0 && o.x == -1.0);
	if (on) {
		return vec4(o.y == 0.0 ? BR_W : BR_VOLT, 1.0);
	}
	bool rim = (o.y == -2.0 && o.x == 0.0) || (o.y == 0.0 && o.x == 1.0) || (o.y == 2.0 && o.x == 0.0);
	return rim ? vec4(BR_O, 1.0) : vec4(0.0);
}

// Punho de 6×5 apontado para +t (luva fechada): punho claro na cor, faixa de impacto no pulso, linha entre os dedos,
// polegar em terra, luz em cima e contorno. `o` = (t, n) em pixels do motivo.
bool br_fist_in(vec2 o) {
	if (o.x < -3.0 || o.x > 2.0 || abs(o.y) > 2.0) {
		return false;
	}
	return !(abs(o.y) == 2.0 && (o.x == -3.0 || o.x == 2.0));
}

int br_fist_px(vec2 o) {
	if (br_fist_in(o)) {
		if (o.x == -3.0) {
			return 5;
		}
		if (o.y == 0.0 && o.x >= 1.0) {
			return 1;
		}
		if (o.y == 1.0 && (o.x == -1.0 || o.x == 0.0)) {
			return 2;
		}
		if (o.y == -2.0) {
			return 5;
		}
		return o.y == 2.0 ? 2 : 4;
	}
	if (br_fist_in(o + vec2(1.0, 0.0)) || br_fist_in(o - vec2(1.0, 0.0)) || br_fist_in(o + vec2(0.0, 1.0))
			|| br_fist_in(o - vec2(0.0, 1.0))) {
		return 1;
	}
	return 0;
}

// Punho no ponto `c` apontado para `dir`, ampliado `k` vezes.
vec4 br_fist(Hz h, vec2 c, vec2 dir, float k, bool warn) {
	return br_map(br_fist_px(floor(e4_rot_off(h.cw, c, dir) / k + 0.5)), warn);
}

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

// Item radial do setor do pixel: dos `nb` itens nos ângulos a0 + k·2π/nb a `rr` px do centro, o centro (mundo) do mais
// perto em ângulo. Um item por pixel em vez de um laço pelos `nb` (menos conta e shader menor).
vec2 br_sector(Hz h, float a, float nb, float a0, float rr) {
	float sec = TAU / nb;
	float an = a0 + floor((a - a0) / sec + 0.5) * sec;
	return h.o + vec2(cos(an), sin(an)) * rr;
}

// Quadro da estrela de um impacto que começa em `s0` s do golpe.
float br_sf(float sq, float s0) {
	return floor((sq - s0) * E4_FPS);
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

// --- Skins ---

// Tumba de Rochas, cela (anel parado com abertura): no aviso, as pedras assentam uma a uma em volta do jogador e divisas
// claras saem pela abertura; no golpe, duas fileiras de pedras 4×4 com poeira entre elas, que desabam em pontilhado.
vec4 br_cage(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	if (br_exit(h, h.len - h.thick * 0.5 - 8.0, h.len + h.thick * 0.5 + 8.0, fr)) {
		return vec4(warn ? P.c : P.w, 1.0);
	}
	if (abs(r - h.len) > h.thick * 0.5 + 8.0) {
		return vec4(0.0); // só perto do anel há desenho (a saída foi vista acima)
	}
	float row = r > h.len ? 1.0 : 0.0;
	float rr = h.len + (row > 0.5 ? 1.0 : -1.0) * h.thick * 0.22;
	float sp = 13.0;
	float kk = floor(a * rr / sp + 0.5 - 0.5 * row) + 0.5 * row;
	float ak = kk * sp / rr;
	float hv = h21(vec2(kk, row + 3.0));
	bool slot = abs(ak) > h.extra + 0.05 && abs(ak) < PI;
	vec2 wc = br_w(h, rr * vec2(cos(ak), sin(ak)));
	if (warn) {
		float due = hv * 0.85 + 0.1 * row;
		if (slot && due < u) {
			float age = floor((u - due) * h.tele * E4_FPS);
			vec4 s = br_rock_at(h, wc + vec2(0.0, age < 1.0 ? -PX * 2.0 : 0.0), 1.0, age > 1.0);
			if (s.a > 0.0) {
				return s;
			}
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	if (br_gone(h, sq, 0.3)) {
		return vec4(0.0);
	}
	if (slot) {
		vec2 shake = (sq < 0.17 && mod(floor(sq * E4_FPS) + kk, 2.0) < 1.0) ? vec2(0.0, -PX) : vec2(0.0);
		vec4 s = br_rock_at(h, wc + shake, 1.0, false);
		if (s.a > 0.0) {
			return s;
		}
	}
	vec4 rim = e4_rim(P, sd, h.cell, 1.0);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	return br_dust(h, vec2(a * h.len, r), vec2(0.0, -sq * 12.0), 0.3, tq);
}

// Tumba de Rochas, laje que cai dentro da cela: no aviso, a laje 6×8 descendo sobre a sombra retangular e cantoneiras; no
// golpe, a laje cravada no primeiro quadro, depois a estrela, 4 pedras que saltam nas diagonais e poeira.
vec4 br_tomb(Hz h, EPal P, float sd, float m, float r, float tq, float u, float sq, bool warn) {
	vec2 lp = h.lp;
	if (warn) {
		int s = br_slab(art_off(h.cw, h.o + vec2(0.0, 6.0 - (1.0 - u) * (h.rad + 26.0))));
		if (s > 0) {
			return br_map(s, false);
		}
		vec2 so = art_off(h.cw, h.o);
		float sw = floor(1.0 + 2.0 * u);
		if (abs(so.x + 0.5) <= sw + 0.5 && abs(so.y) <= 1.0 && bayer4(h.cell) < 0.3 + 0.3 * u) {
			return vec4(P.o, 0.8);
		}
		vec2 q = abs(lp) - vec2(h.rad * 0.62);
		if ((abs(q.x) < 1.0 && q.y > -8.0 && q.y < 1.0) || (abs(q.y) < 1.0 && q.x > -8.0 && q.x < 1.0)) {
			return vec4(P.c, 1.0);
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.12, 0.0, 1.0);
	if (sq < 1.0 / E4_FPS) {
		int s = br_slab(art_off(h.cw, h.o + vec2(0.0, 6.0)));
		if (s > 0) {
			return br_map(s, false);
		}
	}
	vec4 st = br_star_at(h, h.o, 2.0, br_sf(sq, 1.0 / E4_FPS), false);
	if (st.a > 0.0) {
		return st;
	}
	vec2 rc = br_sector(h, ang(lp), 4.0, PI * 0.25, min(8.0 + sq * 240.0, h.rad - 6.0));
	vec4 s = br_rock_at(h, rc + vec2(0.0, -sin(min(sq * 9.0, PI)) * 8.0), 1.0, false);
	if (s.a > 0.0) {
		return s;
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	return br_dust(h, vec2(r, ang(lp) * 24.0), vec2(sq * 200.0, 0.0), 0.45 * fade, tq);
}

// Cavar, círculo de saída: no aviso, rachaduras em zigue-zague crescendo do centro (pixel a pixel) e grãos pulando; no
// golpe, a estrela grande, 8 pedras para fora, as fendas acesas e a onda de poeira.
vec4 br_dig(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	float sd0 = h.seed * 3.0;
	if (warn) {
		float c = br_rays(r, a, 7.0, max(h.rad * u, 8.0), sd0, 0.0);
		if (c > 0.5) {
			return c < 1.5 ? vec4(P.o, 1.0) : vec4(P.c, 1.0);
		}
		if (r < h.rad * 0.35) {
			vec2 o = art_off(h.cw, h.o);
			float hop = mod(fr + h21(o), 4.0) < 2.0 ? 1.0 : 0.0;
			if (grain(h.lp + vec2(0.0, hop * PX), vec2(0.0), 0.35, 2.0, false, tq) > 0.0) {
				return vec4(P.m, 1.0);
			}
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.12, 0.0, 1.0);
	vec4 st = br_star_at(h, h.o, 3.0, br_sf(sq, 0.0), false);
	if (st.a > 0.0) {
		return st;
	}
	vec4 s = br_rock_at(h, br_sector(h, a, 8.0, h.seed, min(14.0 + sq * 300.0, h.rad - 6.0)), 1.0, false);
	if (s.a > 0.0) {
		return s;
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	float c = br_rays(r, a, 7.0, h.rad, sd0, 0.0);
	if (c > 0.5) {
		return c < 1.5 ? vec4(P.o, 1.0) : vec4(P.c, 1.0);
	}
	if (abs(r - sq * 420.0) < 4.0) {
		return br_dust(h, h.lp, vec2(0.0), 0.8, tq);
	}
	return vec4(0.0);
}

// Cauda de Ferro (cone largo e curto que empurra): no aviso, arcos tracejados ")" correndo para fora; no golpe, a frente
// da varrida (risco claro) passa de um lado ao outro com arcos de velocidade atrás e poeira empurrada para fora.
vec4 br_tail(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	vec2 po = vec2(floor(a * r / PX), floor(r / PX));
	if (warn) {
		bool locked = h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
		vec4 acc = br_warn(h, P, sd, m, r, tq, u, locked);
		if (acc.a > 0.0 || sd >= 0.0) {
			return acc;
		}
		if (abs(a) < h.rad - 0.08 && r > 16.0 && mod(po.y - fr * 2.0, 20.0) == 0.0 && fract(po.x / 6.0) < 0.6) {
			return vec4(P.c, 1.0);
		}
		return acc;
	}
	float k = clamp(sq / max(h.act * 0.7, 0.05), 0.0, 1.0);
	float af = -h.rad + 2.0 * h.rad * k;
	float fade = clamp((h.act - sq) / 0.1, 0.0, 1.0);
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	if (abs(a - af) * r < PX && r > 10.0) {
		return vec4(P.w, 1.0);
	}
	if (a < af && a > af - 1.4 && br_speed(vec2(po.x, po.y), fr, 4.0, 5.0, 11.0, 3.0, 2.0)) {
		return vec4(a > af - 0.5 ? P.w : P.m, 1.0);
	}
	if (r > h.reach * 0.6) {
		return br_dust(h, vec2(r, a * 30.0), vec2(sq * 260.0, 0.0), 0.4 * fade, tq);
	}
	return vec4(0.0);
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

// Terremoto (anel com abertura que corre para fora): no aviso, rachaduras do centro até o alcance (fora da abertura),
// alcance final pontilhado e divisas claras na saída; no golpe, a faixa de entulho: rachadura em zigue-zague ao longo do
// anel, pedras que pulam e poeira atrás.
vec4 br_quake(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	if (r > h.reach + h.thick * 0.5 + PX) {
		return vec4(0.0); // cantos do quad: nada passa do alcance final
	}
	if (br_exit(h, 30.0, h.reach + h.thick * 0.5, fr)) {
		return vec4(warn ? P.c : P.w, 1.0);
	}
	if (warn) {
		vec4 acc = br_warn(h, P, sd, m, r, tq, u, false);
		if (acc.a > 0.0) {
			return acc;
		}
		if (abs(a) > h.extra) {
			if (abs(r - h.reach) < 1.0 && fract((h.cell.x + h.cell.y) / 6.0) < 0.5) {
				return vec4(P.d, 0.9);
			}
			float c = r > h.reach * u - BR_QUAKE_RUN ? br_rays(r, a, 9.0, h.reach * u, 1.3, h.extra + 0.1) : 0.0;
			if (c > 0.5) {
				return c < 1.5 ? vec4(P.o, 0.9) : vec4(P.c, 0.9);
			}
		}
		return acc;
	}
	float fade = clamp((h.act - sq) / 0.14, 0.0, 1.0);
	float behind = h.len - h.thick * 0.5 - r;
	if (behind >= 30.0) {
		return vec4(0.0); // por dentro da onda que já passou (a saída foi desenhada acima)
	}
	if (sd >= PX && behind > 0.0 && abs(a) > h.extra) {
		return br_dust(h, h.lp, vec2(0.0), 0.3 * (1.0 - behind / 30.0) * fade, tq);
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	vec2 po = vec2(floor(a * h.len / PX), floor((r - h.len) / PX + 0.5));
	if (br_crack(po, 5.0)) {
		return vec4(P.o, 1.0);
	}
	if (br_crack(po - vec2(0.0, 1.0), 5.0)) {
		return vec4(P.c, 1.0);
	}
	float sp = 16.0;
	float kk = floor(a * h.len / sp + 0.5);
	float ak = kk * sp / max(h.len, 1.0);
	float side = h21(vec2(kk, 7.0)) > 0.5 ? 1.0 : -1.0;
	float hop = mod(fr + kk, 3.0) < 1.0 ? -PX : 0.0;
	vec2 wc = br_w(h, (h.len + side * h.thick * 0.25) * vec2(cos(ak), sin(ak))) + vec2(0.0, hop);
	vec4 s = br_rock_at(h, wc, 1.0, false);
	if (s.a > 0.0) {
		return s;
	}
	return br_dust(h, h.lp, vec2(0.0), 0.3 * fade, tq);
}

// Sequência Mach (soco na ponta da pista): no aviso, três anéis de mira que fecham para o centro e a estrela apagada; no
// golpe, a estrela de impacto (maior no finalizador), 8 linhas de velocidade para fora e um anel de poeira.
vec4 br_jab(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	float k = h.rad > 60.0 ? 3.0 : 2.0;
	if (warn) {
		for (int i = 0; i < 3; i++) {
			float rr = h.rad * (1.0 - fract(tq * 1.5 + float(i) / 3.0));
			if (abs(r - rr) < 1.0 && rr > 10.0 && fract(a * r / 10.0) < 0.6) {
				return vec4(u > 0.72 && mod(fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
			}
		}
		vec4 st = br_star_at(h, h.o, k, 2.0, true);
		if (st.a > 0.0) {
			return st;
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.1, 0.0, 1.0);
	vec4 st = br_star_at(h, h.o, k, br_sf(sq, 0.0), false);
	if (st.a > 0.0) {
		return st;
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	float sec = TAU / 8.0;
	float kk = floor((a - 0.39) / sec + 0.5);
	if (abs(a - 0.39 - kk * sec) * r < 1.0 && r > k * 9.0 && fract((r - sq * 500.0) / 14.0) < 0.5) {
		return vec4(P.w, 1.0);
	}
	if (abs(r - sq * 380.0) < 4.0) {
		return br_dust(h, h.lp, vec2(0.0), 0.7, tq);
	}
	return vec4(0.0);
}

// Socos Elementais (fogo, gelo, trovão): o aviso mostra o elemento seguinte em 8 motivos que giram na borda e a estrela
// apagada no centro; o golpe, a estrela, os motivos voando para fora (trovão: 4 raios em zigue-zague) e grãos na cor.
vec4 br_elem_motif(Hz h, vec2 c, int el, float fr) {
	vec2 o = art_off(h.cw, c);
	if (el == 0) {
		return br_flame(o, mod(fr, 3.0));
	}
	if (el == 1) {
		return br_frost(o);
	}
	return br_bolt(o);
}

vec4 br_elem(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr, int el) {
	vec3 ec = el == 0 ? BR_FIRE : (el == 1 ? BR_ICE : BR_VOLT);
	float rr = warn ? h.rad - 9.0 : min(h.rad * 0.35 + sq * 260.0, h.rad - 6.0);
	float rot = warn ? floor(fr / 2.0) * 0.13 : 0.2;
	if (abs(r - rr) < 8.0) {
		float sec = TAU / 8.0;
		float kk = floor((a - rot) / sec + 0.5);
		float an = rot + kk * sec;
		vec4 mo = br_elem_motif(h, h.o + vec2(cos(an), sin(an)) * rr, el, fr + kk);
		if (mo.a > 0.0) {
			return warn && u < 0.6 && mod(kk, 2.0) > 0.5 ? vec4(0.0) : mo;
		}
	}
	if (warn) {
		vec2 so = art_off(h.cw, h.o);
		int s = br_star_px(so, 2.0);
		if (s > 0) {
			return vec4(ec, 1.0);
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.1, 0.0, 1.0);
	vec4 st = br_star_at(h, h.o, 2.0, br_sf(sq, 0.0), false);
	if (st.a > 0.0) {
		return st.rgb == BR_C ? vec4(ec, 1.0) : st;
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	if (el == 2) {
		float c = br_rays(r, a, 4.0, h.rad, h.seed, 0.0);
		if (c > 0.5) {
			return c < 1.5 ? vec4(BR_VOLT, 1.0) : vec4(BR_W, 1.0);
		}
	}
	if (grain(vec2(r, a * 24.0), vec2(sq * 240.0, 0.0), 0.4 * fade, 6.0, false, tq) > 0.0) {
		return vec4(bayer4(h.cell) < 0.5 ? ec : BR_W, 1.0);
	}
	return vec4(0.0);
}

// Poça de fogo (Soco de Fogo): borda de pedregulho, fendas em brasa que pulsam, chamas 3×5 que tremulam e brasas subindo;
// nasce crescendo e some em pontilhado.
vec4 br_pool(Hz h, EPal P, float r, float a, float tq, float sq, float fr) {
	float grow = clamp(sq / 0.15, 0.0, 1.0);
	float rr = h.rad * (0.6 + 0.4 * grow);
	if (br_gone(h, sq, 0.5)) {
		return vec4(0.0);
	}
	vec4 c = e4_cell(h, h.o, vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(0.0), 14.0, 0.5, 23.0, tq, 0.7);
	if (c.w >= 0.0) {
		vec4 f = br_flame(art_off(h.cw, c.xy), mod(fr + floor(c.z * 3.0), 3.0));
		if (f.a > 0.0) {
			return f;
		}
	}
	float jr = rr - br_jag(a * rr);
	float sdp = r - jr;
	if (sdp >= PX) {
		return vec4(0.0);
	}
	if (sdp >= 0.0) {
		return vec4(P.o, 0.95);
	}
	if (sdp >= -PX) {
		return fract(a * r / 10.0) < 0.5 ? vec4(BR_FIRE, 1.0) : vec4(P.d, 0.9);
	}
	if (cracks(floor(h.rel / PX) * PX, 16.0, h.seed) < 1.6) {
		float pulse = mod(fr + floor(h21(floor(h.rel / 16.0)) * 6.0), 6.0);
		return vec4(ea_col(pulse < 2.0 ? 43 : (pulse < 4.0 ? 42 : 41)), 1.0);
	}
	if (grain(h.lp, vec2(0.0, -sq * 40.0), 0.25, 8.0, false, tq) > 0.0) {
		return vec4(bayer4(h.cell) < 0.5 ? BR_FIRE : BR_C, 1.0);
	}
	return vec4(0.0);
}

// Contra-Ataque (pulso no corpo, avisado desde a guarda): no aviso, 4 punhos nas diagonais apontando para fora, que
// recuam e avançam (o golpe sai para fora: saia do anel); no golpe, a onda de choque e 8 estrelas na borda.
vec4 br_counter(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	if (warn) {
		float jab = mod(fr, 6.0) < 3.0 ? 0.0 : PX * 2.0;
		vec2 fc = br_sector(h, a, 4.0, PI * 0.25, h.rad * 0.55 + jab);
		vec4 f = br_fist(h, fc, normalize(fc - h.o), 2.0, false);
		if (f.a > 0.0) {
			return f;
		}
		if (abs(r - h.rad * 0.55) < 1.0 && fract(a * r / 16.0) < 0.3) {
			return vec4(P.d, 0.9);
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.1, 0.0, 1.0);
	vec4 st = br_star_at(h, br_sector(h, a, 8.0, 0.2, h.rad - 12.0), 1.0, br_sf(sq, 0.05), false);
	if (st.a > 0.0) {
		return st;
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	float wr = h.rad * min(1.0, sq / 0.12);
	if (abs(r - wr) < PX && fract((h.cell.x + h.cell.y) / 6.0) < 0.67) {
		return vec4(P.w, 1.0);
	}
	if (r < wr && r > wr - 20.0) {
		return br_dust(h, h.lp, vec2(0.0), 0.5 * fade, tq);
	}
	return vec4(0.0);
}

// Duas estrelinhas 3×3 girando em volta de `c` (confusão).
vec4 br_dizzy(Hz h, vec2 c, float rad, float fr) {
	for (int k = 0; k < 2; k++) {
		float an = TAU * (fr / 12.0 + float(k) * 0.5);
		vec2 o = art_off(h.cw, c + vec2(cos(an), sin(an) * 0.45) * rad);
		if ((o.x == 0.0 && abs(o.y) <= 1.0) || (o.y == 0.0 && abs(o.x) <= 1.0)) {
			return vec4(o == vec2(0.0) ? BR_W : BR_C, 1.0);
		}
		if (o == vec2(1.0, 1.0)) {
			return vec4(BR_O, 1.0);
		}
	}
	return vec4(0.0);
}

// Soco Dinâmico (enorme, lento, confunde): no aviso, um punho grande descendo do alto sobre a sombra que cresce e duas
// estrelinhas da confusão; no golpe, a estrela 4× maior, as estrelinhas, pedras e o anel de poeira.
vec4 br_dynamic(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	vec4 dz = br_dizzy(h, h.o, h.rad * 0.55, fr);
	if (dz.a > 0.0 && (!warn || u > 0.4)) {
		return dz;
	}
	if (warn) {
		vec4 f = br_fist(h, h.o + vec2(0.0, -12.0 - (1.0 - u) * 50.0), vec2(0.0, 1.0), 3.0, false);
		if (f.a > 0.0) {
			return f;
		}
		float e = length(h.lp * vec2(1.0, 1.7));
		if (e < h.rad * (0.15 + 0.35 * u) && bayer4(h.cell) < 0.3 + 0.2 * u) {
			return vec4(P.o, 0.75);
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.12, 0.0, 1.0);
	vec4 st = br_star_at(h, h.o, 4.0, br_sf(sq, 0.0), false);
	if (st.a > 0.0) {
		return st;
	}
	vec4 s = br_rock_at(h, br_sector(h, a, 6.0, h.seed, min(20.0 + sq * 300.0, h.rad - 6.0)), 1.0, false);
	if (s.a > 0.0) {
		return s;
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	if (abs(r - sq * 500.0) < 5.0) {
		return br_dust(h, h.lp, vec2(0.0), 0.8, tq);
	}
	return vec4(0.0);
}

// Chute Alto (salto): no aviso, divisas "V" descendo para o alvo, quatro cantoneiras e um X no centro; no golpe, a cratera
// (rachaduras radiais de earth_common), a estrela, pedras e poeira.
vec4 br_hjk(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	vec2 o = art_off(h.cw, h.o);
	if (warn) {
		if (abs(o.x) == abs(o.y) && abs(o.x) <= 2.0 && abs(o.x) > 0.0) {
			return vec4(u > 0.72 && mod(fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
		}
		vec2 vo = vec2(-o.y, o.x); // t para baixo (o chute vem de cima)
		for (int k = 0; k < 3; k++) {
			float t0 = -6.0 - float(k) * 6.0 + mod(fr, 6.0);
			if (br_chev(vo, t0, 4.0) || br_chev(vo, t0 - 1.0, 4.0)) {
				return vec4(k == 0 ? P.w : P.c, 1.0);
			}
		}
		vec2 q = abs(h.lp) - vec2(h.rad * 0.62);
		if ((abs(q.x) < 1.0 && q.y > -8.0 && q.y < 1.0) || (abs(q.y) < 1.0 && q.x > -8.0 && q.x < 1.0)) {
			return vec4(P.c, 1.0);
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.12, 0.0, 1.0);
	vec4 st = br_star_at(h, h.o, 2.0, br_sf(sq, 0.0), false);
	if (st.a > 0.0) {
		return st;
	}
	vec2 rc = br_sector(h, a, 5.0, h.seed, min(16.0 + sq * 260.0, h.rad - 6.0));
	vec4 s = br_rock_at(h, rc + vec2(0.0, -sin(min(sq * 8.0, PI)) * 10.0), 1.0, false);
	if (s.a > 0.0) {
		return s;
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	float along;
	float dc = ea_cracks(o * PX, h.rad * 0.95, min(1.0, sq * 10.0), h.seed, 7, 1.4, along);
	if (dc < 0.0) {
		return vec4(along < 0.5 ? P.o : P.d, 1.0);
	}
	if (dc < PX && along < 0.7) {
		return vec4(P.c, 0.9);
	}
	return br_dust(h, vec2(r, a * 24.0), vec2(sq * 220.0, 0.0), 0.3 * fade, tq);
}

// Chute Giratório (braço que gira): no aviso, divisas de través apontando para o lado do giro e a estrela apagada na
// ponta; no golpe, linhas de velocidade atrás do braço, grãos e a estrela piscando no pé.
vec4 br_roll(Hz h, EPal P, float sd, float m, float r, float tq, float u, float sq, bool warn, float fr) {
	vec2 lp = h.lp;
	float hw = h.rad * 0.5;
	float s = h.spin < 0.0 ? -1.0 : 1.0;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	vec2 tip = br_w(h, vec2(h.len - 8.0, 0.0));
	if (warn) {
		vec4 st = br_star_at(h, tip, 1.0, 2.0, true);
		if (st.a > 0.0) {
			return st;
		}
		for (int k = 1; k < 5; k++) {
			float xk = floor(h.len * float(k) / 5.0 / PX);
			float t0 = floor(hw / PX) - 3.0 + mod(fr, 3.0);
			if (br_chev(vec2(o.y * s, o.x - xk), t0, 3.0) || br_chev(vec2(o.y * s, o.x - xk), t0 - 1.0, 3.0)) {
				return vec4(u > 0.72 && mod(fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
			}
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.2, 0.0, 1.0);
	vec4 st = br_star_at(h, tip, 1.0, mod(fr, 3.0), false);
	if (st.a > 0.0) {
		return st;
	}
	float back = -lp.y * s;
	if (back > hw && back < hw + 22.0 && lp.x > 10.0 && lp.x < h.len && br_speed(vec2(o.x, o.y), fr, 3.0, 6.0, 13.0, -2.0, 4.0)) {
		return vec4(back < hw + 8.0 ? P.w : P.m, 1.0);
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	return br_dust(h, lp, vec2(sq * 90.0, 0.0), 0.4 * fade, tq);
}

// Chute Elástico (tesoura de 3 linhas): no aviso, uma mola em zigue-zague que estica pela faixa até a frente do tempo e
// pisca quando a mira trava; no golpe, a mola vira linhas de velocidade retas e a estrela abre na ponta.
vec4 br_stretch(Hz h, EPal P, float sd, float m, float r, float tq, float u, float sq, bool warn, float fr) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	if (warn) {
		bool locked = h.lock_t > 0.0 && h.tm >= h.tele - h.lock_t;
		float reach = h.len * (0.15 + 0.85 * u) / PX;
		if (o.x > 2.0 && o.x < reach) {
			float tri = abs(mod(o.x, 6.0) - 3.0) - 1.5; // −1,5..1,5
			if (abs(o.y - floor(tri * 2.4 + 0.5)) < 0.5) {
				return vec4(locked && mod(fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
			}
		}
		if (h.lock_t > 0.0 && warn_brackets(lp, h.rad * 0.5, h.len, tq, h.tele, h.lock_t)) {
			return vec4(P.d, 1.0);
		}
		return br_warn(h, P, sd, m, r, tq, u, locked);
	}
	float fade = clamp((h.act - sq) / 0.12, 0.0, 1.0);
	vec4 st = br_star_at(h, br_w(h, vec2(h.len - 12.0, 0.0)), 2.0, br_sf(sq, 0.04), false);
	if (st.a > 0.0) {
		return st;
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	if (br_speed(o, fr, 3.0, 7.0, 15.0, 8.0, 9.0)) {
		return vec4(abs(o.y) < 2.0 ? P.w : P.m, fade);
	}
	return vec4(0.0);
}

// Rasteira (anel baixo com saída a 90° do jogador): no aviso, traços de poeira girando rente ao chão até o alcance final,
// e divisas na saída; no golpe, a faixa de linhas de velocidade em arco e poeira levantada (sem pedras: é um chute).
vec4 br_sweep(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	if (r > h.reach + h.thick * 0.5 + PX) {
		return vec4(0.0); // cantos do quad: nada passa do alcance final
	}
	if (br_exit(h, 30.0, h.reach + h.thick * 0.5, fr)) {
		return vec4(warn ? P.c : P.w, 1.0);
	}
	vec2 po = vec2(floor(a * r / PX), floor(r / PX));
	if (warn) {
		vec4 acc = br_warn(h, P, sd, m, r, tq, u, false);
		if (acc.a > 0.0) {
			return acc;
		}
		if (abs(a) > h.extra && r < h.reach) {
			if (abs(r - h.reach) < 1.0 && fract((h.cell.x + h.cell.y) / 6.0) < 0.5) {
				return vec4(P.d, 0.9);
			}
			if (mod(po.y, 9.0) == 0.0 && r > 30.0 && mod(po.x - fr * 3.0, 16.0) < 5.0 * u + 1.0) {
				return vec4(P.m, 0.9);
			}
		}
		return acc;
	}
	float fade = clamp((h.act - sq) / 0.14, 0.0, 1.0);
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	if (br_speed(vec2(po.x, po.y), fr, 2.0, 6.0, 12.0, 4.0, 3.0)) {
		return vec4(mod(po.y, 4.0) == 0.0 ? P.w : P.m, 1.0);
	}
	return br_dust(h, vec2(a * h.len, r), vec2(sq * 160.0, 0.0), 0.35 * fade, tq);
}

// Pedras Furtivas (minas que ficam 9 s): no aviso, três lascas caindo sobre as sombras; na zona, as três lascas boiando
// 1 pixel para cima e para baixo, com sombra, brilho que corre e borda de pedregulho tracejada.
vec4 br_stealth(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	if (!warn && br_gone(h, sq, 0.6)) {
		return vec4(0.0);
	}
	for (int k = 0; k < 3; k++) {
		vec2 at = h.o + vec2(cos(float(k) * 2.1 + h.seed), sin(float(k) * 2.1 + h.seed)) * h.rad * 0.45;
		float lift = warn ? (1.0 - u) * 46.0 : (mod(fr + float(k) * 4.0, 12.0) < 6.0 ? PX : 0.0);
		vec2 o = art_off(h.cw, at + vec2(0.0, -lift - 8.0));
		int s = br_shard(o);
		if (s > 0) {
			bool glint = !warn && s == 5 && mod(fr + float(k) * 5.0, 18.0) < 2.0;
			return glint ? vec4(1.0) : br_map(s, warn && u < 0.72);
		}
		vec2 so = art_off(h.cw, at);
		if (so.y == 0.0 && abs(so.x) <= 1.0 && bayer4(h.cell) < (warn ? 0.3 + 0.4 * u : 0.7)) {
			return vec4(P.o, 0.75);
		}
	}
	if (warn) {
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float jr = h.rad - br_jag(a * r);
	if (abs(r - jr) < PX * 0.5 + 0.5) {
		return fract(a * r / 10.0) < 0.5 ? vec4(P.c, 0.95) : (fract(a * r / 10.0) < 0.7 ? vec4(P.o, 0.9) : vec4(0.0));
	}
	if (r > jr) {
		return vec4(0.0);
	}
	float ring_r = h.rad * fract(sq / 1.0);
	if (abs(r - ring_r) < 1.0 && fract((h.cell.x + h.cell.y) / 6.0) < 0.4) {
		return vec4(P.m, 0.85);
	}
	return bayer4(h.cell) < 0.04 ? vec4(P.d, 0.7) : vec4(0.0);
}

// Constrição (anel que fecha em volta do Onix, com a abertura girando): o corpo do Onix como corrente de pedras 8×8; no
// aviso, a corrente apagada e divisas nas bordas da abertura no sentido do giro; no golpe, a corrente clara, juntas
// escuras e riscos de aperto para dentro.
vec4 br_bind(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	float R = h.len;
	float s = h.spin < 0.0 ? -1.0 : 1.0;
	if (abs(r - R) > h.thick * 0.5 + 14.0) {
		return warn ? br_warn(h, P, sd, m, r, tq, u, false) : vec4(0.0); // longe da corrente
	}
	// Divisas nas bordas da abertura, apontando para onde ela gira.
	for (int e = 0; e < 2; e++) {
		if (abs(abs(a) - h.extra) * r > 18.0) {
			break;
		}
		float ea = e == 0 ? h.extra : -h.extra;
		vec2 tg = vec2(-sin(ea), cos(ea)) * s;
		vec2 c = br_w(h, R * vec2(cos(ea), sin(ea)));
		vec2 o = e4_rot_off(h.cw, c, h.ax * tg.x + h.ay * tg.y);
		if (br_chev(o, 2.0 + mod(fr, 3.0), 3.0) || br_chev(o, -2.0 + mod(fr, 3.0), 3.0)) {
			return vec4(warn ? P.c : P.w, 1.0);
		}
	}
	float sp = 18.0;
	float kk = floor(a * R / sp + 0.5);
	float ak = kk * sp / max(R, 1.0);
	if (abs(ak) > h.extra + 0.06) {
		vec4 ch = br_rock_at(h, br_w(h, R * vec2(cos(ak), sin(ak))), 2.0, warn);
		if (ch.a > 0.0) {
			return ch;
		}
	}
	if (warn) {
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	vec4 rim = e4_rim(P, sd, h.cell, 1.0);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	vec2 po = vec2(floor(a * R / PX), floor((R - r) / PX));
	if (r < R && br_speed(vec2(po.y, po.x), fr, 5.0, 3.0, 9.0, 1.0, 6.0)) {
		return vec4(P.m, 0.9);
	}
	return vec4(0.0);
}

// Deslize de Pedras (chuva de sombras): no aviso, a sombra pontilhada cresce e duas pedras rolam do alto à esquerda com
// linhas de velocidade; no golpe, três pedras quicando, a estrela pequena e poeira.
vec4 br_slide(Hz h, EPal P, float sd, float m, float r, float tq, float u, float sq, bool warn, float fr) {
	vec2 lp = h.lp;
	vec2 dir = normalize(vec2(0.75, 1.0));
	if (warn) {
		for (int k = 0; k < 2; k++) {
			vec2 c = h.o - dir * ((1.0 - u) * 52.0 + float(k) * 16.0) + vec2(float(k) * 12.0 - 6.0, 0.0);
			vec4 s = br_rock_at(h, c, 1.0, false);
			if (s.a > 0.0) {
				return s;
			}
			vec2 o = e4_rot_off(h.cw, c, dir);
			if (o.x < -4.0 && o.x > -10.0 && abs(o.y) <= 2.0 && mod(o.y, 2.0) == 0.0 && mod(o.x + fr, 3.0) < 2.0) {
				return vec4(P.m, 1.0);
			}
		}
		float e = length(lp * vec2(1.0, 1.6));
		if (e < h.rad * (0.2 + 0.6 * u) && bayer4(h.cell) < 0.25 + 0.25 * u) {
			return vec4(P.o, 0.7);
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.12, 0.0, 1.0);
	vec4 st = br_star_at(h, h.o, 1.0, br_sf(sq, 0.0), false);
	if (st.a > 0.0) {
		return st;
	}
	for (int k = 0; k < 3; k++) {
		float an = h.seed + float(k) * 2.2;
		float bounce = mod(fr + float(k), 2.0) < 1.0 ? -PX * 2.0 : 0.0;
		vec4 s = br_rock_at(h, h.o + vec2(cos(an), sin(an)) * h.rad * 0.5 + vec2(0.0, bounce), 1.0, false);
		if (s.a > 0.0) {
			return s;
		}
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	return br_dust(h, vec2(r, ang(lp) * 24.0), vec2(sq * 180.0, 0.0), 0.4 * fade, tq);
}

// Fenda Sísmica (linha do corpo): no aviso, a rachadura em zigue-zague cresce pixel a pixel pela faixa até a frente do
// tempo; no golpe, a fenda abre (miolo escuro, bordas em brasa), pedras pulam ao longo dela e sobe poeira.
vec4 br_fault(Hz h, EPal P, float sd, float m, float r, float tq, float u, float sq, bool warn, float fr) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float sd0 = h.seed * 7.0 + 1.0;
	if (warn) {
		if (o.x > 1.0 && o.x * PX < h.len * u) {
			if (br_crack(o, sd0)) {
				return vec4(P.o, 1.0);
			}
			if (br_crack(o - vec2(0.0, 1.0), sd0)) {
				return vec4(P.c, 1.0);
			}
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.14, 0.0, 1.0);
	float sp = 24.0;
	float kk = floor(lp.x / sp + 0.5);
	if (kk >= 1.0 && kk * sp < h.len - 8.0) {
		float hop = mod(fr + kk, 4.0) < 2.0 ? -PX * 2.0 : 0.0;
		float side = mod(kk, 2.0) < 1.0 ? 1.0 : -1.0;
		vec4 s = br_rock_at(h, br_w(h, vec2(kk * sp, side * h.rad * 0.3)) + vec2(0.0, hop), 1.0, false);
		if (s.a > 0.0) {
			return s;
		}
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	if (o.x > 1.0) {
		if (br_crack(o, sd0) || br_crack(o + vec2(0.0, 1.0), sd0)) {
			return vec4(P.o, 1.0);
		}
		if (br_crack(o - vec2(0.0, 1.0), sd0) || br_crack(o + vec2(0.0, 2.0), sd0)) {
			return vec4(mod(fr + o.x, 6.0) < 3.0 ? P.c : BR_FIRE, 1.0);
		}
	}
	return br_dust(h, lp, vec2(0.0, -sq * 60.0), 0.3 * fade, tq);
}

// Golpe Cruzado (X no jogador): no aviso, divisas de lâmina correndo pelo eixo e um X no cruzamento que pisca; no golpe,
// a frente da lâmina (divisa clara) cruza a faixa com linhas de velocidade atrás e a estrela no cruzamento.
vec4 br_cross(Hz h, EPal P, float sd, float m, float r, float tq, float u, float sq, bool warn, float fr) {
	vec2 lp = h.lp;
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	vec2 mid = br_w(h, vec2(h.len * 0.5, 0.0));
	vec2 mo = art_off(h.cw, mid);
	if (warn) {
		if ((abs(mo.x) == abs(mo.y) || abs(abs(mo.x) - abs(mo.y)) == 1.0) && abs(mo.x) <= 5.0 && abs(mo.y) <= 5.0) {
			return vec4(u > 0.72 && mod(fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
		}
		if (abs(o.y) <= 3.0 && br_chev(vec2(mod(o.x - fr * 2.0, 14.0), o.y), 8.0, 3.0)) {
			return vec4(P.c, 1.0);
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.1, 0.0, 1.0);
	vec4 st = br_star_at(h, mid, 2.0, br_sf(sq, 0.06), false);
	if (st.a > 0.0) {
		return st;
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	float xf = floor(h.len * min(1.0, sq / 0.12) / PX);
	float hh = floor(h.rad * 0.5 / PX) - 1.0;
	if (br_chev(o, xf, hh)) {
		return vec4(P.w, 1.0);
	}
	if (o.x < xf && abs(o.y) < hh && br_speed(o, fr, 2.0, 8.0, 14.0, 6.0, 11.0)) {
		return vec4(abs(o.y) < 3.0 ? P.w : P.c, fade);
	}
	return vec4(0.0);
}

// Quatro Braços (soco no jogador, 3 vezes): no aviso, 4 cantoneiras que fecham para o alvo e uma cruz no meio; no golpe,
// duas estrelas que alternam (dois punhos) e poeira.
vec4 br_arms(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	if (warn) {
		float d = h.rad * (0.95 - 0.5 * u) / sqrt(2.0);
		vec2 q = abs(h.lp) - vec2(d);
		if ((abs(q.x) < 1.0 && q.y < 0.0 && q.y > -8.0) || (abs(q.y) < 1.0 && q.x < 0.0 && q.x > -8.0)) {
			return vec4(u > 0.72 && mod(fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
		}
		vec2 o = art_off(h.cw, h.o);
		if ((o.x == 0.0 && abs(o.y) <= 2.0) || (o.y == 0.0 && abs(o.x) <= 2.0)) {
			return vec4(P.c, 1.0);
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.1, 0.0, 1.0);
	float f = br_sf(sq, 0.0);
	vec2 off = mod(f, 2.0) < 1.0 ? vec2(-10.0, -6.0) : vec2(10.0, 6.0);
	vec4 st = br_star_at(h, h.o + off, 2.0, min(f, 2.0), false);
	if (st.a > 0.0 && f < 4.0) {
		return st;
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	return br_dust(h, vec2(r, a * 24.0), vec2(sq * 200.0, 0.0), 0.45 * fade, tq);
}

// Submissão (agarrão no fim dos Quatro Braços): no aviso, 4 divisas que fecham para o centro (vai puxar); no golpe, a
// estrela e linhas de velocidade convergindo.
vec4 br_grab(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	vec2 o = art_off(h.cw, h.o);
	if (warn) {
		float t0 = floor(h.rad * (0.85 - 0.45 * fract(tq * 2.0)) / PX);
		for (int k = 0; k < 4; k++) {
			vec2 q = k == 0 ? o : (k == 1 ? vec2(-o.x, o.y) : (k == 2 ? vec2(o.y, o.x) : vec2(-o.y, o.x)));
			if (br_chev(vec2(-q.x, q.y), -t0, 4.0)) {
				return vec4(u > 0.72 && mod(fr, 2.0) < 1.0 ? P.w : P.c, 1.0);
			}
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.1, 0.0, 1.0);
	vec4 st = br_star_at(h, h.o, 2.0, br_sf(sq, 0.0), false);
	if (st.a > 0.0) {
		return st;
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	vec2 po = vec2(floor(r / PX), floor(a * r / PX));
	if (r > 18.0 && br_speed(vec2(po.x, po.y), fr, 4.0, 4.0, 12.0, -3.0, 12.0)) {
		return vec4(P.w, fade);
	}
	return vec4(0.0);
}

// Arremesso Sísmico, puxão (vórtice no corpo): três braços de espiral que giram em degraus; no aviso tracejados, no golpe
// feitos de poeira, com linhas de velocidade correndo para o centro.
vec4 br_pull(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	float ph = a + r * 0.018 - fr * 0.18;
	float arm = abs(fract(ph * 3.0 / TAU + 0.5) - 0.5) * TAU / 3.0 * r;
	if (warn) {
		if (arm < 1.0 && r > 14.0 && r < h.rad * (0.3 + 0.7 * u) && fract(r / 10.0) < 0.6) {
			return vec4(P.c, 1.0);
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.15, 0.0, 1.0);
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	if (arm < 5.0 && r > 12.0) {
		vec4 d = br_dust(h, vec2(r, a * r), vec2(-sq * 120.0, 0.0), 0.7 * fade, tq);
		if (d.a > 0.0) {
			return d;
		}
		if (arm < 1.0) {
			return vec4(P.c, fade);
		}
	}
	vec2 po = vec2(floor(r / PX), floor(a * r / PX));
	if (r > 20.0 && br_speed(po, fr, 7.0, 3.0, 15.0, -2.0, 13.0)) {
		return vec4(P.m, 0.9 * fade);
	}
	return vec4(0.0);
}

// Arremesso Sísmico, queda (pulso no corpo): no aviso, a sombra que cresce e pedrinhas subindo do chão; no golpe, duas
// ondas de choque, 8 estrelas na borda e a cratera de earth_common.
vec4 br_slam(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	vec2 lp = h.lp;
	if (warn) {
		vec4 c = e4_cell(h, h.o, vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(0.0), 26.0, 0.55, 29.0, tq, 0.0);
		if (c.w >= 0.0) {
			vec4 s = br_rock_at(h, c.xy + vec2(0.0, -floor(u * 4.0) * PX), 1.0, u < 0.6);
			if (s.a > 0.0) {
				return s;
			}
			vec2 so = art_off(h.cw, c.xy + vec2(0.0, 4.0));
			if (so.y == 0.0 && abs(so.x + 0.5) <= 1.5 && bayer4(h.cell) < 0.6) {
				return vec4(P.o, 0.7);
			}
		}
		float e = length(lp * vec2(1.0, 1.6));
		if (e < h.rad * 0.4 * u && bayer4(h.cell) < 0.3) {
			return vec4(P.o, 0.7);
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.12, 0.0, 1.0);
	vec4 st = br_star_at(h, br_sector(h, a, 8.0, 0.0, h.rad - 12.0), 1.0, br_sf(sq, 0.08), false);
	if (st.a > 0.0) {
		return st;
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	for (int k = 0; k < 2; k++) {
		if (abs(r - (sq * 700.0 - float(k) * 18.0)) < PX && fract((h.cell.x + h.cell.y) / 6.0) < 0.67) {
			return vec4(k == 0 ? P.w : P.c, 1.0);
		}
	}
	float along;
	float dc = ea_cracks(art_off(h.cw, h.o) * PX, h.rad * 0.9, min(1.0, sq * 10.0), h.seed + 2.0, 8, 1.6, along);
	if (dc < 0.0) {
		return vec4(along < 0.5 ? P.o : P.d, 1.0);
	}
	return br_dust(h, vec2(r, a * 24.0), vec2(sq * 240.0, 0.0), 0.25 * fade, tq);
}

// Mil Punhos, giro (4 braços): no aviso, punhos apagados ao longo de cada braço apontando para fora; no golpe, a rajada:
// punhos que trocam de lugar a cada quadro, estrelas piscando e linhas de velocidade atrás do giro.
vec4 br_fists(Hz h, EPal P, float sd, float m, float r, float tq, float u, float sq, bool warn, float fr) {
	vec2 lp = h.lp;
	float s = h.spin < 0.0 ? -1.0 : 1.0;
	float hw = h.rad * 0.5;
	float sp = 40.0;
	float shift = warn ? 0.0 : (mod(fr, 2.0) < 1.0 ? 0.0 : sp * 0.5);
	float kk = floor((lp.x - 30.0 - shift) / sp + 0.5);
	float xk = 30.0 + shift + kk * sp;
	if (kk >= 0.0 && xk < h.len - 10.0) {
		vec4 f = br_fist(h, br_w(h, vec2(xk, 0.0)), h.ax, 1.0, warn && u < 0.72);
		if (f.a > 0.0) {
			return f;
		}
	}
	if (warn) {
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.2, 0.0, 1.0);
	float sk = floor(lp.x / 50.0);
	vec4 st = br_star_at(h, br_w(h, vec2(sk * 50.0 + 25.0, (h21(vec2(sk, floor(fr / 3.0))) - 0.5) * hw)), 1.0, mod(fr + sk, 3.0), false);
	if (st.a > 0.0 && lp.x < h.len) {
		return st;
	}
	vec2 o = vec2(floor(lp.x / PX + 0.5), floor(lp.y / PX + 0.5));
	float back = -lp.y * s;
	if (back > hw && back < hw + 18.0 && lp.x > 10.0 && lp.x < h.len && br_speed(o, fr, 3.0, 5.0, 12.0, -2.0, 21.0)) {
		return vec4(P.m, 1.0);
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	return vec4(0.0);
}

// Mil Punhos, marcas: no aviso, um punho descendo sobre o alvo de dois anéis; no golpe, a estrela grande e 4 punhos para
// fora.
vec4 br_marks(Hz h, EPal P, float sd, float m, float r, float a, float tq, float u, float sq, bool warn, float fr) {
	if (warn) {
		vec4 f = br_fist(h, h.o + vec2(0.0, -10.0 - (1.0 - u) * 40.0), vec2(0.0, 1.0), 2.0, false);
		if (f.a > 0.0) {
			return f;
		}
		if (abs(r - h.rad * 0.5) < 1.0 && fract(a * r / 8.0) < 0.5) {
			return vec4(P.c, 1.0);
		}
		return br_warn(h, P, sd, m, r, tq, u, false);
	}
	float fade = clamp((h.act - sq) / 0.1, 0.0, 1.0);
	vec4 st = br_star_at(h, h.o, 3.0, br_sf(sq, 0.0), false);
	if (st.a > 0.0) {
		return st;
	}
	vec2 fc = br_sector(h, a, 4.0, PI * 0.25, min(24.0 + sq * 280.0, h.rad - 10.0));
	vec4 f = br_fist(h, fc, normalize(fc - h.o), 1.0, false);
	if (f.a > 0.0) {
		return f;
	}
	vec4 rim = e4_rim(P, sd, h.cell, fade);
	if (rim.a > 0.0 || sd >= 0.0) {
		return rim;
	}
	return br_dust(h, vec2(r, a * 24.0), vec2(sq * 200.0, 0.0), 0.35 * fade, tq);
}

vec4 e4_bruno(Hz h, int n) {
	float r = length(h.lp);
	if (h.kind == K_RING && r > max(h.len, h.reach) + h.thick * 0.5 + 16.0) {
		return vec4(0.0); // anéis: o quad é quadrado e nenhum desenho passa do raio maior (com a saída e as divisas)
	}
	if (n == B_QUAKE && br_quake_idle(h, r)) {
		return vec4(0.0);
	}
	EPal P = br_pal();
	float tq = e4_q(h.tm);
	bool warn = h.tm < h.tele;
	float sq = max(tq - h.tele, 0.0);
	float u = clamp(tq / max(h.tele, 0.01), 0.0, 1.0);
	float a = ang(h.lp);
	float sd = hz_sd(h, h.lp);
	float fr = e4_frame(h.tm);
	float m;
	if (h.kind == K_LINE) {
		m = h.lp.x;
	} else if (h.kind == K_CONE) {
		m = abs(a) < h.rad - 0.04 ? a * h.reach : r;
	} else {
		m = a * r;
	}
	if (n == B_CAGE) {
		return br_cage(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_TOMB) {
		return br_tomb(h, P, sd, m, r, tq, u, sq, warn);
	}
	if (n == B_DIG) {
		return br_dig(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_TAIL) {
		return br_tail(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_QUAKE) {
		return br_quake(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_JAB) {
		return br_jab(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_FIRE || n == B_ICE || n == B_VOLT) {
		return br_elem(h, P, sd, m, r, a, tq, u, sq, warn, fr, n - B_FIRE);
	}
	if (n == B_POOL) {
		return warn ? vec4(0.0) : br_pool(h, P, r, a, tq, sq, fr);
	}
	if (n == B_COUNTER) {
		return br_counter(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_DYNAMIC) {
		return br_dynamic(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_HJK) {
		return br_hjk(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_ROLL) {
		return br_roll(h, P, sd, m, r, tq, u, sq, warn, fr);
	}
	if (n == B_STRETCH) {
		return br_stretch(h, P, sd, m, r, tq, u, sq, warn, fr);
	}
	if (n == B_SWEEP) {
		return br_sweep(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_STEALTH) {
		return br_stealth(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_BIND) {
		return br_bind(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_SLIDE) {
		return br_slide(h, P, sd, m, r, tq, u, sq, warn, fr);
	}
	if (n == B_FAULT) {
		return br_fault(h, P, sd, m, r, tq, u, sq, warn, fr);
	}
	if (n == B_CROSS) {
		return br_cross(h, P, sd, m, r, tq, u, sq, warn, fr);
	}
	if (n == B_ARMS) {
		return br_arms(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_GRAB) {
		return br_grab(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_PULL) {
		return br_pull(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_SLAM) {
		return br_slam(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	if (n == B_FISTS) {
		return br_fists(h, P, sd, m, r, tq, u, sq, warn, fr);
	}
	if (n == B_MARKS) {
		return br_marks(h, P, sd, m, r, a, tq, u, sq, warn, fr);
	}
	return sk_basic(h);
}
