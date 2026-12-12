shader_type canvas_item;
render_mode unshaded;

// Piso, anteparo e luz do Laboratório da Ilha Nova (docs/plans/2026-11-29-mewtwo-surgimento-epico.md).
// Um único quad em coordenadas locais da arena (px de mundo, centro = 0). Tudo procedural:
// placas de aço com rebites, grelhas, escotilhas e faixas de perigo; sulcos que acendem em roxo;
// plataforma central elevada; parede norte com painéis. A luz (teto, cápsulas, aura do Mewtwo,
// porta, onda) é somada aqui, por pixel, sem Light2D. Medidas em tiles (TS = 32 px) como em lab-fx.js.

#include "res://shaders/fire_common.gdshaderinc"

const float TS = 32.0;
const float RB = 24.0;
const float RP = 3.7;
const float FACE_H = 5.4;
const float RIM_T = 1.7;
const float PLATE = 64.0;
const vec3 PU = vec3(0.643, 0.486, 1.0);
const vec3 PU_HOT = vec3(0.94, 0.9, 1.0);
const vec3 CY = vec3(0.18, 0.75, 0.81);
const vec3 AMB = vec3(0.52, 0.41, 0.10);

uniform float rings[5];          // brilho de cada sulco (GRV 5 / 8,4 / 12,6 / 17,4 / 21,4)
uniform vec2 caps_pos[16];       // pé das cápsulas
uniform vec3 caps_tint[16];
uniform float caps_lit[16];      // 0..1, de _lit()
uniform vec4 mew = vec4(0.0);    // chão x, y, aura, visível
uniform vec4 hands = vec4(0.0);  // mãos: brilho (x), y do corpo (y)
uniform float power = 0.0;       // luz do teto e faixa ciano da parede (laboratório ligado)
uniform float door = 0.0;        // abertura da porta (luz que vaza)
uniform float lamp = 0.0;        // lâmpada de emergência
uniform vec2 wave = vec2(0.0);   // raio, força da onda psíquica no chão
uniform float plat = 0.0;        // energia da plataforma e dos raios
uniform float fight = 0.0;       // 1 = luta: sulcos pulsam sozinhos (TIME)
// Santuário da Caverna Cerúlea (plano 2026-12-09-kanto, fatia K7): o mesmo roteiro com outro chão. 1 = o aço vira leito de
// cristal azul-petróleo com veios ciano, a plataforma vira um estrado de cristal, o anel âmbar vira lascas de cristal, a borda
// da parede vira o rio subterrâneo que corre em volta da arena e a parede norte vira o paredão de colunas de cristal.
uniform float cave = 0.0;

varying vec2 wp;

void vertex() {
	wp = VERTEX;
}

float smooth01(float u) {
	u = clamp(u, 0.0, 1.0);
	return u * u * (3.0 - 2.0 * u);
}

float ring_glow(int i) {
	if (fight > 0.5) {
		return 0.45 + 0.15 * sin(TIME * 1.6);
	}
	return rings[i];
}

// Placa de aço 64 px: tom, juntas, chanfro, rebites, grelha, escotilha, faixa de perigo, riscos.
vec3 plate_albedo(vec2 p, float dt) {
	vec2 cell = floor(p / PLATE);
	vec2 l = p - cell * PLATE;
	float h = fire_hash(cell + 3.1);
	float h2 = fire_hash(cell + 17.7);
	float tone = 0.115 + (h < 0.16 ? -0.02 : (h > 0.88 ? 0.018 : 0.0));
	tone *= 1.0 - smooth01((dt - 16.0) / 8.0) * 0.35;
	vec3 base = vec3(tone * 0.92, tone * 1.07, tone * 1.42);
	// aço escovado: ruído esticado na direção da placa (alterna por placa)
	vec2 bp = mod(cell.x + cell.y, 2.0) < 1.0 ? vec2(p.x * 0.04, p.y * 0.9) : vec2(p.x * 0.9, p.y * 0.04);
	base *= 0.92 + 0.16 * fire_noise(bp);
	// sujeira de baixa frequência
	base *= 0.82 + 0.3 * fire_noise(p * 0.012 + 4.0);
	// riscos
	if (h2 < 0.34) {
		float ln = abs(l.x - l.y * 0.62 - h * 22.0);
		base += vec3(0.05, 0.06, 0.08) * (1.0 - smoothstep(0.3, 1.1, ln)) * step(6.0, l.y) * step(l.y, 56.0);
	}
	// queimado
	if (h2 > 0.9) {
		float r = length(l - 32.0);
		base *= mix(0.45, 1.0, smoothstep(6.0, 16.0, r + fire_noise(l * 0.3) * 6.0));
	}
	// grelha de ventilação
	if (h >= 0.2 && h < 0.3 && l.x > 14.0 && l.x < 50.0 && l.y > 18.0 && l.y < 46.0) {
		float slat = step(2.0, mod(l.y, 4.0));
		base = mix(vec3(0.02, 0.025, 0.035), base * 1.25, slat);
	}
	// escotilha
	if (h >= 0.5 && h < 0.58) {
		vec2 q = abs(l - 32.0);
		float box = max(q.x, q.y);
		if (box < 21.0) {
			base *= box > 19.0 ? 0.45 : 0.9;
			if (q.x < 6.0 && q.y < 1.5) base += vec3(0.08, 0.09, 0.11);
		}
	}
	// faixa de perigo
	if (h >= 0.62 && h < 0.68 && l.y > 50.0 && l.y < 58.0) {
		base = mod(floor((l.x + l.y) / 6.0), 2.0) < 1.0 ? AMB * 0.8 : vec3(0.05, 0.045, 0.02);
	}
	// chanfro (luz de cima à esquerda) e juntas
	float edge = min(l.x, l.y);
	float far = max(l.x, l.y);
	if (edge < 1.5) return vec3(0.012, 0.016, 0.026);
	if (edge < 3.5) base *= 1.35;
	if (far > PLATE - 2.5) base *= 0.6;
	// rebites
	for (int k = 0; k < 4; k++) {
		vec2 rv = vec2(k % 2 == 0 ? 7.0 : PLATE - 7.0, k < 2 ? 7.0 : PLATE - 7.0);
		vec2 dv = l - rv;
		float r = length(dv);
		if (r < 2.6) {
			base = mix(base * 1.9, base * 0.6, smoothstep(-1.5, 1.5, dv.x + dv.y));
		} else if (r < 3.6 && dv.x + dv.y > 0.0) {
			base *= 0.6;
		}
	}
	return base;
}

// Leito de cristal (cave): placas de rocha azul-petróleo (Voronoi de 90 px) polidas pela água, veios ciano nas juntas,
// manchas de quartzo e o escuro que cresce para a beira (como o aço).
vec3 cave_albedo(vec2 p, float dt, out vec3 vein) {
	vec2 g = p / 90.0;
	vec2 gc = floor(g);
	float d1 = 9.0;
	float d2 = 9.0;
	vec2 own = gc;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = gc + vec2(float(i), float(j));
			vec2 sp = c + vec2(fire_hash(c + 1.7), fire_hash(c + 8.3)) * 0.8 + 0.1;
			float d = distance(g, sp);
			if (d < d1) { d2 = d1; d1 = d; own = c; } else if (d < d2) { d2 = d; }
		}
	}
	float edge = (d2 - d1) * 90.0;
	float h = fire_hash(own + 4.4);
	vec3 base = mix(vec3(0.035, 0.085, 0.12), vec3(0.06, 0.15, 0.2), h);
	base *= 0.86 + 0.12 * floor(fire_noise(p * 0.02 + h * 9.0) * 4.0);
	float grain = fire_hash(floor(p * 0.25));
	if (grain < 0.09) base *= 0.81;
	if (grain > 0.95) base *= 1.22;
	base *= 1.0 - smooth01((dt - 16.0) / 8.0) * 0.35;
	// brilho molhado: faixa diagonal suave
	base += vec3(0.02, 0.05, 0.06) * smoothstep(0.86, 0.98, sin((p.x - p.y) * 0.02 + fire_noise(p * 0.01) * 3.0));
	vein = vec3(0.0);
	if (edge < 4.0) {
		base *= edge < 1.6 ? 0.35 : 0.75;
		vein = CY * (1.0 - smoothstep(0.0, 1.6, edge)) * (0.18 + 0.16 * sin(TIME * 0.9 + h * 6.0 - length(p) * 0.01));
	}
	// quartzo: pontos claros esparsos
	if (fire_hash(floor(p / 3.0) + 2.2) > 0.9975) {
		base = vec3(0.22, 0.48, 0.57);
	}
	return base;
}

void fragment() {
	vec2 p = cave > 0.5 ? floor(wp / 2.0) * 2.0 + 1.0 : wp;
	float d = length(p);
	float dt = d / TS;
	float ang = atan(p.y, p.x);
	vec3 albedo;
	vec3 emit = vec3(0.0);
	float lit_floor = 1.0;
	bool on_floor = dt <= RB;

	bool cv = cave > 0.5;
	if (on_floor) {
		vec3 vein = vec3(0.0);
		albedo = cv ? cave_albedo(p, dt, vein) : plate_albedo(p, dt);
		emit += vein;
		// sulcos gravados que acendem
		float radii[5] = float[](5.0, 8.4, 12.6, 17.4, 21.4);
		for (int i = 0; i < 5; i++) {
			float r = radii[i] * TS;
			float g = abs(d - r);
			float a = ring_glow(i) * (fight > 0.5 ? 0.55 : 1.0);
			if (g < 11.0) {
				albedo = g < 7.0 ? vec3(0.03, 0.035, 0.06) : albedo * (d < r ? 1.45 : 0.55);
			}
			float core = 1.0 - smoothstep(1.0, 3.5, g);
			emit += mix(PU, PU_HOT, core * a * 0.5) * a * (core * 0.85 + exp(-g / 16.0) * 0.3);
		}
		// Mosaico de losangos cravados nas juntas do santuário.
		if (cv) {
			float u = abs(fract(ang * 12.0 / PI + 0.5) - 0.5);
			float v = abs(d - 8.4 * TS);
			float gem = u * 61.0 + v;
			if (gem < 23.0) {
				albedo = vec3(0.03,0.06,0.11);
				if (gem > 19.5) albedo = vec3(0.18,0.34,0.45);
				if (gem < 12.0) {
					albedo = mix(vec3(0.22,0.17,0.43), vec3(0.32,0.53,0.7), step(0.0,sin(ang*24.0)));
					emit += PU * (0.14 + ring_glow(1) * 0.6);
				}
			}
			if (dt > 9.3 && dt < 21.2 && u < 0.018) albedo *= 0.52;
		}
		// raios entre a plataforma e o segundo sulco
		if (dt > RP + 0.6 && dt < 8.4 && !cv) {
			float sector = round(ang / (TAU / 12.0)) * (TAU / 12.0);
			float w = d * abs(sin(ang - sector));
			if (w < 3.0) albedo = vec3(0.02, 0.025, 0.04);
			emit += PU * plat * (1.0 - smoothstep(0.5, 3.0, w)) * 0.9;
		}
		// sombra e borda da plataforma
		float pr = RP * TS;
		if (d < pr) {
			float rr = d / pr;
			float brushed = fire_noise(vec2(d * 0.6, ang * 6.0));
			albedo = cv ? vec3(0.1, 0.22, 0.3) * (0.85 + 0.25 * fire_noise(p * 0.08)) : vec3(0.17, 0.2, 0.28) * (0.9 + 0.14 * brushed);
			albedo *= 1.0 + 0.25 * (-p.y / pr) * smooth01((rr - 0.85) / 0.15);
			if (rr > 0.94) albedo *= p.y < 0.0 ? 1.45 : 0.55;
			if (cv) {
				// Íris do portão inscrita no piso e moldura de ametista talhada.
				float lens = abs(p.x) * 0.58 + abs(p.y);
				float iris = length(p * vec2(1.45, 1.0));
				float facet = abs(fract(ang * 8.0 / PI) - 0.5);
				float inlay = abs(rr-0.78) + facet*0.27;
				if (rr > 0.61) albedo *= facet > 0.46 ? 0.36 : 0.72;
				if (inlay < 0.13) albedo = mix(vec3(0.21,0.18,0.46),vec3(0.29,0.48,0.63),step(0.78,rr));
				if (lens < 32.0) albedo *= 0.42;
				if (abs(lens-32.0)<2.0 || iris<22.0 || abs(inlay-0.14)<0.015) {
					emit += PU * (0.32 + plat*0.86);
				}
				if (iris < 16.0 && abs(p.x)<4.0) emit = vec3(0.0);
			} else {
				// medalhão
				float m = abs(d - 1.2 * TS);
				if (m < 2.5) albedo *= 0.5;
				float tri = abs(cos(ang * 3.0 + 1.5708)) * d;
				if (d < 1.2 * TS && abs(tri - 0.6 * TS) < 2.0) albedo *= 0.55;
				float e = plat * 0.8 + (fight > 0.5 ? 0.25 + 0.1 * sin(TIME * 2.2) : 0.0);
				emit += PU * e * ((1.0 - smoothstep(0.5, 2.5, m)) * 1.2 + (1.0 - smoothstep(0.5, 2.0, abs(tri - 0.6 * TS))) * step(d, 1.2 * TS) * 0.9);
				emit += PU * e * 0.12 * (1.0 - rr);
			}
		} else if (d < pr + 16.0) {
			albedo *= mix(0.35, 1.0, smooth01((d - pr) / 16.0 + (p.y < 0.0 ? 0.3 : 0.0)));
		}
		// anel âmbar tracejado
		float ab = abs(d - (pr + 18.0));
		if (ab < 3.5) {
			if (cv) {
				// lascas de cristal em volta do estrado
				if (mod(floor(ang * 36.0 / PI), 3.0) < 1.0) {
					albedo = vec3(0.45, 0.85, 0.95);
					emit += CY * 0.25;
				}
			} else {
				albedo = mod(floor(ang * 24.0 / PI), 2.0) < 1.0 ? AMB * 1.3 : vec3(0.06, 0.05, 0.02);
			}
		}
		// oclusão perto da parede
		albedo *= 1.0 - 0.55 * smooth01((dt - (RB - 4.0)) / 4.0);
	} else if (dt <= RB + RIM_T && cv) {
		// o rio subterrâneo que corre em volta da arena: margem clara, água funda com a correnteza e o plâncton aceso
		float u = (dt - RB) / RIM_T;
		float flow = fire_noise(vec2(ang * 60.0 - TIME * 1.6, u * 3.0));
		albedo = mix(vec3(0.01, 0.07, 0.12), vec3(0.03, 0.2, 0.28), flow);
		if (u < 0.1 || u > 0.92) {
			albedo = vec3(0.35, 0.75, 0.85);
		}
		emit += CY * 0.35 * smoothstep(0.7, 0.9, flow) + CY * 0.6 * step(0.996, fire_hash(floor(vec2(ang * 300.0 - TIME * 8.0, u * 6.0))));
		lit_floor = 0.6;
	} else if (dt <= RB + RIM_T) {
		// borda da parede (anteparo visto de cima): painéis, faixa de luz e rodapé
		float seg = fract(ang * 90.0 / PI);
		float u = (dt - RB) / RIM_T;
		albedo = vec3(0.07, 0.085, 0.12) * (0.85 + 0.3 * u);
		if (seg < 0.05) albedo *= 0.4;
		if (u < 0.12) albedo = vec3(0.02, 0.025, 0.04);
		if (abs(u - 0.3) < 0.06) {
			albedo = vec3(0.04, 0.12, 0.14);
			emit += CY * (0.15 + power * 1.1) * (1.0 - smoothstep(0.0, 0.06, abs(u - 0.3)));
		}
		lit_floor = 0.6;
	} else {
		// fora: parede norte com painéis, o resto é breu
		albedo = vec3(0.016, 0.02, 0.032);
		float half_x = abs(p.x) / TS;
		if (p.y < 0.0 && half_x < RB) {
			float yb = sqrt(max(0.0, RB * RB - half_x * half_x));
			float fh = FACE_H * smooth01((yb / RB - 0.2) / 0.45);
			float top = -(yb + RIM_T + fh) * TS;
			float bot = -(yb + RIM_T) * TS;
			if (p.y > top && p.y < bot) {
				float v = (p.y - top) / (bot - top);
				vec2 pc = vec2(p.x / (2.0 * TS), p.y / (1.35 * TS));
				vec2 pl = fract(pc);
				albedo = vec3(0.075, 0.09, 0.125) * (0.65 + 0.55 * v);
				albedo *= 0.9 + 0.15 * fire_hash(floor(pc));
				if (cv) {
					vec2 bed = vec2(p.x/44.0, p.y/23.0 + fire_noise(p/62.0));
					bed.x += floor(bed.y)*0.46;
					float stone = fire_hash(floor(bed));
					albedo = mix(vec3(0.03,0.07,0.13),vec3(0.16,0.33,0.46),stone*v);
					if (fract(bed.y)<0.12) albedo *= 1.8;
					if (fract(bed.x)<0.08 || fract(bed.y)>0.84) albedo *= 0.42;
					if (stone>0.78 && fract(bed.y)<0.09) emit += PU * 0.26;
				} else {
					if (pl.x < 0.04 || pl.y < 0.05) albedo *= 0.45;
					if (pl.x > 0.96) albedo *= 1.3;
					// condutos no rodapé
					if (v > 0.84) {
						float pipe = fract((p.y - bot) / 7.0);
						albedo = vec3(0.1, 0.12, 0.16) * (0.6 + 0.8 * sin(pipe * PI));
					}
				}
				// friso de luz no topo
				if (v < 0.04) emit += (cv ? PU : CY) * power * 0.7;
				emit += PU * lamp * 0.25 * exp(-length(p - vec2((2.6 + 1.05) * TS, -(RB + 4.2) * TS)) / 70.0);
			} else if (p.y <= top) {
				albedo *= 0.6;
			}
		}
		lit_floor = 0.35;
	}

	// luz: ambiente + teto (laboratório ligado) + cápsulas + Mewtwo + porta + onda
	vec3 light = (cv ? vec3(0.64, 0.78, 0.89) : vec3(0.42, 0.45, 0.6)) + vec3(0.65, 0.8, 0.95) * power * (1.0 - smooth01(dt / (RB + 2.0)) * 0.6);
	if (dt < RB + RIM_T + FACE_H) {
		for (int i = 0; i < 16; i++) {
			float k = caps_lit[i];
			if (k < 0.01) continue;
			vec2 q = (p - caps_pos[i] - vec2(0.0, -6.0)) * vec2(1.0, 1.25);
			light += caps_tint[i] * k * 2.2 * exp(-dot(q, q) / (2.0 * 70.0 * 70.0));
		}
	}
	if (mew.w > 0.5) {
		vec2 q = (p - mew.xy) * vec2(1.0, 1.5);
		float pool = exp(-dot(q, q) / (2.0 * 150.0 * 150.0));
		light += PU * mew.z * 1.1 * pool;
		// reflexo no aço polido, esticado para baixo
		float refl = exp(-pow((p.x - mew.x) / 26.0, 2.0)) * smooth01(1.0 - (p.y - mew.y) / 110.0) * step(mew.y, p.y);
		emit += PU * mew.z * refl * 0.18 * (on_floor ? 1.0 : 0.0);
		if (hands.x > 0.01) {
			for (int s = -1; s <= 1; s += 2) {
				vec2 hq = (p - vec2(mew.x + float(s) * 52.0, mew.y)) * vec2(1.0, 1.6);
				light += PU_HOT * hands.x * 0.6 * exp(-dot(hq, hq) / (2.0 * 60.0 * 60.0));
			}
		}
	}
	if (door > 0.01) {
		vec2 q = p - vec2(0.0, -RB * TS - 20.0);
		float width = 90.0 + max(q.y, 0.0) * 0.42;
		float cone = (1.0 - smoothstep(width * 0.55, width, abs(q.x))) * exp(-max(q.y, 0.0) / 520.0) * step(-40.0, q.y);
		light += vec3(0.8, 0.7, 1.0) * door * cone * 1.7;
	}
	if (lamp > 0.01) {
		vec2 q = p - vec2((2.6 + 1.05) * TS, -(RB + 4.2) * TS);
		light += PU * lamp * 1.4 * exp(-dot(q, q) / (2.0 * 160.0 * 160.0));
	}
	if (wave.y > 0.01) {
		float g = abs(d - wave.x);
		emit += mix(PU, PU_HOT, 0.6) * wave.y * (exp(-g / 10.0) * 1.3 + step(d, wave.x) * 0.12);
	}
	vec3 col = albedo * light * mix(0.6, 1.0, lit_floor) + emit;
	COLOR = vec4(col, 1.0);
}
