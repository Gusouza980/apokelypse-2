shader_type canvas_item;

// Chão da arena de Terra (Ginásio de Viridian, plano docs/plans/2026-12-09-kanto.md, fatia K5g; scripts/gym_arena.gd e
// scripts/arena_ground.gd). Um quad no mundo, por cima do terreno e do mato e por baixo de tudo que anda. Pixel art na grade
// de arte (SC_PX = 2), paletas dos dados (data/gyms.json, `floor` da arena de Terra). O salão secreto do chefe, meio
// escavado:
// - no meio, o piso de granito polido em lajes grandes com faixas de aço nas juntas; na borda do salão as lajes foram
//   arrancadas (a borda é a das lajes que sobraram) e fica a terra;
// - o disco de aço do emblema no centro com o R vermelho (pulsa na fúria);
// - o tapete vermelho (tile 'r') com a barra dourada, empoeirado onde encosta na terra;
// - a terra batida escavada, com as trilhas de esteira das escavadeiras em volta do salão, pedrinhas e rachas;
// - a terra solta das zonas que desabam (grupos `dynamic`): torrões soltos, rachas finas, estacas e a fita de obra amarela
//   e preta em volta; no aviso as rachas abrem e acendem com a poeira e a fita pisca; aberta, o fosso (beira quebrada,
//   paredes em estratos, o fundo escuro); enchendo, o entulho cobre o fundo;
// - os buracos do Dugtrio (tile 'o'): o montinho de terra com a boca escura; o buraco da vez racha, treme e ganha o anel
//   tracejado do golpe;
// - o anel: a parede de concreto com a faixa de perigo por dentro, a tampa de aço e as luzes de alerta (piscam na fúria);
// - fora: o escuro do salão.
// Tudo é iluminado pelas lâmpadas que balançam (gym_ground_common.gdshaderinc): o salão é escuro fora das poças de luz.
// GL Compatibility: só aritmética, hash e texelFetch da textura de tipos (sem leitura da tela).

#include "res://shaders/scenery_common.gdshaderinc"
#include "res://shaders/gym_ground_common.gdshaderinc"

uniform vec3 stone[5];
uniform vec3 joint = vec3(0.035, 0.03, 0.045);
uniform vec3 steel[3];
uniform vec3 emblem = vec3(0.78, 0.13, 0.17);
uniform vec3 dirt[5];
uniform vec3 loose[2];
uniform vec3 carpet[3];
uniform vec3 pit = vec3(0.016, 0.012, 0.012);
uniform vec3 tape[2];
uniform vec3 rim[4];
uniform vec3 hall = vec3(0.02, 0.016, 0.027);
uniform vec3 warn = vec3(1.0, 0.7, 0.28);

const float RING = 28.0;
const float HALL_R = 205.0; // raio (px de mundo) do piso de granito que sobrou
const float EMBLEM_R = 78.0;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Lajes de granito polido (24 px de arte, fileiras desencontradas): tom por laje, pintas claras e escuras, a junta escura
// com o filete de aço; `here` diz se a laje ainda está no lugar (a borda do salão foi arrancada).
vec3 slab(vec2 q, vec2 p, float b, out bool here) {
	float row = floor(q.y / 24.0);
	float sh = mod(row, 2.0) * 12.0;
	float cx = floor((q.x + sh) / 24.0);
	ivec2 id = ivec2(int(cx), int(row));
	vec2 lp = vec2(q.x + sh - cx * 24.0, q.y - row * 24.0);
	vec2 sc = (vec2(cx * 24.0 - sh, row * 24.0) + 12.0) * SC_PX;
	here = length(sc - center) < HALL_R + (sc_hash(id, 2501) - 0.5) * 110.0;
	float tn = sc_hash(id, 2502);
	vec3 col = stone[clamp(int(floor(1.0 + tn * 2.4 + (b - 0.5) * 0.4)), 0, 4)];
	float sp = sc_hash(ivec2(q), 2503);
	if (sp < 0.03) {
		col = stone[4] * 1.15;
	} else if (sp > 0.97) {
		col = stone[0] * 0.8;
	}
	// Veio claro do granito.
	if (abs(sc_fbm(q / 9.0 + vec2(tn * 13.0), 2504) - 0.5) < 0.012) {
		col = mix(col, stone[4], 0.55);
	}
	if (lp.x < 1.0 || lp.y < 1.0) {
		col = joint;
	} else if (lp.x < 2.0 || lp.y < 2.0) {
		col = steel[1] * 0.85; // filete de aço na junta
	} else if (lp.x > 22.0 || lp.y > 22.0) {
		col *= 0.86;
	}
	// Laje rachada pelo tremor.
	if (tn > 0.82 && abs(lp.x - lp.y * 0.7 - 4.0 + (sc_noise(q * 0.4, 2505) - 0.5) * 5.0) < 0.6) {
		col = joint;
	}
	return col;
}

// Trilhas de esteira das escavadeiras: duas voltas em torno do salão, cada uma com dois sulcos de garras.
float tread(vec2 rel, vec2 q) {
	float ang = atan(rel.y, rel.x);
	float r = length(rel);
	float k = 0.0;
	for (int i = 0; i < 2; i++) {
		float base = (i == 0 ? 262.0 : 330.0) + sin(ang * 2.0 + float(i) * 2.4) * 26.0 + sin(ang * 5.0 + float(i)) * 8.0;
		for (int s = 0; s < 2; s++) {
			float off = abs(r - base - float(s) * 30.0 + 15.0);
			if (off < 9.0) {
				// Garras: barras atravessadas a cada 7 px de arte ao longo da trilha.
				float along = ang * r / SC_PX;
				float bar = step(4.0, mod(along, 7.0));
				k = max(k, off < 7.0 ? 0.6 + 0.4 * bar : 0.35);
			}
		}
	}
	return k;
}

vec3 dirt_ground(vec2 q, vec2 p, vec2 rel, float b) {
	float tone = 1.0 + sc_fbm(p / 90.0, 2511) * 2.0 + sc_fbm(q / 7.0, 2515) * 0.7 + (b - 0.5) * 0.35;
	vec3 col = dirt[clamp(int(floor(tone)), 0, 4)];
	float tr = tread(rel, q);
	if (tr > 0.5) {
		col = mix(col, dirt[0] * 0.8, tr * 0.7);
	} else if (tr > 0.0) {
		col = mix(col, dirt[3], 0.35); // a terra empurrada para a beira do sulco
	}
	float g = sc_hash(ivec2(q), 2513);
	if (g < 0.012) {
		col = dirt[4] * 1.1; // pedrinha
	} else if (g > 0.99) {
		col = dirt[0] * 0.7;
	}
	if (abs(sc_fbm(q / 14.0, 2514) - 0.5) < 0.01) {
		col = dirt[0] * 0.6; // racha da terra seca
	}
	return col;
}

// Distância (px de arte) da borda da zona `z` dentro do tile; cantos de fora arredondados (negativo = o canto recortado).
float zone_edge(ivec2 tl, vec2 lq, int z, out float up) {
	bool n = g_zone(tl + ivec2(0, -1)) == z;
	bool s = g_zone(tl + ivec2(0, 1)) == z;
	bool w = g_zone(tl + ivec2(-1, 0)) == z;
	bool e = g_zone(tl + ivec2(1, 0)) == z;
	const float BIG = 99.0;
	up = n ? (g_zone(tl + ivec2(0, -2)) == z ? BIG : lq.y + 16.0) : lq.y;
	float d = min(min(n ? BIG : lq.y, s ? BIG : 16.0 - lq.y), min(w ? BIG : lq.x, e ? BIG : 16.0 - lq.x));
	const float RC = 6.0;
	if (!n && !w && lq.x < RC && lq.y < RC) {
		d = RC - length(lq - vec2(RC));
	}
	if (!n && !e && lq.x > 16.0 - RC && lq.y < RC) {
		d = RC - length(lq - vec2(16.0 - RC, RC));
	}
	if (!s && !w && lq.x < RC && lq.y > 16.0 - RC) {
		d = RC - length(lq - vec2(RC, 16.0 - RC));
	}
	if (!s && !e && lq.x > 16.0 - RC && lq.y > 16.0 - RC) {
		d = RC - length(lq - vec2(16.0 - RC));
	}
	// Cantos de dentro (diagonal fora da zona): a distância até o canto.
	if (n && w && g_zone(tl + ivec2(-1, -1)) != z) {
		d = min(d, length(lq));
	}
	if (n && e && g_zone(tl + ivec2(1, -1)) != z) {
		d = min(d, length(lq - vec2(16.0, 0.0)));
	}
	if (s && w && g_zone(tl + ivec2(-1, 1)) != z) {
		d = min(d, length(lq - vec2(0.0, 16.0)));
	}
	if (s && e && g_zone(tl + ivec2(1, 1)) != z) {
		d = min(d, length(lq - vec2(16.0)));
	}
	return d;
}

// Terra solta parada ou no aviso: torrões de 5 px, rachas finas (que abrem e acendem no aviso), a fita e as estacas.
vec3 loose_ground(vec2 q, float ed, float w, float t, float b, inout float em) {
	vec2 jq = q + vec2(sin(t * 41.0), cos(t * 37.0)) * w * 1.2;
	// Torrões: manchas do ruído em degraus; a borda de cada degrau escura embaixo e clara em cima (relevo).
	float n = sc_fbm(jq / 4.5, 2521) * 4.0;
	float n_up = sc_fbm((jq - vec2(0.0, 1.0)) / 4.5, 2521) * 4.0;
	float lvl = floor(n);
	vec3 col = mix(loose[0], loose[1], fract(lvl * 0.37) * 0.8 + (b - 0.5) * 0.15);
	if (floor(n_up) < lvl) {
		col = mix(loose[1], vec3(0.85, 0.75, 0.6), 0.25); // a crista do torrão pega luz
	} else if (floor(n_up) > lvl) {
		col *= 0.62; // sombra embaixo do torrão de cima
	}
	float cr = abs(sc_fbm(jq / 10.0, 2522) - 0.5);
	float wide = 0.014 + 0.05 * w;
	if (cr < wide) {
		float pul = 0.5 + 0.5 * sin(t * (6.0 + 18.0 * w));
		col = dirt[0] * 0.5;
		em = max(em, w * (0.35 + 0.5 * pul) * step(wide * 0.45, wide - cr)); // a racha acende com a poeira (brilho próprio)
		if (w <= 0.0) {
			col = dirt[0] * 0.55;
		}
	}
	// Fita de obra (listras diagonais amarelas e pretas) logo dentro da borda, presa em estacas.
	if (ed > 0.5 && ed < 3.0) {
		bool yel = mod(floor((q.x + q.y) / 3.0), 2.0) < 1.0;
		vec3 tc = yel ? tape[0] : tape[1];
		float blink = w > 0.0 ? (0.6 + 0.4 * step(0.0, sin(t * (8.0 + 14.0 * w)))) : 1.0;
		col = tc * blink;
		if (mod(q.x + q.y * 0.3, 14.0) < 2.0) {
			col = vec3(0.32, 0.22, 0.13); // estaca
		}
	} else if (ed >= 3.0 && ed < 4.0) {
		col *= 0.7; // sombra da fita
	}
	// Poeira que cai no aviso: pintas claras que piscam.
	if (w > 0.0 && sc_hash(ivec2(q) + ivec2(int(t * 20.0) * 7, 0), 2523) < 0.03 * w) {
		col = mix(col, vec3(0.82, 0.74, 0.6), 0.7);
	}
	return col;
}

// Fosso aberto (vista 3/4): a beira quebrada em volta, a parede de trás (norte) alta em estratos que escurecem para baixo,
// e o fundo escuro com cascalho e a terra que ainda escorre.
vec3 pit_ground(vec2 q, float ed, float up, float t) {
	float wob = (sc_noise(q / 3.0, 2531) - 0.5) * 2.4;
	float e = ed + wob;
	float u = up + wob * 0.6;
	if (e < 1.6) {
		return mix(loose[1], dirt[4], 0.5) * 1.15; // a beira que pega luz
	}
	if (u < 15.0) {
		// Parede de trás: estratos deitados (com a ondulação do ruído), mais escuros para baixo; raízes e pedras.
		float layer = floor((u + sc_noise(vec2(q.x / 9.0, 0.0), 2532) * 3.0) / 2.2);
		vec3 c = mix(dirt[int(mod(layer, 3.0)) + 2], loose[1], 0.35);
		if (sc_hash(ivec2(q), 2535) < 0.04) {
			c = steel[1] * 0.7;
		}
		return c * (1.0 - clamp((u - 1.6) / 13.0, 0.0, 1.0) * 0.7);
	}
	if (e < 3.0) {
		return dirt[0] * 0.8; // a parede da frente e dos lados aparece pouco
	}
	vec3 c = pit;
	if (sc_hash(ivec2(q), 2533) < 0.05) {
		c = dirt[0] * 0.5;
	}
	// Terra que ainda escorre pela parede: fiapos que descem.
	if (u < 22.0 && sc_hash(ivec2(int(q.x), int(floor(q.y * 0.25 - t * 6.0))), 2534) < 0.05) {
		c = dirt[1] * 0.7;
	}
	return c;
}

// Entulho do aterro: o monte de torrões e pedras sobe da parede de trás e das beiras para o meio conforme `f` sobe.
vec3 rubble(vec2 q, float ed, float f, vec3 under, float b) {
	float reach = sc_fbm(q / 6.0, 2541) * 0.45 + clamp(1.0 - ed / 22.0, 0.0, 1.0) * 0.55;
	if (reach < 1.0 - f * 1.1) {
		return under;
	}
	float n = sc_fbm(q / 3.0, 2542) * 4.0;
	float n_up = sc_fbm((q - vec2(0.0, 1.0)) / 3.0, 2542) * 4.0;
	vec3 c = mix(loose[0], loose[1], fract(floor(n) * 0.41));
	if (sc_hash(ivec2(q / 2.0), 2543) < 0.12) {
		c = mix(steel[0], dirt[3], 0.4); // pedra
	}
	if (floor(n_up) < floor(n)) {
		c *= 1.25;
	} else if (floor(n_up) > floor(n)) {
		c *= 0.6;
	}
	return c;
}

// O R vermelho: haste, bojo (anel) e a perna em diagonal, em coordenadas −1..1.
float r_glyph(vec2 u) {
	float stem = max(abs(u.x + 0.42) - 0.16, abs(u.y) - 0.82);
	vec2 c = vec2(-0.1, -0.36);
	float bowl = abs(length((u - c) * vec2(1.0, 1.1)) - 0.3) - 0.14;
	bowl = u.x < -0.3 ? 9.0 : bowl;
	vec2 a = vec2(-0.12, 0.02);
	vec2 bb = vec2(0.52, 0.82);
	vec2 pa = u - a;
	vec2 ba = bb - a;
	float hh = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	float leg = length(pa - ba * hh) - 0.15;
	return min(min(stem, bowl), leg);
}

vec3 emblem_disc(vec2 rel, vec2 q, float t, float b, inout float em) {
	float d = length(rel);
	vec3 col;
	if (d > EMBLEM_R - 8.0) {
		// Aro de aço com rebites a cada 22,5°.
		col = steel[2] * (0.75 + 0.25 * (rel.y < 0.0 ? 1.0 : 0.6));
		float ang = atan(rel.y, rel.x);
		float rv = abs(fract(ang / 0.3927) - 0.5) * 0.3927 * d;
		if (rv < 3.0 && abs(d - (EMBLEM_R - 4.0)) < 2.0) {
			col = steel[1] * 0.7;
		}
		if (d > EMBLEM_R - 1.5) {
			col = joint;
		}
		return col;
	}
	if (d > EMBLEM_R - 12.0) {
		return joint;
	}
	// Chapa escura escovada.
	col = steel[0] * (0.85 + 0.15 * sc_noise(vec2(q.x * 0.1, q.y * 2.0), 2551));
	vec2 u = rel / 50.0;
	float g = r_glyph(u);
	float glow = rage * (0.5 + 0.5 * sin(t * 6.0));
	if (g < 0.0) {
		col = emblem * (1.0 + 0.5 * glow);
		em = max(em, 0.25 * glow);
		if (g > -0.05 && (u.x + u.y) < 0.2) {
			col = mix(col, vec3(1.0, 0.6, 0.55), 0.45); // brilho da borda
		}
	} else if (g < 0.06) {
		col = joint;
	} else if (glow > 0.0 && g < 0.3) {
		col = mix(col, emblem, glow * (0.3 - g) * 1.4);
	}
	return col;
}

vec3 carpet_tile(ivec2 tl, vec2 lq, vec2 q, vec2 p, float b) {
	bool w = g_kind(tl + ivec2(-1, 0)) == GK_CARPET;
	bool e = g_kind(tl + ivec2(1, 0)) == GK_CARPET;
	vec3 col = mix(carpet[1], carpet[0], 0.25 + 0.2 * sc_noise(q / 4.0, 2561) + (b - 0.5) * 0.15);
	// Losangos do tecido.
	vec2 dq = mod(q, 16.0) - 8.0;
	if (abs(abs(dq.x) + abs(dq.y) - 5.0) < 0.6) {
		col = mix(col, carpet[2], 0.35);
	}
	if ((!w && lq.x < 2.0) || (!e && lq.x > 14.0)) {
		col = carpet[0] * 0.7;
	} else if ((!w && lq.x < 3.0) || (!e && lq.x > 13.0)) {
		col = carpet[2]; // barra dourada
	}
	// Poeira da escavação nas pontas e nas beiras.
	float dust = sc_fbm(p / 40.0, 2562) + (b - 0.5) * 0.15 + smoothstep(240.0, 360.0, length(p - center)) * 0.4;
	if (dust > 0.62) {
		col = mix(col, dirt[3], dust > 0.7 ? 0.55 : 0.3);
	}
	return col;
}

vec3 hole_tile(ivec2 tl, vec2 p, vec2 q, float t, vec3 base, out bool dark, inout float em) {
	vec2 hc = grid_origin + (vec2(tl) + 0.5) * GT;
	vec2 rq = (p - hc) / SC_PX;
	float target = burrow.z > 0.0 && length(burrow.xy - hc) < 8.0 ? burrow.z : 0.0;
	rq += vec2(sin(t * 47.0), cos(t * 43.0)) * target * 1.3;
	float r = length(rq * vec2(1.0, 1.25));
	dark = false;
	vec3 col = base;
	if (r < 3.6 + target * 1.5) {
		dark = true;
		col = pit;
		em = max(em, target * (0.4 + 0.4 * sin(t * 20.0)));
	} else if (r < 6.5) {
		float lit = dot(normalize(rq + 0.001), vec2(-0.6, -0.8));
		col = lit > 0.1 ? dirt[4] : (lit > -0.4 ? dirt[2] : dirt[0]);
	} else if (r < 8.5 && sc_hash(ivec2(q), 2571) < 0.3) {
		col = dirt[3];
	}
	// Rachas que saem do buraco da vez.
	if (target > 0.0 && r < 6.0 + target * 14.0) {
		float ang = atan(rq.y, rq.x);
		float ray = abs(fract(ang / 0.785 + sc_noise(vec2(r * 0.4, 0.0), 2572) * 0.3) - 0.5);
		if (ray < 0.06) {
			col = dirt[0] * 0.4;
			em = max(em, 0.55 * target);
		}
	}
	return col;
}

// Parede do salão no anel: concreto em blocos com a faixa de perigo por dentro, a tampa de aço e as luzes de alerta.
vec3 ring_wall(vec2 rel, float d, float open, vec2 q, float t, float b, inout float em, inout vec3 emc) {
	float k = d - open; // 0 na beira de dentro .. RING na de fora
	float ang = atan(rel.y, rel.x);
	float arc = ang * d / SC_PX;
	vec3 col;
	if (k < 6.0) {
		bool yel = mod(floor((arc + k / SC_PX * 2.0) / 4.0), 2.0) < 1.0;
		col = yel ? tape[0] * 0.85 : tape[1];
		if (k < 1.5) {
			col = joint;
		}
	} else if (k < 9.0) {
		col = steel[2];
	} else if (k < 11.0) {
		col = steel[0];
	} else {
		float blk = floor(arc / 20.0);
		float tn = sc_hash(ivec2(int(blk), 0), 2581);
		col = rim[clamp(int(floor(1.0 + tn * 1.5 + (b - 0.5) * 0.4)), 0, 2)];
		if (mod(arc, 20.0) < 1.0) {
			col = rim[0];
		}
		if (sc_hash(ivec2(q), 2582) < 0.04) {
			col *= 0.8;
		}
		// Luz de alerta a cada 30°: vermelha, pisca na fúria.
		float la = abs(fract(ang / 0.5236) - 0.5) * 0.5236 * d;
		if (la < 5.0 && abs(k - 19.0) < 4.0) {
			float on = rage > 0.0 ? step(0.0, sin(t * 8.0 + floor(ang / 0.5236))) : 0.25;
			col = mix(rim[1], rim[3] * 1.3, on);
			em = on * 0.85;
			emc = rim[3] * 1.2;
		}
	}
	if (k > RING - 2.0) {
		col = rim[0] * 0.6;
	}
	return col;
}

void fragment() {
	ivec2 ap = ivec2(floor(wpos / SC_PX));
	vec2 p = (vec2(ap) + 0.5) * SC_PX;
	vec2 rel = p - center;
	float d = length(rel);
	float open = radius - RING;
	float b = sc_bayer(ap);
	float t = TIME;
	vec2 q = vec2(ap);
	vec3 col;
	float lit_k = 1.0; // quanto a luz das lâmpadas pega aqui (o fundo do fosso quase nada)
	float em = 0.0; // brilho próprio (não depende das lâmpadas): rachas do aviso, anel do Dugtrio, alertas, o R na fúria
	vec3 emc = warn;
	float shine = 0.0;
	if (d < open) {
		ivec2 tl = g_tile(p);
		int kind = g_kind(tl);
		vec2 lq = (p - grid_origin - vec2(tl) * GT) / SC_PX;
		bool here;
		vec3 base_stone = slab(q, p, b, here);
		vec3 base = here ? base_stone : dirt_ground(q, p, rel, b);
		if (here) {
			shine = 1.0;
		}
		col = base;
		if (kind == GK_CARPET) {
			col = carpet_tile(tl, lq, q, p, b);
			shine = 0.0;
		} else if (kind == GK_HOLE) {
			bool dark;
			col = hole_tile(tl, p, q, t, base, dark, em);
			shine = 0.0;
			if (dark) {
				lit_k = 0.3;
			}
		} else if (kind == GK_ZONE) {
			int z = g_zone(tl);
			vec4 st = zones[clamp(z, 0, 7)];
			float up;
			float ed = zone_edge(tl, lq, z, up) + (sc_noise(q / 2.5, 2591) - 0.5) * 1.6;
			if (ed > 0.0) {
				shine = 0.0;
				vec3 ground = loose_ground(q, ed, st.x, t, b, em);
				if (st.y > 0.0) {
					// Desabando: o buraco abre do meio para a beira, com a borda rasgada (o bloqueio já vale; só desenho).
					vec2 zc = zone_c[clamp(z, 0, 7)];
					float rr = length(p - zc) / 80.0 + (sc_fbm(q / 5.0, 2592) - 0.5) * 0.5;
					if (rr < st.y * 1.45) {
						col = pit_ground(q, ed, up, t);
						lit_k = up < 15.0 || ed < 3.0 ? 0.75 : 0.18;
						if (st.z > 0.0) {
							vec3 rb = rubble(q, ed, st.z, col, b);
							if (rb != col) {
								col = rb;
								lit_k = 0.9;
							}
						}
					} else {
						col = ground * 0.85;
					}
				} else {
					col = ground;
				}
			}
		}
		if (d < EMBLEM_R) {
			col = emblem_disc(rel, q, t, b, em);
			emc = emblem;
			shine = 0.6;
		}
		// Anel tracejado do golpe do Dugtrio (o buraco da vez), girando.
		if (burrow.z > 0.0) {
			float bd = length(p - burrow.xy);
			float ring = abs(bd - burrow.w);
			if (ring < 3.5) {
				float dash = step(0.0, sin(atan(p.y - burrow.y, p.x - burrow.x) * 12.0 + t * 6.0));
				em = max(em, (0.5 + 0.45 * burrow.z) * dash);
				emc = warn;
			} else if (bd < burrow.w) {
				em = max(em, 0.1 * burrow.z);
				emc = warn;
			}
		}
	} else if (d < radius) {
		col = ring_wall(rel, d, open, q, t, b, em, emc);
		lit_k = 0.8;
	} else {
		col = hall * (1.0 + 0.4 * sc_noise(q / 30.0, 2599));
		float grid = step(mod(q.x, 24.0), 0.8) + step(mod(q.y, 24.0), 0.8);
		col = mix(col, hall * 2.2, min(grid, 1.0) * 0.4);
		lit_k = 0.4;
	}
	// Luz das lâmpadas sobre o salão escuro (na fúria, a de emergência vermelha); o granito polido tem um brilho a mais.
	float l = g_light(p, t);
	vec3 lc = g_light_col(t);
	float amb = 0.27 + 0.06 * rage;
	vec3 lit = col * (vec3(amb) + lc * l * 1.75 * lit_k);
	if (shine > 0.0 && l > 0.85) {
		lit = mix(lit, lc, 0.12 * shine * (l - 0.85) * 4.0);
	}
	lit = mix(lit, emc, clamp(em, 0.0, 1.0));
	COLOR = vec4(lit, 1.0);
}
