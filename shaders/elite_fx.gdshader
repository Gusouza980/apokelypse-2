shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// Visual do elite no mundo (plano 2026-12-08-elites, E3). Um quad centrado na origem do nó, de meio-lado `extent` px de
// mundo, sem textura e sem ler a tela (sem cópia de tela). Tudo preso à grade de px de arte (ART = 2 px de mundo) e com
// degraus pontilhados (Bayer 4x4 da mega), como o resto do jogo. Saída em alfa pré-multiplicado: o que é "chão" cobre com
// alfa (escurece/colore) e o que é "luz" soma (alfa 0), sem esconder a horda.
// mode 0 aura (chão, sob os sprites): elipse no pé na cor do afixo, anel de runas que gira e respira; `pulse` clareia
//        (degrau do Furioso); `shield` acende faíscas amarelas no anel (Escudo de Raios).
// mode 1 presságio (chão): o chão racha em placas a partir do centro (`p` de 0 a 1 abre as rachaduras), luz sai das fendas,
//        mancha queimada; `fade` (0..1) apaga depois que o elite surge.
// mode 2 poça do Trampeiro (chão): `age`, `warn`, `life`: aviso branco tracejado e depois a gosma na cor do afixo, com
//        bolhas; esmaece no fim. Círculo de raio `radius` (o mesmo da lentidão).
// mode 3 ponto do Salto (chão): sigilo em losango que gira e quatro setas que fecham para o centro (`p` de 0 a 1).
// mode 4 ondas do grito (sobre os sprites, só luz): até 3 anéis (`ages`, < 0 = não saiu) de raio final `radius` em
//        `travel` s, com frente branca, faixa na cor do afixo e rastro pontilhado; somem ao crescer.
// mode 5 pilar do presságio (sobre os sprites, só luz): coluna de luz fina que sobe do ponto e engrossa com `p`.
// GL Compatibility: só aritmética e laços de limite constante.

#include "res://shaders/mega_dither.gdshaderinc"

uniform int mode = 0;
uniform vec2 extent = vec2(48.0, 48.0);
uniform vec3 tint = vec3(1.0, 0.5, 0.2);
uniform float t = 0.0;      // relógio do visual (s)
uniform float p = 0.0;      // progresso (presságio, Salto, pilar)
uniform float fade = 0.0;   // apagar (presságio depois da chegada)
uniform float pulse = 0.0;  // clarão do Furioso (aura)
uniform float shield = 0.0; // Escudo de Raios ativo (aura)
uniform float radius = 34.0;
uniform float age = 0.0;
uniform float warn = 0.6;
uniform float life = 9.0;
uniform vec3 ages = vec3(-1.0);
uniform float travel = 0.6;

const float ART = 2.0;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float ef_hash(vec2 q) {
	vec3 p3 = fract(vec3(q.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 ef_hash2(vec2 q) {
	return vec2(ef_hash(q), ef_hash(q + 17.31));
}

float ef_noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(ef_hash(i), ef_hash(i + vec2(1.0, 0.0)), f.x), mix(ef_hash(i + vec2(0.0, 1.0)), ef_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Distância até a borda da célula de Voronoi mais próxima (rachaduras em placas).
float ef_crack(vec2 q) {
	vec2 n = floor(q);
	vec2 f = fract(q);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = ef_hash2(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}
	md = 8.0;
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 o = ef_hash2(n + g);
			vec2 r = g + o - f;
			if (dot(mr - r, mr - r) > 0.00001) {
				md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
			}
		}
	}
	return md;
}

// Degrau pontilhado (wx_dq do clima): `a` em `levels` degraus com o limiar Bayer do px de arte `g`.
float ef_dq(float a, vec2 g, float levels) {
	return clamp(floor(a * levels + mega_bayer4(g)) / levels, 0.0, 1.0);
}

// Cobre (cor com alfa) por cima do acumulado, em pré-multiplicado.
void ef_over(inout vec4 acc, vec3 col, float a) {
	acc.rgb = col * a + acc.rgb * (1.0 - a);
	acc.a = a + acc.a * (1.0 - a);
}

void fragment() {
	vec2 g = floor(local / ART);          // px de arte
	vec2 q = (g + 0.5) * ART;             // centro do px de arte, em px de mundo
	vec4 acc = vec4(0.0);
	vec3 hot = mix(tint, vec3(1.0), 0.65);
	vec3 deep = tint * 0.45;
	if (mode == 0) {
		// Aura no chão: elipse achatada (0,45) de raio `radius`.
		vec2 e = q / vec2(radius, radius * 0.45);
		float r = length(e);
		float ang = atan(e.y, e.x);
		float breath = 0.5 + 0.5 * sin(t * 3.6);
		float glow = exp(-r * r * 2.0) * (0.3 + 0.15 * breath + 0.35 * pulse);
		ef_over(acc, mix(deep, tint, 0.6), ef_dq(glow * 2.0, g, 4.0) * 0.55);
		acc.rgb += tint * ef_dq(exp(-r * r * 3.0) * (0.15 + 0.1 * breath), g, 3.0);
		// Anel externo de runas: tracinhos que giram.
		float band = 1.0 - smoothstep(0.0, 0.09, abs(r - 1.0));
		float dash = step(0.38, fract(ang * 9.0 / 6.2832 + t * 0.22));
		float ring = band * dash;
		ef_over(acc, mix(tint, hot, 0.3 + 0.5 * pulse), ring * (0.85 + 0.15 * breath));
		acc.rgb += tint * ring * 0.3;
		ef_over(acc, vec3(0.05, 0.03, 0.06), (1.0 - smoothstep(0.0, 0.07, abs(r - 1.12))) * 0.35);
		// Anel interno pontilhado, girando ao contrário.
		float band2 = 1.0 - smoothstep(0.0, 0.08, abs(r - 0.62));
		float dots = step(0.7, fract(ang * 6.0 / 6.2832 - t * 0.4));
		ef_over(acc, hot, band2 * dots * (0.45 + 0.4 * breath));
		// Faíscas do escudo: pontos amarelos que piscam no anel.
		if (shield > 0.0) {
			float cell = floor(ang * 14.0 / 6.2832 + 7.0);
			float on = step(0.72, ef_hash(vec2(cell, floor(t * 12.0))));
			float spark = (1.0 - smoothstep(0.0, 0.12, abs(r - 1.0 - 0.06 * sin(cell)))) * on;
			acc.rgb += vec3(1.0, 0.88, 0.3) * spark * 0.9;
		}
		acc.rgb += hot * pulse * exp(-r * r * 1.5) * 0.4;
	} else if (mode == 1) {
		// Presságio: chão rachado (placas de Voronoi) que abre do centro para fora.
		vec2 e = q / vec2(1.0, 0.55);         // chão achatado
		float r = length(e);
		float reach = 78.0 * smoothstep(0.0, 1.0, p);
		float live = 1.0 - fade;
		// Mancha escura de queimado, crescendo junto.
		float scorch = (1.0 - smoothstep(reach * 0.4, reach * 0.95 + 1.0, r)) * 0.62;
		ef_over(acc, vec3(0.07, 0.04, 0.05), ef_dq(scorch, g, 4.0) * live);
		// Rachaduras: 6 raios principais tortos que partem do centro e se ramificam; perto do centro o chão estilhaça em placas.
		float ang = atan(e.y, e.x);
		float ray = 0.0;
		float glow = 0.0;
		for (int i = 0; i < 6; i++) {
			float a0 = float(i) * 1.0472 + 0.3 + (ef_hash(vec2(float(i), 3.0)) - 0.5) * 0.6;
			a0 += (ef_noise(vec2(r * 0.07, float(i) * 3.1)) - 0.5) * 0.9;
			float len = reach * (0.7 + 0.3 * ef_hash(vec2(float(i), 9.0)));
			float da = abs(mod(ang - a0 + 3.1416, 6.2832) - 3.1416) * r;
			float w = mix(2.6, 0.9, clamp(r / max(len, 1.0), 0.0, 1.0));
			ray = max(ray, (1.0 - step(w, da)) * (1.0 - step(len, r)));
			glow = max(glow, (1.0 - smoothstep(w, w + 6.0, da)) * (1.0 - smoothstep(len * 0.8, len, r)));
			// Galho: sai do meio do raio, abre para um lado.
			float b0 = a0 + (ef_hash(vec2(float(i), 5.0)) > 0.5 ? 0.45 : -0.45) * smoothstep(len * 0.35, len, r);
			float db = abs(mod(ang - b0 + 3.1416, 6.2832) - 3.1416) * r;
			ray = max(ray, (1.0 - step(0.9, db)) * step(len * 0.4, r) * (1.0 - step(len * 0.85, r)));
		}
		float d = ef_crack(e / 18.0) * 18.0;
		float plates = (1.0 - step(1.0, d)) * (1.0 - smoothstep(reach * 0.25, reach * 0.45, r));
		float crack = max(ray, plates) * step(2.0, r);
		float beat = 0.6 + 0.4 * sin(t * 9.0 - r * 0.15);
		float heat = exp(-r / 40.0);
		ef_over(acc, vec3(0.04, 0.02, 0.03), crack * 0.9 * live);
		ef_over(acc, mix(tint, hot, heat), crack * clamp((0.45 + 0.45 * beat) * (0.4 + 0.8 * p), 0.0, 1.0) * live);
		// Brilho em volta das fendas (meio px de arte para cada lado).
		acc.rgb += tint * ef_dq(glow * (1.0 - crack) * 0.5, g, 3.0) * (0.4 + 0.6 * p) * live;
		// Luz que vaza do miolo, cada vez mais forte.
		float core = exp(-r * r / (260.0 + 900.0 * p)) * (0.25 + 0.55 * p) * (0.75 + 0.25 * beat);
		acc.rgb += tint * ef_dq(core, g, 5.0) * live;
	} else if (mode == 2) {
		float r = length(q);
		if (age < warn) {
			// Aviso: círculo branco tracejado que pisca e um véu fraco.
			float ang = atan(q.y, q.x);
			float edge = 1.0 - smoothstep(0.0, ART * 1.0, abs(r - radius));
			float dash = step(0.45, fract(ang * 10.0 / 6.2832 - t * 0.6));
			float blink = 0.65 + 0.35 * sin(age * 22.0);
			ef_over(acc, vec3(1.0), edge * dash * blink);
			ef_over(acc, vec3(1.0), ef_dq((1.0 - smoothstep(0.0, radius, r)) * 0.4, g, 4.0) * 0.22 * blink);
		} else {
			float since = age - warn;
			float grow = smoothstep(0.0, 0.25, since);
			float out_k = 1.0 - smoothstep(life - 1.2, life, age);
			float ang = atan(q.y, q.x);
			float wob = ef_noise(vec2(ang * 2.0 + 10.0, since * 0.6)) * 0.12 + ef_noise(vec2(ang * 5.0, since * 1.3)) * 0.05;
			float edge_r = radius * (0.88 + wob) * (0.35 + 0.65 * grow) * (0.85 + 0.15 * out_k);
			float inside = 1.0 - step(edge_r, r);
			float rim = inside * step(edge_r - ART * 1.5, r);
			float depth = 1.0 - r / max(edge_r, 1.0);
			// Gosma: escura no meio, mais viva na borda, manchas pela superfície.
			float blot = ef_noise(q / 9.0 + vec2(since * 0.2, 0.0));
			vec3 goo = mix(tint * 0.55, tint * 0.8, step(0.55, blot));
			ef_over(acc, goo, inside * ef_dq(0.55 + 0.25 * (1.0 - depth), g, 4.0) * 0.82 * out_k);
			ef_over(acc, mix(tint, hot, 0.25), rim * 0.95 * out_k);
			// Brilho molhado em cima à esquerda.
			float shine = inside * (1.0 - smoothstep(0.0, edge_r * 0.25, length(q - vec2(-edge_r * 0.35, -edge_r * 0.4))));
			ef_over(acc, vec3(1.0), step(0.5, shine) * 0.55 * out_k);
			// Bolhas: células que crescem e estouram.
			vec2 cell = floor(q / 14.0);
			float h = ef_hash(cell);
			float ph = fract(since * (0.5 + h) + h * 7.0);
			vec2 cc = (cell + 0.5) * 14.0 + (ef_hash2(cell) - 0.5) * 6.0;
			float br = ph * 4.0;
			float bub = (1.0 - step(br, length(q - cc))) * step(br - ART, length(q - cc)) * step(0.45, h) * inside;
			ef_over(acc, hot, bub * 0.8 * out_k * step(ph, 0.92));
		}
	} else if (mode == 3) {
		// Ponto do Salto: losango que gira e quatro setas que fecham.
		vec2 e = q / vec2(1.0, 0.6);
		float rot = t * 2.2;
		vec2 rq = mat2(vec2(cos(rot), sin(rot)), vec2(-sin(rot), cos(rot))) * e;
		float dia = abs(rq.x) + abs(rq.y);
		float size = mix(30.0, 18.0, p);
		float sigil = (1.0 - smoothstep(0.0, ART * 1.0, abs(dia - size))) + (1.0 - smoothstep(0.0, ART * 0.8, abs(dia - size * 0.55))) * 0.7;
		ef_over(acc, vec3(0.06, 0.03, 0.1), (1.0 - smoothstep(size * 0.6, size * 1.2, length(e))) * 0.35);
		ef_over(acc, mix(tint, hot, p), clamp(sigil, 0.0, 1.0) * (0.8 + 0.2 * sin(t * 14.0)));
		acc.rgb += tint * clamp(sigil, 0.0, 1.0) * 0.4;
		float far = mix(46.0, 20.0, p * p);
		for (int k = 0; k < 4; k++) {
			float a = float(k) * 1.5708 + 0.7854;
			vec2 dir = vec2(cos(a), sin(a));
			vec2 rel = e - dir * far;
			float along = dot(rel, -dir);
			float side = abs(dot(rel, vec2(-dir.y, dir.x)));
			float chev = step(0.0, along) * step(along, 7.0) * (1.0 - step(ART * 1.2, abs(side - along * 0.9 + 1.0)));
			ef_over(acc, hot, chev);
		}
		acc.rgb += tint * exp(-dot(e, e) / 90.0) * (0.3 + 0.6 * p);
	} else if (mode == 4) {
		// Ondas: anéis de luz (só somam: alfa 0) com frente branca de 2 px de arte, faixa grossa na cor do afixo que se
		// quebra em pedaços de energia, rastro pontilhado e uma franja escura fina por dentro (lê sobre chão claro).
		float r = length(q);
		float ang = atan(q.y, q.x);
		for (int i = 0; i < 3; i++) {
			float a = ages[i];
			if (a < 0.0 || a > travel) {
				continue;
			}
			float u = a / travel;
			float front = radius * (1.0 - (1.0 - u) * (1.0 - u));
			float k = pow(1.0 - u, 1.2);
			float d = front - r; // > 0: atrás da frente
			float rough = ef_noise(vec2(ang * 11.0 + float(i) * 7.0, a * 5.0));
			float lead = (1.0 - step(ART, abs(d - ART * 0.5))) * (0.7 + 0.3 * rough);
			float bandw = (8.0 + 18.0 * u) * (0.6 + 0.8 * rough);
			float band = step(0.0, d) * (1.0 - smoothstep(bandw * 0.4, bandw, d));
			float trail = step(0.0, d) * (1.0 - smoothstep(bandw, bandw + 26.0 + 30.0 * u, d));
			vec3 c = vec3(0.0);
			c += vec3(1.0, 0.98, 0.94) * lead * 1.1;
			c += tint * ef_dq(band * (0.6 + 0.4 * rough), g, 4.0) * 1.5;
			c += tint * ef_dq(trail * 0.45 * rough, g, 4.0);
			// Franja fria por fora da frente (aberração de cor).
			c += vec3(0.4, 0.6, 1.0) * (1.0 - step(ART, abs(d + ART * 1.5))) * 0.45;
			acc.rgb += c * k;
			float inner = step(bandw, d) * (1.0 - step(bandw + ART * 1.5, d));
			ef_over(acc, tint * 0.12, inner * 0.5 * k);
		}
	} else {
		// Pilar do presságio: coluna fina que sobe do ponto, sem ultrapassar `extent`.
		float h = -q.y;                       // altura acima do ponto
		float w = mix(3.0, 12.0, p) * (1.0 + 0.25 * sin(t * 18.0 + h * 0.08));
		float body = (1.0 - smoothstep(w * 0.4, w, abs(q.x))) * step(0.0, h);
		float top = 1.0 - smoothstep(extent.y * 0.4, extent.y * 0.98, h);
		float flick = 0.7 + 0.3 * ef_noise(vec2(h * 0.05 - t * 6.0, 0.0));
		float core = (1.0 - step(ART * 0.75 + p * ART, abs(q.x))) * step(0.0, h);
		float base = exp(-dot(q / vec2(1.0, 0.5), q / vec2(1.0, 0.5)) / (120.0 + 200.0 * p));
		vec3 c = tint * ef_dq(body * top * flick * (0.35 + 0.65 * p), g, 4.0) * 1.2 + mix(tint, vec3(1.0), 0.4) * core * top * p * 0.7 + tint * base * 0.6 * p;
		acc.rgb += c * (1.0 - fade);
	}
	COLOR = acc;
}
