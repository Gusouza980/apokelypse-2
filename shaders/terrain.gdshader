shader_type canvas_item;

// Chão, muros e água do mapa aberto num só shader (plano 2026-11-29-visual-cenario, 2.1).
// O quad cobre o mapa (ou a janela dele); tudo é calculado na grade de pixel de arte (PX = 2) e quantizado em
// paletas fixas, então sai nítido como a pixel art do web. Regras de tile iguais às de
// js/world/tiles.js (paintFloor, paintWall, paintLiquid) e de WorldGen (tipo e árvore por tile).
// GL Compatibility: texelFetch, int/uint, sem compute.

#include "res://shaders/scenery_common.gdshaderinc"

// R = tipo (0 chão, 1 muro, 2 líquido), G = árvore (255). Um texel por tile.
// Mapa aberto (wrap = true; plano 2026-12-08-mapa-infinito): janela toroidal em volta da câmera, o tile (tx, ty) fica
// no texel (tx mod map_size.x, ty mod map_size.y) e o quad cobre só a janela. Mapa fechado (wrap = false, o
// acampamento): retângulo a partir de map_origin, e fora dele (e na primeira linha/coluna) é muro.
uniform sampler2D map_tex : filter_nearest, repeat_disable;
uniform bool wrap = false;
uniform ivec2 map_origin = ivec2(-64, -48);
uniform ivec2 map_size = ivec2(128, 96);
// Árvores escondidas pela fenda/Mewtwo: centro (mundo) e raio. z < 0 = nenhuma.
uniform vec3 veil = vec3(0.0, 0.0, -1.0);
// Tema do local (plano 2026-12-09-kanto, K2; data/site_themes.json `terrain`). ground_style 0 = a campina de sempre;
// 1 = chão de mata: musgo escuro, folhas caídas em montinhos, gravetos, sombra de copa grande e manchas de sol que passam
// pelas frestas (f_dapple), sem a sombra das nuvens (a copa cobre o céu). wall_moss: limiar do musgo no topo do muro
// (0,5 de sempre). water_tint multiplica a água. 2 = chão de pedra (Ginásio de Pewter, K3): lajes irregulares de rocha em
// f_moss (5 tons), cascalho e rachaduras em f_litter (4 tons), poeira clara nas juntas; o muro fica cinza (sem verde).
// 3 = ginásio aquático (Cerulean, K5): lajotas de cerâmica azulada em f_moss (5 tons), rejunte e faixas de azulejo em
// f_litter (rejunte, azul-escuro, azul, branco; uma faixa a cada 16 lajotas), piso molhado com o reflexo das claraboias; a água vira piscina com borda
// de azulejo e cáusticas; o muro vira parede de azulejo.
// 4 = ginásio elétrico (Vermilion, K5b): chapas de aço xadrez (tread) em f_moss (5 tons de cinza), juntas, rebites,
// grelhas no campo de terra (por tile), faixas de segurança amarelas e pretas, cabos retos no chão e LEDs que piscam nas juntas; f_litter
// = junta escura, amarelo de segurança, preto da faixa e o amarelo claro da luz. A água vira tanque com borda de faixa de
// segurança e faíscas; o muro vira parede de aço com faixa de perigo no pé. Sem sombra de nuvem (ambiente coberto).
// 5 = jardim de Celadon (K5c): gramado de musgo aparado em f_moss (5 tons) com listras do corte, cascalho rastelado no
// campo de terra (f_litter 0..2, sulcos ondulados e beira de pedrinhas), pedras de pisar soltas, pétalas de cerejeira
// caídas (f_litter[3]) e a sombra da armação da estufa; a água vira lago de carpas com ninfeias e beira de pedras; o muro
// vira cerca-viva podada. Sem sombra de nuvem (estufa).
// 6 = Fuchsia (K5d): terra de pântano arroxeada em f_moss (5 tons) com rachaduras de lama seca e folhas mortas (as manchas
// de lodo soltas saíram em 2026-12-11: o roxo no chão agora é o musgo da decoração, que deixa lento); passarelas de tábua no campo de terra (f_litter 0..2, tábuas com pregos e frestas);
// a água vira pântano tóxico roxo com bolhas que estouram e película de gosma; o muro vira paliçada de madeira queimada
// com telhas cinza no alto. Sem sombra de nuvem (a névoa roxa cobre o céu).
// 7 = cidade de Saffron (K5e): asfalto em f_moss (5 tons) com o agregado, remendos de piche, ruas com faixa tracejada e
// faixa de pedestres (a cada 24 tiles), bueiros e poças que refletem letreiros rosa e ciano; o campo de terra vira calçada
// de lajes (f_litter 0..2: junta/meio-fio, laje, laje clara) com o meio-fio e a sarjeta; f_litter[3] = tinta das faixas;
// a água vira espelho d'água com borda de granito e o reflexo dos letreiros; o muro vira prédio (telhado com mureta e caixas
// de ar, fachada com janelas acesas). Sem sombra de nuvem (entardecer rosado).
// 8 = ilha vulcânica de Cinnabar (K5f): chão de cinza e lapili em f_moss (5 tons) com pedra-pomes clara (f_litter[3]) e
// fendas finas que soltam brilho de magma; o campo de terra vira derrame de lava resfriada (pahoehoe: cordas onduladas pretas
// e vítreas em f_litter[0], com rachas que acendem e apagam em f_litter[1..2] e a beira levantada); a água vira lago de
// lava com placas de crosta à deriva e margem de crosta preta; o muro vira penhasco vulcânico (basalto em colunas na cara,
// fendas acesas, cinza no alto). Sem sombra de nuvem (céu de cinza).
// 9 = canteiro de obras e pedreira de Viridian (K5g): terra escura batida em f_moss (5 tons) com os sulcos dos pneus dos
// caminhões (trilhas duplas com as garras), cascalho solto (f_litter[0..1]) e poças de lama (f_litter[3]); o campo de terra
// vira a cava da pedreira em bancadas (degraus com a beira clara e o talude escuro, cascalho no piso de cada bancada); a água
// vira cava alagada de lama com manchas de óleo; o muro vira o corte da pedreira (estratos deitados, furos da perfuratriz na
// cara, a cerca laranja de obra no alto, f_litter[2]). Sem sombra de nuvem (poeira no céu).
// 10 = caverna do Monte Lua (K6): rocha de escorrimento em f_moss (5 tons) com veios em curvas de nível, cascalho, lascas de
// cristal que piscam (f_litter[2]) e pó de pedra da lua (f_litter[3]); areia fina com ondulação no campo de terra (f_litter[1]);
// a água vira lago subterrâneo com os anéis das gotas; o muro vira parede de caverna (calombos no alto, estalactites na cara e
// veios de cristal que pulsam). 11 = Esconderijo Rocket (K6): chapas de aço escuro de 2 × 2 tiles com painel, frestas de luz
// vermelha (f_litter[1]) nas juntas, esteiras rolantes com caixas, trilhos e setas brancas (f_litter[2]); tapete de borracha
// no campo de terra; a água vira poço de rejeito sob a grade; o muro vira antepara com o R e a passarela no alto. 12 = Torre
// Pokémon (K6): terra de cemitério com capim seco, lajes de sepultura rasas e pétalas roxas (f_litter[3]); caminho de lajotas
// gastas no campo de terra (f_litter[0..2]); a água vira poço de névoa violeta; o muro vira tijolo com janelas acesas e ameias.
// Os três sem sombra de nuvem (subterrâneo e névoa).
// 13 = Caverna Cerúlea (K7): leito de rocha cristalina azul-petróleo em f_moss (5 tons) em placas largas (Voronoi), com veios
// de cristal ciano (f_litter[1]) nas juntas que acendem em onda, lascas de quartzo que cintilam (f_litter[3]), o brilho
// molhado que escorre e manchas de luz dos rios (cáusticas) que tremem no chão; no campo de terra, leito de cascalho de quartzo
// azul-claro; a água vira rio subterrâneo que corre (correnteza em listras, plâncton que brilha, espuma clara na margem); o
// muro vira paredão de colunas de cristal (prismas sextavados na cara, o topo de rocha com drusas e veios violeta, f_litter[2],
// que pulsam). Sem sombra de nuvem (subterrâneo).
// 14 = Usina (S1v do plano 2026-12-22-kanto-mapas-secretos): galpão velho. Chapas compridas de aço esverdeado em fiadas
// desencontradas, em f_moss (5 tons), com a ferrugem (f_litter[1]) que sai das juntas e escorre; onde a chapa foi arrancada
// aparece o contrapiso de concreto (f_litter[2]); óleo empoçado; feixes de cabos que levam aos geradores (canais B e A de
// map_tex, PlantLayout) e acendem em f_litter[3] quando o gerador liga; a água vira tanque de óleo; o muro vira galpão de
// telha metálica com encanamento. Sem sombra de nuvem.
// 15 = Zona Safari (S2v do mesmo plano): savana ao fim da tarde (terrain_safari.gdshaderinc). Capim seco em f_moss, terra
// batida vermelha com pegadas de casco nas trilhas, barro rachado na margem e barranco de arenito no lugar do muro.
// 16 = Ilhas Espuma (S3v do mesmo plano): gruta marinha de colunas de basalto, areia preta, gelo do mar e canais com
// correnteza (terrain_seafoam.gdshaderinc).
// 17 = Estrada Vitória (S4v do mesmo plano): via cerimonial de pedra clara dentro da montanha, salas do portão e entulho
// (terrain_victory.gdshaderinc).
// 20 = Ruínas de Alph (J3): arenito, areia que escorre e friso de letras (terrain_alph.gdshaderinc).
// 22 = Ginásio de Goldenrod (J5): galeria de lojas, piso encerado e néon (terrain_goldenrod.gdshaderinc).
// 24 = Ginásio de Ecruteak (J7): teatro abandonado, chão falso e luz das velas (terrain_ecruteak.gdshaderinc).
// 25 = Ginásio de Cianwood (J8): dojo na rocha, leitos que enchem e a represa (terrain_cianwood.gdshaderinc).
// 21 = Ginásio de Azalea (J4): estufa de vidro quebrado, seda e luz do telhado (terrain_azalea.gdshaderinc).
// 23 = Torre Queimada (J6): tábua carbonizada, cinza, poças, piso que cede e porão de laje (terrain_burned.gdshaderinc).
// 28 = Ginásio de Mahogany (J11): a casa de inverno do Pryce, poças em volta dos fogareiros (terrain_mahogany.gdshaderinc).
// 29 = Ginásio de Blackthorn (J12): templo da Toca dos Dragões, com bacias de lava e água que trocam (terrain_blackthorn.gdshaderinc).
// 32 = Monte Prateado (J15): neve que se solta e descobre a rocha, gruta de prata e bordas sobre as nuvens (terrain_silver.gdshaderinc).
// 26 = Ginásio de Olivine (J9): sala da lanterna do farol, janelas e mar de noite (terrain_olivine.gdshaderinc).
// 31 = Ilhas Redemoinho (J14): o fundo de sete grutas marinhas, redemoinhos e raios que alagam (terrain_whirl.gdshaderinc).
// 30 = Torre Sino (J13): cascalho penteado, tacos com tapete, laje vidrada, telhado e copas de bordo (terrain_bell.gdshaderinc).
// 27 = Lago da Fúria (J10): margem de capim e lodo, bancos de areia, cais e a água com nível (terrain_rage.gdshaderinc).
// 18 = Torre Sprout (J1 do plano 2026-12-24-johto): assoalho de cedro, tatames, rombos e parede de papel
// (terrain_sprout.gdshaderinc).
// 19 = Ginásio de Violet (J2 do mesmo plano): terraços de madeira clara, o céu com a cidade lá embaixo e o banco de nuvens
// (terrain_violet.gdshaderinc). A sombra das nuvens passa por eles.
uniform int ground_style = 0;
uniform vec3 f_moss[5];
uniform vec3 f_litter[4];
uniform float f_dapple = 0.0;
uniform float f_shade = 1.0;
uniform float wall_moss = 0.5;
uniform vec3 water_tint = vec3(1.0);

const int FLOOR = 0;
const int WALL = 1;
const int LIQUID = 2;
const int ART = 16; // pixels de arte por tile
const int FACE_H = 9; // altura da cara do muro (6 no web): mais volume

const vec3 G_COOL[5] = vec3[5](vec3(0.173, 0.361, 0.180), vec3(0.204, 0.412, 0.184), vec3(0.243, 0.478, 0.224), vec3(0.282, 0.529, 0.247), vec3(0.353, 0.604, 0.298));
const vec3 G_WARM[5] = vec3[5](vec3(0.227, 0.388, 0.161), vec3(0.271, 0.447, 0.184), vec3(0.322, 0.510, 0.212), vec3(0.388, 0.573, 0.239), vec3(0.478, 0.651, 0.282));
const vec3 DIRT[5] = vec3[5](vec3(0.361, 0.282, 0.176), vec3(0.420, 0.337, 0.220), vec3(0.490, 0.404, 0.259), vec3(0.541, 0.455, 0.314), vec3(0.612, 0.533, 0.384));
const vec3 FLOWER[3] = vec3[3](vec3(0.957, 0.839, 0.361), vec3(0.953, 0.604, 0.753), vec3(0.933, 0.949, 1.000));
const vec3 WTOP[3] = vec3[3](vec3(0.365, 0.431, 0.286), vec3(0.404, 0.478, 0.314), vec3(0.337, 0.396, 0.267));
const vec3 MOSS[3] = vec3[3](vec3(0.333, 0.478, 0.263), vec3(0.373, 0.525, 0.290), vec3(0.420, 0.569, 0.322));
const vec3 WFACE[2] = vec3[2](vec3(0.243, 0.286, 0.204), vec3(0.212, 0.247, 0.176));
const vec3 SPECK = vec3(0.184, 0.373, 0.169);
const vec3 GLIGHT = vec3(0.373, 0.616, 0.314);
const vec3 WLIGHT = vec3(0.533, 0.627, 0.431);
const vec3 WEDGE = vec3(0.149, 0.188, 0.122);
const vec3 WDARK = vec3(0.137, 0.165, 0.114);
const vec3 FACE_LIGHT = vec3(0.310, 0.357, 0.259);
const vec3 FRINGE = vec3(0.435, 0.639, 0.337);
const vec3 FRINGE_DARK = vec3(0.298, 0.478, 0.227);
const vec3 SHORE = vec3(0.169, 0.357, 0.165);
const vec3 FOAM = vec3(0.702, 0.871, 0.980);
const vec3 SHALLOW = vec3(0.494, 0.722, 0.894);
const vec3 LIQ = vec3(0.231, 0.498, 0.776);
const vec3 DEEP = vec3(0.173, 0.392, 0.651);
const vec3 DEEPER = vec3(0.153, 0.353, 0.600);
const vec3 WATER[4] = vec3[4](vec3(0.153, 0.353, 0.600), vec3(0.173, 0.392, 0.651), vec3(0.231, 0.498, 0.776), vec3(0.494, 0.722, 0.894));
const vec3 GLINT = vec3(0.957, 0.984, 1.000);
const vec3 CLOUD_SHADE = vec3(0.82, 0.86, 0.95);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

bool outside(ivec2 q) {
	return q.x <= 0 || q.y <= 0 || q.x >= map_size.x || q.y >= map_size.y;
}

// Módulo sem sinal (o % do GLSL com negativo não é definido): t − size·floor(t / size).
ivec2 wrap_tile(ivec2 t) {
	return t - map_size * ivec2(floor(vec2(t) / vec2(map_size)));
}

int kind_at(ivec2 t) {
	if (wrap) {
		return int(texelFetch(map_tex, wrap_tile(t), 0).r * 255.0 + 0.5);
	}
	ivec2 q = t - map_origin;
	if (outside(q)) {
		return WALL;
	}
	return int(texelFetch(map_tex, q, 0).r * 255.0 + 0.5);
}

bool tree_at(ivec2 t) {
	if (wrap) {
		return texelFetch(map_tex, wrap_tile(t), 0).g > 0.5;
	}
	ivec2 q = t - map_origin;
	if (outside(q)) {
		return false;
	}
	return texelFetch(map_tex, q, 0).g > 0.5;
}

int floor_div(int a, int b) {
	return int(floor(float(a) / float(b)));
}

// Terra: o campo contínuo do web (fbm(gx/96, gy/96, seed+303) > 0,64 com tremor de hash) e o
// claro inicial (9 tiles), aqui com borda irregular.
bool is_dirt(ivec2 ap) {
	float v = sc_fbm(vec2(ap) / 96.0, 304) + (sc_hash(ap >> 1, 10) - 0.5) * 0.05;
	if (v > 0.64) {
		return true;
	}
	float r = length(vec2(ap) + 0.5) / float(ART);
	float edge = (sc_fbm(vec2(ap) / 18.0, 77) - 0.5) * 2.6;
	return r < 8.6 + edge;
}

vec3 grass(ivec2 ap, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	float tone = sc_fbm(p / 150.0, 21) * 3.4 + 0.25 + (b - 0.5) * 0.9 + (sc_hash(ap, 12) - 0.5) * 0.45;
	// Folhas de capim: traços verticais de 3 px, ponta clara e pé escuro.
	int off = int(sc_hash(ivec2(ap.x, 7), 31) * 4.0);
	int cy = floor_div(ap.y + off, 4);
	int r = ap.y + off - cy * 4;
	if (sc_hash(ivec2(ap.x, cy), 32) < 0.3) {
		if (r == 0) {
			tone += 1.2 + sc_gust(p * SC_PX, t) * 1.6; // a rajada clareia as pontas
		} else if (r == 1) {
			tone += 0.6;
		} else if (r == 3) {
			tone -= 0.8;
		}
	}
	int i = clamp(int(floor(tone)), 0, 4);
	bool warm = sc_fbm(p / 260.0 + vec2(40.0), 23) + (b - 0.5) * 0.12 > 0.58;
	return warm ? G_WARM[i] : G_COOL[i];
}

vec3 dirt(ivec2 ap) {
	float tone = sc_fbm(vec2(ap) / 40.0, 41) * 1.8 + 1.3 + (sc_bayer(ap) - 0.5) * 0.7 + (sc_hash(ap >> 1, 44) - 0.5) * 0.9 + (sc_hash(ap, 42) - 0.5) * 0.7;
	float r = sc_hash(ap, 13);
	if (r < 0.06) {
		tone = 0.0;
	} else if (r > 0.988) {
		tone = 4.0;
	}
	// Pedrinhas de 2 px com sombra embaixo.
	ivec2 cell = ap >> 2;
	if (sc_hash(cell, 43) < 0.05) {
		ivec2 l = ap - cell * 4;
		if (l.y == 1 && l.x >= 1 && l.x <= 2) {
			tone = 4.0;
		} else if (l.y == 2 && l.x >= 1 && l.x <= 2) {
			tone = 0.0;
		}
	}
	return DIRT[clamp(int(floor(tone)), 0, 4)];
}

// Detalhes por tile do web (matojo, flor, pedrinha): só em tile de chão fora do claro.
vec3 details(ivec2 tile, ivec2 lp, bool on_dirt, vec3 col) {
	float d = sc_hash(tile, 14);
	int dx = 3 + int(sc_hash(tile, 15) * 10.0);
	int dy = 4 + int(sc_hash(tile, 16) * 9.0);
	ivec2 q = lp - ivec2(dx, dy);
	if (on_dirt) {
		if (d < 0.22 && q.x >= 0 && q.x <= 1 && q.y >= 0 && q.y <= 1) {
			return q.y == 0 ? GLIGHT : SPECK;
		}
		return col;
	}
	if (d < 0.18) {
		if (q == ivec2(0, 0) || q == ivec2(-1, -1) || q == ivec2(1, -1) || q == ivec2(0, -2)) {
			return GLIGHT;
		}
		if (q == ivec2(0, 1)) {
			return SPECK;
		}
	} else if (d < 0.26) {
		vec3 f = FLOWER[int(sc_hash(tile, 17) * 3.0) % 3];
		if (q == ivec2(0, -1) || q == ivec2(-1, 0) || q == ivec2(1, 0) || q == ivec2(0, 1)) {
			return f;
		}
		if (q == ivec2(0, 0)) {
			return GLIGHT;
		}
	} else if (d < 0.32) {
		if (q.x >= 0 && q.x <= 1 && q.y >= 0 && q.y <= 1) {
			return q.y == 0 ? GLIGHT : SPECK;
		}
	}
	return col;
}

// Sombra das árvores: elipse pontilhada deslocada para baixo-direita (sol de cima-esquerda).
float tree_shadow(ivec2 ap, ivec2 tile) {
	float s = 0.0;
	float b = sc_bayer(ap);
	for (int dy = -1; dy <= 1; dy++) {
		for (int dx = -2; dx <= 1; dx++) {
			ivec2 tt = tile + ivec2(dx, dy);
			if (!tree_at(tt)) {
				continue;
			}
			vec2 c = vec2(tt * ART) + vec2(13.0, 15.0); // pé da árvore (tile·16 + (8, 14)) + deslocamento do sol
			if (veil.z > 0.0 && distance(c * SC_PX, veil.xy) <= veil.z) {
				continue;
			}
			vec2 d = (vec2(ap) + 0.5 - c) / vec2(15.5, 6.0);
			float e = dot(d, d);
			if (e < 1.0 - b * 0.3) {
				s = max(s, e < 0.3 ? 1.0 : 0.72);
			}
		}
	}
	return s;
}

// Sombra dos muros ao norte e a oeste (caem para baixo e para a direita).
float wall_shadow(ivec2 ap, ivec2 tile, ivec2 lp) {
	float b = sc_bayer(ap) * 2.0;
	if (kind_at(tile + ivec2(0, -1)) == WALL && float(lp.y) < 6.0 - b) {
		return 1.0;
	}
	if (kind_at(tile + ivec2(-1, 0)) == WALL && float(lp.x) < 4.0 - b) {
		return 1.0;
	}
	if (kind_at(tile + ivec2(-1, -1)) == WALL && float(lp.x + lp.y) < 5.0 - b) {
		return 1.0;
	}
	return 0.0;
}

vec3 ground(ivec2 ap, ivec2 tile, ivec2 lp, int kind, float t) {
	bool on_dirt = is_dirt(ap);
	bool above_dirt = is_dirt(ap - ivec2(0, 1));
	vec3 col;
	if (on_dirt) {
		col = above_dirt ? dirt(ap) : SPECK; // lábio escuro em cima
	} else {
		col = grass(ap, t);
		if (above_dirt && sc_hash(ap, 13) < 0.5) {
			col = GLIGHT; // a grama invade a terra por baixo
		}
	}
	bool clearing = length(vec2(tile)) < 9.0;
	if (kind == FLOOR && !clearing) {
		col = details(tile, lp, on_dirt, col);
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL) {
		// Contato sob o muro, como no web.
		if (lp.y == 0) {
			col = WDARK;
		} else if (lp.y == 1 && ((lp.x + tile.y) & 1) == 0) {
			col = SPECK;
		}
	}
	float s = max(tree_shadow(ap, tile), wall_shadow(ap, tile, lp) * 0.8);
	return col * mix(vec3(1.0), SC_SHADE * 0.86, s * 0.85);
}

// Chão de mata (ground_style 1). Mesmo contato com o muro e as mesmas sombras de árvore e de muro do chão de sempre.
vec3 forest_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	bool on_dirt = is_dirt(ap);
	vec3 col;
	if (on_dirt) {
		// Terra escura de trilha, pontilhada entre os dois tons mais escuros das folhas.
		float d = sc_fbm(p / 30.0, 231) + (b - 0.5) * 0.5 + (sc_hash(ap, 232) - 0.5) * 0.3;
		col = d > 0.55 ? f_litter[1] * 0.8 : f_litter[0];
	} else {
		// Musgo: tom pelo campo grande, pontilhado e grão fino; tufinhos claros de 1 px.
		float tone = sc_fbm(p / 70.0, 221) * 3.6 + (b - 0.5) * 0.9 + (sc_hash(ap, 222) - 0.5) * 0.5;
		if (sc_hash(ap, 233) < 0.05) {
			tone += 1.3;
		}
		col = f_moss[clamp(int(floor(tone)), 0, 4)];
	}
	// Folhas caídas: montinhos de 3 × 2 px, mais densos onde o campo de folhas sobe; lado claro em cima.
	float field = sc_fbm(p / 34.0 + vec2(13.0, 7.0), 223);
	ivec2 c3 = ivec2(floor_div(ap.x, 3), floor_div(ap.y, 2));
	ivec2 l = ap - c3 * ivec2(3, 2);
	float density = smoothstep(0.42, 0.78, field) * 0.5 + 0.05;
	if (sc_hash(c3, 224) < density) {
		int k = int(sc_hash(c3, 225) * 3.0);
		if (l.y == 0 && l.x < 2) {
			col = f_litter[k + 1];
		} else if (l.y == 1 && l.x > 0) {
			col = f_litter[k];
		}
	}
	// Gravetos: risco diagonal de 4 px em ~1 de cada 9 tiles.
	if (sc_hash(tile, 226) < 0.11) {
		ivec2 q = lp - ivec2(3 + int(sc_hash(tile, 227) * 8.0), 4 + int(sc_hash(tile, 228) * 8.0));
		bool down = sc_hash(tile, 229) < 0.5;
		if (q.x >= 0 && q.x < 5 && q.y == (down ? q.x / 2 : -q.x / 2)) {
			col = f_litter[0] * 0.75;
		}
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL) {
		if (lp.y == 0) {
			col = WDARK;
		} else if (lp.y == 1 && ((lp.x + tile.y) & 1) == 0) {
			col = f_moss[0];
		}
	}
	// Sombra das copas grandes (luz filtrada): manchas lentas presas ao mundo, em 3 degraus pontilhados.
	float canopy = sc_fbm(p / 180.0 + vec2(5.0, 11.0), 234);
	float dim = canopy + (b - 0.5) * 0.16 > 0.55 ? 0.82 : (canopy + (b - 0.5) * 0.16 > 0.42 ? 0.92 : 1.0);
	col *= dim;
	float s = max(tree_shadow(ap, tile), wall_shadow(ap, tile, lp) * 0.8);
	col *= mix(vec3(1.0), SC_SHADE * 0.86 * f_shade, s * 0.9);
	// Manchas de sol pelas frestas: só onde a copa abre (dim = 1) e fora da sombra das árvores; balançam com o vento.
	if (f_dapple > 0.0 && s < 0.5 && dim > 0.99) {
		vec2 sway = vec2(sin(t * 0.35) * 0.35, t * 0.04);
		float fleck = sc_fbm(p / 22.0 + sway, 235) + (b - 0.5) * 0.14;
		if (fleck > 1.0 - f_dapple) {
			col = col * 1.55 + vec3(0.07, 0.06, 0.0);
		} else if (fleck > 0.97 - f_dapple && b < 0.5) {
			col = col * 1.25 + vec3(0.03, 0.025, 0.0);
		}
	}
	return col;
}


// Chão de pedra (ground_style 2, Pewter). Lajes de rocha em células irregulares (Voronoi em px de arte), juntas escuras com
// poeira, cascalho em montinhos de 2 px, rachaduras finas e manchas de terra batida no campo de terra de sempre.
// Mesmo contato com o muro e as mesmas sombras de árvore e de muro do chão de sempre.
vec3 rock_ground(ivec2 ap, ivec2 tile, ivec2 lp) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	// Lajes: a célula mais perto entre os vizinhos de uma grade de 10 px com o ponto sorteado; borda = 2ª distância perto.
	vec2 g = floor(p / 10.0);
	float d1 = 99.0;
	float d2 = 99.0;
	vec2 best = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = g + vec2(float(x), float(y));
			vec2 pt = c * 10.0 + vec2(sc_hash(ivec2(c), 241), sc_hash(ivec2(c), 242)) * 10.0;
			float d = distance(p, pt);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				best = c;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float slab = sc_hash(ivec2(best), 243);
	float tone = 1.2 + slab * 2.2 + sc_fbm(p / 60.0, 244) * 1.2 + (b - 0.5) * 0.7 + (sc_hash(ap, 245) - 0.5) * 0.5;
	// Luz de cima-esquerda na laje: o lado de cima de cada laje um tom mais claro.
	vec2 to_c = p - (best * 10.0 + vec2(sc_hash(ivec2(best), 241), sc_hash(ivec2(best), 242)) * 10.0);
	if (to_c.y < -2.5 && d2 - d1 > 1.5) {
		tone += 0.6;
	}
	vec3 col = f_moss[clamp(int(floor(tone)), 0, 4)];
	float edge = d2 - d1;
	if (edge < 1.0) {
		col = f_litter[0]; // junta funda
	} else if (edge < 2.0 && b < 0.6) {
		col = f_litter[1]; // borda gasta da laje
	}
	// Terra batida (o mesmo campo de terra do chão de sempre): cascalho miúdo no lugar da laje.
	if (is_dirt(ap) && edge > 1.0) {
		float gv = sc_hash(ap >> 1, 246);
		col = gv < 0.45 ? f_litter[1] : (gv < 0.85 ? f_litter[2] : f_moss[1]);
	}
	// Cascalho: montinhos de 2 × 2 px com o ponto claro em cima.
	ivec2 c3 = ap >> 2;
	ivec2 l = ap - c3 * 4;
	if (sc_hash(c3, 247) < 0.06 && l.x < 2 && l.y < 2) {
		col = l.y == 0 ? f_litter[3] : f_litter[1];
	}
	// Rachadura fina: um risco em zigue-zague em ~1 de cada 7 tiles.
	if (sc_hash(tile, 248) < 0.14) {
		ivec2 q = lp - ivec2(2 + int(sc_hash(tile, 249) * 6.0), 3 + int(sc_hash(tile, 250) * 6.0));
		if (q.x >= 0 && q.x < 9 && q.y == ((q.x / 2) & 1) + (q.x / 4)) {
			col = f_litter[0];
		}
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL) {
		if (lp.y == 0) {
			col = WDARK;
		} else if (lp.y == 1 && ((lp.x + tile.y) & 1) == 0) {
			col = f_litter[0];
		}
	}
	float s = max(tree_shadow(ap, tile), wall_shadow(ap, tile, lp) * 0.8);
	return col * mix(vec3(1.0), SC_SHADE * 0.86 * f_shade, s * 0.85);
}

// Piso do ginásio aquático (ground_style 3, Cerulean). Lajotas de 8 px de arte (duas por tile), rejunte, bisel; uma faixa
// de azulejo azul a cada 16 lajotas (cruzamento branco); manchas de piso molhado (o mesmo campo de terra do chão de
// sempre) com o reflexo trêmulo das claraboias. Mesmo contato com o muro e as mesmas sombras do chão de sempre.
vec3 pool_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	ivec2 cell = ivec2(floor_div(ap.x, 8), floor_div(ap.y, 8));
	ivec2 l = ap - cell * 8;
	float tone = 1.5 + sc_hash(cell, 261) * 1.6 + sc_fbm(p / 110.0, 262) * 1.3 + (b - 0.5) * 0.5;
	int i = clamp(int(floor(tone)), 0, 4);
	vec3 col = f_moss[i];
	int mx = cell.x - 16 * floor_div(cell.x, 16);
	int my = cell.y - 16 * floor_div(cell.y, 16);
	if (mx == 0 && my == 0) {
		col = f_litter[3];
	} else if (mx == 0 || my == 0) {
		col = mix(col, ((cell.x + cell.y) & 1) == 0 ? f_litter[1] : f_litter[2], 0.6);
	}
	if (l.x == 0 || l.y == 0) {
		col = f_litter[0];
	} else if (l.x == 1 || l.y == 1) {
		col = mix(col, vec3(1.0), 0.14);
	} else if (l.x == 7 || l.y == 7) {
		col = mix(col, f_litter[0], 0.3);
	}
	// Piso molhado: mais escuro, com o reflexo das claraboias (retângulos claros que tremem) e brilhos.
	bool wet = is_dirt(ap) && length(vec2(tile)) >= 9.0;
	if (wet) {
		col *= vec3(0.8, 0.88, 0.96);
		float wob = sin(p.y * 0.21 + t * 1.3) * 1.5;
		vec2 q = vec2(p.x + wob, p.y);
		vec2 c = floor(q / vec2(64.0, 88.0));
		vec2 lq = abs(q - c * vec2(64.0, 88.0) - vec2(32.0, 44.0)) / vec2(8.0, 20.0);
		float m = max(lq.x, lq.y);
		if (sc_hash(ivec2(c), 263) > 0.4 && m < 1.0 && (1.0 - m) > b * 0.7) {
			col = mix(col, vec3(0.92, 0.97, 1.0), 0.32);
		}
		if (((ap.x & 3) == 1) && ((ap.y & 3) == 2) && sin(t * 2.0 + sc_hash(ap >> 2, 264) * 60.0) > 0.98) {
			col = vec3(0.95, 0.99, 1.0);
		}
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL) {
		if (lp.y == 0) {
			col = WDARK;
		} else if (lp.y == 1 && ((lp.x + tile.y) & 1) == 0) {
			col = f_litter[0];
		}
	}
	float s = max(tree_shadow(ap, tile), wall_shadow(ap, tile, lp) * 0.8);
	return col * mix(vec3(1.0), SC_SHADE * 0.86 * f_shade, s * 0.85);
}

// Parede de azulejo (ground_style 3): a pedra do muro vira azulejo de 4 px de arte (a luz e as sombras do desenho do
// muro ficam, pela luminância), branco-azulado em cima e azul na cara.
vec3 tile_wall(vec3 col, ivec2 ap, ivec2 tile, ivec2 lp) {
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	bool face = kind_at(tile + ivec2(0, 1)) != WALL && lp.y >= ART - FACE_H;
	ivec2 c = ivec2(floor_div(ap.x, 4), floor_div(ap.y, 4));
	ivec2 l = ap - c * 4;
	vec3 base = face ? (((c.x + c.y) & 1) == 0 ? f_litter[1] : f_litter[2]) : mix(f_moss[1], f_moss[3], sc_hash(c, 265));
	vec3 outc = base * (0.62 + lum * 0.9);
	if (l.x == 0 || l.y == 0) {
		outc = mix(outc, f_litter[0], 0.5);
	}
	return outc;
}

// Faixa de segurança: listras diagonais de 3 px, amarelo e preto.
vec3 hazard(ivec2 ap) {
	return (((ap.x + ap.y) / 3) & 1) == 0 ? f_litter[1] : f_litter[2];
}

// Grelha do piso elétrico: o campo de terra de sempre no centro do tile, fora do claro inicial.
bool is_grate(ivec2 tile) {
	return length(vec2(tile)) >= 9.0 && is_dirt(tile * ART + ivec2(8, 8));
}

// Piso do ginásio elétrico (ground_style 4, Vermilion). Uma chapa de aço por tile (16 px de arte) com junta, bisel e
// rebites nos cantos; padrão xadrez (tread: traços diagonais desencontrados com luz e sombra); no campo de terra de sempre,
// grelha com o vão escuro e uma borda de faixa de segurança (por tile); faixas de segurança a cada 20 tiles; trechos retos
// de cabo; LEDs nas juntas que piscam cada um no seu ritmo.
vec3 steel_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	float tone = 1.4 + sc_hash(tile, 281) * 1.2 + sc_fbm(p / 120.0, 282) * 1.2 + (b - 0.5) * 0.5;
	int i = clamp(int(floor(tone)), 0, 4);
	vec3 col = f_moss[i];
	// Tread: traços de 3 px em células de 6 px, "/" e "\" alternados.
	ivec2 c6 = ivec2(floor_div(ap.x, 6), floor_div(ap.y, 6));
	ivec2 q = ap - c6 * 6;
	bool slash = ((c6.x + c6.y) & 1) == 0;
	int u = slash ? q.x + q.y - 4 : q.x - q.y;
	if (q.x >= 1 && q.x <= 4 && q.y >= 1 && q.y <= 4) {
		if (u == 0) {
			col = f_moss[min(4, i + 1)];
		} else if (u == (slash ? 1 : -1)) {
			col = f_moss[max(0, i - 1)];
		}
	}
	// Grelha no campo de terra (decidida por tile, no centro dele): barras de 1 px a cada 3 px sobre o vão escuro; a borda
	// do tile que encosta em chapa ganha a faixa de segurança.
	bool grate = is_grate(tile);
	if (grate) {
		bool edge = (lp.y < 2 && !is_grate(tile + ivec2(0, -1))) || (lp.y > ART - 3 && !is_grate(tile + ivec2(0, 1)))
				|| (lp.x < 2 && !is_grate(tile + ivec2(-1, 0))) || (lp.x > ART - 3 && !is_grate(tile + ivec2(1, 0)));
		if (edge) {
			col = hazard(ap);
		} else {
			int gx = ap.x - 3 * floor_div(ap.x, 3);
			int gy = ap.y - 3 * floor_div(ap.y, 3);
			col = (gx == 0 || gy == 0) ? f_moss[2] : f_litter[0] * 0.55;
			if (gx == 0 && gy != 0) {
				col = f_moss[1];
			}
			// Brilho amarelado lá embaixo (máquinas), lento.
			if (gx != 0 && gy != 0 && sc_fbm(p / 40.0 + vec2(t * 0.05, 0.0), 283) > 0.62) {
				col = mix(col, f_litter[3], 0.22);
			}
		}
	} else {
		// Junta, bisel e rebites da chapa.
		if (lp.x == 0 || lp.y == 0) {
			col = f_litter[0];
		} else if (lp.x == 1 || lp.y == 1) {
			col = mix(col, f_moss[4], 0.45);
		} else if (lp.x == ART - 1 || lp.y == ART - 1) {
			col = mix(col, f_litter[0], 0.4);
		}
		ivec2 r = ivec2(lp.x < 8 ? lp.x - 3 : lp.x - 12, lp.y < 8 ? lp.y - 3 : lp.y - 12);
		if (r == ivec2(0, 0)) {
			col = f_moss[4];
		} else if (r == ivec2(1, 1) || r == ivec2(0, 1)) {
			col = f_litter[0];
		}
		// Chapa pintada de amarelo (painel de manutenção), rara, gasta nas bordas.
		if (sc_hash(tile, 284) < 0.035 && lp.x > 1 && lp.y > 1 && lp.x < ART - 1 && lp.y < ART - 1 && sc_hash(ap, 285) > 0.12) {
			col = mix(f_litter[1], f_litter[3], step(0.8, sc_hash(ap >> 1, 286))) * (0.82 + 0.18 * b);
		}
	}
	// Faixas de segurança: uma linha e uma coluna de tiles a cada 20, listra no meio do tile.
	int my = tile.y - 20 * floor_div(tile.y, 20);
	int mx = tile.x - 20 * floor_div(tile.x, 20);
	if ((my == 0 && lp.y >= 5 && lp.y <= 10) || (mx == 0 && lp.x >= 5 && lp.x <= 10)) {
		col = hazard(ap);
	}
	// Cabos: trechos retos no meio dos tiles (horizontais e verticais), pretos com o brilho em cima; capa amarela às vezes.
	bool run_h = sc_hash(ivec2(floor_div(tile.x, 5), tile.y), 287) < 0.06 && (lp.y == 7 || lp.y == 8);
	bool run_v = sc_hash(ivec2(tile.x, floor_div(tile.y, 5)), 288) < 0.05 && (lp.x == 7 || lp.x == 8);
	if (run_h || run_v) {
		bool lit = run_h ? lp.y == 7 : lp.x == 7;
		col = lit ? vec3(0.2, 0.2, 0.22) : vec3(0.06, 0.06, 0.07);
		if (sc_hash(tile, 289) < 0.15) {
			col = lit ? f_litter[3] : f_litter[1] * 0.8;
		}
	}
	// LEDs nas juntas: 2 × 2 px no canto da chapa, vermelho, âmbar ou verde, piscando.
	if (!grate && lp.x <= 1 && lp.y <= 1 && sc_hash(tile, 290) < 0.12) {
		float k = sc_hash(tile, 291);
		vec3 led = k < 0.45 ? vec3(1.0, 0.25, 0.18) : (k < 0.8 ? vec3(1.0, 0.72, 0.15) : vec3(0.35, 1.0, 0.45));
		float on = step(0.5, fract(t * (0.6 + k * 1.4) + sc_hash(tile, 292)));
		col = mix(led * 0.28, led, on);
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL) {
		if (lp.y == 0) {
			col = WDARK;
		} else if (lp.y == 1 && ((lp.x + tile.y) & 1) == 0) {
			col = f_litter[0];
		}
	}
	float s = max(tree_shadow(ap, tile), wall_shadow(ap, tile, lp) * 0.8);
	return col * mix(vec3(1.0), SC_SHADE * 0.86 * f_shade, s * 0.85);
}

// Jardim de Celadon (ground_style 5): gramado de musgo aparado com listras do corte, cascalho rastelado no campo de terra,
// pedras de pisar, pétalas caídas e a sombra das vigas da estufa.
vec3 garden_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	vec3 col;
	if (is_dirt(ap)) {
		float tone = 1.0 + sc_fbm(p / 70.0, 601) * 1.3 + (sc_hash(ap, 602) - 0.5) * 0.8 + (b - 0.5) * 0.4;
		col = f_litter[clamp(int(floor(tone)), 0, 2)];
		float v = p.y + 2.2 * sin(p.x * 0.055) + 1.2 * sin(p.x * 0.017 + 1.3);
		float m = v - 4.0 * floor(v / 4.0);
		if (m < 1.0) {
			col = mix(f_litter[0] * 0.9, col, 0.2);
		} else if (m < 2.0) {
			col = mix(col, f_litter[2] * 1.03, 0.55);
		}
		// Beira do cascalho: fiada de pedrinhas onde encosta no gramado.
		if (!is_dirt(ap + ivec2(0, -3)) || !is_dirt(ap + ivec2(0, 3)) || !is_dirt(ap + ivec2(-3, 0)) || !is_dirt(ap + ivec2(3, 0))) {
			ivec2 c2 = ivec2(floor_div(ap.x, 2), floor_div(ap.y, 2));
			float ph = sc_hash(c2, 603);
			col = ph < 0.35 ? f_litter[0] * 0.7 : (ph < 0.75 ? f_litter[0] : f_litter[1]);
		}
	} else {
		float tone = 1.1 + sc_fbm(p / 130.0, 604) * 2.4 + (b - 0.5) * 0.7 + (sc_hash(ap, 605) - 0.5) * 0.35;
		// Listras do corte: faixas diagonais de 3 tiles, uma mais clara que a outra.
		if ((floor_div(ap.x + ap.y, 48) & 1) == 0) {
			tone += 0.55;
		}
		col = f_moss[clamp(int(floor(tone)), 0, 4)];
		if (sc_hash(ap, 606) < 0.05) {
			col = f_moss[clamp(int(floor(tone)) + 1, 0, 4)];
		}
		// Trevinhos e florzinhas brancas raras.
		if (sc_hash(ap, 607) < 0.0025) {
			col = vec3(0.96, 0.95, 0.9);
		}
	}
	// Pedras de pisar soltas no gramado (uma por tile sorteado), sombra embaixo.
	if (sc_hash(tile, 608) < 0.05) {
		vec2 c = vec2(tile * ART) + vec2(5.0 + sc_hash(tile, 609) * 6.0, 6.0 + sc_hash(tile, 610) * 4.0);
		vec2 q = p + 0.5 - c;
		float e = (q.x / 5.5) * (q.x / 5.5) + (q.y / 3.8) * (q.y / 3.8);
		if (e < 1.0) {
			col = q.y < -1.0 && q.x < 1.5 ? f_litter[2] : (e > 0.65 ? f_litter[0] * 0.8 : f_litter[1] * 0.85);
		} else if (e < 1.4 && q.y > 0.0) {
			col *= 0.75;
		}
	}
	// Pétalas de cerejeira caídas, em montinhos.
	if (sc_fbm(p / 40.0 + vec2(t * 0.01, 0.0), 611) > 0.6 && sc_hash(ap, 612) < 0.05) {
		col = sc_hash(ap, 613) < 0.5 ? f_litter[3] : mix(f_litter[3], vec3(1.0), 0.5);
	}
	// Vigas da estufa: sombra fina em grade inclinada.
	vec2 g = p / 64.0 + vec2(p.y / 256.0, 0.0);
	vec2 fg = fract(g);
	if (fg.x < 0.03 || fg.y < 0.03) {
		col *= 0.9;
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL && lp.y == 0) {
		col = f_moss[0] * 0.6;
	}
	float s = max(tree_shadow(ap, tile), wall_shadow(ap, tile, lp) * 0.8);
	return col * mix(vec3(1.0), SC_SHADE * 0.86 * f_shade, s * 0.85);
}

// Cerca-viva podada (ground_style 5): topo plano de folhas miúdas com luz, cara de folhagem mais escura, pé sombreado.
vec3 hedge_wall(vec3 col, ivec2 ap, ivec2 tile, ivec2 lp) {
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	bool face = kind_at(tile + ivec2(0, 1)) != WALL && lp.y >= ART - FACE_H;
	float leaf = sc_fbm(vec2(ap) / 3.0, 621) + (sc_bayer(ap) - 0.5) * 0.35;
	vec3 outc;
	if (face) {
		int fy = lp.y - (ART - FACE_H);
		outc = leaf > 0.55 ? f_moss[1] * 0.85 : f_moss[0] * 0.8;
		if (fy >= FACE_H - 2) {
			outc = f_moss[0] * 0.5;
		}
		if (fy == 0) {
			outc = f_moss[3];
		}
	} else {
		outc = leaf > 0.62 ? f_moss[4] : (leaf > 0.42 ? f_moss[3] : f_moss[2]);
		outc *= 0.72 + lum * 0.6;
		if (sc_hash(ap, 622) < 0.012) {
			outc = mix(f_litter[3], vec3(1.0), 0.3); // florzinha na sebe
		}
	}
	return outc;
}

// Parede de aço (ground_style 4): chapas de 8 px com rebites no topo (a luz do desenho do muro fica, pela luminância) e
// a cara escura com a faixa de perigo no pé.
vec3 steel_wall(vec3 col, ivec2 ap, ivec2 tile, ivec2 lp) {
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	bool face = kind_at(tile + ivec2(0, 1)) != WALL && lp.y >= ART - FACE_H;
	vec3 outc;
	if (face) {
		int fy = lp.y - (ART - FACE_H);
		outc = f_moss[1] * (0.7 + lum * 0.8);
		if ((ap.x & 7) == 0) {
			outc = f_litter[0];
		}
		if (fy >= FACE_H - 4 && fy < FACE_H - 1) {
			outc = hazard(ap);
		}
	} else {
		ivec2 c = ivec2(floor_div(ap.x, 8), floor_div(ap.y, 8));
		ivec2 l = ap - c * 8;
		outc = mix(f_moss[2], f_moss[3], sc_hash(c, 293)) * (0.66 + lum * 0.85);
		if (l.x == 0 || l.y == 0) {
			outc = f_litter[0];
		} else if (l == ivec2(2, 2) || l == ivec2(6, 2) || l == ivec2(2, 6) || l == ivec2(6, 6)) {
			outc = f_moss[4];
		}
	}
	return outc;
}


// Fuchsia (ground_style 6): terra de pântano com lama seca rachada, folhas mortas e as passarelas de tábua no campo de terra.
vec3 swamp_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	vec3 col;
	if (is_dirt(ap)) {
		// Tábuas de 5 px de arte de altura, emendas desencontradas, frestas escuras e pregos.
		int row = floor_div(ap.y, 5);
		int ly = ap.y - row * 5;
		int sh = int(sc_hash(ivec2(row, 7), 641) * 23.0);
		int cx = floor_div(ap.x + sh, 23);
		int lx = ap.x + sh - cx * 23;
		ivec2 cell = ivec2(cx, row);
		float tone = sc_hash(cell, 642) * 2.2 + (b - 0.5) * 0.35 + sc_fbm(p / 9.0, 643) * 0.6;
		col = f_litter[clamp(int(floor(tone)), 0, 2)];
		// Veio da madeira.
		if (sin(p.x * 0.55 + sc_hash(cell, 644) * 9.0 + float(ly) * 1.7) > 0.86) {
			col *= 0.86;
		}
		if (ly == 4) {
			col = f_litter[0] * 0.45; // fresta entre as tábuas
		} else if (ly == 0) {
			col = mix(col, f_litter[2] * 1.12, 0.5);
		}
		if (lx == 0) {
			col = f_litter[0] * 0.55; // emenda
		} else if ((lx == 2 || lx == 20) && ly == 2) {
			col = vec3(0.55, 0.53, 0.6); // prego
		}
		// Beira da passarela: lama subindo nas tábuas.
		if (!is_dirt(ap + ivec2(0, -3)) || !is_dirt(ap + ivec2(0, 3)) || !is_dirt(ap + ivec2(-3, 0)) || !is_dirt(ap + ivec2(3, 0))) {
			col = mix(col, f_moss[0], 0.55 + 0.3 * step(0.5, sc_hash(ap >> 1, 645)));
		}
	} else {
		float tone = 1.2 + sc_fbm(p / 90.0, 646) * 2.4 + (b - 0.5) * 0.7 + (sc_hash(ap, 647) - 0.5) * 0.4;
		col = f_moss[clamp(int(floor(tone)), 0, 4)];
		// Lama seca rachada: placas de ~9 px com a borda escura.
		vec2 q = p / 9.0 + vec2(sc_noise(p / 13.0, 648), sc_noise(p / 13.0 + 7.0, 649)) * 0.7;
		vec2 fq = fract(q);
		float edge = min(min(fq.x, 1.0 - fq.x), min(fq.y, 1.0 - fq.y));
		if (edge < 0.05 && sc_fbm(p / 40.0, 650) > 0.56) {
			col = f_moss[0] * 0.72;
		}
		// Folhas mortas em montinhos.
		if (sc_fbm(p / 34.0, 651) > 0.62 && sc_hash(ap, 652) < 0.07) {
			col = sc_hash(ap, 653) < 0.5 ? vec3(0.36, 0.25, 0.22) : vec3(0.48, 0.33, 0.27);
		}
	}
	// Sem manchas de lodo soltas no chão (2026-12-11): pareciam veneno e não faziam nada. O veneno do mapa é só o pântano
	// (water()); as manchas roxas que restam são o musgo (SceneryDeco MOSS), que deixa lento.
	if (kind_at(tile + ivec2(0, -1)) == WALL && lp.y == 0) {
		col = f_moss[0] * 0.5;
	}
	float s = wall_shadow(ap, tile, lp) * 0.85;
	return col * mix(vec3(1.0), SC_SHADE * 0.8 * f_shade, s * 0.85);
}

// Paliçada de Fuchsia (ground_style 6): a cara de tábuas verticais de madeira queimada (couro de jacaré) e o alto de telhas
// cinza em fiadas, com a luz do desenho do muro (pela luminância).
vec3 palisade_wall(vec3 col, ivec2 ap, ivec2 tile, ivec2 lp) {
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	bool face = kind_at(tile + ivec2(0, 1)) != WALL && lp.y >= ART - FACE_H;
	vec3 outc;
	if (face) {
		int fy = lp.y - (ART - FACE_H);
		int cx = floor_div(ap.x, 3);
		int lx = ap.x - cx * 3;
		float h = sc_hash(ivec2(cx, tile.y), 661);
		outc = mix(vec3(0.09, 0.07, 0.08), vec3(0.17, 0.13, 0.12), h);
		if (sc_hash(ap, 662) < 0.18) {
			outc *= 0.6; // escamas do carvão
		}
		if (lx == 0) {
			outc = vec3(0.04, 0.03, 0.04);
		} else if (lx == 1 && sc_hash(ap >> 1, 663) < 0.3) {
			outc = vec3(0.26, 0.2, 0.18);
		}
		if (fy == 0) {
			outc = vec3(0.32, 0.32, 0.36); // beiral
		} else if (fy == 1) {
			outc = vec3(0.12, 0.12, 0.15);
		}
	} else {
		// Telhas em fiadas de 4 px: curva clara em cima, sombra embaixo.
		int row = floor_div(ap.y, 4);
		int ly = ap.y - row * 4;
		int sh = (row & 1) * 2;
		int cx = floor_div(ap.x + sh, 4);
		int lx = ap.x + sh - cx * 4;
		vec3 g = mix(vec3(0.27, 0.27, 0.31), vec3(0.36, 0.36, 0.41), sc_hash(ivec2(cx, row), 664));
		outc = g * (0.7 + lum * 0.7);
		if (ly == 3) {
			outc = vec3(0.12, 0.12, 0.15);
		} else if (ly == 0 && lx > 0 && lx < 3) {
			outc = g * 1.35;
		} else if (lx == 3) {
			outc *= 0.75;
		}
	}
	return outc;
}

// Cidade de Saffron (ground_style 7): asfalto (agregado, piche, faixas, faixa de pedestres, bueiros, poças com letreiros) e,
// no campo de terra, a calçada de lajes com o meio-fio; a sarjeta escurece o asfalto colado na calçada.
vec3 city_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	vec3 col;
	// A calçada é feita de lajes inteiras (8 px de arte): o campo de terra é lido no meio de cada laje, então a beira fica
	// em degraus limpos de laje, com o meio-fio por laje.
	ivec2 cell = ivec2(floor_div(ap.x, 8), floor_div(ap.y, 8));
	ivec2 l = ap - cell * 8;
	bool walk = is_dirt(cell * 8 + ivec2(4));
	bool rim_n = l.y == 0 && is_dirt((cell + ivec2(0, -1)) * 8 + ivec2(4)) != walk;
	bool rim_s = l.y == 7 && is_dirt((cell + ivec2(0, 1)) * 8 + ivec2(4)) != walk;
	bool rim_w = l.x == 0 && is_dirt((cell + ivec2(-1, 0)) * 8 + ivec2(4)) != walk;
	bool rim_e = l.x == 7 && is_dirt((cell + ivec2(1, 0)) * 8 + ivec2(4)) != walk;
	if (walk) {
		// Lajes com a junta escura, o bisel claro em cima e manchas.
		float tone = sc_hash(cell, 701) + (b - 0.5) * 0.25 + (sc_fbm(p / 40.0, 702) - 0.5) * 0.5;
		col = tone > 0.55 ? f_litter[2] : f_litter[1];
		if (l.x == 0 || l.y == 0) {
			col = f_litter[0];
		} else if (l.y == 1) {
			col = mix(col, f_litter[2] * 1.1, 0.45);
		}
		if (sc_fbm(p / 14.0, 704) > 0.74) {
			col *= 0.88;
		}
		// Meio-fio: a beira clara em volta e a face escura do lado de baixo (2 px).
		bool low_s = l.y >= 6 && is_dirt((cell + ivec2(0, 1)) * 8 + ivec2(4)) != walk;
		if (low_s) {
			col = l.y == 7 ? f_litter[0] * 0.55 : f_litter[0] * 0.85;
		} else if (rim_n || rim_w || rim_e) {
			col = f_litter[2] * 1.15;
		}
	} else {
		float tone = 1.6 + (sc_fbm(p / 60.0, 705) - 0.5) * 1.8 + (b - 0.5) * 0.5;
		float ag = sc_hash(ap, 706);
		if (ag < 0.08) {
			tone += 1.2;
		} else if (ag > 0.94) {
			tone -= 0.9;
		}
		col = f_moss[clamp(int(floor(tone)), 0, 4)];
		// Remendos de piche.
		if (abs(sc_fbm(p / 22.0, 707) - 0.5) < 0.012 && sc_fbm(p / 50.0, 708) > 0.55) {
			col = f_moss[0] * 0.6;
		}
		// Ruas a cada 24 tiles: a faixa do meio tracejada e, perto do cruzamento, a faixa de pedestres.
		ivec2 sp = ap - 384 * ivec2(floor(p / 384.0));
		int cx = sp.x - 192;
		int cy = sp.y - 192;
		bool paint = false;
		if (abs(cy) <= 1 && abs(cx) > 40 && (sp.x & 15) < 9) {
			paint = true;
		}
		if (abs(cx) <= 1 && abs(cy) > 40 && (sp.y & 15) < 9) {
			paint = true;
		}
		if (abs(cx) >= 26 && abs(cx) < 38 && abs(cy) < 22 && (ap.y & 3) < 2) {
			paint = true;
		}
		if (abs(cy) >= 26 && abs(cy) < 38 && abs(cx) < 22 && (ap.x & 3) < 2) {
			paint = true;
		}
		if (paint && sc_hash(ap, 714) > 0.12) {
			col = mix(f_litter[3], col, 0.12 + 0.2 * step(0.8, sc_fbm(p / 9.0, 715)));
		}
		// Bueiro: tampa redonda de ferro com a grade, um por bloco de 6 × 6 tiles (sorteado).
		ivec2 blk = ivec2(floor_div(ap.x, 96), floor_div(ap.y, 96));
		if (sc_hash(blk, 709) < 0.35) {
			vec2 mc = vec2(blk * 96) + vec2(20.0 + sc_hash(blk, 710) * 56.0, 20.0 + sc_hash(blk, 711) * 56.0);
			float md = length(p + 0.5 - mc);
			if (md < 6.0) {
				col = md > 5.0 ? f_moss[0] * 0.45 : ((((ap.x + ap.y) & 1) == 0 && md < 4.2) ? f_moss[4] * 0.9 : f_moss[1]);
			}
		}
		// Poças: escuras e lisas, com o reflexo dos letreiros (traços verticais rosa e ciano que tremem).
		float wet = sc_fbm(p / 34.0, 712);
		if (wet > 0.71) {
			col = mix(col, f_moss[0] * 0.8, 0.6);
			float stripe = sc_hash(ivec2(ap.x >> 1, floor_div(ap.y, 40)), 713);
			float flick = sin(t * 1.5 + float(ap.y) * 0.6 + stripe * 30.0);
			if (stripe < 0.1 && flick > -0.2) {
				col = mix(col, vec3(1.0, 0.45, 0.78), 0.5);
			} else if (stripe > 0.93 && flick > 0.0) {
				col = mix(col, vec3(0.35, 0.85, 1.0), 0.45);
			}
			if (wet < 0.722) {
				col = f_moss[0] * 0.55;
			}
		}
		// Sarjeta.
		if (rim_n || rim_s || rim_w || rim_e) {
			col = f_moss[0] * 0.5;
		}
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL && lp.y == 0) {
		col = f_moss[0] * 0.5;
	}
	float s = wall_shadow(ap, tile, lp) * 0.85;
	return col * mix(vec3(1.0), SC_SHADE * 0.8 * f_shade, s * 0.85);
}

// Prédios de Saffron (ground_style 7): a fachada de concreto com a cornija e as janelas acesas (amarelo e rosa, algumas
// apagadas) e o telhado de piche com cascalho, a mureta clara na borda e caixas de ar.
vec3 building_wall(vec3 col, ivec2 ap, ivec2 tile, ivec2 lp) {
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	bool face = kind_at(tile + ivec2(0, 1)) != WALL && lp.y >= ART - FACE_H;
	vec3 wallc = mix(vec3(0.31, 0.28, 0.37), vec3(0.41, 0.37, 0.46), sc_hash(ivec2(tile.x >> 1, tile.y), 721));
	vec3 outc;
	if (face) {
		int fy = lp.y - (ART - FACE_H);
		int wx = ap.x & 3;
		outc = wallc;
		if (fy == 0) {
			outc = wallc * 1.35;
		} else if (fy == 1) {
			outc = wallc * 0.55;
		} else if (fy >= 3 && fy <= 5 && wx >= 1) {
			float h = sc_hash(ivec2(ap.x >> 2, tile.y), 722);
			outc = h < 0.45 ? vec3(1.0, 0.84, 0.5) : (h < 0.62 ? vec3(1.0, 0.56, 0.84) : vec3(0.11, 0.11, 0.18));
			if (wx == 3 || fy == 5) {
				outc *= 0.78;
			}
		} else if (fy == 6) {
			outc = wallc * 1.15;
		} else if (fy >= 7) {
			outc = wallc * 0.62;
		}
	} else {
		bool n = kind_at(tile + ivec2(0, -1)) == WALL;
		bool w = kind_at(tile + ivec2(-1, 0)) == WALL;
		bool e = kind_at(tile + ivec2(1, 0)) == WALL;
		vec3 roof = mix(vec3(0.2, 0.19, 0.24), vec3(0.27, 0.25, 0.31), step(0.5, sc_hash(ap, 723)));
		outc = roof * (0.85 + lum * 0.4);
		if ((!n && lp.y <= 1) || (!w && lp.x <= 1) || (!e && lp.x >= ART - 2)) {
			outc = vec3(0.52, 0.48, 0.56); // mureta
		} else if ((!n && lp.y == 2) || (!w && lp.x == 2)) {
			outc = roof * 0.6;
		}
		// Caixa de ar: um a cada tantos tiles, com a hélice.
		if (sc_hash(tile, 724) < 0.18 && lp.x >= 5 && lp.x <= 10 && lp.y >= 4 && lp.y <= 9) {
			vec2 q = vec2(lp) - vec2(7.5, 6.0);
			outc = lp.y == 9 ? vec3(0.15, 0.14, 0.18) : (length(q) < 2.2 ? vec3(0.25, 0.25, 0.3) : vec3(0.6, 0.6, 0.66));
		}
	}
	return outc;
}

// Ilha vulcânica de Cinnabar (ground_style 8): cinza e lapili com pedra-pomes e fendas acesas; no campo de terra, o derrame
// de lava resfriada (cordas onduladas vítreas com rachas que pulsam); o pé do muro com cinza escura.
vec3 volcano_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	vec3 col;
	if (is_dirt(ap)) {
		// Pahoehoe: cordas que ondulam no sentido do derrame (curvas de ruído), crista clara e vale escuro.
		float flow = sc_fbm(p / 60.0, 801) * 6.0;
		float amp = 0.35 + 0.65 * sc_fbm(p / 30.0, 815);
		float rope = sin(p.y * 0.4 + sin(p.x * 0.07 + flow) * 4.0 + flow * 2.0) * amp;
		col = rope > 0.45 ? mix(f_litter[0], f_moss[2], 0.4) : (rope > -0.25 ? f_litter[0] * 1.2 : f_litter[0] * 0.8);
		// Brilho vítreo.
		if (rope > 0.85 && sc_hash(ap, 802) < 0.35) {
			col = mix(col, vec3(0.42, 0.38, 0.5), 0.6);
		}
		// Rachas com magma por baixo: acendem e apagam devagar, cada uma na sua fase.
		float cr = abs(sc_fbm(p / 11.0, 803) - 0.5);
		if (cr < 0.022) {
			float ph = sc_fbm(p / 50.0, 804) * 12.0;
			float hot = 0.5 + 0.5 * sin(t * 0.9 + ph);
			col = mix(f_litter[1], f_litter[2], hot * step(0.012, 0.022 - cr) * 0.9);
			col = mix(f_litter[0], col, 0.35 + 0.65 * hot);
		}
		// Beira levantada do derrame.
		if (!is_dirt(ap + ivec2(0, -2)) || !is_dirt(ap + ivec2(-2, 0)) || !is_dirt(ap + ivec2(2, 0))) {
			col = mix(f_litter[0], f_moss[3], 0.5);
		} else if (!is_dirt(ap + ivec2(0, 2))) {
			col = f_litter[0] * 0.45;
		}
	} else {
		float tone = 1.2 + sc_fbm(p / 80.0, 805) * 2.4 + (b - 0.5) * 0.7 + (sc_hash(ap, 806) - 0.5) * 0.5;
		col = f_moss[clamp(int(floor(tone)), 0, 4)];
		// Lapili: grãos escuros soltos e pedra-pomes clara.
		float g = sc_hash(ap, 807);
		if (g < 0.06) {
			col = f_moss[0] * 0.7;
		} else if (g > 0.985) {
			col = f_litter[3];
		}
		// Dunas de cinza clara levadas pelo vento.
		float dn = sc_fbm(vec2(p.x / 40.0 + p.y / 90.0, p.y / 18.0), 808);
		if (dn > 0.66) {
			col = mix(col, f_litter[3], dn > 0.7 ? 0.5 : 0.25);
		}
		// Fendas finas que soltam brilho.
		float fs = abs(sc_fbm(p / 26.0, 809) - 0.5);
		if (fs < 0.008 && sc_fbm(p / 70.0, 810) > 0.55) {
			col = mix(f_moss[0] * 0.5, f_litter[1], 0.5 + 0.5 * sin(t * 1.3 + p.x * 0.05));
		}
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL && lp.y == 0) {
		col = f_moss[0] * 0.5;
	}
	float s = wall_shadow(ap, tile, lp) * 0.85;
	return col * mix(vec3(1.0), SC_SHADE * 0.8 * f_shade, s * 0.85);
}

// Penhasco vulcânico de Cinnabar (ground_style 8): a cara de colunas de basalto (3 px) com fendas acesas e o alto de rocha
// escura coberto de cinza, com a luz do desenho do muro (pela luminância).
vec3 volcano_wall(vec3 col, ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	bool face = kind_at(tile + ivec2(0, 1)) != WALL && lp.y >= ART - FACE_H;
	vec3 outc;
	if (face) {
		int fy = lp.y - (ART - FACE_H);
		int cx = floor_div(ap.x, 3);
		int lx = ap.x - cx * 3;
		float h = sc_hash(ivec2(cx, tile.y), 811);
		outc = mix(vec3(0.09, 0.075, 0.08), vec3(0.19, 0.16, 0.16), h);
		if (lx == 0) {
			outc = vec3(0.04, 0.03, 0.035);
		} else if (lx == 1) {
			outc *= 1.25;
		}
		// Fenda acesa que desce pela cara.
		if (sc_hash(ivec2(cx, tile.y), 812) < 0.08 && lx == 1) {
			outc = mix(f_litter[1], f_litter[2], 0.5 + 0.5 * sin(t * 1.2 + float(cx)));
		}
		if (fy == 0) {
			outc = vec3(0.3, 0.27, 0.26);
		}
	} else {
		vec3 rock = mix(vec3(0.13, 0.11, 0.11), vec3(0.2, 0.17, 0.16), sc_hash(ap >> 1, 813));
		outc = rock * (0.7 + lum * 0.8);
		float ashk = sc_fbm(vec2(ap) / 9.0, 814) + (sc_bayer(ap) - 0.5) * 0.15;
		if (ashk > 0.55) {
			outc = mix(outc, f_litter[3] * 0.85, ashk > 0.62 ? 0.7 : 0.4);
		}
	}
	return outc;
}

// Canteiro de Viridian (ground_style 9): terra batida, sulcos de pneu, cascalho e poças; a cava em bancadas no campo de terra.
vec3 quarry_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	vec3 col;
	if (is_dirt(ap)) {
		// Bancadas: degraus de nível (curvas do ruído); a beira de cima clara, o talude logo abaixo escuro.
		float lvl = sc_fbm(p / 150.0, 901) * 9.0;
		float here = floor(lvl);
		float up = floor(sc_fbm((p - vec2(0.0, 2.0)) / 150.0, 901) * 9.0);
		float up2 = floor(sc_fbm((p - vec2(0.0, 5.0)) / 150.0, 901) * 9.0);
		float tone = 0.6 + mod(here, 2.0) * 0.8 + (b - 0.5) * 0.6 + (sc_hash(ap >> 1, 902) - 0.5) * 0.6;
		col = f_moss[clamp(int(floor(tone)), 0, 4)];
		if (up != here) {
			col = up > here ? f_moss[0] * 0.55 : f_moss[4];
		} else if (up2 != here && up2 > here) {
			col = mix(f_moss[0], f_moss[1], 0.5) * 0.8; // talude
		}
		float g = sc_hash(ap, 903);
		if (g < 0.03) {
			col = mix(col, f_litter[0], 0.6);
		} else if (g > 0.985) {
			col = mix(col, f_litter[1], 0.6);
		}
	} else {
		float tone = 1.0 + sc_fbm(p / 70.0, 904) * 2.4 + (b - 0.5) * 0.7 + (sc_hash(ap, 905) - 0.5) * 0.5;
		col = f_moss[clamp(int(floor(tone)), 0, 4)];
		// Sulcos dos pneus: trilhas duplas que serpenteiam, com as garras atravessadas.
		float v = p.y + sin(p.x / 47.0) * 18.0 + sc_fbm(p / 120.0, 906) * 30.0;
		float m = mod(v, 110.0);
		if ((m > 2.0 && m < 6.0) || (m > 13.0 && m < 17.0)) {
			col = f_moss[0] * 0.8;
			if (mod(p.x + floor(v / 110.0) * 3.0, 4.0) < 1.0) {
				col = f_moss[2];
			}
		} else if ((m > 1.0 && m < 2.0) || (m > 6.0 && m < 7.0) || (m > 12.0 && m < 13.0) || (m > 17.0 && m < 18.0)) {
			col = f_moss[3]; // a terra empurrada pela borda do sulco
		}
		float g = sc_hash(ap >> 1, 907);
		if (g < 0.012) {
			col = mix(col, f_litter[0], 0.55);
		} else if (g > 0.994) {
			col = mix(col, f_litter[1], 0.55);
		}
		// Poças de lama com o brilho do céu de poeira.
		float pd = sc_fbm(p / 26.0, 908);
		if (pd > 0.72) {
			// Lama: beira mais clara e úmida, o meio escuro e liso com o céu de poeira refletido em riscos que tremem.
			col = pd > 0.74 ? f_litter[3] * 0.55 : mix(f_moss[3], f_litter[3], 0.5);
			if (pd > 0.75 && abs(sin(p.y * 0.5 + sin(t * 1.2 + p.x * 0.1) * 1.5)) > 0.97) {
				col = mix(col, vec3(0.55, 0.5, 0.45), 0.45);
			}
		}
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL && lp.y == 0) {
		col = f_moss[0] * 0.5;
	}
	float s = wall_shadow(ap, tile, lp) * 0.85;
	return col * mix(vec3(1.0), SC_SHADE * 0.8 * f_shade, s * 0.85);
}

// Corte da pedreira de Viridian (ground_style 9): estratos deitados na cara (tons de terra, ocre e cinza) com os furos da
// perfuratriz descendo; o alto de terra escura com a cerca laranja de obra na beira.
vec3 quarry_wall(vec3 col, ivec2 ap, ivec2 tile, ivec2 lp) {
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	bool face = kind_at(tile + ivec2(0, 1)) != WALL && lp.y >= ART - FACE_H;
	bool n = kind_at(tile + ivec2(0, -1)) == WALL;
	vec3 outc;
	if (face) {
		int fy = lp.y - (ART - FACE_H);
		float band = floor((float(fy) + sc_hash(ivec2(ap.x >> 3, tile.y), 911) * 2.0) / 2.0);
		vec3 strata[3] = vec3[3](vec3(0.2, 0.15, 0.11), vec3(0.36, 0.27, 0.16), vec3(0.3, 0.29, 0.28));
		outc = strata[int(mod(band, 3.0))];
		if (mod(float(ap.x), 7.0) < 1.0) {
			outc *= 0.6; // furo da perfuratriz
		} else if (mod(float(ap.x), 7.0) < 2.0) {
			outc *= 1.18;
		}
		if (fy == 0) {
			outc = vec3(0.42, 0.33, 0.22);
		}
	} else {
		outc = mix(f_moss[1], f_moss[2], sc_hash(ap >> 1, 912)) * (0.7 + lum * 0.7);
		if (!n && lp.y >= 2 && lp.y <= 3) {
			outc = mod(float(ap.x), 4.0) < 2.0 ? f_litter[2] : f_litter[2] * 0.6; // cerca laranja
			if (mod(float(ap.x), 12.0) < 1.0) {
				outc = vec3(0.25, 0.2, 0.15); // estaca
			}
		}
	}
	return outc;
}

// Caverna do Monte Lua (ground_style 10, fatia K6): rocha lisa de escorrimento em f_moss (5 tons) com veios em curvas de
// nível (a pedra que a água moldou), cascalho, lascas de cristal (f_litter[2]) que piscam e pó de pedra da lua (f_litter[3])
// que cintila devagar; no campo de terra, areia fina de caverna (f_litter[1]) com marcas de ondulação. A escuridão (ar
// `dark`) cobre tudo longe das luzes, então o detalhe é para perto do jogador e dos cristais.
vec3 cave_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	float lvl = sc_fbm(p / 70.0, 1001) * 7.0 + sc_fbm(p / 23.0, 1002) * 0.8;
	float tone = 1.2 + fract(lvl) * 1.6 + sc_fbm(p / 160.0, 1003) * 1.3 + (b - 0.5) * 0.6;
	vec3 col = f_moss[clamp(int(floor(tone)), 0, 4)];
	// Veio: a linha de cada curva de nível, escura embaixo e com a luz fria em cima.
	float fl = fract(lvl);
	if (fl < 0.05) {
		col = f_moss[0];
	} else if (fl > 0.95 && b < 0.7) {
		col = mix(f_moss[4], f_litter[1], 0.35);
	}
	if (is_dirt(ap)) {
		// Areia fina com ondulação (riscos claros e escuros que seguem a corrente antiga).
		float rip = sin(p.y * 0.55 + sc_fbm(p / 30.0, 1004) * 9.0);
		col = mix(f_moss[2], f_litter[1], 0.32 + 0.12 * (b - 0.5) + sc_fbm(p / 50.0, 1008) * 0.2);
		if (rip > 0.94 && sc_hash(ap >> 1, 1009) < 0.75) {
			col = mix(col, f_litter[3], 0.22);
		} else if (rip < -0.95) {
			col = mix(col, f_moss[1], 0.6);
		}
	}
	// Cascalho: montinhos de 2 px com a luz fria em cima.
	ivec2 c3 = ap >> 2;
	ivec2 l = ap - c3 * 4;
	if (sc_hash(c3, 1005) < 0.05 && l.x < 2 && l.y < 2) {
		col = l.y == 0 ? f_moss[4] : f_litter[0];
	}
	// Lascas de cristal: 1 px que pisca forte, e o pó da pedra da lua, que acende e apaga devagar.
	ivec2 c5 = ivec2(floor_div(ap.x, 5), floor_div(ap.y, 5));
	float h5 = sc_hash(c5, 1006);
	if (h5 < 0.035 && ap == c5 * 5 + ivec2(2, 2)) {
		float tw = sin(t * 3.1 + h5 * 300.0);
		col = mix(f_litter[1], f_litter[2], step(0.3, tw));
		if (tw > 0.9) {
			col = vec3(0.92, 0.98, 1.0);
		}
	} else if (h5 > 0.985 && (ap == c5 * 5 + ivec2(1, 3) || ap == c5 * 5 + ivec2(3, 1))) {
		col = mix(col, f_litter[3], 0.45 + 0.4 * sin(t * 0.9 + h5 * 90.0));
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL) {
		if (lp.y == 0) {
			col = f_litter[0];
		} else if (lp.y <= 2 && ((lp.x + lp.y + tile.x) & 1) == 0) {
			col = f_moss[0]; // o pé da parede molhado
		}
	}
	float s = wall_shadow(ap, tile, lp) * 0.9;
	return col * mix(vec3(1.0), SC_SHADE * 0.75 * f_shade, s * 0.85);
}

// Parede da caverna (ground_style 10): no alto, rocha em calombos arredondados (a luz fria em cima de cada um); na cara,
// estalactites que descem em pontas e veios de cristal (f_litter[2]) que pulsam devagar.
vec3 cave_wall(vec3 col, ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	bool face = kind_at(tile + ivec2(0, 1)) != WALL && lp.y >= ART - FACE_H;
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	vec3 outc;
	if (face) {
		int fy = lp.y - (ART - FACE_H);
		float n = sc_fbm(vec2(p.x / 6.0, 3.0), 1011);
		// Ponta da estalactite: cada coluna de 3 px desce até uma altura sorteada.
		int col3 = floor_div(ap.x, 3);
		int tip = 3 + int(sc_hash(ivec2(col3, tile.y), 1012) * 6.0);
		outc = mix(f_moss[1], f_moss[2], step(0.5, n + (b - 0.5) * 0.3));
		if (ap.x - col3 * 3 == 0) {
			outc = f_moss[3]; // a luz na beira da ponta
		}
		if (fy > tip) {
			outc = f_moss[0] * 0.8; // o vão escuro entre as pontas
		}
		if (fy == 0) {
			outc = f_moss[4];
		}
	} else {
		// Calombos de 6 px: o claro em cima-esquerda, o escuro embaixo-direita.
		ivec2 c6 = ivec2(floor_div(ap.x + (tile.y & 1) * 3, 6), floor_div(ap.y, 6));
		vec2 q = p - vec2(c6 * 6) - vec2(float((tile.y & 1) * -3), 0.0) - vec2(3.0);
		float r = length(q);
		outc = f_moss[2];
		if (r > 3.2) {
			outc = f_moss[0];
		} else if (q.x + q.y < -2.0) {
			outc = f_moss[3];
		} else if (q.x + q.y > 2.5) {
			outc = f_moss[1];
		}
	}
	// Veio de cristal: uma linha fina e torta que atravessa a parede e pulsa.
	float v = abs(sc_fbm(p / 18.0, 1013) - 0.5);
	if (v < 0.018) {
		float pulse = 0.55 + 0.45 * sin(t * 1.3 + sc_hash(tile, 1014) * 6.0);
		outc = mix(f_litter[1], f_litter[2], pulse);
	}
	return outc;
}

// Esconderijo Rocket (ground_style 11, fatia K6): chapas de 2 × 2 tiles de aço escuro em f_moss (5 tons) com bisel e painel
// recortado; frestas de luz vermelha (f_litter[1]) nas juntas a cada 4 tiles, pulsando devagar; esteiras rolantes (faixas de
// 2 tiles) com as ripas andando e caixas passando, trilhos de aço e setas brancas pintadas (f_litter[2]) no rumo delas; no
// campo de terra, tapete de borracha antiderrapante com pinos redondos.
bool rk_belt(int ty) {
	int band = floor_div(ty, 18);
	return ty - band * 18 <= 1 && sc_hash(ivec2(band, 7), 1101) < 0.75;
}

vec3 hideout_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	ivec2 pl = ivec2(floor_div(tile.x, 2), floor_div(tile.y, 2));
	ivec2 q = ap - pl * 32; // posição dentro da chapa de 32 px de arte
	float tone = 1.3 + sc_hash(pl, 1102) * 1.1 + sc_fbm(p / 140.0, 1103) * 0.9 + (b - 0.5) * 0.45;
	vec3 col = f_moss[clamp(int(floor(tone)), 0, 4)];
	if (is_dirt(ap)) {
		// Tapete de borracha: pinos de 2 px numa grade de 4, com o brilho em cima.
		col = mix(f_moss[0], f_moss[1], 0.5 + 0.3 * (b - 0.5));
		ivec2 s4 = ap - 4 * (ap >> 2);
		if (s4.x >= 1 && s4.x <= 2 && s4.y >= 1 && s4.y <= 2) {
			col = s4.y == 1 ? f_moss[3] : f_moss[2];
		}
	} else {
		// Chapa: bisel claro em cima-esquerda, sombra embaixo-direita, um painel recortado no meio com 4 parafusos.
		if (q.x == 0 || q.y == 0) {
			col = f_litter[0];
		} else if (q.x == 1 || q.y == 1) {
			col = f_moss[4];
		} else if (q.x == 31 || q.y == 31) {
			col = f_moss[0];
		}
		ivec2 r = q - ivec2(8, 8);
		if (r.x >= 0 && r.y >= 0 && r.x < 16 && r.y < 16) {
			if (r.x == 0 || r.y == 0) {
				col = f_moss[0];
			} else if (r.x == 15 || r.y == 15) {
				col = f_moss[3];
			} else {
				col = mix(col, f_moss[0], 0.25);
				// Ranhuras do painel.
				if ((r.y & 3) == 2 && r.x > 2 && r.x < 13) {
					col = f_moss[0];
				}
			}
			if ((r.x == 2 || r.x == 13) && (r.y == 2 || r.y == 13)) {
				col = f_litter[3];
			}
		}
		// Desgaste: risco claro raro.
		if (sc_hash(ap >> 1, 1104) > 0.992) {
			col = f_moss[4];
		}
	}
	// Frestas de luz vermelha: as juntas a cada 6 tiles acendem por baixo (pulso lento, em onda pelo corredor), em trechos.
	int mx = tile.x - 6 * floor_div(tile.x, 6);
	int my = tile.y - 6 * floor_div(tile.y, 6);
	bool run_x = mx == 0 && lp.x == 0 && sc_hash(ivec2(floor_div(tile.x, 6), floor_div(tile.y, 3)), 1108) < 0.6;
	bool run_y = my == 0 && lp.y == 0 && sc_hash(ivec2(floor_div(tile.x, 3), floor_div(tile.y, 6)), 1109) < 0.6;
	if (run_x || run_y) {
		float wave = 0.5 + 0.5 * sin(t * 2.0 - float(tile.x + tile.y) * 0.35);
		col = mix(f_litter[1] * 0.3, f_litter[1] * 0.95, wave);
	}
	// Esteiras rolantes (faixas de 2 tiles) com trilhos, ripas andando e caixas passando.
	if (rk_belt(tile.y)) {
		int by = tile.y - 18 * floor_div(tile.y, 18);
		int yy = by * ART + lp.y; // 0..31 na faixa
		float dir = sc_hash(ivec2(floor_div(tile.y, 18), 3), 1105) < 0.5 ? 1.0 : -1.0;
		float run = p.x - dir * t * 24.0;
		if (yy <= 2 || yy >= 29) {
			col = yy == 1 || yy == 30 ? f_litter[3] * 1.45 : (yy == 0 || yy == 31 ? f_litter[0] : f_litter[3] * 0.8); // trilho de aço
			if (mod(p.x, 8.0) < 1.0 && (yy == 1 || yy == 30)) {
				col = f_litter[0]; // rolete
			}
		} else {
			col = mix(f_moss[0], f_moss[1], 0.55);
			if (mod(run, 6.0) < 1.0) {
				col = f_moss[3]; // ripa da esteira
			}
			// Seta pintada na lona, andando com ela.
			float ax = mod(run, 64.0) - 40.0;
			float ay = abs(float(yy) - 15.5);
			float u = dir > 0.0 ? ax : -ax;
			if (ay <= 5.0 && u >= ay * 0.9 - 1.0 && u <= ay * 0.9 + 2.0) {
				col = f_litter[2] * 0.8;
			}
			// Caixa passando: um bloco de 12 × 14 px a cada ~70 px da esteira.
			float cell = floor(run / 70.0);
			float cx = mod(run, 70.0);
			if (sc_hash(ivec2(int(cell), floor_div(tile.y, 18)), 1106) < 0.55 && cx > 20.0 && cx < 32.0 && yy > 8 && yy < 23) {
				vec3 box = vec3(0.44, 0.33, 0.22);
				col = (yy == 9 || cx < 21.0) ? box * 1.3 : (yy == 22 || cx > 31.0 ? box * 0.6 : box);
				if (yy == 15 && cx > 22.0 && cx < 30.0) {
					col = f_litter[1]; // fita vermelha da caixa
				}
			}
		}
	} else if (rk_belt(tile.y - 2)) {
		// Faixa de passagem pintada ao lado da esteira: duas linhas brancas gastas e, a cada 8 tiles, a seta grande no rumo dela.
		int band = floor_div(tile.y - 2, 18);
		float dir = sc_hash(ivec2(band, 3), 1105) < 0.5 ? 1.0 : -1.0;
		if ((lp.y == 1 || lp.y == 14) && sc_hash(ap >> 1, 1107) > 0.2) {
			col = mix(col, f_litter[2], 0.7);
		}
		int ax = ap.x - 128 * floor_div(ap.x, 128);
		int ay = lp.y - 8;
		int u = dir > 0.0 ? ax - 56 : 71 - ax;
		if (abs(ay) <= 4 && u >= abs(ay) * 2 && u <= abs(ay) * 2 + 4 && sc_hash(ap, 1107) > 0.15) {
			col = f_litter[2] * (0.78 + 0.22 * b);
		}
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL && lp.y <= 1) {
		col = f_litter[0];
	}
	float s = wall_shadow(ap, tile, lp) * 0.9;
	return col * mix(vec3(1.0), SC_SHADE * 0.8 * f_shade, s * 0.85);
}

// Antepara do Esconderijo (ground_style 11): a cara de aço escuro com nervuras verticais, a faixa de luz vermelha no pé e,
// em 1 de cada 6 trechos, o painel com o R vermelho; no alto, a passarela de grade com o corrimão.
vec3 hideout_wall(vec3 col, ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	bool face = kind_at(tile + ivec2(0, 1)) != WALL && lp.y >= ART - FACE_H;
	vec3 outc;
	if (face) {
		int fy = lp.y - (ART - FACE_H);
		outc = (ap.x & 3) == 0 ? f_moss[3] : ((ap.x & 3) == 3 ? f_moss[0] : f_moss[1]);
		if (fy == 0) {
			outc = f_moss[4];
		} else if (fy >= FACE_H - 2) {
			float pulse = 0.6 + 0.4 * sin(t * 2.4 + float(tile.x) * 0.5);
			outc = f_litter[1] * pulse; // faixa de luz vermelha no pé
		}
		// Painel com o R: um tile a cada trecho sorteado.
		if (sc_hash(ivec2(floor_div(tile.x, 3), tile.y), 1111) < 0.18 && (tile.x - 3 * floor_div(tile.x, 3)) == 1 && fy >= 1 && fy <= FACE_H - 3) {
			ivec2 r = ivec2(lp.x - 4, fy - 1);
			outc = f_litter[2] * 0.85;
			// R de 7 × 6 px: haste, barriga e perna.
			bool stem = r.x == 1 || r.x == 2;
			bool top = (r.y == 0 || r.y == 3) && r.x >= 1 && r.x <= 5;
			bool belly = r.x == 6 && r.y >= 1 && r.y <= 2;
			bool leg = r.y >= 4 && r.x == r.y + 1;
			if (r.x >= 0 && r.x < 8 && r.y >= 0 && r.y < 6 && (stem || top || belly || leg)) {
				outc = f_litter[1];
			}
		}
	} else {
		// Passarela de grade: barras de 1 px a cada 3 px sobre o vão escuro, e o corrimão na beira.
		int gx = ap.x - 3 * floor_div(ap.x, 3);
		int gy = ap.y - 3 * floor_div(ap.y, 3);
		outc = (gx == 0 || gy == 0) ? f_moss[2] : f_litter[0];
		bool n = kind_at(tile + ivec2(0, -1)) == WALL;
		if (!n && lp.y <= 2) {
			outc = lp.y == 1 ? f_litter[3] * 1.2 : f_moss[0];
		}
	}
	return outc;
}

// Torre Pokémon (ground_style 12, fatia K6): terra de cemitério roxo-acinzentada em f_moss (5 tons) com capim seco sem cor,
// lajes de sepultura rasas em fileiras (a cruz gravada em algumas) e pétalas roxas caídas (f_litter[3]); no campo de terra,
// o caminho de lajotas gastas da Torre (f_litter[1..2]) com as frestas escuras.
vec3 tower_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	float tone = 1.1 + sc_fbm(p / 90.0, 1201) * 2.2 + (b - 0.5) * 0.7 + (sc_hash(ap, 1202) - 0.5) * 0.5;
	vec3 col = f_moss[clamp(int(floor(tone)), 0, 4)];
	if (is_dirt(ap)) {
		// Caminho de terra pisada (mais escura) com pedras de pisar arredondadas, uma por célula de 14 × 11 px, gastas no
		// meio e com a borda de baixo escura.
		col = mix(f_litter[0], f_moss[1], 0.55 + 0.25 * (b - 0.5));
		ivec2 cc = ivec2(floor_div(ap.x, 14), floor_div(ap.y, 11));
		float h = sc_hash(cc, 1203);
		vec2 sc = vec2(cc) * vec2(14.0, 11.0) + vec2(7.0 + (h - 0.5) * 4.0, 5.5 + (sc_hash(cc, 1209) - 0.5) * 3.0);
		vec2 q = (p + 0.5 - sc) / vec2(5.5, 4.0);
		float r = dot(q, q);
		if (h < 0.8 && r < 1.0) {
			col = mix(f_litter[1], f_litter[2], step(0.5, h + (b - 0.5) * 0.4));
			if (q.y > 0.55) {
				col = f_litter[0]; // a borda de baixo, na sombra
			} else if (q.y < -0.5 && r > 0.45) {
				col = mix(f_litter[2], vec3(0.72, 0.7, 0.78), 0.35);
			}
			if (h > 0.7 && abs(q.x - q.y * 0.6) < 0.08) {
				col = f_litter[0]; // pedra trincada
			}
		}
	} else {
		// Capim seco: tufos cinza de 3 px em pé.
		int off = int(sc_hash(ivec2(ap.x, 9), 1204) * 4.0);
		int cy = floor_div(ap.y + off, 5);
		int r = ap.y + off - cy * 5;
		if (sc_hash(ivec2(ap.x, cy), 1205) < 0.12 && r <= 1) {
			col = r == 0 ? vec3(0.42, 0.4, 0.38) : vec3(0.3, 0.28, 0.3);
		}
		// Lajes de sepultura rasas: fileiras de 3 tiles de passo, laje de 10 × 6 px no meio do tile, gasta.
		int gx = tile.x - 3 * floor_div(tile.x, 3);
		int gy = tile.y - 3 * floor_div(tile.y, 3);
		if (gx == 1 && gy == 1 && sc_hash(tile, 1206) < 0.6) {
			ivec2 q = lp - ivec2(3, 5);
			if (q.x >= 0 && q.x < 10 && q.y >= 0 && q.y < 6) {
				col = mix(f_litter[1], f_litter[2], 0.4) * (0.85 + 0.15 * b);
				if (q.y == 0) {
					col = f_litter[2];
				} else if (q.y == 5 || q.x == 9) {
					col = f_litter[0];
				}
				if (sc_hash(tile, 1207) < 0.5 && ((q.x == 4 && q.y >= 1 && q.y <= 4) || (q.y == 2 && q.x >= 3 && q.x <= 5))) {
					col = f_litter[0] * 1.4; // a cruz gravada
				}
			}
		}
	}
	// Pétalas roxas caídas (das coroas): pontinhos soltos.
	if (sc_hash(ap >> 1, 1208) > 0.9975) {
		col = f_litter[3] * (0.7 + 0.3 * b);
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL) {
		if (lp.y == 0) {
			col = f_litter[0];
		} else if (lp.y == 1 && ((lp.x + tile.y) & 1) == 0) {
			col = f_moss[0];
		}
	}
	float s = wall_shadow(ap, tile, lp) * 0.9;
	return col * mix(vec3(1.0), SC_SHADE * 0.82 * f_shade, s * 0.85);
}

// Muro da Torre (ground_style 12): tijolos escuros roxo-acinzentados na cara com as frestas de janela em arco acesas em
// violeta (pulsam devagar, cada uma na sua fase); no alto, ameias de pedra.
vec3 tower_wall(vec3 col, ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	bool face = kind_at(tile + ivec2(0, 1)) != WALL && lp.y >= ART - FACE_H;
	vec3 outc;
	if (face) {
		int fy = lp.y - (ART - FACE_H);
		int row = fy / 3;
		int sh = (row & 1) * 3;
		int bx = ap.x + sh - 6 * floor_div(ap.x + sh, 6);
		outc = (fy - row * 3 == 2 || bx == 5) ? f_litter[0] : mix(f_moss[2], f_moss[3], sc_hash(ivec2(floor_div(ap.x + sh, 6), row + tile.y * 4), 1211));
		if (fy == 0) {
			outc = f_moss[4];
		}
		// Janela em arco de 4 × 6 px no meio de 1 em cada 4 tiles, com a luz violeta.
		if (sc_hash(tile, 1212) < 0.25) {
			ivec2 w = ivec2(lp.x - 6, fy - 1);
			bool arch = w.y == 0 ? (w.x >= 1 && w.x <= 2) : (w.x >= 0 && w.x <= 3);
			if (w.x >= 0 && w.x <= 3 && w.y >= 0 && w.y <= 5 && arch) {
				float glow = 0.55 + 0.45 * sin(t * 1.1 + sc_hash(tile, 1213) * 6.28);
				outc = mix(f_litter[0], f_litter[3], glow);
			}
		}
	} else {
		// Ameias: merlões de 4 px com o vão escuro; pedra do alto em blocos.
		bool n = kind_at(tile + ivec2(0, -1)) == WALL;
		outc = mix(f_moss[3], f_moss[4], step(0.6, sc_hash(ap >> 2, 1214)));
		if ((ap.y & 3) == 3 || (ap.x & 7) == 7) {
			outc = f_moss[1];
		}
		if (!n && lp.y <= 3 && (ap.x & 7) >= 5) {
			outc = f_litter[0]; // o vão entre as ameias
		}
	}
	return outc;
}

// Caverna Cerúlea (ground_style 13, fatia K7): placas largas de rocha cristalina (Voronoi de 22 px de arte) em f_moss, polidas
// pela água, com o veio de cristal ciano nas juntas (f_litter[1]; aceso em ondas lentas que correm pelo chão), lascas de quartzo
// que cintilam (f_litter[3]), um brilho molhado que escorre devagar e as manchas de luz dos rios (cáusticas) que tremem. No
// campo de terra, cascalho de quartzo azul-claro.
vec3 cerulean_ground(ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	// Placas: Voronoi de célula 30 px (as duas sementes mais perto dão a junta e quem são os dois vizinhos dela).
	vec2 g = p / 30.0;
	ivec2 gc = ivec2(floor(g));
	float d1 = 9.0;
	float d2 = 9.0;
	ivec2 owner = gc;
	ivec2 other = gc;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 c = gc + ivec2(i, j);
			vec2 sp = vec2(c) + vec2(sc_hash(c, 1301), sc_hash(c, 1302)) * 0.8 + 0.1;
			float d = distance(g, sp);
			if (d < d1) {
				d2 = d1;
				other = owner;
				d1 = d;
				owner = c;
			} else if (d < d2) {
				d2 = d;
				other = c;
			}
		}
	}
	float edge = (d2 - d1) * 30.0;
	float ph = sc_hash(owner, 1303);
	float tone = 1.5 + ph * 1.1 + (sc_fbm(p / 70.0, 1304) - 0.5) * 1.2 + (b - 0.5) * 0.5;
	vec3 col = f_moss[clamp(int(floor(tone)), 1, 3)];
	vec2 dir = g - (vec2(owner) + vec2(sc_hash(owner, 1301), sc_hash(owner, 1302)) * 0.8 + 0.1);
	bool dirt = is_dirt(ap);
	if (dirt) {
		// Cascalho de quartzo: o leito mais claro e liso, com grãos de 2 px esparsos (claros e escuros).
		float n = sc_fbm(p / 36.0, 1305);
		col = mix(f_moss[2], f_moss[3], clamp(0.3 + n * 0.8 + (b - 0.5) * 0.35, 0.0, 1.0));
		float hg = sc_hash(ap >> 1, 1306);
		if (hg < 0.012) {
			col = mix(mix(f_litter[3], f_litter[1], 0.35), f_moss[3], 0.3);
		} else if (hg > 0.98) {
			col = f_moss[1];
		}
	} else {
		// Bisel discreto: a beira de cima-esquerda da placa um tom acima, a de baixo-direita um abaixo.
		if (edge < 2.2) {
			col = (dir.x + dir.y < 0.0) ? mix(col, f_moss[4], 0.3) : mix(col, f_moss[0], 0.35);
		}
		// Junta: 1 px escuro; em 1 de cada 4 juntas, o veio de cristal ciano que acende numa onda lenta.
		if (edge < 1.0) {
			col = f_moss[0];
			if (sc_hash(owner + other * 7, 1310) < 0.26) {
				float wave = 0.5 + 0.5 * sin(t * 0.8 - (p.x + p.y) * 0.02 + ph * 2.0);
				col = mix(f_moss[2], f_litter[1], 0.35 + 0.65 * step(0.6, wave + (b - 0.5) * 0.3));
			}
		}
		// Brilho molhado: uma faixa diagonal clara que escorre devagar.
		float sheen = sin((p.x - p.y) * 0.05 + t * 0.35 + sc_fbm(p / 45.0, 1307) * 4.0);
		if (edge > 2.0 && sheen > 0.94 && b < 0.55) {
			col = mix(col, f_litter[1], 0.22);
		}
	}
	// Manchas de luz dos rios (cáusticas): trama que treme, em degraus, só onde o campo de luz passa.
	float lightfield = sc_fbm(p / 110.0 + vec2(t * 0.01, 0.0), 1308);
	if (lightfield > 0.56) {
		float ca = sin(p.x * 0.21 + sin(p.y * 0.17 + t * 0.9) * 2.0) * sin(p.y * 0.19 + sin(p.x * 0.13 - t * 0.7) * 2.0);
		if (ca > 0.66 - (lightfield - 0.56) * 0.8 + (b - 0.5) * 0.12) {
			col = mix(col, f_litter[1], 0.2);
		}
	}
	// Lascas de quartzo: 1 px que cintila forte (poucas).
	ivec2 c6 = ivec2(floor_div(ap.x, 7), floor_div(ap.y, 7));
	float h6 = sc_hash(c6, 1309);
	if (h6 < 0.025 && ap == c6 * 7 + ivec2(3, 2)) {
		float tw = sin(t * 2.6 + h6 * 400.0);
		col = tw > 0.85 ? f_litter[3] : mix(f_litter[1], f_moss[4], 0.5);
	}
	if (kind_at(tile + ivec2(0, -1)) == WALL) {
		if (lp.y == 0) {
			col = f_litter[0];
		} else if (lp.y <= 2 && ((lp.x + lp.y + tile.x) & 1) == 0) {
			col = f_moss[0]; // o pé do paredão molhado
		}
	}
	float s = wall_shadow(ap, tile, lp) * 0.9;
	return col * mix(vec3(1.0), SC_SHADE * 0.72 * f_shade, s * 0.85);
}

// Xisto estratificado, com bolsões descontínuos de minério entre as lajes.
vec3 cerulean_wall(vec3 col, ivec2 ap, ivec2 tile, ivec2 lp, float t) {
	bool face = kind_at(tile + ivec2(0, 1)) != WALL && lp.y >= ART - FACE_H;
	vec2 p = vec2(ap);
	float b = sc_bayer(ap);
	vec3 outc;
	if (face) {
		int fy = lp.y - (ART - FACE_H);
		float seam = sc_noise(p / vec2(17.0, 6.0), 1311);
		int layer = (fy + int(seam * 5.0)) / 3;
		int slab = floor_div(ap.x + layer * 7, 13);
		float h = sc_hash(ivec2(slab, tile.y * 5 + layer), 1312);
		float ridge = mod(float(fy) + floor(seam * 5.0), 3.0);
		outc = mix(f_moss[0], f_moss[2], h * 0.62);
		if (ridge == 0.0) outc *= 1.45;
		if (ridge == 2.0 || fy == FACE_H - 1) outc *= 0.58;
		if (seam > 0.58 && fy > 0 && fy < FACE_H - 1) {
			float light = 0.34 + 0.16 * sin(t * 1.2 + p.x * 0.04);
			outc = mix(outc, mix(f_litter[1], f_litter[2], h), light * (ridge == 0.0 ? 1.0 : 0.38));
		}
	} else {
		// Rocha do alto: lisa e escura em dois tons (ruído e pontilhado), com drusas de cristal raras (prisma de 3 × 4 px com a
		// ponta clara).
		float n = sc_fbm(p / 14.0, 1313) + (b - 0.5) * 0.25;
		outc = n > 0.55 ? f_moss[2] : (n > 0.38 ? f_moss[1] : f_moss[0]);
		ivec2 c7 = ivec2(floor_div(ap.x, 7), floor_div(ap.y, 7));
		ivec2 l7 = ap - c7 * 7;
		if (sc_hash(c7, 1315) < 0.06 && l7.x >= 2 && l7.x <= 4 && l7.y >= 1 && l7.y <= 4) {
			outc = l7.y == 1 ? (l7.x == 3 ? f_litter[3] : f_moss[2]) : (l7.x == 2 ? mix(f_litter[1], f_litter[3], 0.3) : (l7.x == 3 ? f_litter[1] : mix(f_moss[2], f_litter[1], 0.4)));
		}
	}
	// Veio violeta: linha fina e torta que atravessa o paredão e pulsa devagar.
	float v = abs(sc_fbm(p / 26.0, 1316) - 0.5);
	if (v < 0.006) {
		float pulse = 0.5 + 0.5 * sin(t * 1.1 + sc_hash(tile, 1317) * 6.0);
		outc = mix(f_moss[1], f_litter[2], 0.3 + 0.5 * pulse);
	}
	return outc;
}

#include "res://shaders/terrain_plant.gdshaderinc"
#include "res://shaders/terrain_safari.gdshaderinc"
#include "res://shaders/terrain_seafoam.gdshaderinc"
#include "res://shaders/terrain_victory.gdshaderinc"
#include "res://shaders/terrain_sprout.gdshaderinc"
#include "res://shaders/terrain_violet.gdshaderinc"
#include "res://shaders/terrain_alph.gdshaderinc"
#include "res://shaders/terrain_goldenrod.gdshaderinc"
#include "res://shaders/terrain_ecruteak.gdshaderinc"
#include "res://shaders/terrain_cianwood.gdshaderinc"
#include "res://shaders/terrain_azalea.gdshaderinc"
#include "res://shaders/terrain_burned.gdshaderinc"
#include "res://shaders/terrain_mahogany.gdshaderinc"
#include "res://shaders/terrain_olivine.gdshaderinc"
#include "res://shaders/terrain_rage.gdshaderinc"
#include "res://shaders/terrain_whirl.gdshaderinc"
#include "res://shaders/terrain_blackthorn.gdshaderinc"
#include "res://shaders/terrain_bell.gdshaderinc"
#include "res://shaders/terrain_silver.gdshaderinc"

vec3 wall(ivec2 ap, ivec2 tile, ivec2 lp, out bool hole) {
	hole = false;
	bool n = kind_at(tile + ivec2(0, -1)) == WALL;
	bool s = kind_at(tile + ivec2(0, 1)) == WALL;
	bool w = kind_at(tile + ivec2(-1, 0)) == WALL;
	bool e = kind_at(tile + ivec2(1, 0)) == WALL;
	int x = lp.x;
	int y = lp.y;
	int face = s ? 0 : FACE_H;
	int last = ART - 1;
	if ((!n && !w && x + y < 3) || (!n && !e && (last - x) + y < 3)
			|| (!s && !w && x + (last - y) < 2) || (!s && !e && (last - x) + (last - y) < 2)) {
		hole = true;
		return vec3(0.0);
	}
	vec3 col;
	if (y >= ART - face) {
		int fy = y - (ART - face);
		// Cara de pedra em colunas de 4 px: luz à esquerda, fenda à direita, veio horizontal.
		int shift = int(sc_hash(ivec2(tile.x, tile.y), 21) * 4.0);
		int cx = floor_div(ap.x + shift, 4);
		int lx = ap.x + shift - cx * 4;
		float ch = sc_hash(ivec2(cx, tile.y), 24);
		col = ch < 0.5 ? WFACE[0] : WFACE[1];
		if (lx == 0) {
			col = FACE_LIGHT;
		} else if (lx == 3 && sc_hash(ivec2(cx, fy), 26) < 0.7) {
			col = WDARK;
		}
		if (fy == 4 + int(ch * 2.0) && lx != 0) {
			col = WDARK;
		}
		if (fy == 0) {
			col = WEDGE;
		} else if (y == last || fy == face - 2 && sc_hash(ap, 22) < 0.5) {
			col = WDARK;
		}
		// Musgo pendurado da borda.
		int drip = int(sc_hash(ivec2(ap.x, tile.y), 27) * 5.0) - 2;
		if (fy <= drip) {
			col = fy == drip ? FRINGE_DARK : FRINGE;
		}
		if (!w && x == 0) {
			col = WDARK;
		}
	} else {
		// Topo de pedras irregulares (7×5 px, fileiras desencontradas, juntas só às vezes) com musgo.
		int row = floor_div(ap.y, 5);
		int sh = int(sc_hash(ivec2(row, tile.x), 19) * 7.0);
		int cx = floor_div(ap.x + sh, 7);
		int lx = ap.x + sh - cx * 7;
		int ly = ap.y - row * 5;
		ivec2 cell = ivec2(cx, row);
		int top = int(sc_hash(cell, 23) * 3.0);
		col = WTOP[top];
		bool gap_x = lx == 6 && sc_hash(cell, 18) < 0.55;
		bool gap_y = ly == 4 && sc_hash(ivec2(ap.x >> 1, row), 17) < 0.6;
		if (gap_x || gap_y) {
			col = WFACE[0];
		} else if (ly == 0 && lx < 5 && sc_hash(cell, 16) < 0.6) {
			col = WLIGHT;
		} else if (sc_hash(ap, 24) < 0.08) {
			col = WTOP[(top + 1) % 3];
		}
		if (sc_fbm(vec2(ap) / 10.0, 28) + (sc_bayer(ap) - 0.5) * 0.18 > wall_moss) {
			col = MOSS[int(sc_hash(ap, 24) * 2.2 + sc_hash(ap >> 1, 20) * 0.8) % 3];
		}
		// Luz ao norte e a oeste, sombra a leste; franja de grama no alto.
		if (!w && x == 1) {
			col = WLIGHT;
		}
		if (!e && x == last - 1) {
			col = WFACE[0];
		}
		if (!n && y == 1) {
			col = sc_hash(ap, 29) < 0.7 ? FRINGE : WLIGHT;
		} else if (!n && y == 2 && sc_hash(ap, 30) < 0.35) {
			col = FRINGE_DARK;
		}
		if (!n && y == 0) {
			col = WEDGE;
		}
		if (!w && x == 0) {
			col = WEDGE;
		}
		if (!e && x == last) {
			col = WEDGE;
		}
	}
	return col;
}

vec3 water(ivec2 ap, ivec2 tile, ivec2 lp, float t, out bool hole) {
	hole = false;
	bool n = kind_at(tile + ivec2(0, -1)) == LIQUID;
	bool s = kind_at(tile + ivec2(0, 1)) == LIQUID;
	bool w = kind_at(tile + ivec2(-1, 0)) == LIQUID;
	bool e = kind_at(tile + ivec2(1, 0)) == LIQUID;
	int x = lp.x;
	int y = lp.y;
	int last = ART - 1;
	if ((!n && !w && x + y < 3) || (!n && !e && (last - x) + y < 3)
			|| (!s && !w && x + (last - y) < 3) || (!s && !e && (last - x) + (last - y) < 3)) {
		hole = true;
		return vec3(0.0);
	}
	const float BIG = 99.0;
	float d = min(min(n ? BIG : float(y), s ? BIG : float(last - y)), min(w ? BIG : float(x), e ? BIG : float(last - x)));
	if (n && w && kind_at(tile + ivec2(-1, -1)) != LIQUID) {
		d = min(d, length(vec2(float(x), float(y))) - 0.5);
	}
	if (n && e && kind_at(tile + ivec2(1, -1)) != LIQUID) {
		d = min(d, length(vec2(float(last - x), float(y))) - 0.5);
	}
	if (s && w && kind_at(tile + ivec2(-1, 1)) != LIQUID) {
		d = min(d, length(vec2(float(x), float(last - y))) - 0.5);
	}
	if (s && e && kind_at(tile + ivec2(1, 1)) != LIQUID) {
		d = min(d, length(vec2(float(last - x), float(last - y))) - 0.5);
	}
	if (ground_style == 3) {
		// Piscina: borda de azulejo branco (3 px) com a fiada azul por dentro; a água é clara, com cáusticas.
		if (d < 3.0) {
			ivec2 c3 = ivec2(floor_div(ap.x, 3), floor_div(ap.y, 3));
			return ((c3.x + c3.y) & 1) == 0 ? f_litter[3] : mix(f_litter[3], f_moss[3], 0.5);
		}
		if (d < 4.0) {
			return f_litter[1];
		}
		float b = sc_bayer(ap);
		vec2 p = vec2(ap);
		float n = sc_fbm(p / 26.0 + vec2(t * 0.05, t * 0.03), 271) + (b - 0.5) * 0.25;
		int tn = d < 7.0 ? 3 : (n > 0.6 ? 2 : (n > 0.35 ? 1 : 0));
		vec3 pc = WATER[tn];
		float c1 = sc_fbm(p / 15.0 + vec2(t * 0.22, t * 0.15), 272);
		float c2 = sc_fbm(p / 15.0 - vec2(t * 0.17, -t * 0.11), 273);
		float v = abs(c1 - c2);
		if (v < 0.035) {
			pc = mix(pc, FOAM, 0.6);
		} else if (v < 0.07 && b < 0.5) {
			pc = mix(pc, SHALLOW, 0.55);
		}
		if (((ap.x & 3) == 1) && ((ap.y & 3) == 2) && sin(t * 2.3 + sc_hash(ap >> 2, 274) * 60.0) > 0.985) {
			pc = GLINT;
		}
		return pc;
	}
	if (ground_style == 5) {
		// Lago de carpas: beira de pedras redondas, água funda verde-azulada, ninfeias com flor e carpas que passam.
		if (d < 3.0) {
			ivec2 c3 = ivec2(floor_div(ap.x, 3), floor_div(ap.y, 3));
			float ph = sc_hash(c3, 631);
			return ph < 0.4 ? f_litter[0] * 0.75 : (ph < 0.8 ? f_litter[1] * 0.8 : f_litter[2] * 0.85);
		}
		float b = sc_bayer(ap);
		vec2 p = vec2(ap);
		float n = sc_fbm(p / 28.0 + vec2(t * 0.03, t * 0.02), 632) + (b - 0.5) * 0.2;
		vec3 pc = d < 5.0 ? vec3(0.29, 0.56, 0.47) : (n > 0.55 ? vec3(0.11, 0.32, 0.29) : vec3(0.07, 0.24, 0.23));
		// Carpa: uma por bloco de 4 × 4 tiles, nadando em volta do meio do bloco.
		ivec2 blk = ivec2(floor_div(ap.x, 64), floor_div(ap.y, 64));
		float kh = sc_hash(blk, 633);
		if (kh < 0.6 && d > 4.0) {
			float a = t * (0.25 + kh * 0.3) + kh * 40.0;
			vec2 kc = vec2(blk * 64) + vec2(32.0) + vec2(cos(a) * 14.0, sin(a) * 9.0);
			vec2 vel = normalize(vec2(-sin(a) * 14.0, cos(a) * 9.0));
			vec2 q = p + 0.5 - kc;
			float al = dot(q, vel);
			float ac = dot(q, vec2(-vel.y, vel.x));
			if ((al / 4.0) * (al / 4.0) + (ac / 1.8) * (ac / 1.8) < 1.0 || (al < -3.0 && al > -6.0 && abs(ac) < (-al - 2.0) * 0.6)) {
				pc = (al > 1.0 && kh < 0.3) ? vec3(0.97, 0.95, 0.9) : vec3(0.95, 0.48, 0.17);
			}
		}
		ivec2 cell = ivec2(floor_div(ap.x, 18), floor_div(ap.y, 18));
		float h = sc_hash(cell, 634);
		if (h < 0.45 && d > 4.0) {
			vec2 cc = vec2(cell * 18) + vec2(5.0 + sc_hash(cell, 635) * 8.0, 5.0 + sc_hash(cell, 636) * 8.0);
			vec2 q = p + 0.5 - cc;
			float ang = atan(q.y, q.x);
			float notch = mod(ang - h * 6.28 + 6.28, 6.28);
			float rad = 3.5 + sc_hash(cell, 637) * 2.5;
			if (length(q) < rad && notch > 0.5) {
				pc = dot(normalize(q + vec2(0.001)), vec2(-0.6, -0.8)) > 0.2 ? vec3(0.48, 0.78, 0.33) : vec3(0.28, 0.55, 0.22);
				if (h < 0.15 && length(q) < 1.8) {
					pc = f_litter[3];
				}
			}
		}
		if (((ap.x & 3) == 1) && ((ap.y & 3) == 2) && sin(t * 2.3 + sc_hash(ap >> 2, 638) * 60.0) > 0.985) {
			pc = GLINT;
		}
		return pc;
	}
	if (ground_style == 6) {
		// Pântano tóxico: beira de lama preta e gosma, lodo roxo que gira devagar, película de gosma e bolhas que estouram.
		if (d < 2.5) {
			return f_moss[0] * 0.45;
		}
		if (d < 4.0) {
			return f_litter[3] * 0.62;
		}
		float b = sc_bayer(ap);
		vec2 p = vec2(ap);
		float n = sc_fbm(p / 24.0 + vec2(t * 0.025, -t * 0.018), 671) + (b - 0.5) * 0.2;
		vec3 pc = n > 0.6 ? f_litter[3] * 0.62 : (n > 0.4 ? f_litter[3] * 0.42 : f_litter[3] * 0.26);
		if (d < 6.0) {
			pc *= 0.75;
		}
		float film = sc_fbm(p / 11.0 - vec2(t * 0.04, t * 0.03), 672);
		if (film > 0.66 && film < 0.69) {
			pc = mix(pc, vec3(0.62, 0.86, 0.34), 0.45); // película de gosma
		}
		ivec2 bc = ivec2(floor_div(ap.x, 7), floor_div(ap.y, 7));
		float ph = fract(t * (0.3 + sc_hash(bc, 673) * 0.5) + sc_hash(bc, 674));
		if (sc_hash(bc, 675) < 0.45 && d > 5.0) {
			vec2 bp = vec2(bc * 7) + vec2(2.0 + sc_hash(bc, 676) * 3.0, 2.0 + sc_hash(bc, 677) * 3.0);
			float bd = length(p + 0.5 - bp);
			float br = ph * 3.0;
			if (ph < 0.8 && bd < br) {
				pc = bd > br - 0.9 ? mix(f_litter[3], vec3(1.0), 0.5) : f_litter[3] * 0.9;
				if (bd < 0.8 && br > 1.5) {
					pc = vec3(0.95, 0.85, 1.0);
				}
			} else if (ph >= 0.8 && abs(bd - br * 1.3) < 0.6) {
				pc = vec3(0.7, 0.9, 0.36); // estouro
			}
		}
		return pc;
	}
	if (ground_style == 7) {
		// Espelho d'água: borda de granito (3 px) com a quina clara, água escura e o reflexo dos letreiros que ondula.
		if (d < 3.0) {
			float g = sc_hash(ap, 731);
			return d < 1.0 ? vec3(0.72, 0.7, 0.76) : (g < 0.3 ? vec3(0.42, 0.4, 0.46) : vec3(0.55, 0.53, 0.6));
		}
		float b = sc_bayer(ap);
		vec2 p = vec2(ap);
		float n = sc_fbm(p / 22.0 + vec2(t * 0.05, t * 0.03), 732) + (b - 0.5) * 0.2;
		vec3 pc = n > 0.55 ? vec3(0.13, 0.12, 0.22) : vec3(0.08, 0.08, 0.16);
		if (d < 5.0) {
			pc *= 0.7;
		}
		float rip = sin(p.y * 0.9 + t * 2.2 + sin(p.x * 0.2) * 2.0);
		float col_k = sc_hash(ivec2(ap.x >> 2, 3), 733);
		if (rip > 0.55 && col_k < 0.25) {
			pc = mix(pc, vec3(1.0, 0.45, 0.78), 0.45);
		} else if (rip > 0.55 && col_k > 0.85) {
			pc = mix(pc, vec3(0.35, 0.85, 1.0), 0.4);
		}
		if (((ap.x & 3) == 1) && ((ap.y & 3) == 2) && sin(t * 2.3 + sc_hash(ap >> 2, 734) * 60.0) > 0.985) {
			pc = GLINT;
		}
		return pc;
	}
	if (ground_style == 8) {
		// Lago de lava: margem de crosta preta (3 px), depois vermelho escuro; magma com placas de crosta à deriva e veios.
		if (d < 2.0) {
			return f_litter[0] * 0.6;
		}
		if (d < 3.5) {
			return mix(f_litter[0], f_litter[1] * 0.6, step(0.5, sc_bayer(ap)));
		}
		float b = sc_bayer(ap);
		vec2 p = vec2(ap);
		vec2 s = p - vec2(t * 3.0, t * 1.2);
		float n = sc_fbm(s / 10.0, 821) + (b - 0.5) * 0.2;
		vec3 pc = n > 0.62 ? vec3(1.0, 0.66, 0.2) : (n > 0.42 ? vec3(0.93, 0.32, 0.06) : vec3(0.6, 0.13, 0.04));
		float pl = sc_fbm(s / 7.0 + vec2(5.0, 2.0), 822);
		if (pl > 0.63) {
			pc = pl > 0.66 ? f_litter[0] * 0.9 : vec3(1.0, 0.75, 0.3);
		}
		if (abs(sc_fbm(s / 4.0, 823) - 0.5) < 0.015) {
			pc = vec3(1.0, 0.93, 0.66);
		}
		if (d < 6.0) {
			pc *= 0.8;
		}
		return pc;
	}
	if (ground_style == 9) {
		// Cava alagada: margem de lama escura, água barrenta com manchas de óleo que andam.
		if (d < 2.5) {
			return f_moss[0] * 0.55;
		}
		float b = sc_bayer(ap);
		vec2 p = vec2(ap);
		float n = sc_fbm(p / 22.0 + vec2(t * 0.03, t * 0.02), 921) + (b - 0.5) * 0.2;
		vec3 pc = n > 0.55 ? mix(f_litter[3], f_moss[2], 0.4) : f_litter[3] * 0.72;
		if (d < 5.0) {
			pc *= 0.78;
		}
		float oil = sc_fbm(p / 12.0 - vec2(t * 0.05, -t * 0.03), 922);
		if (oil > 0.64 && oil < 0.68) {
			pc = mix(pc, vec3(0.45, 0.3, 0.55), 0.4);
		} else if (oil > 0.68 && oil < 0.7) {
			pc = mix(pc, vec3(0.35, 0.55, 0.45), 0.35);
		}
		if (((ap.x & 3) == 1) && ((ap.y & 3) == 2) && sin(t * 2.0 + sc_hash(ap >> 2, 923) * 60.0) > 0.988) {
			pc = vec3(0.8, 0.72, 0.58);
		}
		return pc;
	}
	if (ground_style == 10) {
		// Lago subterrâneo: margem de rocha molhada, água quase preta e anéis de luz fria das gotas que caem do teto.
		if (d < 2.0) {
			return f_moss[1];
		}
		float b = sc_bayer(ap);
		vec2 p = vec2(ap);
		float n = sc_fbm(p / 30.0 + vec2(t * 0.02, t * 0.015), 1021) + (b - 0.5) * 0.2;
		vec3 pc = n > 0.6 ? vec3(0.05, 0.08, 0.14) : vec3(0.02, 0.04, 0.08);
		// Gota: anel que abre e some, um por célula de 10 px, cada um no seu ritmo.
		ivec2 dc = ivec2(floor_div(ap.x, 10), floor_div(ap.y, 10));
		float ph = fract(t * (0.25 + sc_hash(dc, 1022) * 0.3) + sc_hash(dc, 1023));
		vec2 dp = vec2(dc * 10) + vec2(3.0 + sc_hash(dc, 1024) * 4.0, 3.0 + sc_hash(dc, 1025) * 4.0);
		float rr = ph * 5.0;
		if (sc_hash(dc, 1026) < 0.5 && d > 3.0 && abs(length(p + 0.5 - dp) - rr) < 0.6) {
			pc = mix(pc, f_litter[2], (1.0 - ph) * 0.8);
		}
		if (((ap.x & 3) == 1) && ((ap.y & 3) == 2) && sin(t * 1.7 + sc_hash(ap >> 2, 1027) * 60.0) > 0.99) {
			pc = f_litter[3];
		}
		return pc;
	}
	if (ground_style == 11) {
		// Poço de rejeito sob a grade: barras de 1 px a cada 3 px por cima do líquido escuro, bolhas e o reflexo vermelho.
		if (d < 2.0) {
			return f_litter[0];
		}
		int gx = ap.x - 3 * floor_div(ap.x, 3);
		int gy = ap.y - 3 * floor_div(ap.y, 3);
		if (gx == 0 || gy == 0) {
			return gx == 0 && gy == 0 ? f_moss[3] : f_moss[2];
		}
		vec2 p = vec2(ap);
		float n = sc_fbm(p / 20.0 + vec2(t * 0.04, -t * 0.03), 1121);
		vec3 pc = mix(vec3(0.05, 0.1, 0.09), vec3(0.09, 0.17, 0.14), step(0.55, n));
		float pulse = 0.5 + 0.5 * sin(t * 2.0 - float(tile.x + tile.y) * 0.35);
		if (n > 0.66) {
			pc = mix(pc, f_litter[1], 0.25 * pulse);
		}
		return pc;
	}
	if (ground_style == 13) {
		// Rio subterrâneo: margem de rocha molhada (2 px) com a espuma clara em trechos que andam, água azul-petróleo que corre
		// para leste (listras de correnteza esticadas, mais claras no raso), redemoinhos e o plâncton que brilha.
		vec2 p = vec2(ap);
		float b = sc_bayer(ap);
		// Quebra a borda reta do tile em saliências e seixos meio submersos.
		float bed = sc_noise(p / 5.0, 1325);
		float bank = d - floor(bed * 5.0) + 1.0;
		if (bank < 1.0) {
			float facet = sc_hash(ap >> 1, 1326);
			return mix(f_moss[0], f_moss[3], facet * (bank < -0.5 ? 0.7 : 0.42));
		}
		if (bank < 2.5) {
			float foam = sc_fbm(vec2(p.x / 6.0 - t * 1.2, p.y / 6.0), 1321) + (b - 0.5) * 0.2;
			if (foam > 0.52) {
				return mix(f_litter[3], f_litter[1], 0.45);
			}
		}
		vec2 flow = vec2(p.x / 34.0 - t * 0.55, p.y / 7.0 + sin(p.x / 40.0 + t * 0.3) * 0.4);
		float n = sc_fbm(flow, 1322) + (b - 0.5) * 0.18;
		float depth = clamp((bank - 3.0) / 7.0, 0.0, 1.0);
		vec3 deep = mix(vec3(0.05, 0.26, 0.34), vec3(0.02, 0.12, 0.2), depth);
		vec3 pc = n > 0.64 ? mix(deep, f_litter[1], 0.42) : (n > 0.5 ? mix(deep, f_litter[1], 0.16) : deep);
		vec2 c = vec2(tile * ART) + vec2(8.0);
		vec2 q = p - c;
		float ang = atan(q.y, q.x);
		if (sc_hash(tile, 1323) < 0.12 && abs(length(q) - 4.0 - sin(ang * 2.0 + t * 2.0)) < 0.6) {
			pc = mix(pc, f_litter[3], 0.3);
		}
		ivec2 pp = ivec2(floor_div(ap.x + int(t * 9.0), 7), floor_div(ap.y, 5));
		float hp = sc_hash(pp, 1324);
		if (hp < 0.06 && ((ap.y - floor_div(ap.y, 5) * 5) == 2) && ((ap.x + int(t * 9.0)) - pp.x * 7) == 3) {
			pc = mix(f_litter[1], vec3(0.9, 1.0, 1.0), 0.5 + 0.5 * sin(t * 4.0 + hp * 100.0));
		}
		return pc;
	}
	if (ground_style == 12) {
		// Poço de névoa: margem de pedra, líquido violeta escuro que gira devagar e vultos claros que passam por baixo.
		if (d < 2.5) {
			return f_litter[0];
		}
		vec2 p = vec2(ap);
		float b = sc_bayer(ap);
		vec2 c = vec2(tile * ART) + vec2(8.0);
		vec2 q = p - c;
		float a = atan(q.y, q.x) + t * 0.25;
		float sw = sc_fbm(vec2(a * 3.0, length(q) / 9.0 - t * 0.2), 1221) + (b - 0.5) * 0.2;
		vec3 pc = sw > 0.58 ? f_moss[3] * 0.9 : (sw > 0.4 ? f_moss[1] : f_moss[0] * 0.7);
		float ghost = sc_fbm(p / 16.0 + vec2(t * 0.12, t * 0.05), 1222);
		if (ghost > 0.7) {
			pc = mix(pc, f_litter[3], (ghost - 0.7) * 2.2);
		}
		return pc;
	}
	if (ground_style == 14) {
		return plant_sump(ap, d, t);
	}
	if (ground_style == 15) {
		return safari_water(ap, d, t);
	}
	if (ground_style == 4) {
		// Tanque de resfriamento: borda de faixa de segurança (3 px) e lábio de aço; água escura, ondas lentas e
		// faíscas azuis que estalam na superfície.
		if (d < 3.0) {
			return hazard(ap);
		}
		if (d < 4.5) {
			return f_moss[1];
		}
		float b = sc_bayer(ap);
		vec2 p = vec2(ap);
		float n = sc_fbm(p / 24.0 + vec2(t * 0.04, -t * 0.03), 294) + (b - 0.5) * 0.25;
		vec3 pc = mix(vec3(0.07, 0.17, 0.22), vec3(0.12, 0.3, 0.36), step(0.5, n));
		if (d < 6.5) {
			pc *= 0.7;
		}
		float c1 = sc_fbm(p / 14.0 + vec2(t * 0.3, t * 0.2), 295);
		float c2 = sc_fbm(p / 14.0 - vec2(t * 0.25, -t * 0.17), 296);
		if (abs(c1 - c2) < 0.02 && sin(t * 9.0 + sc_hash(ap >> 3, 297) * 50.0) > 0.6) {
			pc = vec3(0.62, 0.9, 1.0);
		}
		return pc;
	}
	if (d < 1.0) {
		return SHORE;
	}
	// Espuma que vai e volta na margem.
	float foam = 2.0 + 0.9 * sin(t * 1.7 + float(ap.x + ap.y) * 0.21);
	if (d < foam) {
		return FOAM;
	}
	float r = sc_hash(ap, 31);
	// Tom: 0 mais fundo, 1 fundo, 2 médio, 3 raso. Faixas do web até 6 px da margem; dali para
	// dentro, manchas de profundidade por ruído (o web usava só o tile, que fazia quadrados).
	int tone = 1;
	if (d < 4.0) {
		tone = 3;
	} else if (d < 6.0) {
		tone = r < 0.5 ? 2 : 3;
	} else {
		float n = sc_fbm(vec2(ap) / 22.0 + vec2(t * 0.04, t * 0.015), 37) + (sc_bayer(ap) - 0.5) * 0.22;
		tone = n > 0.64 ? 2 : (n > 0.4 ? 1 : 0);
		if (d < 8.0 && r < 0.5) {
			tone = max(tone, 2);
		}
	}
	// Reflexo das nuvens: clareia um tom onde a nuvem passa.
	vec2 sky = vec2(ap) * SC_PX + vec2(240.0, -310.0);
	if (d >= 3.0 && sc_cloud(sky, t) > sc_bayer(ap)) {
		tone = min(tone + 1, 3);
	}
	vec3 col = WATER[tone];
	if (d >= 3.0) {
		// Ondinhas de 3 px que andam (as "olas" do web, animadas).
		int drift = int(floor(t * 3.0 + sc_hash(ivec2(ap.y, 3), 35) * 8.0));
		int gx = ap.x - drift;
		if (sc_hash(ivec2(gx >> 2, ap.y), 33) < 0.05 && (gx & 3) != 3
				&& sin(t * 1.4 + float(ap.y) * 0.7) > -0.3) {
			col = tone == 3 ? FOAM : SHALLOW;
		}
		// Brilho do web (drawLiquid): traço 3×1 por tile, alfa k·0,7.
		float ph = sc_hash(tile, 77) * 6.28;
		float k = (sin(t * 1.6 + ph) + 1.0) * 0.5;
		int sx = int(floor(sc_hash(tile, 78) * 12.0 + 2.0)) + int(round(k * 2.0));
		int sy = int(floor(sc_hash(tile, 79) * 12.0 + 2.0));
		if (y == sy && x >= sx && x < sx + 3 && k * 0.7 > sc_bayer(ap)) {
			col = FOAM;
		}
		// Brilhos de sol que piscam.
		ivec2 cell = ap >> 2;
		if (((ap.x & 3) == 1) && ((ap.y & 3) == 2) && sin(t * 2.3 + sc_hash(cell, 36) * 60.0) > 0.985) {
			col = GLINT;
		}
	}
	return col;
}

#include "res://shaders/league_hall.gdshaderinc"

void fragment() {
	ivec2 ap = ivec2(floor(wpos / SC_PX));
	ivec2 tile = ivec2(floor(vec2(ap) / float(ART)));
	ivec2 lp = ap - tile * ART;
	int kind = kind_at(tile);
	float t = TIME;
	vec3 col = vec3(0.0);
	bool hole = false;
	bool safari = ground_style == 15;
	bool seafoam = ground_style == 16;
	bool victory = ground_style == 17;
	bool sprout = ground_style == 18;
	bool violet = ground_style == 19;
	bool alph = ground_style == 20;
	bool goldenrod = ground_style == 22;
	bool ecruteak = ground_style == 24;
	bool cianwood = ground_style == 25;
	bool azalea = ground_style == 21;
	bool burned = ground_style == 23;
	bool mahogany = ground_style == 28;
	bool olivine = ground_style == 26;
	bool lake = ground_style == 27;
	bool whirl = ground_style == 31;
	bool blackthorn = ground_style == 29;
	bool bell = ground_style == 30;
	bool silver = ground_style == 32;
	if (kind == WALL && safari) {
		col = safari_wall(ap, tile, lp, t, hole);
	} else if (kind == WALL && seafoam) {
		col = foam_wall(ap, tile, lp, t, hole);
	} else if (kind == WALL && victory) {
		col = vi_wall(ap, tile, lp, t, hole);
	} else if (kind == LIQUID && victory) {
		col = vi_lava(ap, tile, lp, sc_bayer(ap), t);
		if (col.x < 0.0) { // fora da margem, no mesmo tile: é piso
			hole = true;
			col = vec3(99.0);
		}
	} else if (kind == WALL && goldenrod) {
		col = gd_wall(ap, tile, lp, t);
	} else if (cianwood && kind != FLOOR) {
		col = kind == WALL ? cw_wall(ap, tile, lp, t) : cw_still(ap, tile, lp, t);
	} else if (ecruteak && kind != FLOOR) {
		col = kind == WALL ? ec_wall(ap, tile, lp, t) : ec_floor(ap, tile, lp, true, t);
	} else if (kind == WALL && alph) {
		col = al_wall(ap, tile, lp, t);
	} else if (kind == WALL && azalea) {
		col = az_wall(ap, tile, lp, t);
	} else if (kind == WALL && mahogany) {
		col = mh_wall(ap, tile, lp, t);
	} else if (kind == WALL && blackthorn) {
		col = bt_wall(ap, tile, lp, t);
	} else if (kind == WALL && silver) {
		col = sv_wall(ap, tile, lp, t);
	} else if (kind == WALL && olivine) {
		col = ol_wall(ap, tile, lp, t);
	} else if (lake) {
		col = kind == WALL ? rg_wood(ap, tile, lp, t) : rg_ground(ap, tile, lp, t);
	} else if (whirl) {
		col = kind == WALL ? wl_wall(ap, tile, lp, t) : wl_floor(ap, tile, lp, t);
	} else if (bell) {
		col = kind == WALL ? bl_wall(ap, tile, lp, t) : bl_floor(ap, tile, lp, t);
	} else if (kind == WALL && burned) {
		col = bu_wall(ap, tile, lp, t);
	} else if (kind == LIQUID && burned) {
		col = bu_hole(ap, tile, lp, t);
	} else if (kind == WALL && sprout) {
		col = sp_wall(ap, tile, lp, t);
	} else if (kind == LIQUID && sprout) {
		col = sp_gap(ap, tile, lp, t, hole);
		if (hole && col.x < 0.0) col = sp_floor(ap, tile, lp, t);
	} else if (kind != FLOOR && violet) {
		col = kind == WALL ? va_bank(ap, t) : va_sky(ap, tile, lp, t);
	} else if (kind == WALL) {
		col = wall(ap, tile, lp, hole);
	} else if (kind == LIQUID && !seafoam) {
		col = water(ap, tile, lp, t, hole);
	}
	bool wet = kind == LIQUID && !hole;
	bool forest = ground_style == 1;
	bool rocky = ground_style == 2;
	bool pooly = ground_style == 3;
	bool steel = ground_style == 4;
	bool garden = ground_style == 5;
	bool swamp = ground_style == 6;
	bool city = ground_style == 7;
	bool volcano = ground_style == 8;
	bool quarry = ground_style == 9;
	bool cave = ground_style == 10;
	bool hideout = ground_style == 11;
	bool tower = ground_style == 12;
	bool cerulean = ground_style == 13;
	bool plant = ground_style == 14;
	if (lake || whirl || bell) {
	} else if (wet && !burned) {
		col *= water_tint;
	} else if (kind == WALL && pooly && !hole) {
		col = tile_wall(col, ap, tile, lp);
	} else if (kind == WALL && steel && !hole) {
		col = steel_wall(col, ap, tile, lp);
	} else if (kind == WALL && garden && !hole) {
		col = hedge_wall(col, ap, tile, lp);
	} else if (kind == WALL && swamp && !hole) {
		col = palisade_wall(col, ap, tile, lp);
	} else if (kind == WALL && city && !hole) {
		col = building_wall(col, ap, tile, lp);
	} else if (kind == WALL && volcano && !hole) {
		col = volcano_wall(col, ap, tile, lp, t);
	} else if (kind == WALL && quarry && !hole) {
		col = quarry_wall(col, ap, tile, lp);
	} else if (kind == WALL && cave && !hole) {
		col = cave_wall(col, ap, tile, lp, t);
	} else if (kind == WALL && hideout && !hole) {
		col = hideout_wall(col, ap, tile, lp, t);
	} else if (kind == WALL && tower && !hole) {
		col = tower_wall(col, ap, tile, lp, t);
	} else if (kind == WALL && cerulean && !hole) {
		col = cerulean_wall(col, ap, tile, lp, t);
	} else if (kind == WALL && plant && !hole) {
		col = plant_wall(ap, tile, lp, t);
	} else if (kind == WALL && forest) {
		col *= vec3(0.64, 0.72, 0.66); // pedra à sombra da mata
	} else if (kind == WALL && rocky && !hole) {
		// Muro de rocha nua: tira o verde (o musgo e a franja viram pedra) puxando para o cinza quente do chão.
		float lum = dot(col, vec3(0.3, 0.55, 0.15));
		col = mix(vec3(lum) * vec3(1.12, 1.04, 0.92), col, 0.18);
	}
	if (hall >= 0 && (kind == FLOOR || hole)) {
		col = league_tiles(vec2(ap), t);
	} else if (plant && (kind == FLOOR || hole)) {
		col = plant_ground(ap, tile, lp, t);
	} else if (safari && (kind == FLOOR || hole)) {
		bool ledge = false;
		if (kind == FLOOR && min(min(lp.x, 15 - lp.x), min(lp.y, 15 - lp.y)) < 5) col = safari_ledge(ap, tile, lp, t, ledge);
		if (!ledge) col = safari_ground(ap, tile, lp, t);
	} else if (seafoam && (kind != WALL || hole)) {
		col = foam_floor(ap, tile, lp, wet, t);
	} else if (victory && (kind == FLOOR || hole)) {
		col = vi_floor(ap, tile, lp, t, hole ? col.x : 99.0);
	} else if (cianwood && kind == FLOOR) {
		col = cw_floor(ap, tile, lp, t);
	} else if (ecruteak && kind == FLOOR) {
		col = ec_floor(ap, tile, lp, false, t);
	} else if (goldenrod && kind == FLOOR) {
		col = gd_floor(ap, tile, lp, t);
	} else if (alph && kind == FLOOR) {
		col = al_floor(ap, tile, lp, t);
	} else if (azalea && kind == FLOOR) {
		col = az_floor(ap, tile, lp, t);
	} else if (mahogany && kind == FLOOR) {
		col = mh_floor(ap, tile, lp, t);
	} else if (blackthorn && kind == FLOOR) {
		col = bt_ground(ap, tile, lp, t);
	} else if (silver && kind == FLOOR) {
		col = sv_ground(ap, tile, lp, t);
	} else if (olivine && kind == FLOOR) {
		col = ol_floor(ap, tile, lp, t);
	} else if (burned && kind == FLOOR) {
		col = bu_floor(ap, tile, lp, t);
	} else if (sprout && (kind == FLOOR || hole)) {
		if (kind == FLOOR) col = sp_floor(ap, tile, lp, t);
	} else if (violet && kind == FLOOR) {
		col = va_floor(ap, tile, lp, t);
	} else if ((kind == FLOOR || hole) && !lake && !whirl && !bell) {
		col = forest ? forest_ground(ap, tile, lp, t) : (rocky ? rock_ground(ap, tile, lp) : (pooly ? pool_ground(ap, tile, lp, t) : (steel ? steel_ground(ap, tile, lp, t) : (garden ? garden_ground(ap, tile, lp, t) : (swamp ? swamp_ground(ap, tile, lp, t) : (city ? city_ground(ap, tile, lp, t) : (volcano ? volcano_ground(ap, tile, lp, t) : (quarry ? quarry_ground(ap, tile, lp, t) : (cave ? cave_ground(ap, tile, lp, t) : (hideout ? hideout_ground(ap, tile, lp, t) : (tower ? tower_ground(ap, tile, lp, t) : (cerulean ? cerulean_ground(ap, tile, lp, t) : ground(ap, tile, lp, kind, t)))))))))))));
	}
	if (hall >= 0) col = league_relief(col, vec2(ap), t);
	// Clima no mapa (neve, seca, areia, molhado): só em terra e muro; a água fica como está.
	if (!wet && !(violet && kind == WALL) && !lake && !whirl && !bell) {
		col = sc_weather(col, ap, kind == WALL ? 0.35 : 0.0, true, t);
	}
	// Sombra de nuvem em terra (na água vira reflexo, acima). Na mata a copa já cobre o céu.
	if (!wet && !forest && !pooly && !steel && !garden && !swamp && !city && !volcano && !quarry && !cave && !hideout && !tower && !cerulean && !plant && !safari && !seafoam && !victory && !sprout && !alph && !goldenrod && !ecruteak && !mahogany && !cianwood && !burned && !azalea && !(violet && kind == WALL) && !olivine && !lake && !whirl && !blackthorn && !bell && !silver && sc_cloud(vec2(ap) * SC_PX, t) > sc_bayer(ap + ivec2(2, 1))) {
		col *= CLOUD_SHADE;
	}
	COLOR = vec4(col, 1.0);
}
