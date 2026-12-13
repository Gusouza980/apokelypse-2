shader_type canvas_item;
render_mode unshaded, blend_mix;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Tiros do ShotSystem (plano golpes-agua-planta, T1 e T3). O quad vem girado na direção do voo.
// INSTANCE_CUSTOM = (idade, vida, raio, visual). COLOR = cor do tipo (visual genérico).
// Visual: 0 disco genérico · 1 gota (Jato d'Água) · 2 bolha (Bolha, Bolha Saltitante)
//         · 3 cata-vento d'água (Shuriken d'Água) · 4 folha (Folha Navalha) · 5 semente com broto
//         (Bomba de Sementes) · 6 semente pequena (Semente Metralhadora) · 7 orbe de energia
//         (Bola de Energia) · 8 redemoinho de folhas (Tornado de Folhas) — Planta refeita no T3 de
//         visual-agua-planta-fogo (folha que vira, semente que gira, orbe com motas, funil de vento) · 9 faísca com cauda
//         (Choque do Trovão) · 10 esfera elétrica (Bola Elétrica). Os Elétricos (plano
//         golpes-eletrico-normal, T2) seguem drawThunderShock e drawElectroBall do web: células de
//         2 px em eixos do mundo, 5 tons e contorno. · 11 onda sonora (Hipervoz: arcos que nascem
//         que correm para fora) · 12 nota musical que balança (um tiro de Hipervoz em cada 4),
//         paleta voice. Psíquicos (plano golpes-psiquico-veneno, T3; desenho novo, paleta de
//         psychic_common.gdshaderinc): 13 onda de confusão (anéis que pulsam e ondulam em volta de
//         um miolo) · 14 orbe psíquico (espiral girando, miolo branco e dois brilhos em órbita)
//         · 15 lâmina do Psicocorte (crescente com fio branco e um eco atrás) · 16 Bola de Névoa
//         (bola fofa de bruma cuja borda ferve, com tufos que ficam para trás). Veneno (T4; paleta
//         de poison_common.gdshaderinc): 17 bolota de lodo (Lama Tóxica: treme, estica no voo, pinga)
//         · 18 ferrão (Ferrão Venenoso: agulha clara com ponta roxa e rastro) · 19 gota de ácido
//         (Spray Ácido: verde, borbulha por dentro) · 20 esfera de veneno (Venenochoque: miolo que
//         pulsa, bolhas que sobem pela superfície e pingo atrás). Leque (plano de erros, T3;
//         forms_common.gdshaderinc): 21 baforada do Sopro do Dragão · 22 lâmina do Cortador de Ar.
//         Regras de Normal (liso, desenho do Godot): 23 triângulo do Triataque (COLOR = estado) · 24 estrela
//         da Rapidez com cauda · 25 punho do Desquite · 26 punho do contragolpe (aura vermelha).
//         Regras de Psíquico e Veneno (liso): 27 orbe do Psíquico girando em volta de quem lançou (cauda curva para o
//         lado de dentro do giro) · 28 onda filha da Confusão (pequena, ciano, com rastro) · 29 estrepe dos Espinhos
//         Tóxicos que salta (2 raios, gira, pontas de ácido, borrão) · 30 X do Corte Venenoso que voa (gira devagar, ecos).
//         Voadores (plano golpes-voador, T5; células de 2 px, paleta Voador de forms_common): 31 redemoinho solto da
//         Rajada (em pé no chão, faixas em espiral, riscos atrás) · 32 pena do Ataque de Asa (lâmina com raque, ondula)
//         · 33 lâmina do Corte Aéreo (crescente que gira rápido, com anéis de ar atrás).
//         Inseto (plano golpes-inseto, T4): 34 agulha do Míssil de Espinhos (quitina clara, ponta de veneno, rastro verde).
//         Terra (plano golpes-terra, T5; paleta de earth_common.gdshaderinc): 35 gota de lama · 36 gota evoluída (mais grossa,
//         pinga) · 37 osso girando · 38 osso cravado (chão 12 px abaixo do centro) · 39 bola de barro · 40 bola evoluída (com
//         pedras) · 41 pedra que voa com cauda de poeira · 42 grumo de lama · 43 lasca de osso.
//         Lutador (plano golpes-lutador, T5; paleta de fight_common.gdshaderinc): 44 Esfera de Aura (azul-clara, miolo
//         branco, espiral e cauda de aura) · 45 esfera filha (menor, cauda curta) · 46 bola da Explosão Focal (ki dourado,
//         coroa vermelha; cresce 10% por esfera engolida, contada em 1 − COLOR.a em oitavos) · 47 onda cortante do Corte
//         Cruzado (crescente com ecos) · 48 onda da Quebra-Telha (lajes de pedra que saltam do chão, 12 px abaixo) · 49
//         estilhaço do Megasoco (pedra com fenda em brasa).
//         Pedra (plano golpes-pedra, T5; paleta de rock_common.gdshaderinc): 50 pedra do Arremesso (rocha facetada girando com
//         poeira atrás) · 51 lasca da Pedra Afiada · 52 pedrinha da Rajada · 53 matacão do Rolamento (rola; COLOR.r = dano
//         acumulado 0..1 acende rachas claras, COLOR.g × 480 = velocidade: acima da de saída, 240, riscos do Polir Rocha) · 54
//         gema do Poder (rubi facetado) · 55 diamante da Tempestade de Diamantes.
//         Dragão (plano golpes-dragao, T6; paleta de dragon_common.gdshaderinc): 56 Pulso do Dragão (dragão de energia: cabeça
//         com chifres e olhos dourados, corpo que serpenteia e afina) · 57 escama da Rajada de Escamas (escudo azul que gira)
//         · 58 Dracoflecha (flecha de energia com aletas e rastro ciano) · 59 escama com a Muda completa (borda ciano, rastro).
//         A baforada 21 do Sopro do Dragão também usa a paleta nova.
//         Fada (plano golpes-fada, T6; liso, paleta de fairy_common.gdshaderinc): 60 pétala do Vento de Fada (gira em volta do
//         próprio eixo, rastro de purpurina que curva; COLOR.r = lado da curva, COLOR.a < 0,9 = acesa pelo clarão, par P1) · 61
//         beijo do Beijo Drenante (coração; COLOR.r = voltando com a cura, fio de luz verde-rosado atrás; COLOR.g = relançado;
//         COLOR.b = força da cura) · 62 coração do Encanto (grande, bate, brilhos em órbita e coraçõezinhos atrás) · 63 lasca da
//         lua (crescente prateado girando) · 64 nuvem de briga rolando (Brincadeira evoluída: rola, estrelinhas, poeira atrás).
//         Aço (plano golpes-aco, T6; liso, paleta de steel_common.gdshaderinc): 65 Tiro Espelhado (espelho hexagonal cromado que vira
//         no voo, reflexo que corre e ecos de luz atrás) · 66 Bomba Ímã (esfera de aço com cinta e polos azul e magenta, laços de campo
//         girando e rastro de faíscas frias).
//         Sombrio (plano golpes-sombrio, T6; liso, paleta de dark_common.gdshaderinc): 67 fiapo da onda do Pulso Sombrio (crescente de
//         sombra com borda magenta e fumaça atrás) · 68 punho de sombra do Soco Enganador (olho aceso, rastro de fumaça) · 69 rosnado em
//         zigue-zague do Rosnado · 70 bolinha do Ladrão (sombra com garrinhas na frente, gema que gira e fumaça atrás).
//         Fantasma (plano golpes-fantasma, T6; liso e translúcido, paleta de ghost_common.gdshaderinc; COLOR.r × 16 = bits da evolução:
//         1 explosões da Bola, 2 chama da Sombra, 4 estilhaços do Osso, 8 corrente do Laço): 71 Bola Sombria (esfera índigo que ferve
//         com borda azul-fantasma, dois olhos e caudas de ectoplasma) · 72 Sombra Furtiva (vulto rasteiro de sombra com olhos e fumaça;
//         evoluída, chama fria verde em cima) · 73 Osso Sombrio (osso espectral girando com ecos azuis) · 74 Laço Espiritual (algema
//         etérea aberta na frente e a corrente atrás).
//         Gelo (plano golpes-gelo, T6; liso, paleta de ice_common.gdshaderinc; COLOR.r = 1 na evoluída): 75 Estilhaço de Gelo (cristal
//         facetado com reflexo que corre e rastro de cintilas frias) · 76 Lança de Gelo (pingente comprido com sulcos em espiral, base
//         partida e neblina atrás) · 77 floco-tempestade da Nevasca (bola de neve que gira, riscos de vento e flocos) · 78 baforada do
//         Sopro Gélido (vapor frio que cresce com cristais dentro).
// Paletas de Água e Planta do web (js/entities/vfx.js).

const vec3 P0 = vec3(0.059, 0.184, 0.471);
const vec3 P1 = vec3(0.122, 0.337, 0.769);
const vec3 P2 = vec3(0.239, 0.545, 1.0);
const vec3 P3 = vec3(0.549, 0.792, 1.0);
const vec3 P4 = vec3(0.918, 0.969, 1.0);

const vec3 G0 = vec3(0.078, 0.251, 0.059);
const vec3 G1 = vec3(0.141, 0.447, 0.118);
const vec3 G2 = vec3(0.271, 0.698, 0.235);
const vec3 G3 = vec3(0.592, 0.890, 0.424);
const vec3 G4 = vec3(0.918, 1.0, 0.816);

#include "res://shaders/electric_common.gdshaderinc"
#include "res://shaders/psychic_common.gdshaderinc"
#include "res://shaders/poison_common.gdshaderinc"
#include "res://shaders/forms_common.gdshaderinc"
#include "res://shaders/earth_common.gdshaderinc"
#include "res://shaders/fight_common.gdshaderinc"
#include "res://shaders/rock_common.gdshaderinc"
#include "res://shaders/dragon_common.gdshaderinc"
#include "res://shaders/fairy_common.gdshaderinc"
#include "res://shaders/steel_common.gdshaderinc"
#include "res://shaders/dark_common.gdshaderinc"
#include "res://shaders/ghost_common.gdshaderinc"
#include "res://shaders/ice_common.gdshaderinc"
#include "res://shaders/skin_tint.gdshaderinc"

const float PI_SB = 3.14159;

varying vec4 v_custom;
varying float v_size; // lado do quad em px (QuadMesh 1 × 1 escalado)
varying vec2 v_axis; // direção do voo

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_size = length(MODEL_MATRIX[0].xy);
	v_axis = normalize(MODEL_MATRIX[0].xy);
}

const vec3 V0 = vec3(0.243, 0.220, 0.204);
const vec3 V1 = vec3(0.541, 0.478, 0.659);
const vec3 V2 = vec3(0.788, 0.741, 0.910);
const vec3 V3 = vec3(0.953, 0.933, 1.0);

vec3 voice_col(int r) {
	return r <= 0 ? V0 : (r == 1 ? V1 : (r == 2 ? V2 : (r == 3 ? V3 : vec3(1.0))));
}

// Onda sonora (T3b): arcos que nascem perto da origem do tiro e correm para fora sem parar,
// abrindo e esfriando de branco a lilás. `a` = célula da arte (13 × 17, aponta para a direita).
int voice_wave(vec2 a, float age) {
	int r = -1;
	vec2 d = a - vec2(1.0, 8.0);
	float dist = length(d);
	float ang = abs(atan(d.y, d.x));
	for (int i = 0; i < 3; i++) {
		float ph = fract(age * 4.0 + float(i) / 3.0);
		float rad = 2.5 + ph * 8.0;
		float span = 1.0 - 0.35 * ph;
		if (abs(dist - rad) < 0.6 && ang <= span) r = max(r, ph < 0.4 ? 4 : (ph < 0.75 ? 3 : 2));
	}
	return r;
}

bool note_on(vec2 a) {
	if (length(a - vec2(2.5, 9.5)) < 2.3) return true;
	if (a.x == 4.0 && a.y >= 1.0 && a.y <= 9.0) return true;
	return all(equal(a, vec2(5.0, 1.0))) || all(equal(a, vec2(6.0, 2.0))) || all(equal(a, vec2(7.0, 3.0)))
		|| all(equal(a, vec2(7.0, 4.0))) || all(equal(a, vec2(6.0, 5.0)));
}

// musicnote (9 × 12): cabeça redonda, haste e bandeirola, com contorno.
int music_note(vec2 a) {
	if (length(a - vec2(2.5, 9.5)) < 2.3) return a.x < 2.5 && a.y < 9.5 ? 4 : 3;
	if (a.x == 4.0 && a.y >= 1.0 && a.y <= 9.0) return 4;
	if (all(equal(a, vec2(7.0, 3.0))) || all(equal(a, vec2(7.0, 4.0)))) return 2;
	if (note_on(a)) return 3;
	if (note_on(a + vec2(1.0, 0.0)) || note_on(a - vec2(1.0, 0.0)) || note_on(a + vec2(0.0, 1.0)) || note_on(a - vec2(0.0, 1.0))) return 0;
	return -1;
}

// Choque do Trovão: bola de raio 4 células, cauda em ziguezague de 28 a 6 px atrás com galho, e 4
// faíscas curtas. `w` = posição em eixos do mundo (já na célula), `fwd` = direção do voo.
int thunder_shock(vec2 w, vec2 fwd, float age) {
	float frame = floor(age * 18.0);
	vec2 q = vec2(dot(w, fwd), dot(w, vec2(-fwd.y, fwd.x)));
	float RC = 4.0;
	float dc = length(w) / PX;
	int rank = 0;
	float reach = max(0.0, dc - RC - 0.4) * PX;
	if (dc <= RC + 0.4) {
		float lit = length(w / PX + vec2(1.2));
		rank = dc > RC - 0.3 ? 1 : (lit < 1.4 ? 5 : (lit < RC * 0.6 ? 4 : 3));
	}
	float al;
	float sd;
	float ls;
	vec2 p2;
	float dt = jag(q, vec2(-28.0, 0.0), vec2(-6.0, 0.0), frame, 5.0, 0.0, 0.0, al, sd, ls, p2);
	if (rank == 0 && dt < 1.0) rank = int(mod(floor(al / PX), 3.0)) == 0 ? 5 : 4;
	reach = min(reach, dt);
	vec2 fp;
	float df = jag(q, p2, p2 + vec2(-6.0, 10.0), frame + 4.0, 3.0, 0.0, 0.0, al, sd, ls, fp);
	if (rank == 0 && df < 1.0) rank = int(mod(floor(al / PX), 3.0)) == 0 ? 5 : 4;
	reach = min(reach, df);
	for (int i = 0; i < 4; i++) {
		float a = hash3(float(i), frame, 7.0) * TAU;
		float sp = 1.0 + floor(hash3(float(i), frame, 8.0) * 2.0);
		vec2 dir = vec2(cos(a), sin(a));
		float ds = seg_d(w, dir * RC * PX, dir * (RC + sp) * PX, al, sd);
		if (rank == 0 && ds < 1.0) rank = al >= sp * PX - 0.5 ? 4 : 5;
		reach = min(reach, ds);
	}
	if (rank == 0 && reach < 3.0) rank = 1;
	return rank;
}

// Bola Elétrica: esfera de 6 células com anel escuro, brilho no alto à esquerda, cintilação,
// 3 filamentos que cruzam a bola, rastro de 4 células e 5 faíscas.
int electro_ball(vec2 w, vec2 fwd, float age) {
	float frame = floor(age * 12.0);
	float RC = 6.0 + 0.8 * sin(age * 14.0); // pulsa (T3b)
	vec2 c = w / PX;
	float dc = length(c);
	int rank = 0;
	float reach = max(0.0, dc - RC - 0.4) * PX;
	if (dc <= RC + 0.4) {
		float lit = length(c + vec2(1.8));
		rank = dc > RC - 0.3 ? 1 : (dc > RC - 1.2 ? 2 : (lit < 2.0 ? 5 : (lit < RC * 0.5 ? 4 : 3)));
		if (rank >= 4 && hash3(floor(c.x) + 9.0, floor(c.y) + 9.0, frame) < 0.18) rank = 5;
	}
	float al;
	float sd;
	float half_f = floor(frame * 0.5);
	for (int k = 0; k < 3; k++) {
		float sdk = half_f + float(k) * 23.0;
		float a0 = hash3(float(k), sdk, 4.0) * TAU;
		float a1 = a0 + 1.4 + hash3(float(k), sdk, 5.0) * 2.2;
		vec2 e0 = vec2(cos(a0), sin(a0)) * (RC - 2.0) * PX;
		vec2 mid = vec2(hash3(1.0, sdk, 2.0) - 0.5, hash3(2.0, sdk, 3.0) - 0.5) * RC * PX;
		vec2 e1 = vec2(cos(a1), sin(a1)) * (RC - 2.0) * PX;
		float d = min(seg_d(w, e0, mid, al, sd), seg_d(w, mid, e1, al, sd));
		if (d < 1.0 && rank >= 2) rank = max(rank, 4 + int(mod(floor(al / PX), 2.0)));
	}
	for (int i = 1; i <= 4; i++) {
		vec2 tp = -fwd * float(i) * 4.08; // 340 px/s × 0,012 s
		if (rank == 0 && length(w - tp) < 1.0) rank = i < 3 ? 4 : 3;
		reach = min(reach, length(w - tp));
	}
	for (int i = 0; i < 5; i++) {
		float a = hash3(float(i), frame, 9.0) * TAU;
		float sp = 2.0 + floor(hash3(float(i), frame, 10.0) * 2.0);
		vec2 dir = vec2(cos(a), sin(a));
		float ds = seg_d(w, dir * RC * PX, dir * (RC + sp) * PX, al, sd);
		if (rank == 0 && ds < 1.0) rank = al >= sp * PX - 0.5 ? 4 : 5;
		reach = min(reach, ds);
	}
	if (rank == 0 && reach < 3.0) rank = 1;
	return rank;
}

float bayer(vec2 frag) {
	ivec2 p = ivec2(mod(floor(frag * 0.5), 4.0));
	int idx = p.x + p.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

vec3 water(float t, vec2 frag) {
	float x = clamp(t, 0.0, 1.0) * 4.0 + (bayer(frag) - 0.5) * 0.6;
	int i = int(clamp(floor(x + 0.5), 0.0, 4.0));
	if (i == 0) return P0;
	if (i == 1) return P1;
	if (i == 2) return P2;
	if (i == 3) return P3;
	return P4;
}

vec3 grass(float t, vec2 frag) {
	float x = clamp(t, 0.0, 1.0) * 4.0 + (bayer(frag) - 0.5) * 0.6;
	int i = int(clamp(floor(x + 0.5), 0.0, 4.0));
	if (i == 0) return G0;
	if (i == 1) return G1;
	if (i == 2) return G2;
	if (i == 3) return G3;
	return G4;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 rot2(vec2 v, float r) {
	float c = cos(r);
	float s = sin(r);
	return vec2(v.x * c - v.y * s, v.x * s + v.y * c);
}

// Triângulo equilátero de lado 2 centrado na origem (< 0 dentro).
float tri_sd(vec2 v) {
	const float k = 1.7320508;
	v.x = abs(v.x) - 1.0;
	v.y = v.y + 1.0 / k;
	if (v.x + k * v.y > 0.0) v = vec2(v.x - k * v.y, -k * v.x - v.y) / 2.0;
	v.x -= clamp(v.x, -2.0, 0.0);
	return -length(v) * sign(v.y);
}

// Estrela de 5 pontas de raio 1 (< 0 dentro), ponta para cima.
float star5_sd(vec2 v) {
	float an = 0.6283185;
	float a = mod(atan(v.x, -v.y) + an, 2.0 * an) - an;
	vec2 w = length(v) * vec2(cos(a), abs(sin(a))) - vec2(1.0, 0.0);
	vec2 e = vec2(0.45 * cos(an), 0.45 * sin(an)) - vec2(1.0, 0.0);
	float t = clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
	float dd = length(w - e * t);
	return (w.x * e.y - w.y * e.x) < 0.0 ? -dd : dd;
}

float box_sd(vec2 v, vec2 b, float r) {
	vec2 d = abs(v) - b + r;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

float steps_a(float a) {
	return a > 0.66 ? 1.0 : (a > 0.33 ? 0.66 : (a > 0.05 ? 0.33 : 0.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0; // x = para a frente (voo), y = de lado
	float age = v_custom.x;
	float fade = clamp((v_custom.y - age) * 4.0, 0.0, 1.0);
	float look = v_custom.w;
	// Skin do jogador (skin_tint.gdshaderinc): o ShotSystem soma 1000 ou 2000 ao visual.
	float skin = 0.0;
	if (look > 999.5) {
		skin = floor(look / 1000.0);
		look -= skin * 1000.0;
	}
	vec3 col = COLOR.rgb;
	float a = 0.0;
	if (look > 74.5) {
		// Gelo (T6): liso; q nos eixos do voo. Pinta em alfa pré-multiplicado e converte no fim (blend_mix).
		vec2 q = p * v_size * 0.5;
		float R = max(v_custom.z, 2.0);
		float fin = clamp((v_custom.y - age) * 6.0, 0.0, 1.0) * clamp(age * 14.0 + 0.2, 0.0, 1.0);
		bool evo = COLOR.r > 0.5;
		vec4 acc = vec4(0.0);
		if (look < 75.5) {
			// Estilhaço de Gelo: rastro de cintilas frias atrás, halo azul e o cristal facetado com o reflexo correndo.
			float t = clamp((-q.x - R * 1.2) / (R * 3.0), 0.0, 1.0);
			float tr = step(q.x, -R * 1.2) * exp(-q.y * q.y / (R * R * (0.15 + 0.5 * t))) * (1.0 - t);
			dk_glow(acc, IC_CYAN, tr * 0.55);
			dk_glow(acc, IC_WHITE, ic_specks(q + vec2(age * 300.0, 0.0), max(R * 0.9, 3.0), age * 3.0, 0.3) * step(q.x, -R) * (1.0 - t) * 1.2);
			if (evo) {
				dk_glow(acc, IC_BLUE, exp(-dot(q, q) / (R * R * 2.0)) * 0.5);
			}
			ic_shard(acc, q + vec2(R * 1.3, 0.0), R * 2.6, R * 0.62, 1.0, fract(age * 2.5));
		} else if (look < 76.5) {
			// Lança de Gelo: pingente comprido com sulcos em espiral, base partida, neblina fria atrás.
			float L = R * 5.0;
			vec2 b = q + vec2(L * 0.5, 0.0);
			float t = clamp((-b.x) / (R * 3.0), 0.0, 1.0);
			float mist = step(b.x, 0.0) * exp(-q.y * q.y / (R * R * (0.3 + 1.0 * t))) * (1.0 - t);
			dk_over(acc, IC_MIST, mist * smoothstep(0.35, 0.75, dk_fbm(q * (0.6 / R) + vec2(age * 8.0, 0.0))) * 0.4);
			dk_glow(acc, IC_CYAN, mist * 0.35);
			ic_shard(acc, b, L, R * 0.72, 1.0, fract(age * 2.0));
			float d = ic_shard_d(b, L, R * 0.72);
			float groove = abs(fract((b.x + q.y * 1.6 - age * 40.0) / (R * 1.1)) - 0.5) - 0.12;
			dk_glow(acc, IC_WHITE, dk_fill(groove * R * 1.1, 0.7) * dk_fill(d + 1.0, 0.8) * 0.35);
			float jag = b.x + abs(sin(q.y * 1.7 / R * 3.0)) * R * 0.5;
			dk_glow(acc, IC_WHITE, dk_fill(abs(jag) - 0.6, 0.6) * dk_fill(d, 0.8) * 0.6);
			if (evo) {
				dk_glow(acc, IC_BLUE, exp(-pow(d / (R * 0.8), 2.0)) * 0.4);
			}
		} else if (look < 77.5) {
			// Floco-tempestade da Nevasca: bola de neve que gira, riscos de vento atrás e flocos à volta.
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				float t = clamp(-q.x / (R * 3.5), 0.0, 1.0);
				float y = (fk - 1.0) * R * 0.6 * (1.0 - t * 0.4) + sin(q.x * 0.3 / R * 3.0 + age * 10.0 + fk) * R * 0.25 * t;
				float d = abs(q.y - y) - R * 0.12 * (1.0 - t);
				dk_glow(acc, IC_WHITE, dk_fill(d, 0.8) * step(q.x, 0.0) * (1.0 - t) * 0.55);
			}
			vec2 sp = dk_rot(q, age * 9.0);
			float pf = dk_fbm(sp * (0.55 / R) + vec2(age * 2.0, 3.0));
			float d = length(q) - R * (1.0 + 0.25 * (pf - 0.5));
			dk_glow(acc, evo ? IC_BLUE : IC_CYAN, exp(-max(d, 0.0) * max(d, 0.0) / (R * 0.7)) * 0.45);
			dk_over(acc, mix(IC_SNOW, IC_SHADE, smoothstep(-R, R, q.y + q.x * 0.3) * 0.5), dk_fill(d, 1.0) * 0.88);
			dk_glow(acc, IC_WHITE, dk_fill(length(q - vec2(R * 0.25, -R * 0.35)) - R * 0.3, 1.0) * 0.5);
			for (int k = 0; k < 4; k++) {
				float a = float(k) * 1.5708 + age * 7.0;
				vec2 c = vec2(cos(a), sin(a)) * R * 1.55;
				dk_glow(acc, IC_WHITE, ic_flake(dk_rot(q - c, age * 5.0), R * 0.42) * 0.9);
			}
		} else {
			// Baforada do Sopro Gélido: vapor frio que cresce e se desfaz, com cristais minúsculos que piscam dentro.
			float k = clamp(age / max(v_custom.y, 0.01), 0.0, 1.0);
			float rr = R * (0.8 + 1.5 * k);
			vec2 c = q + vec2(rr * 0.3, 0.0);
			float pf = dk_fbm(c * (0.5 / R) + vec2(age * 4.0, R));
			float d = length(c / vec2(1.3, 1.0)) - rr * (0.8 + 0.4 * pf);
			dk_over(acc, IC_MIST, dk_fill(d, rr * 0.5) * smoothstep(0.3, 0.7, pf) * 0.55 * (1.0 - k * 0.6));
			dk_glow(acc, evo ? IC_BLUE : IC_CYAN, dk_fill(d, rr * 0.6) * 0.25 * (1.0 - k * 0.5));
			dk_glow(acc, IC_WHITE, ic_specks(q, max(R * 0.7, 3.0), age * 4.0, 0.7) * dk_fill(d, 2.0) * 1.3);
		}
		acc *= fin;
		float ao = clamp(max(acc.a, max(acc.r, max(acc.g, acc.b))), 0.0, 1.0);
		if (ao <= 0.003) discard;
		col = clamp(acc.rgb / max(ao, 0.001), 0.0, 1.0);
		a = ao;
	} else if (look > 70.5) {
		// Fantasma (T6): liso e translúcido; q nos eixos do voo. Pinta em alfa pré-multiplicado e converte no fim (blend_mix).
		vec2 q = p * v_size * 0.5;
		float R = max(v_custom.z, 2.0);
		float fin = clamp((v_custom.y - age) * 6.0, 0.0, 1.0) * clamp(age * 14.0 + 0.2, 0.0, 1.0);
		float bits = floor(COLOR.r * 16.0 + 0.5);
		vec4 acc = vec4(0.0);
		if (look < 71.5) {
			// Bola Sombria: caudas de ectoplasma que ondulam atrás, esfera índigo que ferve por dentro, borda azul-fantasma, dois olhos.
			bool evo = mod(bits, 2.0) > 0.5;
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				float t = clamp(-q.x / (R * 3.0), 0.0, 1.0);
				float y = sin(q.x * 0.35 + age * 18.0 + fk * 2.1) * R * 0.4 * t + (fk - 1.0) * R * 0.6 * (1.0 - t * 0.3);
				float d = abs(q.y - y) - R * 0.42 * (1.0 - t);
				float on = step(q.x, 0.0) * step(-R * 3.0, q.x);
				dk_glow(acc, mix(GH_BLUE, GH_LAV, fk * 0.5), dk_fill(d, 1.2) * on * (1.0 - t) * 0.6);
				dk_over(acc, GH_DUSK, dk_fill(d, 1.2) * on * (1.0 - t) * 0.25);
			}
			float lq = length(q);
			float d = lq - R * 1.3;
			float sw = dk_fbm(dk_rot(q, age * 5.0) * (0.9 / R) + vec2(age * 2.0, 0.0));
			dk_glow(acc, evo ? GH_VIOLET : GH_BLUE, exp(-max(d, 0.0) * max(d, 0.0) / (R * 0.5)) * 0.8);
			dk_over(acc, mix(GH_DEEP, GH_DUSK, sw), dk_fill(d, 1.0) * 0.72);
			dk_glow(acc, GH_VIOLET, dk_fill(d, 1.0) * smoothstep(0.45, 0.8, sw) * 0.8);
			dk_glow(acc, GH_CYAN, dk_fill(abs(d + 1.0) - 0.9, 0.9) * 0.9);
			for (int k = 0; k < 2; k++) {
				vec2 e = (q - vec2(R * 0.35, (float(k) - 0.5) * R * 0.8)) / vec2(R * 0.2, R * 0.3);
				dk_glow(acc, GH_CYAN, exp(-dot(e, e) * 1.5) * 1.1);
			}
		} else if (look < 72.5) {
			// Sombra Furtiva: vulto rasteiro (gota de sombra deitada) com dois olhos, fumaça atrás; evoluída, chama fria verde em cima.
			bool flame = mod(floor(bits / 2.0), 2.0) > 0.5;
			for (int k = 0; k < 4; k++) {
				float fk = float(k);
				vec2 c = vec2(-R * (0.9 + fk * 0.75), sin(age * 12.0 + fk * 1.9) * R * 0.3);
				dk_over(acc, GH_DEEP, dk_fill(length((q - c) / vec2(1.4, 1.0)) - R * (0.65 - fk * 0.12), 1.4) * (0.45 - fk * 0.09));
				dk_glow(acc, GH_VIOLET, exp(-dot(q - c, q - c) / (R * R * 0.5)) * (0.35 - fk * 0.07));
			}
			vec2 b = q / vec2(1.5, 0.8);
			float d = length(b) - R * 1.2;
			dk_glow(acc, GH_VIOLET, exp(-max(d, 0.0) * max(d, 0.0) / (R * 0.6)) * 0.7);
			dk_over(acc, GH_DEEP, dk_fill(d, 1.0) * 0.82);
			dk_glow(acc, GH_LAV, dk_fill(abs(d + 0.8) - 0.6, 0.8) * 0.6);
			for (int k = 0; k < 2; k++) {
				vec2 e = (q - vec2(R * 0.8, (float(k) - 0.5) * R * 0.75)) / vec2(R * 0.26, R * 0.14);
				float de = (length(e) - 1.0) * R * 0.15;
				dk_glow(acc, flame ? GH_GREEN : GH_CYAN, dk_fill(de, 0.6) * 1.2);
				dk_glow(acc, flame ? GH_GREEN : GH_CYAN, exp(-dot(e, e) * 0.4) * 0.5);
			}
			if (flame) {
				vec2 fp = dk_rot(q - vec2(-R * 0.2, 0.0), 1.5708);
				gh_flame(acc, fp, R * 0.7, R * 2.6, GH_GREEN, GH_MINT, 1.0, age * 2.0, 0.3);
			}
		} else if (look < 73.5) {
			// Osso Sombrio: osso espectral que gira, aura azul e dois ecos atrás.
			for (int k = 2; k >= 0; k--) {
				float fk = float(k);
				vec2 c = vec2(-R * 1.1 * fk, 0.0);
				vec2 bp = dk_rot(q - c, -(age * 16.0 - fk * 0.5));
				float bd = gh_bone_d(bp, R * 0.95, R * 0.32);
				float a = fk < 0.5 ? 1.0 : 0.35 - fk * 0.1;
				dk_glow(acc, GH_BLUE, exp(-max(bd, 0.0) * max(bd, 0.0) / (R * 0.8)) * 0.8 * a);
				if (k == 0) {
					dk_over(acc, GH_BONE, dk_fill(bd, 0.9) * 0.92);
					dk_over(acc, GH_LAV * 0.7, dk_fill(bd + R * 0.08, 0.9) * step(0.0, bp.y) * 0.4);
					dk_glow(acc, GH_CYAN, dk_fill(abs(bd + 0.6) - 0.5, 0.7) * 0.6);
				} else {
					dk_glow(acc, GH_CYAN, dk_fill(bd, 1.0) * a);
				}
			}
		} else {
			// Laço Espiritual: algema etérea aberta na frente que gira devagar, corrente atrás e brilho frio.
			float spin = age * 4.0;
			vec2 e = dk_rot(q, spin) / vec2(R, R * 0.8);
			float le = length(e);
			float an = atan(e.y, e.x);
			float gap = smoothstep(0.35, 0.55, abs(an));
			float ring = (abs(le - 1.0) * R - R * 0.18);
			dk_glow(acc, GH_CYAN, exp(-max(ring, 0.0) * max(ring, 0.0) / (R * 0.6)) * 0.8 * gap);
			dk_over(acc, GH_DUSK, dk_fill(ring, 0.9) * 0.6 * gap);
			dk_glow(acc, GH_CYAN, dk_fill(ring, 0.9) * gap);
			dk_glow(acc, GH_WHITE, dk_fill(ring + R * 0.1, 0.7) * gap * step(e.y, 0.0) * 0.6);
			vec2 cp = vec2(-q.x - R * 0.9, q.y + sin(q.x * 0.25 - age * 14.0) * R * 0.15);
			gh_chain(acc, cp, R * 3.2, R * 0.75, R * 0.2, GH_CYAN, 1.0 - clamp(cp.x / (R * 3.4), 0.0, 1.0) * 0.6);
			dk_glow(acc, GH_BLUE, exp(-dot(q, q) / (R * R * 2.0)) * 0.4);
		}
		acc *= fin;
		float ao = clamp(max(acc.a, max(acc.r, max(acc.g, acc.b))), 0.0, 1.0);
		if (ao <= 0.003) discard;
		col = clamp(acc.rgb / max(ao, 0.001), 0.0, 1.0);
		a = ao;
	} else if (look > 66.5) {
		// Sombrio (T6): liso; q nos eixos do voo. Pinta em alfa pré-multiplicado e converte no fim (blend_mix).
		vec2 q = p * v_size * 0.5;
		float R = max(v_custom.z, 2.0);
		float fin = clamp((v_custom.y - age) * 6.0, 0.0, 1.0) * clamp(age * 14.0 + 0.2, 0.0, 1.0);
		vec4 acc = vec4(0.0);
		if (look < 67.5) {
			// Pulso: crescente de sombra voltado para a frente, borda magenta e fumaça que fica para trás.
			vec2 c = q - vec2(-R * 1.4, 0.0);
			float d = length(c) - R * 1.9;
			float side = clamp(abs(q.y) / (R * 2.3), 0.0, 1.0);
			float on = step(-R * 0.6, q.x) * (1.0 - side * side);
			float band = abs(d + R * 0.3) - R * 0.38 * (1.0 - side);
			float sm = dk_fbm(q * 0.25 + vec2(-age * 9.0, 0.0));
			if (q.x < 0.0) {
				float t = clamp(-q.x / (R * 2.4), 0.0, 1.0);
				dk_over(acc, DK_INK, smoothstep(0.35, 0.75, sm) * (1.0 - t) * (1.0 - side) * 0.55);
			}
			dk_over(acc, DK_INK, dk_fill(band, 1.0) * on * 0.95);
			dk_over(acc, DK_MAGENTA, dk_fill(abs(d) - 0.9, 0.9) * on);
			dk_glow(acc, DK_GLOW, exp(-d * d / (R * 0.8)) * on * 0.7);
		} else if (look < 68.5) {
			// Soco Enganador: punho de sombra (nós dos dedos para a frente, polegar por cima), brilho violeta em cada nó, contorno magenta,
			// rastro de fumaça e riscos de velocidade atrás.
			float s = R / 5.5;
			vec2 f = q / s;
			float body = st_box(f - vec2(-1.0, 0.0), vec2(7.0, 6.5), 3.0);
			float kn = 1e5;
			for (int j = 0; j < 4; j++) {
				kn = min(kn, length(f - vec2(6.2, (float(j) - 1.5) * 3.3)) - 2.1);
			}
			float thumb = st_box(f - vec2(1.0, -6.2), vec2(4.5, 1.6), 1.5);
			float cuff = st_box(f - vec2(-10.0, 0.0), vec2(3.0, 7.5), 1.2);
			float d = min(min(body, kn), min(thumb, cuff)) * s;
			for (int k = 0; k < 4; k++) {
				float fk = float(k);
				vec2 c = vec2(-R * (1.6 + fk * 0.6), sin(age * 11.0 + fk * 1.7) * R * 0.3);
				dk_over(acc, DK_NIGHT, dk_fill(length(q - c) - R * (0.8 - fk * 0.15), 1.5) * (0.6 - fk * 0.12));
			}
			for (int k = 0; k < 3; k++) {
				float yy = (float(k) - 1.0) * R * 0.7;
				float on = step(-R * 3.2, q.x) * step(q.x, -R * 1.2);
				dk_glow(acc, DK_MAGENTA, clamp(0.9 - abs(q.y - yy), 0.0, 1.0) * on * (1.0 + q.x / (R * 3.2)) * 0.8);
			}
			dk_glow(acc, DK_MAGENTA, exp(-max(d, 0.0) * max(d, 0.0) / (R * 0.4)) * 0.9);
			dk_over(acc, DK_INK, dk_fill(d, 1.0));
			float gap = step(3.0, f.x) * (1.0 - smoothstep(0.2, 0.7, abs(fract(f.y / 3.3 + 0.5) - 0.5) * 3.3)) * step(abs(f.y), 5.0);
			dk_over(acc, DK_NIGHT * 0.4, gap * dk_fill(d, 1.0) * 0.8);
			for (int j = 0; j < 4; j++) {
				vec2 kp = f - vec2(6.6, (float(j) - 1.5) * 3.3 - 0.6);
				dk_glow(acc, DK_PURPLE, exp(-dot(kp, kp) / 1.2) * 1.2);
			}
			dk_glow(acc, DK_SHADE, dk_fill(abs(d + 1.0) - 0.7, 0.8) * step(q.y, 0.0));
			dk_eye(acc, q - vec2(-R * 0.3, R * 0.15), R / 10.0, 1.0, 0.7, 0.9);
		} else if (look < 69.5) {
			// Rosnado: arco em zigue-zague (dentes de serra) de sombra com fio magenta.
			vec2 c = q - vec2(-R * 1.1, 0.0);
			float an = atan(c.y, c.x);
			float zz = abs(fract(an * 4.0 + age * 3.0) - 0.5) * 2.0;
			float d = abs(length(c) - R * 1.55 - zz * R * 0.35) - R * 0.18;
			float on = 1.0 - smoothstep(0.75, 1.05, abs(an));
			dk_over(acc, DK_INK, dk_fill(d - 1.2, 1.0) * on * 0.85);
			dk_over(acc, DK_MAGENTA, dk_fill(d, 0.9) * on);
			dk_glow(acc, DK_GLOW, exp(-max(d, 0.0) * max(d, 0.0) / 3.0) * on * 0.6);
		} else {
			// Ladrão: bolinha de sombra com borda violeta, três garrinhas magenta na frente, gema dourada girando e fumaça atrás.
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				vec2 c = vec2(-R * (1.2 + fk * 0.7), sin(age * 13.0 + fk * 2.1) * R * 0.3);
				dk_over(acc, DK_NIGHT, dk_fill(length(q - c) - R * (0.6 - fk * 0.13), 1.2) * (0.55 - fk * 0.12));
			}
			float d = length(q) - R * 0.9;
			dk_glow(acc, DK_PURPLE, exp(-max(d, 0.0) * max(d, 0.0) / (R * 0.6)) * 0.9);
			dk_over(acc, DK_INK, dk_fill(d, 1.0));
			dk_glow(acc, DK_GLOW, dk_fill(abs(d + 0.8) - 0.6, 0.8) * 0.8);
			for (int k = 0; k < 3; k++) {
				float a = (float(k) - 1.0) * 0.55;
				vec2 b0 = vec2(cos(a), sin(a)) * R * 0.8;
				vec2 b1 = vec2(cos(a * 0.4), sin(a * 0.4)) * R * 1.6;
				dk_glow(acc, DK_MAGENTA, clamp(1.2 - dk_seg(q, b0, b1), 0.0, 1.0) * 0.9);
			}
			vec2 gp = q - vec2(cos(age * 10.0), sin(age * 10.0)) * R * 1.25;
			vec2 h = abs(gp);
			float dia = h.x * 1.3 + h.y - R * 0.45;
			dk_over(acc, DK_GOLD, dk_fill(dia, 0.8));
			dk_glow(acc, vec3(1.0), dk_glint(gp, R * 0.9) * 0.6);
		}
		acc *= fin;
		float ao = clamp(max(acc.a, max(acc.r, max(acc.g, acc.b))), 0.0, 1.0);
		if (ao <= 0.003) discard;
		col = clamp(acc.rgb / max(ao, 0.001), 0.0, 1.0);
		a = ao;
	} else if (look > 64.5) {
		// Aço (T6): liso; q nos eixos do voo, w nos do mundo (a bomba fica em pé). Pinta em alfa pré-multiplicado e converte no fim.
		vec2 q = p * v_size * 0.5;
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		float R = max(v_custom.z, 2.0);
		float fin = clamp((v_custom.y - age) * 6.0, 0.0, 1.0) * clamp(age * 14.0 + 0.2, 0.0, 1.0);
		vec4 acc = vec4(0.0);
		if (look < 65.5) {
			// Espelho: rastro de luz fria e três ecos do espelho atrás; o hexágono cromado vira em volta do eixo do voo e o reflexo
			// corre pela face.
			if (q.x < -R * 0.5 && q.x > -R * 3.4) {
				float t = (-q.x - R * 0.5) / (R * 2.9);
				st_glow(acc, mix(ST_ICE, ST_COLD, t), st_fill(abs(q.y) - (1.6 * (1.0 - t) + 0.3), 1.0) * (1.0 - t) * 1.1);
			}
			for (int k = 1; k < 3; k++) {
				float fk = float(k);
				vec2 e = abs(q + vec2(R * 1.15 * fk, 0.0));
				float hx = max(e.x * 0.866 + e.y * 0.5, e.y) - R * (0.85 - 0.18 * fk);
				st_glow(acc, ST_COLD, st_fill(hx, 1.2) * (0.38 - 0.12 * fk));
			}
			float flip = cos(age * 16.0);
			float sx = 0.25 + 0.75 * abs(flip);
			vec2 m = vec2(q.x / sx, q.y);
			vec2 h = abs(m);
			float hex = max(h.x * 0.5 + h.y * 0.866, h.x) - R * 1.05;
			float face = clamp((m.y + m.x * 0.6) / (R * 1.2), -1.0, 1.0);
			vec3 c = st_chrome(face * (flip > 0.0 ? 1.0 : -1.0) * 0.9);
			float band = exp(-pow((m.x * 0.7 + m.y - R * 1.6 * sin(age * 9.0)) / (R * 0.25), 2.0));
			c = mix(c, ST_WHITE, band * 0.8);
			st_glow(acc, ST_ICE, exp(-dot(q, q) / (R * R * 2.6)) * 0.5);
			st_over(acc, ST_INK, st_fill(hex * sx - 1.0, 1.0));
			st_over(acc, c, st_fill(hex * sx, 1.0));
			st_glow(acc, vec3(1.0), st_glint(q - vec2(R * 0.3, -R * 0.35), R * 1.3) * (0.4 + 0.6 * pow(abs(flip), 6.0)));
		} else {
			// Bomba Ímã: faíscas frias ficam para trás no voo; a bomba (cinta, polos, laços de campo) gira em pé.
			for (int k = 0; k < 4; k++) {
				float fk = float(k);
				vec2 c = vec2(-R * (1.5 + fk * 0.8), sin(age * 13.0 + fk * 1.9) * R * 0.5);
				st_glow(acc, k % 2 == 0 ? ST_MAG : ST_MAG_PINK, st_glint(q - c, R * 0.55 * (1.0 - fk * 0.18)) * (1.0 - fk * 0.2));
			}
			st_bomb(acc, w, R * 0.95, age, 0.3 + 0.3 * sin(age * 12.0));
		}
		acc *= fin;
		float ao = clamp(max(acc.a, max(acc.r, max(acc.g, acc.b))), 0.0, 1.0);
		if (ao <= 0.003) discard;
		col = clamp(acc.rgb / max(ao, 0.001), 0.0, 1.0);
		a = ao;
	} else if (look > 59.5) {
		// Fada (T6): liso; q nos eixos do voo, w nos do mundo (o coração e a nuvem ficam em pé). Pinta em alfa pré-multiplicado e
		// converte no fim para o blend_mix deste shader (a luz vira cor clara com alfa).
		vec2 q = p * v_size * 0.5;
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		float R = max(v_custom.z, 2.0);
		float fin = clamp((v_custom.y - age) * 6.0, 0.0, 1.0) * clamp(age * 14.0 + 0.2, 0.0, 1.0);
		vec4 acc = vec4(0.0);
		if (look < 60.5) {
			// Pétala: rastro de purpurina que curva para o lado da espiral; a pétala vira em volta do próprio eixo.
			bool bright = COLOR.a < 0.9;
			float sgn = COLOR.r > 0.5 ? 1.0 : -1.0;
			for (int k = 0; k < 7; k++) {
				float fk = float(k);
				float t = (fk + 1.0) * R * 0.5;
				vec2 c = vec2(-t, sgn * 0.02 * t * t) + (vec2(fy_hash(vec2(fk, floor(age * 8.0))), fy_hash(vec2(fk + 3.0, floor(age * 8.0)))) - 0.5) * 2.0;
				float tw = 0.5 + 0.5 * sin(age * 30.0 + fk * 2.3);
				float kk = 1.0 - fk / 7.0;
				fy_glow(acc, k % 2 == 0 ? FY_PINK : FY_BLUSH, fy_sparkle(q - c, R * 0.75 * kk + 1.5) * kk * (0.7 + 0.5 * tw) * (bright ? 1.8 : 1.3));
			}
			if (bright) {
				fy_glow(acc, mix(FY_GOLD, FY_BLUSH, 0.4), exp(-dot(q, q) / (R * R * 2.2)) * 0.9);
				fy_glow(acc, vec3(1.0), fy_sparkle(fy_rot(q, age * 3.0), R * 1.6) * 0.9);
			}
			float fl = 0.3 + 0.7 * abs(cos(age * 11.0 + R));
			vec2 pp = fy_rot(q, -0.5 * sin(age * 7.0));
			pp.y /= fl;
			float d = fy_petal(pp, R * 1.3, R * 0.62);
			vec3 pc = mix(FY_ROSE, FY_BLUSH, smoothstep(-R, R * 1.2, pp.x - pp.y * 0.6));
			pc = mix(pc, FY_PINK, fy_line(pp.y, 0.4) * step(-R, pp.x) * 0.6);
			if (bright) pc = mix(pc, vec3(1.0), 0.3);
			fy_over(acc, FY_PLUM, fy_fill(d - 1.0, 1.0) * 0.85);
			fy_over(acc, pc, fy_fill(d, 1.0));
		} else if (look < 61.5) {
			// Beijo: coração rosa com brilho; na volta (cura) fica verde-rosado e puxa um fio de luz; relançado, um anel rosa.
			bool back = COLOR.r > 0.5;
			float again = COLOR.g;
			float heal = COLOR.b;
			if (back) {
				float x0 = -R * 0.7;
				float span = R * 5.4;
				if (q.x < x0 && q.x > x0 - span) {
					float t = (x0 - q.x) / span;
					float wv = sin(q.x * 0.22 + age * 22.0) * 1.6 * t;
					float wd = (1.1 + 1.4 * heal) * (1.0 - t) + 0.3;
					vec3 tc = mix(FY_MINT, FY_PINK, 0.25 + 0.5 * t);
					fy_glow(acc, tc, fy_fill(abs(q.y - wv) - wd, 1.5) * (1.0 - t) * 1.2);
					fy_glow(acc, FY_MINT, exp(-pow(q.y - wv, 2.0) / (wd * wd * 8.0)) * (1.0 - t) * 0.45);
				}
				for (int k = 0; k < 3; k++) {
					float fk = float(k);
					vec2 c = vec2(-R * (1.6 + fk * 1.4), sin(age * 9.0 + fk * 2.0) * R * 0.5);
					fy_glow(acc, FY_MINT, fy_sparkle(q - c, R * 0.45) * (1.0 - fk * 0.25));
				}
			} else {
				for (int k = 0; k < 3; k++) {
					float fk = float(k);
					vec2 c = vec2(-R * (1.4 + fk * 0.9), sin(age * 14.0 + fk) * R * 0.3);
					fy_glow(acc, FY_PINK, fy_sparkle(q - c, R * 0.5 * (1.0 - fk * 0.2)) * (1.0 - fk * 0.25));
				}
			}
			float b = 1.0 + 0.08 * sin(age * 20.0);
			float hd = fy_heart(w, R * 1.3 * b);
			vec3 body = back ? mix(FY_ROSE, FY_MINT, 0.35) : FY_ROSE;
			fy_glow(acc, back ? FY_MINT : FY_PINK, exp(-dot(w, w) / (R * R * 2.4)) * 0.6);
			if (again > 0.01) {
				fy_glow(acc, FY_ROSE, exp(-pow((length(w) - R * 1.7) / 1.3, 2.0)) * (0.6 + 0.4 * sin(age * 18.0)));
			}
			fy_over(acc, FY_PLUM, fy_fill(hd - 1.2, 1.0));
			fy_over(acc, mix(body, FY_BLUSH, smoothstep(R * 0.3, -R * 0.9, w.y + w.x * 0.3) * 0.35), fy_fill(hd, 1.0));
			fy_over(acc, FY_BLUSH, fy_fill(length((w - vec2(-R * 0.42, -R * 0.38)) * vec2(1.0, 1.4)) - R * 0.22, 1.0) * 0.9);
		} else if (look < 62.5) {
			// Coração do Encanto: grande, bate, halo rosa, três brilhos em órbita e coraçõezinhos que ficam atrás.
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				vec2 c = vec2(-R * (1.7 + fk * 1.05), sin(age * 8.0 + fk * 1.6) * R * 0.45);
				float sd = fy_heart(fy_rot(q - c, -1.5708), R * 0.34 * (1.0 - fk * 0.22));
				fy_over(acc, FY_PINK, fy_fill(sd, 1.0) * (0.85 - fk * 0.22));
			}
			float beat = 1.0 + 0.16 * pow(abs(sin(age * 6.0)), 6.0);
			float hs = R * 1.15 * beat;
			fy_glow(acc, FY_ROSE, exp(-dot(w, w) / (hs * hs * 2.8)) * 0.75);
			float hd = fy_heart(w, hs);
			fy_over(acc, FY_PLUM, fy_fill(hd - 1.5, 1.0));
			fy_over(acc, mix(FY_ROSE, FY_PINK, smoothstep(hs, -hs, w.y)), fy_fill(hd, 1.0));
			fy_over(acc, FY_BLUSH, fy_fill(length((w - vec2(-hs * 0.4, -hs * 0.36)) * vec2(1.0, 1.4)) - hs * 0.22, 1.0) * 0.95);
			for (int k = 0; k < 3; k++) {
				float a = age * 5.0 + float(k) * 2.094;
				vec2 c = vec2(cos(a) * hs * 1.75, sin(a) * hs * 0.8);
				fy_glow(acc, vec3(1.0), fy_sparkle(w - c, R * 0.6) * 1.1);
			}
		} else if (look < 63.5) {
			// Lasca da lua: crescente prateado que gira, com rastro prata-lavanda.
			if (q.x < -R * 0.4 && q.x > -R * 3.6) {
				float t = (-q.x - R * 0.4) / (R * 3.2);
				float wd = 1.8 * (1.0 - t) + 0.3;
				fy_glow(acc, mix(FY_SILVER, FY_LAVENDER, t), fy_fill(abs(q.y) - wd, 1.2) * (1.0 - t) * 1.1);
			}
			float cd = fy_crescent(fy_rot(q, age * 8.0), R * 1.1, 0.45);
			fy_glow(acc, FY_SILVER, exp(-dot(q, q) / (R * R * 2.0)) * 0.5);
			fy_over(acc, FY_LILAC, fy_fill(cd - 1.0, 1.0));
			fy_over(acc, mix(FY_SILVER, FY_BLUSH, 0.4), fy_fill(cd, 1.0));
		} else {
			// Nuvem de briga rolando: bolhas que giram (rola), estrelinhas e um punho que aparecem, poeira atrás.
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				vec2 c = vec2(-R * (1.0 + fk * 0.35), (fy_hash(vec2(fk, floor(age * 10.0))) - 0.5) * R * 0.6);
				float pd = length(q - c) - R * (0.32 - fk * 0.07);
				fy_over(acc, FY_DUST, fy_fill(pd, 2.0) * (0.55 - fk * 0.15));
			}
			float roll = -age * 9.0;
			vec2 wr = fy_rot(w, roll);
			float an = atan(wr.y, wr.x);
			float d = length(w) - R * (0.86 + 0.1 * sin(an * 6.0) + 0.04 * sin(an * 11.0 + age * 5.0));
			float lit = clamp(0.55 + dot(w / R, vec2(-0.45, -0.6)) * 0.5, 0.0, 1.0);
			vec3 dust = mix(FY_DUST_DARK, FY_DUST, lit);
			float sw = sin(an * 3.0 + length(w) * 0.25);
			dust = mix(dust, FY_PINK, 0.3 * smoothstep(0.6, 1.0, sw) * step(length(w), R * 0.7));
			fy_over(acc, FY_PLUM, fy_fill(d - 1.8, 1.0) * 0.9);
			fy_over(acc, dust, fy_fill(d, 1.0));
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				float slot = floor(age * 7.0 + fk * 0.33);
				float a = fy_hash(vec2(slot, fk)) * 6.28;
				float pop = fract(age * 7.0 + fk * 0.33);
				vec2 c = vec2(cos(a), sin(a)) * R * (0.85 + 0.35 * pop);
				float st = fy_star5(fy_rot(w - c, pop * 3.0), R * 0.22);
				vec3 scol = k == 0 ? vec3(1.0) : (k == 1 ? FY_PINK : FY_SILVER);
				fy_over(acc, FY_PLUM, fy_fill(st - 1.0, 1.0) * (1.0 - pop));
				fy_over(acc, scol, fy_fill(st, 1.0) * (1.0 - pop));
			}
			float fslot = floor(age * 5.0);
			float fa = fy_hash(vec2(fslot, 9.0)) * 6.28;
			float fpop = sin(fract(age * 5.0) * 3.14159);
			vec2 fc = vec2(cos(fa), sin(fa)) * R * (0.8 + 0.25 * fpop);
			float fist = length(w - fc) - R * 0.2 * fpop;
			fy_over(acc, FY_PLUM, fy_fill(fist - 1.2, 1.0));
			fy_over(acc, FY_BLUSH, fy_fill(fist, 1.0));
		}
		acc *= fin;
		float ao = clamp(max(acc.a, max(acc.r, max(acc.g, acc.b))), 0.0, 1.0);
		if (ao <= 0.003) discard;
		col = clamp(acc.rgb / max(ao, 0.001), 0.0, 1.0);
		a = ao;
	} else if (look > 55.5) {
		// Dragão: célula de 2 px nos eixos do mundo; q nos eixos do voo, w nos do mundo.
		vec2 q = p * v_size * 0.5;
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		vec2 c = floor(w / DR_PX);
		w = (c + 0.5) * DR_PX;
		q = vec2(w.x * v_axis.x + w.y * v_axis.y, -w.x * v_axis.y + w.y * v_axis.x);
		float R = max(v_custom.z, 2.0);
		int rank = -1;
		float al = 1.0;
		if (look < 56.5) {
			// Pulso do Dragão: dragão de energia. Cabeça em cunha com dois chifres para trás e olhos dourados; o corpo
			// serpenteia atrás, afinando, com escamas e o dorso aceso.
			vec2 hc = q - vec2(R * 0.55, 0.0);
			float snout = R * 1.7 - q.x;
			bool head = (length(hc / vec2(R * 0.85, R * 0.62)) < 1.0) || (q.x > R * 0.5 && snout > 0.0 && abs(q.y) < snout * 0.5);
			if (head) {
				rank = 4;
				if (q.y < -R * 0.15) rank = 5;
				if (snout < R * 0.35) rank = 6;
				if (abs(q.x - R * 0.7) < 1.5 && abs(abs(q.y) - R * 0.32) < 1.3) rank = 12;
				if (q.x < R * 0.2 && length(hc / vec2(R * 0.85, R * 0.62)) > 0.82) rank = 1;
			}
			for (int k = 0; k < 2; k++) {
				float sg = k == 0 ? -1.0 : 1.0;
				vec2 a = vec2(R * 0.25, sg * R * 0.4);
				vec2 b = vec2(-R * 0.7, sg * R * 0.95);
				float tt;
				if (fm_seg(q, a, b, tt) < 1.1) rank = tt > 0.7 ? 6 : 3;
			}
			if (rank < 0 && q.x < R * 0.3 && q.x > -R * 3.3) {
				float k = (R * 0.3 - q.x) / (R * 3.6);
				float y0 = sin(q.x * 0.32 / max(R / 9.0, 0.5) + age * 16.0) * R * 0.5 * k;
				float hw = R * 0.55 * (1.0 - k) + 0.6;
				float d = abs(q.y - y0);
				if (d < hw) {
					rank = d < hw * 0.3 ? (k < 0.4 ? 6 : 5) : (d > hw - 1.2 ? 2 : 3);
					if (d > hw * 0.3 && dr_scales(vec2(q.x + age * 60.0, q.y - y0 + R), 5.0) > 0.5) rank = 2;
					if (k > 0.6 && fm_bayer(c) < (k - 0.6) * 2.0) rank = -1;
				} else if (d < hw + 2.5 && fm_bayer(c) < 0.35 * (1.0 - k)) {
					rank = 2;
					al = 0.6;
				}
			}
		} else if (look < 57.5 || look > 58.5) {
			// Escama: escudo azul que gira no ar; com a Muda completa (59) a borda acende em ciano e deixa rastro.
			bool glow = look > 58.5;
			int r = dr_scale(w, R * 1.25, age * 13.0, abs(cos(age * 21.0)) * 0.85 + 0.15, glow);
			if (r >= 0) rank = r;
			else if (q.x < -R * 0.9 && q.x > -R * (glow ? 2.2 : 1.8) && abs(q.y) < (glow ? 1.6 : 1.0) && fm_bayer(c) < 0.75) {
				rank = glow ? 5 : 32;
				al = 0.8;
			}
		} else {
			// Dracoflecha: flecha de energia com ponta clara, haste, aletas atrás e rastro ciano que vira violeta.
			float tipx = R * 2.1;
			if (q.x > R * 0.5 && q.x < tipx && abs(q.y) < (tipx - q.x) * 0.42 + 0.4) {
				rank = q.x > R * 1.5 ? 7 : (q.y < 0.0 ? 6 : 5);
				if (abs(q.y) > (tipx - q.x) * 0.42 - 0.8) rank = 1;
			} else if (q.x > -R * 1.0 && q.x <= R * 0.5 && abs(q.y) < 1.4) {
				rank = abs(q.y) < 0.8 ? 5 : 3;
			} else if (q.x > -R * 1.5 && q.x < -R * 0.6 && abs(q.y) < (q.x + R * 1.5) * 0.9 + 1.0 && abs(q.y) > 1.0) {
				rank = 3;
			} else if (q.x < -R * 0.8 && q.x > -R * 3.4) {
				float k = (-q.x - R * 0.8) / (R * 2.6);
				float wob = sin(q.x * 0.5 + age * 30.0) * 1.2 * k;
				if (abs(q.y - wob) < 1.6 * (1.0 - k) + 0.6 && fm_bayer(c) > k * 0.9) {
					rank = k < 0.35 ? 5 : (k < 0.7 ? 4 : 3);
					al = 0.85;
				}
			}
		}
		if (rank < 0) discard;
		col = dr_col(rank);
		a = al;
	} else if (look > 49.5) {
		// Pedra: célula de 2 px nos eixos do mundo; q nos eixos do voo, w nos do mundo.
		vec2 q = p * v_size * 0.5;
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		vec2 c = floor(w / RK_PX);
		w = (c + 0.5) * RK_PX;
		q = vec2(w.x * v_axis.x + w.y * v_axis.y, -w.x * v_axis.y + w.y * v_axis.x);
		float R = max(v_custom.z, 2.0);
		int rank = -1;
		float al = 1.0;
		if (look < 50.5) {
			// Pedra do Arremesso: rocha facetada que gira, com um rastro de poeira de pedra.
			int r = rk_rock(w, R * 1.15, 0.37, age * 9.0, 0);
			if (r >= 0) {
				rank = r;
			} else if (q.x < -R * 0.5 && q.x > -R * 2.3) {
				float k = (-q.x - R * 0.5) / (R * 1.8);
				float n = fm_noise(vec2(q.x * 0.3 + age * 8.0, q.y * 0.4));
				if (abs(q.y) < R * 0.75 * (1.0 - k * 0.5) * (0.6 + 0.6 * n) && fm_bayer(c) > k * 0.9 + 0.05) {
					rank = k < 0.35 ? 13 : 12;
					al = 0.75 - 0.4 * k;
				}
			}
		} else if (look < 51.5) {
			// Lasca da Pedra Afiada: ponta para a frente e um risco atrás.
			int r = rk_shard(q, R * 2.0, R * 0.8, 0.0, 0);
			if (r >= 0) rank = r;
			else if (abs(q.y) < 1.0 && q.x < -R * 1.6 && q.x > -R * 4.0 && fm_bayer(c) < 0.7) {
				rank = 13;
				al = 0.6;
			}
		} else if (look < 52.5) {
			// Pedrinha da Rajada de Pedras: gira rápido, com dois riscos de velocidade atrás.
			int r = rk_rock(w, R * 1.05, 0.71, age * 20.0, 0);
			if (r >= 0) rank = r;
			else if (q.x < -R * 0.8 && q.x > -R * 3.2 && abs(abs(q.y) - R * 0.45) < 0.9) {
				float k = (-q.x - R * 0.8) / (R * 2.4);
				if (fm_bayer(c) > k) {
					rank = k < 0.4 ? 14 : 13;
					al = 0.75;
				}
			}
		} else if (look < 53.5) {
			// Matacão do Rolamento: rola pelo caminho; rachas claras com o dano acumulado; poeira no chão atrás; riscos de
			// velocidade com o Polir Rocha (par P6).
			float mom = COLOR.r;
			float spd = COLOR.g * 480.0;
			float roll = age * spd / max(R, 1.0) * (v_axis.x < 0.0 ? -1.0 : 1.0);
			int r = rk_rock(w, R * 1.1, 0.53, roll, 0);
			if (r >= 0) {
				rank = r;
				vec2 cq = rk_rot(w, roll);
				int cracks = int(mom * 4.0 + 0.5);
				for (int k = 0; k < 4; k++) {
					if (k >= cracks || r == 0) break;
					float a2 = float(k) * 1.6 + 0.4;
					vec2 dq = rk_rot(cq, a2);
					if (abs(dq.y - sin(dq.x * 0.5 + float(k)) * 1.5) < 0.8 && dq.x > 0.0 && dq.x < R * (0.5 + 0.4 * mom)) rank = mom > 0.6 ? 50 : 14;
				}
			} else if (q.x < -R * 0.4 && q.x > -R * 2.6) {
				float k = (-q.x - R * 0.4) / (R * 2.2);
				float n = fm_noise(vec2(q.x * 0.25 - age * 6.0, 3.0));
				if (w.y > R * 0.1 && w.y < R * (0.7 + 0.5 * n) && fm_bayer(c) > k * 0.95) {
					rank = n > 0.5 ? 13 : 12;
					al = 0.7 - 0.4 * k;
				}
				if (spd > 252.0 && abs(abs(q.y) - R * 0.8) < 0.9 && k < 0.8 && fm_bayer(c) > k) {
					rank = 14;
					al = 0.85;
				}
			}
		} else if (look < 54.5) {
			// Gema do Poder: rubi facetado que gira, brilho que pisca e um rastro de facetas.
			int r = rk_gem(w, R * 1.25, age * 7.0, 20);
			if (r >= 0) rank = r;
			float tw = fract(age * 4.0);
			if (tw < 0.3) {
				vec2 sp = w - vec2(-R * 0.5, -R * 0.6);
				vec2 as = abs(sp);
				float st = min(as.x + as.y * 3.5, as.y + as.x * 3.5);
				if (st < 6.0 * sin(tw / 0.3 * 3.14159)) rank = st < 2.5 ? 25 : 24;
			}
			if (rank < 0 && q.x < -R && q.x > -R * 3.6 && abs(q.y) < R * 0.6 * (1.0 + (q.x + R) / (R * 2.6))) {
				float k = (-q.x - R) / (R * 2.6);
				if (fm_bayer(c) > 0.35 + k * 0.6) {
					rank = k < 0.4 ? 24 : 23;
					al = 0.8;
				}
			}
		} else {
			// Diamante da Tempestade de Diamantes: branco-lilás girando, rastro claro.
			int r = rk_diamond(w, R * 1.5, age * 10.0, 30);
			if (r >= 0) rank = r;
			else if (q.x < -R && q.x > -R * 3.4 && abs(q.y) < 1.4 * (1.0 + (q.x + R) / (R * 2.4)) + 0.4 && fm_bayer(c) < 0.8) {
				rank = 33;
				al = 0.8;
			}
		}
		if (rank < 0) discard;
		col = rk_col(rank);
		a = al;
	} else if (look > 43.5) {
		// Lutador: célula de 2 px nos eixos do mundo, como a Terra.
		vec2 q = p * v_size * 0.5;
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		vec2 c = floor(w / FT_PX);
		w = (c + 0.5) * FT_PX;
		q = vec2(w.x * v_axis.x + w.y * v_axis.y, -w.x * v_axis.y + w.y * v_axis.x);
		float R = max(v_custom.z, 3.0);
		int rank = -1;
		float al = 1.0;
		if (look < 45.5) {
			// Esfera de Aura: bola de energia com miolo branco e espiral girando; anel que crepita e cauda que ondula.
			bool kid = look > 44.5;
			float rb = R * (kid ? 1.15 : 1.2) * (1.0 + 0.07 * sin(age * 34.0));
			vec2 fc = q - vec2(R * 0.15, 0.0);
			float l = length(fc);
			float an = atan(fc.y, fc.x);
			if (l < rb) {
				float k = l / rb;
				rank = k < 0.42 ? 15 : (k < 0.72 ? 14 : (k < 0.9 ? 13 : 12));
				if (k > 0.3 && k < 0.85 && fract(an / FT_TAU * 2.0 + k * 1.2 - age * 5.0) < 0.18) rank = 15;
			} else if (l < rb + 1.6) {
				rank = 11;
			} else if (!kid && abs(l - rb - 4.0) < 1.0 && fract(an / FT_TAU * 3.0 + age * 3.0) < 0.3) {
				rank = 13;
				al = 0.85;
			}
			if (rank < 0 && q.x < R * 0.1) {
				float tl = R * (kid ? 2.4 : 3.3);
				float k = clamp(-(q.x - R * 0.1) / tl, 0.0, 1.0);
				float wy = q.y - sin(q.x * 0.35 + age * 26.0) * 1.6 * k;
				float hw = rb * (1.0 - k) * (1.0 - k * 0.3);
				if (k < 1.0 && abs(wy) < hw) {
					rank = k < 0.3 ? 14 : (k < 0.62 ? 13 : 12);
					al = 0.9;
					if (k > 0.5 && fm_bayer(c) < (k - 0.5) * 1.6) rank = -1;
				}
			}
		} else if (look < 46.5) {
			// Bola da Explosão Focal: ki dourado com bandas que giram, coroa vermelha que ferve e um rastro curto.
			float n = floor((1.0 - COLOR.a) * 8.0 + 0.5);
			float grow = 1.0 + 0.1 * min(n, 6.0);
			float rb = R * 1.05 * grow * (1.0 + 0.05 * sin(age * 18.0));
			float l = length(w);
			float an = atan(w.y, w.x);
			float corona = rb + 2.5 + 3.5 * fm_noise(vec2(an * 3.0 + age * 9.0, age * 5.0));
			if (l < rb) {
				float k = l / rb;
				float lit = dot(w / max(l, 0.001), vec2(-0.6, -0.8)) * k;
				rank = k < 0.38 ? 34 : (lit > 0.3 ? 34 : (k < 0.75 ? 33 : 32));
				if (k > 0.35 && fract(an / FT_TAU * 3.0 - k * 0.8 + age * 3.0) < 0.14) rank = 31;
				if (l > rb - 2.0) rank = 34;
			} else if (l < corona) {
				rank = l < corona - 1.8 ? 33 : 3;
				al = l < corona - 1.8 ? 0.75 : 1.0;
			} else if (q.x < 0.0 && abs(q.y) < rb * 0.7 * (1.0 + q.x / (R * 2.2)) && q.x > -R * 2.2 && fm_bayer(c) < 0.5) {
				rank = 32;
				al = 0.7;
			}
		} else if (look < 47.5) {
			// Corte Cruzado: crescente de ar comprimido com fio branco na frente e dois ecos atrás.
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				vec2 o = q + vec2(R * 1.0 * fk, 0.0);
				float outer = length(o - vec2(-R * 0.7, 0.0)) - R * 1.5;
				float inner = length(o - vec2(-R * 1.45, 0.0)) - R * 1.55;
				if (outer < 0.0 && inner > 0.0 && abs(o.y) < R * 1.45) {
					int r = k == 0 ? (outer > -2.0 ? 6 : (inner < 2.5 ? 3 : 5)) : (k == 1 ? 4 : 3);
					if (k > 0 && fm_bayer(c) < 0.35 * fk) r = -1;
					if (r >= 0 && rank < 0) {
						rank = r;
						al = k == 0 ? 1.0 : 0.75;
					}
				}
			}
		} else if (look < 48.5) {
			// Onda da Quebra-Telha: três lajes de pedra saltam do chão em cunha e caem atrás; fenda em brasa embaixo.
			vec2 gnd = vec2(0.0, 12.0);
			vec2 side = vec2(-v_axis.y, v_axis.x);
			float rise = ft_ease(age / 0.08);
			int best = -1;
			float best_y = -1e3;
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				vec2 b = gnd + v_axis * (R * 0.5 - fk * R * 0.55) + side * (fk - 1.0) * R * 0.5;
				float H = (14.0 - fk * 3.0) * rise * (0.85 + 0.15 * sin(age * 30.0 + fk));
				vec2 pp = vec2(w.x - b.x, b.y - w.y);
				int r = H > 1.0 ? ea_stake(pp, H, 4.5 - fk * 0.5, (fk - 1.0) * 2.0) : -1;
				if (r >= 0 && b.y > best_y) {
					best = r;
					best_y = b.y;
				}
			}
			if (best >= 0) {
				rank = 100 + best;
			} else {
				vec2 gl = w - gnd;
				float along = dot(gl, v_axis);
				float across = dot(gl, side);
				if (along < R * 0.6 && along > -R * 1.8 && abs(across) < 1.6) rank = along > -R * 0.6 ? 3 : 40;
				int r = ft_dust(w, gnd - v_axis * R * 1.1 - vec2(0.0, 3.0), R * 0.7, 3.0, 0.2, c);
				if (rank < 0 && r >= 0) rank = r;
			}
		} else {
			// Estilhaço do Megasoco: pedra angulosa que gira, com a fenda em brasa e um risco de poeira atrás.
			float sp = age * 14.0;
			vec2 lp = vec2(w.x * cos(sp) + w.y * sin(sp), -w.x * sin(sp) + w.y * cos(sp));
			float sh = max(abs(lp.x) * 1.05 + abs(lp.y) * 0.55, abs(lp.y) * 1.1 + abs(lp.x) * 0.35);
			float re = R * 1.15;
			if (sh < re) {
				float lit = dot(normalize(w + vec2(0.001)), vec2(-0.6, -0.8));
				rank = sh > re - 1.3 ? 120 : (lit > 0.45 ? 125 : (lit > 0.0 ? 124 : (lit > -0.45 ? 123 : 122)));
				if (abs(lp.x - lp.y * 0.3) < 0.9 && sh < re - 1.3) rank = 4;
			} else if (q.x < -R * 0.6 && q.x > -R * 2.4 && abs(q.y) < R * 0.6) {
				float k = (-q.x - R * 0.6) / (R * 1.8);
				if (fm_bayer(c) > k * 0.95 + 0.1) {
					rank = k < 0.4 ? 24 : 23;
					al = 0.8 - k * 0.5;
				}
			}
		}
		if (rank < 0) discard;
		col = rank >= 100 ? ea_col(rank - 100) : ft_col(rank);
		a = al;
	} else if (look > 34.5) {
		// Terra: célula de 2 px nos eixos do mundo; q nos eixos do voo, w nos do mundo (y para baixo, luz de cima à esquerda).
		vec2 q = p * v_size * 0.5;
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		vec2 c = floor(w / EA_PX);
		w = (c + 0.5) * EA_PX;
		q = vec2(w.x * v_axis.x + w.y * v_axis.y, -w.x * v_axis.y + w.y * v_axis.x);
		float R = max(v_custom.z, 3.0);
		int rank = -1;
		float al = 1.0;
		vec2 light = vec2(-0.6, -0.8);
		if (look < 36.5) {
			// Gota de lama: corpo que treme na frente e cauda que afina atrás; a evoluída é mais grossa e solta pingos.
			bool evo = look > 35.5;
			float an = atan(q.y, q.x);
			float rb = R * (evo ? 1.2 : 1.05) * (1.0 + 0.09 * sin(age * 32.0 + an * 3.0));
			vec2 fc = q - vec2(R * 0.3, 0.0);
			float d = length(fc) - rb;
			if (fc.x < 0.0) {
				float tl = R * 1.5;
				float k = clamp(-fc.x / tl, 0.0, 1.0);
				d = min(d, abs(q.y) - rb * (1.0 - k) * (1.0 - k) + (k >= 1.0 ? 1e3 : 0.0));
			}
			if (d < 0.0) {
				float lit = dot(normalize(w - v_axis * R * 0.3 + vec2(0.001)), light);
				rank = d > -1.3 ? 0 : (lit > 0.55 && d < -2.0 ? (lit > 0.8 ? 5 : 4) : (lit > -0.2 ? (evo ? 2 : 3) : (evo ? 1 : 2)));
			}
			if (evo) {
				for (int k = 0; k < 3; k++) {
					float fk = float(k);
					vec2 dc = vec2(-R * (2.8 + fk * 0.9), sin(age * 20.0 + fk * 2.0) * R * 0.5);
					if (length(q - dc) < 1.8 - fk * 0.3) rank = 1;
				}
			}
		} else if (look < 37.5) {
			// Osso girando, com um eco claro atrás no giro.
			float sp = age * 17.0;
			vec2 lp = vec2(q.x * cos(sp) + q.y * sin(sp), -q.x * sin(sp) + q.y * cos(sp));
			rank = ea_bone(lp, R * 0.95, R * 0.55);
			if (rank < 0) {
				float sp2 = sp - 0.5;
				vec2 lp2 = vec2(q.x * cos(sp2) + q.y * sin(sp2), -q.x * sin(sp2) + q.y * cos(sp2));
				if (ea_bone(lp2, R * 0.95, R * 0.55) >= 0) {
					rank = 33;
					al = 0.35;
				}
			}
		} else if (look < 38.5) {
			// Osso cravado: inclinado, a ponta de baixo enterrada; o chão racha em volta do pé.
			vec2 base = vec2(0.0, 12.0);
			vec2 dir = normalize(vec2(-0.45, -1.0));
			float L = R * 1.4;
			vec2 cc = base + dir * L * 0.7;
			vec2 rel = w - cc;
			vec2 lp = vec2(dot(rel, dir), dot(rel, vec2(-dir.y, dir.x)));
			if (w.y < base.y + 1.0) rank = ea_bone(lp, L, R * 0.7);
			vec2 gb = vec2(w.x, (w.y - base.y) * 2.4);
			float lb = length(gb);
			if (rank < 0 && lb < 11.0) {
				float cr = abs(fract(atan(gb.y, gb.x) * 0.95 + 0.3) - 0.5);
				if (lb < 5.0) rank = 45;
				else if (cr < 0.08) rank = 45;
				else if (lb > 8.5 && fm_bayer(c) < 0.5) rank = 2;
			}
		} else if (look < 40.5) {
			// Bola de barro que treme e pinga; a evoluída leva pedras grudadas.
			bool evo = look > 39.5;
			float an = atan(w.y, w.x);
			float re = R * (1.35 + 0.12 * fm_noise(vec2(an * 2.0 + age * 5.0, age * 2.0)));
			float l = length(w);
			if (l < re) {
				float lit = dot(w / max(l, 0.001), light) * clamp(l / re, 0.0, 1.0);
				rank = l > re - 1.4 ? 0 : (lit > 0.6 ? 4 : (lit > 0.15 ? 3 : (lit > -0.35 ? 2 : 1)));
				if (lit > 0.75 && l > re * 0.45 && l < re * 0.7) rank = 5;
				if (evo && fm_noise(w * 0.55 + vec2(age * 3.0, 0.0)) > 0.72) rank = lit > 0.2 ? 24 : 22;
			}
			vec2 drip = q - vec2(-R * 1.8, sin(age * 18.0) * R * 0.3);
			if (length(drip * vec2(0.8, 1.0)) < R * 0.32 + 0.8) rank = 1;
		} else if (look < 41.5) {
			// Pedra angulosa que gira, com poeira atrás.
			float sp = age * 13.0;
			vec2 lp = vec2(w.x * cos(sp) + w.y * sin(sp), -w.x * sin(sp) + w.y * cos(sp));
			float sh = max(abs(lp.x) * 1.05 + abs(lp.y) * 0.55, abs(lp.y) * 1.1 + abs(lp.x) * 0.35);
			float re = R * 1.05;
			if (sh < re) {
				float lit = dot(normalize(w + vec2(0.001)), light);
				rank = sh > re - 1.3 ? 20 : (lit > 0.45 ? 25 : (lit > 0.0 ? 24 : (lit > -0.45 ? 23 : 22)));
			} else if (q.x < -R * 0.6 && q.x > -R * 2.4 && abs(q.y) < R * 0.7) {
				float k = (-q.x - R * 0.6) / (R * 1.8);
				if (fm_bayer(c) > k * 0.95 + 0.1) {
					rank = k < 0.4 ? 13 : 12;
					al = 0.8 - k * 0.5;
				}
			}
		} else if (look < 42.5) {
			// Grumo de lama: torrão que gira.
			float sp = age * 15.0;
			vec2 lp = vec2(w.x * cos(sp) + w.y * sin(sp), -w.x * sin(sp) + w.y * cos(sp));
			float re = R * (0.95 + 0.25 * fm_noise(lp * 0.5 + 3.0));
			float l = length(lp);
			if (l < re) {
				float lit = dot(w / max(length(w), 0.001), light);
				rank = l > re - 1.3 ? 0 : (lit > 0.5 ? 4 : (lit > -0.2 ? 2 : 1));
			}
		} else {
			// Lasca de osso que gira.
			float sp = age * 20.0;
			vec2 lp = vec2(w.x * cos(sp) + w.y * sin(sp), -w.x * sin(sp) + w.y * cos(sp));
			rank = ea_bone(lp, R * 0.6, R * 0.45);
		}
		if (rank < 0) discard;
		col = ea_col(rank);
		a = al;
	} else if (look > 33.5) {
		// Agulha do Míssil de Espinhos (Inseto; plano golpes-inseto, T4): espinho de quitina clara com anéis, ponta verde
		// de veneno e um rastro verde que treme atrás. Células de 2 px nos eixos do mundo, como os Voadores.
		vec2 q = p * v_size * 0.5;
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		vec2 c = floor(w / FM_PX);
		w = (c + 0.5) * FM_PX;
		q = vec2(w.x * v_axis.x + w.y * v_axis.y, -w.x * v_axis.y + w.y * v_axis.x);
		float R = max(v_custom.z, 3.0);
		float L = R * 3.4;
		float ft = L * 0.5 - q.x;
		int rank = -1;
		float al = 1.0;
		if (ft >= 0.0 && ft <= L) {
			float th = (ft < L * 0.35 ? 1.9 * ft / (L * 0.35) : 1.9 - (ft - L * 0.35) / (L * 0.65) * 0.5) + 0.3;
			if (abs(q.y) < th) {
				if (ft < L * 0.22) rank = ft < L * 0.1 ? 25 : 24;
				else if (abs(q.y) > th - 1.2) rank = 30;
				else if (fract(ft / 5.0) < 0.25) rank = 32;
				else rank = q.y < 0.0 ? 34 : 33;
			}
		}
		float back = -L * 0.5;
		if (q.x < back && q.x > back - R * 2.6 && rank < 0) {
			float k = (back - q.x) / (R * 2.6);
			float yy = sin(q.x * 0.7 + age * 60.0);
			if (abs(q.y - yy) < (1.0 - k) + 0.3 && fm_bayer(c) > k * 0.8) {
				rank = k < 0.4 ? 24 : 23;
				al = 1.0 - k * 0.5;
			}
		}
		if (rank < 0) discard;
		col = fm_col(rank);
		a = al;
	} else if (look > 30.5) {
		// Voadores: forma no centro da célula de 2 px dos eixos do mundo; q nos eixos do voo, w nos do mundo (y para baixo).
		vec2 q = p * v_size * 0.5;
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		vec2 c = floor(w / FM_PX);
		w = (c + 0.5) * FM_PX;
		q = vec2(w.x * v_axis.x + w.y * v_axis.y, -w.x * v_axis.y + w.y * v_axis.x);
		float R = max(v_custom.z, 3.0);
		float lf = clamp(age / max(v_custom.y, 0.01), 0.0, 1.0);
		int rank = -1;
		float al = 1.0;
		if (look < 31.5) {
			// Redemoinho solto: em pé (a base fica no chão, 12 px abaixo do centro do tiro), faixas que sobem girando.
			float base = 12.0;
			float H = R * 4.6;
			float h = (base - w.y) / H;
			if (h >= 0.0 && h <= 1.0) {
				float cx = sin(h * 4.5 - age * 18.0) * 2.0 * h;
				float hw = mix(2.0, R * 1.65, pow(h, 1.25));
				float x = w.x - cx;
				if (abs(x) < hw) {
					float rel = x / hw;
					float band = fract(h * 3.5 - age * 9.0 + asin(clamp(rel, -1.0, 1.0)) * 0.45);
					bool lit = band < 0.45;
					rank = abs(rel) > 0.78 ? (rel < 0.0 ? 13 : 11) : (lit ? (rel < 0.0 ? 14 : 13) : 12);
					al = lit || abs(rel) > 0.78 ? 1.0 : 0.65;
				} else if (abs(x) < hw + 1.8) {
					rank = 10;
					al = 0.85;
				}
			}
			// Riscos de vento atrás (eixos do voo).
			for (int i = 0; i < 2; i++) {
				float yy = (float(i) - 0.5) * R * 1.4;
				float x0 = -R * 2.2 + fract(age * 5.0 + float(i) * 0.5) * R * 0.6;
				if (abs(q.y - yy) < 1.0 && q.x > x0 && q.x < -R * 1.0 && rank < 0) {
					rank = 13;
					al = 0.8;
				}
			}
		} else if (look < 32.5) {
			// Pena: raque ao longo do voo, barbas que ondulam, ponta azulada; dois riscos atrás.
			float wob = sin(age * 22.0) * 0.12;
			vec2 f = vec2(q.x * cos(wob) + q.y * sin(wob), -q.x * sin(wob) + q.y * cos(wob));
			float L = R * 2.6;
			float s = (f.x + L * 0.55) / L;
			float y = f.y + (s - 0.5) * (s - 0.5) * R * 0.8;
			float vane = R * 0.9 * pow(max(0.0, sin(PI_SB * clamp(s, 0.0, 1.0))), 0.6) * (y < 0.0 ? 1.0 : 0.75);
			if (s > 0.0 && s < 1.0 && abs(y) < vane) {
				rank = y < 0.0 ? 14 : 13;
				if (s > 0.8) rank = 12;
			} else if (s > 0.0 && s < 1.0 && abs(y) < vane + 1.2 && vane > 0.6) {
				rank = 11;
			} else if (s > -0.3 && s < 0.0 && abs(y) < 1.2) {
				rank = 11;
			}
			for (int i = 0; i < 2; i++) {
				float yy = (float(i) - 0.5) * R * 1.1;
				if (abs(q.y - yy) < 0.9 && q.x < -L * 0.6 && q.x > -L * 0.6 - R * (1.0 + fract(age * 6.0 + float(i) * 0.5)) && rank < 0) {
					rank = 13;
					al = 0.7;
				}
			}
		} else {
			// Lâmina do Corte Aéreo: duas foices de ar opostas girando (um redemoinho cortante), fio branco por fora, borda
			// azul por dentro; anéis de ar atrás.
			float spin_a = age * 16.0;
			vec2 g0 = vec2(q.x * cos(spin_a) + q.y * sin(spin_a), -q.x * sin(spin_a) + q.y * cos(spin_a));
			for (int j = 0; j < 2; j++) {
				vec2 g = j == 0 ? g0 : -g0;
				float r1 = length(g - vec2(R * 0.2, 0.0));
				float r2 = length(g - vec2(-R * 0.55, R * 0.25));
				float big = R * 1.6;
				if (r1 < big && r2 > big && g.y < R * 0.5) {
					rank = r2 < big + 1.8 ? 11 : (r1 > big - 2.2 ? 14 : 13);
				}
			}
			// Brilho no meio do giro.
			if (length(q) < 1.5) rank = 14;
			for (int i = 0; i < 2; i++) {
				float cx = -R * (1.4 + 0.9 * float(i)) - fract(age * 5.0) * R * 0.5;
				float rr = R * (0.9 - 0.25 * float(i));
				vec2 e = vec2((q.x - cx) * 1.8, q.y);
				if (abs(length(e) - rr) < 1.0 && q.x > cx && rank < 0) {
					rank = i == 0 ? 13 : 12;
					al = i == 0 ? 0.85 : 0.6;
				}
			}
		}
		if (rank < 0) discard;
		col = fm_col(rank);
		a = al * (1.0 - smoothstep(0.9, 1.0, lf));
	} else if (look > 26.5) {
		// Regras de Psíquico e Veneno (visual das regras de Psíquico e Veneno): liso, girado no voo; q em px, x para a
		// frente; o UV do quad sobe em y, então y < 0 é o lado de dentro do giro (horário na tela).
		vec2 q = p * v_size * 0.5;
		float R = max(v_custom.z, 3.0);
		float lf = clamp(age / max(v_custom.y, 0.01), 0.0, 1.0);
		vec4 o = vec4(0.0);
		if (look < 27.5) {
			// Orbe girando: cauda que curva para dentro do giro, com estrias que correm; halo rosa, corpo com braços
			// que giram e miolo branco.
			float tx = -q.x / (R * 4.6);
			float ty = q.y + q.x * q.x / (R * 6.0);
			float tw = R * 0.95 * (1.0 - clamp(tx, 0.0, 1.0));
			float tail = step(q.x, 0.0) * step(tx, 1.0) * (1.0 - smoothstep(tw * 0.25, tw, abs(ty))) * (1.0 - tx);
			float stria = 0.75 + 0.25 * sin(tx * 18.0 + age * 40.0 + ty / R * 3.0);
			o = vec4(mix(vec3(1.0, 0.62, 0.92), vec3(0.5, 0.22, 0.88), clamp(tx, 0.0, 1.0)), tail * 0.8 * stria);
			float l = length(q) / R;
			float halo = exp(-max(l - 1.0, 0.0) * 2.2) * step(1.0, l) * 0.55;
			o = mix(o, vec4(1.0, 0.6, 0.92, 1.0), halo * (1.0 - o.a));
			float an = atan(q.y, q.x);
			float arm = pow(max(sin(an * 2.0 - l * 4.0 + age * 14.0), 0.0), 2.0);
			vec3 bc = mix(vec3(0.86, 0.36, 0.9), vec3(1.0, 0.78, 0.97), arm * 0.6 + (1.0 - l) * 0.5);
			bc = mix(bc, vec3(1.0), 1.0 - smoothstep(0.0, 0.45, l));
			o = mix(o, vec4(bc, 1.0), 1.0 - smoothstep(0.88, 1.0, l));
		} else if (look < 28.5) {
			// Onda filha: miolo ciano-claro, dois anéis que pulsam rápido e um rastro curto de anéis atrás.
			float l = length(q) / R;
			float ring = 0.0;
			for (int k = 0; k < 2; k++) {
				float ph = fract(age * 4.0 + float(k) * 0.5);
				ring = max(ring, (1.0 - smoothstep(0.0, 0.14, abs(l - 0.55 - ph * 0.85))) * (1.0 - ph));
			}
			float tl = clamp(-q.x / (R * 2.2), 0.0, 1.0);
			float trail = step(q.x, 0.0) * (1.0 - smoothstep(0.2, 0.55, abs(q.y) / R / max(1.0 - tl, 0.05))) * (1.0 - tl) * 0.5;
			float core = 1.0 - smoothstep(0.42, 0.55, l);
			o = vec4(vec3(0.95, 0.55, 0.95), trail);
			o = mix(o, vec4(vec3(0.55, 0.92, 1.0), 1.0), ring);
			o = mix(o, vec4(mix(vec3(0.55, 0.92, 1.0), vec3(1.0), 1.0 - l / 0.55), 1.0), core);
		} else if (look < 29.5) {
			// Estrepe: quatro pontas girando rápido, corpo roxo com luz lilás, pontas de ácido e um borrão atrás.
			float S = R * 2.0;
			vec2 r2 = rot2(q, age * 22.0) / S;
			float l = length(r2);
			float an = atan(r2.y, r2.x);
			float shape = 0.32 + 0.68 * pow(abs(cos(an * 2.0)), 5.0);
			float sd = l - shape;
			vec2 g2 = rot2(q, age * 22.0 - 0.55) / S;
			float gsd = length(g2) - (0.32 + 0.68 * pow(abs(cos(atan(g2.y, g2.x) * 2.0)), 5.0));
			float tl = clamp(-q.x / (S * 2.0), 0.0, 1.0);
			float smear = step(q.x, 0.0) * (1.0 - smoothstep(0.3, 0.8, abs(q.y) / S)) * (1.0 - tl) * 0.35;
			o = vec4(vec3(0.6, 0.3, 0.8), smear);
			o = mix(o, vec4(0.55, 0.3, 0.75, 1.0), (1.0 - smoothstep(-0.03, 0.05, gsd)) * 0.35);
			float fill = 1.0 - smoothstep(-0.04, 0.04, sd);
			float rim = (1.0 - smoothstep(0.0, 0.12, sd)) * (1.0 - fill);
			vec3 body = mix(vec3(0.42, 0.14, 0.56), vec3(0.88, 0.66, 0.98), smoothstep(0.1, -0.4, r2.y + r2.x * 0.3) * 0.7);
			body = mix(body, vec3(0.62, 0.95, 0.25), smoothstep(0.55, 0.85, l));
			o = mix(o, vec4(vec3(0.12, 0.04, 0.16), 1.0), rim);
			o = mix(o, vec4(body, 1.0), fill);
		} else {
			// X que voa: dois braços de lodo cruzados que giram devagar, com borda de ácido acesa, luz lilás em
			// cima e dois ecos que ficam para trás.
			float L = R * 1.2;
			float th = R * 0.24;
			for (int k = 2; k >= 0; k--) {
				vec2 e = rot2(q + vec2(R * 0.75 * float(k), 0.0), age * 5.0 - float(k) * 0.35);
				float sd = 1e3;
				for (int j = 0; j < 2; j++) {
					vec2 dir = j == 0 ? vec2(0.7071, 0.7071) : vec2(0.7071, -0.7071);
					float t = clamp(dot(e, dir), -L, L);
					float wob = 1.0 + 0.12 * sin(t / R * 6.0 + age * 18.0 + float(j));
					sd = min(sd, length(e - dir * t) - th * wob * (1.0 - 0.45 * abs(t) / L));
				}
				if (k > 0) {
					float ea = (1.0 - smoothstep(-1.0, 1.0, sd)) * (k == 1 ? 0.4 : 0.2);
					o = mix(o, vec4(0.55, 0.85, 0.3, 1.0), ea * (1.0 - o.a));
					continue;
				}
				float glow = exp(-max(sd, 0.0) / (R * 0.25)) * step(0.0, sd) * 0.6;
				o = mix(o, vec4(0.6, 0.95, 0.3, 1.0), glow);
				float fill = 1.0 - smoothstep(-0.8, 0.8, sd);
				float edge = smoothstep(-th * 0.55, -0.3, sd) * fill;
				vec3 body = mix(vec3(0.4, 0.13, 0.52), vec3(0.85, 0.6, 0.98), smoothstep(L, -L, q.y) * 0.75);
				body = mix(body, vec3(0.62, 0.95, 0.28), edge * 0.8);
				o = mix(o, vec4(body, 1.0), fill);
			}
		}
		if (o.a <= 0.01) discard;
		col = o.rgb;
		a = o.a * (1.0 - smoothstep(0.92, 1.0, lf));
	} else if (look > 22.5) {
		// Regras de Normal (visual das regras de Normal): 23 triângulo do Triataque · 24 estrela da Rapidez
		// · 25 punho do Desquite · 26 punho do contragolpe. Liso (sem células), girado no voo.
		vec2 q = p * v_size * 0.5;
		float R = max(v_custom.z, 3.0);
		float lf = clamp(age / max(v_custom.y, 0.01), 0.0, 1.0);
		vec4 o = vec4(0.0);
		if (look < 23.5) {
			// Triângulo girando: corpo na cor do estado (COLOR), miolo claro, os três elementos nos vértices
			// (fogo, raio, gelo) e um eco do triângulo atrás.
			float tr = R * 1.15;
			float spin = age * 9.0;
			float sd = tri_sd(rot2(q, spin) / tr);
			float echo = tri_sd(rot2(q + vec2(tr * 1.7, 0.0), spin - 0.6) / tr);
			float fill = 1.0 - smoothstep(-0.03, 0.03, sd);
			float rim = (1.0 - smoothstep(0.0, 0.14, sd)) * (1.0 - fill);
			vec3 body = mix(COLOR.rgb, vec3(1.0), (1.0 - smoothstep(-0.55, -0.15, sd)) * 0.45);
			o = vec4(COLOR.rgb * 0.5, 0.35 * (1.0 - smoothstep(-0.03, 0.03, echo)));
			o = mix(o, vec4(vec3(0.16, 0.1, 0.14), 1.0), rim);
			o = mix(o, vec4(body, 1.0), fill);
			vec2 t = rot2(q, spin) / tr;
			for (int k = 0; k < 3; k++) {
				vec2 v = k == 0 ? vec2(-1.0, -0.577) : (k == 1 ? vec2(1.0, -0.577) : vec2(0.0, 1.155));
				vec3 vc = k == 0 ? vec3(1.0, 0.48, 0.24) : (k == 1 ? vec3(1.0, 0.86, 0.25) : vec3(0.55, 0.92, 1.0));
				float dv = length(t - v * 0.82);
				float orb = 1.0 - smoothstep(0.2, 0.3, dv);
				float glow = exp(-dv * 5.0) * 0.8 * (0.8 + 0.2 * sin(age * 30.0 + float(k) * 2.0));
				o = mix(o, vec4(mix(vc, vec3(1.0), 0.35 * (1.0 - dv / 0.3)), 1.0), max(orb, glow * (1.0 - fill * 0.5) * step(o.a, glow)));
			}
		} else if (look < 24.5) {
			// Estrela dourada girando, contorno escuro, cauda de luz que afina para trás com brilhos.
			float sr = R * 1.9;
			float sd = star5_sd(rot2(q, age * 10.0) / sr);
			float fill = 1.0 - smoothstep(-0.03, 0.03, sd);
			float rim = (1.0 - smoothstep(0.0, 0.16, sd)) * (1.0 - fill);
			float tail_len = R * 3.2;
			float along = clamp(-q.x / tail_len, 0.0, 1.0);
			float tw = R * 1.0 * (1.0 - along);
			float tail = step(q.x, 0.0) * (1.0 - smoothstep(tw * 0.4, tw, abs(q.y))) * (1.0 - along);
			float sparkle = step(0.9, hash12(floor(q / 2.0) + floor(age * 24.0))) * step(along, 0.95) * (1.0 - smoothstep(tw, tw * 1.6, abs(q.y))) * step(q.x, 0.0);
			o = vec4(mix(vec3(1.0, 0.78, 0.25), vec3(1.0, 0.98, 0.85), 1.0 - along), tail * 0.85);
			o = mix(o, vec4(1.0, 1.0, 0.92, 1.0), sparkle * 0.8);
			o = mix(o, vec4(0.55, 0.3, 0.06, 1.0), rim);
			o = mix(o, vec4(mix(vec3(1.0, 0.72, 0.16), vec3(1.0, 0.97, 0.72), smoothstep(0.0, -0.45, sd)), 1.0), fill);
		} else {
			// Punho: luva clara fechada com nós dos dedos à frente, polegar, punho da luva e riscos de vento;
			// o contragolpe (26) arde em vermelho em volta e a luva avermelha.
			bool counter = look > 25.5;
			vec2 f = q / (R * 1.5);
			float palm = box_sd(f, vec2(0.72, 0.82), 0.34);
			float kn = 1e3;
			for (int k = 0; k < 4; k++) {
				kn = min(kn, length(f - vec2(0.62, -0.6 + 0.4 * float(k))) - 0.25);
			}
			float thumb = box_sd(f - vec2(0.05, 0.74), vec2(0.42, 0.17), 0.15);
			float cuff = box_sd(f - vec2(-1.0, 0.0), vec2(0.3, 0.62), 0.12);
			float hand = min(min(palm, kn), thumb);
			float sd = min(hand, cuff);
			float fill = 1.0 - smoothstep(-0.03, 0.03, sd);
			float rim = (1.0 - smoothstep(0.0, 0.14, sd)) * (1.0 - fill);
			float gap = (1.0 - smoothstep(0.015, 0.05, abs(fract((f.y + 0.6) / 0.4 + 0.5) - 0.5) * 0.4)) * step(0.3, f.x) * step(abs(f.y), 0.78) * step(hand, 0.0);
			vec3 glove = counter ? vec3(1.0, 0.72, 0.62) : vec3(0.98, 0.95, 0.88);
			vec3 shade = mix(glove, glove * vec3(0.62, 0.58, 0.6), smoothstep(-0.6, 0.9, f.y + f.x * 0.2));
			vec3 cuff_c = counter ? vec3(0.85, 0.15, 0.1) : vec3(0.82, 0.3, 0.22);
			vec3 fc = cuff < hand ? cuff_c : mix(shade, vec3(0.45, 0.38, 0.36), gap * 0.8);
			float lines = 0.0;
			for (int k = 0; k < 3; k++) {
				float yy = (float(k) - 1.0) * 0.55;
				float x0 = -1.5 - fract(age * 7.0 + float(k) * 0.37) * 0.9;
				lines = max(lines, (1.0 - smoothstep(0.03, 0.08, abs(f.y - yy))) * step(x0, f.x) * step(f.x, x0 + 0.8));
			}
			o = vec4(vec3(1.0), lines * 0.6);
			if (counter) {
				float n = fm_noise(vec2(f.x * 3.0 + age * 12.0, f.y * 3.0));
				float aura = exp(-max(sd, 0.0) * (2.2 + 1.5 * n)) * step(0.0, sd);
				o = mix(o, vec4(mix(vec3(1.0, 0.2, 0.08), vec3(1.0, 0.7, 0.3), aura), 1.0), aura * 0.75);
			}
			o = mix(o, vec4(0.22, 0.12, 0.1, 1.0), rim);
			o = mix(o, vec4(fc, 1.0), fill);
		}
		if (o.a <= 0.01) discard;
		col = o.rgb;
		a = o.a * (1.0 - smoothstep(0.9, 1.0, lf));
	} else if (look > 20.5) {
		// Leque (plano 2026-12-04-ataques-erros-e-evolucao, T3): forma no centro da célula de 2 px, eixos do voo.
		vec2 q = p * v_size * 0.5;
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		vec2 c = floor(w / FM_PX);
		w = (c + 0.5) * FM_PX;
		q = vec2(w.x * v_axis.x + w.y * v_axis.y, -w.x * v_axis.y + w.y * v_axis.x);
		float R = max(v_custom.z, 3.0);
		float lf = clamp(age / max(v_custom.y, 0.01), 0.0, 1.0);
		int rank = -1;
		if (look < 21.5) {
			// Baforada do Sopro do Dragão: chama roxo-azulada em gota que cresce no voo, borda que
			// tremula, miolo claro e cauda que afina para trás.
			float g = R * (0.8 + 0.7 * lf);
			float tail = g * 2.4;
			float n = fm_noise(vec2(q.x * 0.28 + age * 22.0, q.y * 0.28 + R));
			float d;
			if (q.x >= 0.0) d = length(q) / g;
			else d = q.x > -tail ? abs(q.y) / max(g * (1.0 + q.x / tail), 0.01) : 2.0;
			float edge = 1.0 - 0.32 * n;
			if (d < edge) {
				// Paleta de Dragão (golpes-dragao, T6): borda violeta, corpo cobalto e miolo ciano-branco.
				float heat = 1.0 - d / edge + 0.25 * n - (q.x < 0.0 ? -q.x / tail * 0.6 : 0.0) - lf * 0.35;
				rank = d > edge - 0.2 ? 100 : 100 + dr_heat(heat * 1.05);
			}
		} else {
			// Lâmina do Cortador de Ar: crescente de vento com a ponta convexa para a frente, fio
			// branco na frente, borda azul atrás e dois riscos de vento atrás.
			float r1 = length(q - vec2(-R * 0.5, 0.0));
			float r2 = length(q - vec2(-R * 1.3, 0.0));
			float big = R * 1.5;
			if (r1 < big && r2 > big) {
				rank = r2 < big + 1.8 ? 11 : (r1 > big - 2.4 ? 14 : 13);
				// Brilho que corre pelo fio (golpes Voadores, T5).
				float glint = fract(age * 4.0) * 2.0 - 1.0;
				if (r1 > big - 2.4 && abs(q.y / big - glint) < 0.12) rank = 50;
			} else {
				// Eco da lâmina, logo atrás, pontilhado.
				float e1 = length(q - vec2(-R * 1.3, 0.0));
				float e2 = length(q - vec2(-R * 2.0, 0.0));
				if (e1 < big * 0.9 && e2 > big * 0.9 && e1 > big * 0.9 - 2.0 && fract((c.x + c.y) * 0.5) < 0.5) rank = 13;
			}
			for (int i = 0; i < 2; i++) {
				float yy = (float(i) - 0.5) * R * 1.2;
				float x0 = -R * 2.4 + fract(age * 6.0 + float(i) * 0.5) * R * 0.6;
				if (abs(q.y - yy) < 1.0 && q.x > x0 && q.x < -R * 1.1 && rank < 0) rank = 13;
			}
		}
		if (rank < 0) discard;
		col = rank >= 100 ? dr_col(rank - 100) : fm_col(rank);
		a = 1.0;
	} else if (look < 0.5) {
		float d = length(p);
		if (d > 1.0) discard;
		col = mix(COLOR.rgb * 0.55, COLOR.rgb, smoothstep(1.0, 0.7, d));
		col = mix(col, vec3(1.0), smoothstep(0.45, 0.0, length(p - vec2(-0.3, -0.35))) * 0.6);
		a = 1.0;
	} else if (look < 1.5) {
		// Jato d'Água (T2 de visual-agua-planta-fogo): gota com cabeça cheia na frente, cauda que
		// afina e ondula para trás, reflexo branco e gotículas soltas atrás da cauda.
		float R = max(v_custom.z, 2.0);
		vec2 q = p * v_size * 0.5;
		vec2 c = floor(q / PX);
		q = (c + 0.5) * PX;
		float head = length(q - vec2(R * 0.4, 0.0)) / R;
		float tx = clamp((R * 0.4 - q.x) / (R * 2.4), 0.0, 1.0);
		float wav = sin(q.x * 0.6 - age * 40.0) * 0.8 * tx;
		float tail = abs(q.y - wav) / max(0.5, R * (1.0 - tx));
		bool in_tail = q.x < R * 0.4 && q.x > R * 0.4 - R * 2.4;
		if (head <= 1.0 || (in_tail && tail <= 1.0)) {
			float rim = head <= 1.0 ? smoothstep(0.65, 1.0, head) : smoothstep(0.5, 1.0, tail);
			col = water(0.75 - 0.45 * rim - 0.25 * tx, c * 2.0);
			if (length(q - vec2(R * 0.75, -R * 0.4)) < max(R * 0.3, 1.5)) col = P4;
			a = 1.0;
		} else if (q.x < R * 0.4 - R * 2.4 && q.x > -v_size * 0.5 + 2.0 && abs(q.y) < R && hash12(c + floor(age * 20.0)) > 0.9) {
			col = P3;
			a = 0.8;
		} else {
			discard;
		}
	} else if (look < 2.5) {
		// Bolha (T2): película que treme (achata e estica), centro quase transparente, reflexo em
		// crescente que gira devagar e um ponto de brilho. Não gira com o voo.
		float R = max(v_custom.z, 3.0);
		vec2 q = p * v_size * 0.5;
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		vec2 c = floor(w / PX);
		w = (c + 0.5) * PX;
		float wob = 0.12 * sin(age * 14.0 + R);
		vec2 e = vec2(w.x / (R * (1.0 + wob)), w.y / (R * (1.0 - wob)));
		float d = length(e);
		if (d > 1.0 + 1.0 / R) discard;
		float rim = abs(d - 1.0) * R;
		float an = atan(e.y, e.x);
		float sheen = age * 2.0 + R;
		col = P3;
		a = 0.12;
		if (rim < 1.1) { col = P3; a = 0.9; }
		if (d > 0.6 && d < 0.88 && abs(mod(an - sheen + PI, TAU) - PI) < 0.5) { col = P4; a = 0.8; }
		if (length(e - vec2(-0.4, -0.45)) < 0.18) { col = P4; a = 1.0; }
	} else if (look < 3.5) {
		// Shuriken d'Água (T2): cata-vento de 4 lâminas curvas girando rápido, miolo branco e névoa
		// fina em volta.
		float R = max(v_custom.z, 3.0);
		vec2 q = p * v_size * 0.5;
		vec2 c = floor(q / PX);
		q = (c + 0.5) * PX;
		float r = length(q);
		float an = atan(q.y, q.x) + age * 22.0 + r * 0.12;
		float blade = pow(max(cos(an * 4.0), 0.0), 1.4); // 4 lâminas
		float reach = R * (0.5 + 0.7 * blade);
		if (r < R * 0.35) {
			col = P4;
			a = 1.0;
		} else if (r < reach) {
			col = water(0.95 - 0.6 * r / max(reach, 0.01), c * 2.0);
			a = 1.0;
		} else if (r < R * 1.45 && r > R * 0.9 && hash12(c + floor(age * 16.0)) > 0.86) {
			col = P3;
			a = 0.5;
		} else {
			discard;
		}
	} else if (look > 3.5 && look < 4.5) {
		// Folha Navalha (T3 de visual-agua-planta-fogo): folha pontuda girando rápido e virando
		// (achata no giro), nervura escura, borda escura e metade de baixo mais escura.
		vec2 q = p * v_size * 0.5;
		vec2 c = floor(q / PX);
		q = (c + 0.5) * PX;
		float R = max(v_custom.z, 3.0) * 1.2;
		float sp = age * 16.0;
		float flip = 0.45 + 0.55 * abs(cos(age * 9.0));
		vec2 d = vec2(q.x * cos(sp) + q.y * sin(sp), (-q.x * sin(sp) + q.y * cos(sp)) / flip);
		float half_w = R * 0.45 * (1.0 - pow(abs(d.x) / R, 2.0));
		if (abs(d.x) > R || abs(d.y) > half_w + 1.0) discard;
		col = abs(d.y) > half_w - 0.5 ? G0 : (d.y > 0.0 ? G1 : G2);
		if (abs(d.y) < 0.8 && abs(d.x) < R * 0.8) col = G0;
		if (d.y < -half_w * 0.4 && d.x > 0.0) col = G3;
		a = 1.0;
	} else if (look > 4.5 && look < 5.5) {
		// Bomba de Sementes (T3): semente marrom que gira devagar, com broto que balança.
		vec2 q = p * v_size * 0.5;
		vec2 c = floor(q / PX);
		q = (c + 0.5) * PX;
		float R = max(v_custom.z, 4.0);
		float sp = age * 5.0;
		vec2 d = vec2(q.x * cos(sp) + q.y * sin(sp), -q.x * sin(sp) + q.y * cos(sp));
		float body = length(d * vec2(1.0, 1.3)) / R;
		vec2 sprout = d - vec2(R * 0.7, -R * 0.5 + sin(age * 12.0) * 1.2);
		bool leafy = length(sprout * vec2(1.0, 1.8)) < R * 0.4;
		if (body > 1.0 && !leafy) discard;
		col = body > 0.8 ? vec3(0.22, 0.13, 0.06) : (length(d - vec2(-R * 0.3, -R * 0.3)) < R * 0.3 ? vec3(0.70, 0.50, 0.27) : vec3(0.45, 0.29, 0.14));
		if (leafy) col = G2;
		a = 1.0;
	} else if (look > 5.5 && look < 6.5) {
		// Semente Metralhadora (T3): semente pequena alongada no voo, brilho em cima.
		vec2 q = p * v_size * 0.5;
		vec2 c = floor(q / PX);
		q = (c + 0.5) * PX;
		float R = max(v_custom.z, 2.0);
		float d = length(q * vec2(0.7, 1.3)) / R;
		if (d > 1.0) discard;
		col = d > 0.75 ? vec3(0.25, 0.16, 0.08) : vec3(0.62, 0.48, 0.24);
		if (q.y < -R * 0.2 && q.x > 0.0 && d < 0.75) col = vec3(0.88, 0.78, 0.5);
		a = 1.0;
	} else if (look > 6.5 && look < 7.5) {
		// Bola de Energia (T3): núcleo claro que pulsa, anéis de energia girando e 3 motas em órbita.
		vec2 q = p * v_size * 0.5;
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		vec2 c = floor(w / PX);
		w = (c + 0.5) * PX;
		float R = max(v_custom.z, 4.0) * (0.9 + 0.1 * sin(age * 18.0));
		float r = length(w);
		float an = atan(w.y, w.x);
		a = 0.0;
		if (r < R) {
			float swirl = sin(an * 2.0 - r * 0.6 + age * 14.0);
			col = r < R * 0.35 ? G4 : grass(0.95 - 0.5 * r / R + 0.15 * swirl, c * 2.0);
			a = r > R * 0.85 ? 0.75 : 1.0;
		}
		for (int k = 0; k < 3; k++) {
			float ma = age * 7.0 + float(k) * 2.094;
			vec2 m = vec2(cos(ma), sin(ma) * 0.7) * R * 1.35;
			if (length(w - m) < 1.6) { col = G4; a = 1.0; }
		}
		if (a <= 0.0) discard;
	} else if (look > 16.5) {
		// Veneno (T4): forma avaliada no centro da célula de 2 px; q nos eixos do voo.
		vec2 q = p * v_size * 0.5;
		q.y = -q.y; // o UV do quad dos tiros sobe em y; assim y > 0 é para baixo, como no mundo
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		vec2 c = floor(w / PO_PX);
		w = (c + 0.5) * PO_PX;
		q = vec2(w.x * v_axis.x + w.y * v_axis.y, -w.x * v_axis.y + w.y * v_axis.x);
		float R = max(v_custom.z, 3.0);
		int rank = -1;
		if (look < 17.5) {
			// Bolota de lodo: esticada para trás, borda que treme, luz em cima, dois pingos atrás.
			vec2 e = q * vec2(1.0 / 1.25, 1.0);
			e.x += R * 0.15;
			float an = atan(e.y, e.x);
			float edge = R * (0.95 + 0.1 * sin(an * 4.0 + age * 18.0));
			float l = length(e);
			if (l < edge) {
				rank = l > edge - 1.5 ? 0 : (w.y < -R * 0.35 ? 4 : (w.y < R * 0.2 ? 3 : 2));
				if (length(w - vec2(-R * 0.3, -R * 0.45)) < max(1.2, R * 0.22)) rank = 5;
			}
			for (int i = 0; i < 2; i++) {
				float ph = fract(age * 3.0 + float(i) * 0.5);
				vec2 dc = vec2(-R * (1.3 + ph * 1.4), (float(i) - 0.5) * R * 0.6);
				if (length(q - dc) < R * 0.3 * (1.0 - ph) + 0.8 && rank < 0) rank = 2;
			}
		} else if (look < 18.5) {
			// Ferrão: agulha fina e clara, ponta roxa; rastro roxo pontilhado atrás.
			float len = R * 2.6;
			if (q.x < R * 1.3 && q.x > -len * 0.5) {
				float th = mix(0.6, R * 0.55, clamp((R * 1.3 - q.x) / (R * 1.2), 0.0, 1.0));
				if (abs(q.y) < th) rank = q.x > R * 0.5 ? 2 : (abs(q.y) < th * 0.5 ? 5 : 4);
				else if (abs(q.y) < th + 1.2) rank = 0;
			}
			if (q.x <= -len * 0.5 && q.x > -len * 1.5 && abs(q.y) < 1.0 && mod(c.x + c.y + floor(age * 30.0), 2.0) < 1.0) rank = 3;
		} else if (look < 19.5) {
			// Gota de ácido: gota verde com contorno escuro, bolhinhas claras subindo por dentro.
			vec2 e = q;
			float tail = e.x < 0.0 ? 1.0 + (-e.x / R) * 0.6 : 1.0;
			float l = length(vec2(e.x / (e.x < 0.0 ? 1.6 : 1.0), e.y * tail));
			if (l < R) {
				rank = l > R - 1.5 ? 8 : 6;
				for (int i = 0; i < 3; i++) {
					float ph = fract(age * 2.5 + float(i) / 3.0);
					vec2 bc = vec2((float(i) - 1.0) * R * 0.35, R * 0.5 - ph * R);
					if (length(w - bc) < 1.2) rank = 7;
				}
				if (length(w - vec2(-R * 0.3, -R * 0.4)) < max(1.0, R * 0.2)) rank = 7;
			}
		} else {
			// Esfera de veneno: miolo que pulsa, casca escura, bolhas na superfície; pingo atrás.
			float l = length(w);
			float pulse = 0.5 + 0.5 * sin(age * 14.0);
			if (l < R) {
				rank = l > R - 1.5 ? 0 : (l < R * (0.3 + 0.15 * pulse) ? 5 : (l < R * 0.65 ? 4 : 2));
				float an = atan(w.y, w.x) + age * 3.0;
				if (l > R * 0.7 && sin(an * 5.0) > 0.85) rank = 6;
			}
			for (int i = 0; i < 2; i++) {
				float ph = fract(age * 2.0 + float(i) * 0.5);
				vec2 bc = vec2((float(i) - 0.5) * R, -R * (0.8 + ph * 0.8));
				int b = po_bubble(w - bc, 1.5 * (1.0 - ph) + 0.8);
				if (b >= 0 && rank < 0) rank = b == 0 ? 0 : 3;
			}
			vec2 dc = vec2(-R * 1.6, 0.0);
			if (length((q - dc) * vec2(0.6, 1.0)) < R * 0.35 && rank < 0) rank = 2;
		}
		if (rank < 0) discard;
		col = po_col(rank);
		a = 1.0;
	} else if (look > 12.5) {
		// Psíquicos (T3): forma avaliada no centro da célula de 2 px, em eixos do mundo.
		vec2 q = p * v_size * 0.5;
		q.y = -q.y; // o UV do quad dos tiros sobe em y; assim y > 0 é para baixo, como no mundo
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		vec2 c = floor(w / PS_PX);
		w = (c + 0.5) * PS_PX;
		q = vec2(w.x * v_axis.x + w.y * v_axis.y, -w.x * v_axis.y + w.y * v_axis.x);
		float R = max(v_custom.z, 3.0);
		float r = length(w);
		float an = atan(w.y, w.x);
		int rank = -1;
		if (look < 13.5) {
			// Onda de confusão: miolo com contorno e três anéis que nascem e abrem, tortos.
			for (int i = 0; i < 3; i++) {
				float ph = fract(age * 3.0 + float(i) / 3.0);
				float rr = R * (0.5 + ph * 1.05) + sin(an * 5.0 + age * 12.0 + float(i)) * 1.2;
				if (abs(r - rr) < 1.0 + (1.0 - ph)) rank = ph < 0.5 ? 6 : 3;
			}
			if (r < R * 0.5) rank = r < R * 0.25 ? 5 : 4;
			else if (r < R * 0.5 + 1.5) rank = 0;
		} else if (look < 14.5) {
			// Orbe psíquico: espiral de dois braços que gira, borda escura e miolo branco.
			if (r < R) {
				float arm = sin(an * 2.0 - r * 0.5 + age * 10.0);
				rank = r > R - 1.6 ? 0 : (r < R * 0.35 ? 5 : (arm > 0.2 ? 4 : 2));
			}
			for (int i = 0; i < 2; i++) {
				float a = age * 7.0 + float(i) * 3.1416;
				vec2 sc = vec2(cos(a) * R * 1.35, sin(a) * R * 0.7);
				int st = ps_star(w - sc, 3.0);
				if (st == 2) rank = 5;
				else if (st == 1 && rank < 0) rank = 6;
			}
		} else if (look < 15.5) {
			// Psicocorte: crescente para a frente (fio branco por fora), que pulsa; eco atrás.
			float pulse = 1.0 + 0.08 * sin(age * 30.0);
			for (int i = 0; i < 2; i++) {
				vec2 o = q + vec2(R * 0.9 * float(i), 0.0);
				float ro = length(o) - R * 1.3 * pulse;
				float ri = length(o - vec2(-R * 0.6, 0.0)) - R * 1.1 * pulse;
				if (ro < 0.0 && ri > 0.0) {
					if (i == 1) { if (rank < 0) rank = 2; }
					else rank = ro > -1.6 ? 5 : (ri < 1.6 ? 2 : 3);
				}
			}
		} else {
			// Bola de Névoa: borda que ferve, luz de cima, rodamoinho fraco; tufos ficam para trás.
			float edge = R * (0.9 + 0.22 * ps_noise(vec2(an * 2.0 + 7.0, age * 4.0)));
			if (r < edge) {
				float lit = -w.y / max(R, 1.0);
				float sw = sin(an * 3.0 + r * 0.6 - age * 8.0);
				rank = r > edge - 1.6 ? 1 : (lit > 0.35 ? 5 : (lit > -0.2 ? (sw > 0.6 ? 5 : 4) : 3));
			}
			for (int i = 0; i < 3; i++) {
				float ph = fract(age * 2.5 + float(i) / 3.0);
				vec2 tc = vec2(-R * (1.0 + ph * 1.4), sin(age * 9.0 + float(i) * 2.0) * R * 0.5);
				float tr = R * 0.45 * (1.0 - ph);
				if (length(q - tc) < tr && rank < 0) rank = ph < 0.5 ? 4 : 3;
			}
		}
		if (rank < 0) discard;
		col = ps_col(rank);
		a = 1.0;
	} else if (look > 10.5) {
		// Hipervoz: k = fração da vida; encolhe e some até a metade (drawVoice).
		float k = clamp(age / max(v_custom.y, 0.01), 0.0, 1.0);
		vec2 q = p * v_size * 0.5;
		int rank = -1;
		if (look < 11.5) {
			float art = PX * (1.7 - 0.55 * k);
			vec2 cell = floor(q / art + vec2(6.5, 8.5));
			rank = voice_wave(cell, age);
		} else {
			// A nota não gira: volta para os eixos do mundo.
			vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
			float art = PX * (1.2 - 0.3 * k);
			rank = music_note(floor(w / art + vec2(4.5 + sin(age * 7.0) * 0.8, 6.0 + sin(age * 10.0))));
		}
		if (rank < 0) discard;
		col = voice_col(rank);
		a = 1.0 - k * 0.5;
	} else if (look > 8.5) {
		// Elétricos: a forma é avaliada no centro da célula de 2 px, em eixos do mundo.
		vec2 q = p * v_size * 0.5;
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		w = (floor(w / PX) + 0.5) * PX;
		int rank = look < 9.5 ? thunder_shock(w, v_axis, age) : electro_ball(w, v_axis, age);
		if (rank == 0) discard;
		col = rank_col(rank);
		a = 1.0;
	} else if (look > 7.5) {
		// Tornado de Folhas (T3): funil de vento girando rápido (traços claros) e 5 folhas em órbita
		// que sobem e descem.
		vec2 q = p * v_size * 0.5;
		vec2 w = vec2(q.x * v_axis.x - q.y * v_axis.y, q.x * v_axis.y + q.y * v_axis.x);
		vec2 c = floor(w / PX);
		w = (c + 0.5) * PX;
		float R = max(v_custom.z, 4.0);
		float r = length(w * vec2(1.0, 1.4));
		float an = atan(w.y, w.x) - age * 14.0;
		a = 0.0;
		if (r < R) {
			float streak = step(0.6, sin(an * 3.0 + r * 0.5));
			if (streak > 0.5) { col = r < R * 0.5 ? G4 : G3; a = 0.8; }
		}
		for (int k = 0; k < 5; k++) {
			float la = age * 10.0 + float(k) * 1.257;
			vec2 lc = vec2(cos(la) * R * 1.1, sin(la) * R * 0.5 - sin(age * 6.0 + float(k)) * 2.0);
			vec2 ld = w - lc;
			if (length(ld * vec2(0.6, 1.2)) < 2.2) { col = k % 2 == 0 ? G2 : G1; a = 1.0; }
		}
		if (a <= 0.0) discard;
	} else {
		discard;
	}
	if (skin > 0.5) {
		col = skin_tint(col, skin);
	}
	COLOR = vec4(col, a * (look > 30.5 ? 1.0 : fade));
	COLOR.a *= attack_alpha;
}
