shader_type canvas_item;

// O ar da Câmara Funda das Ilhas Espuma (roteiro "Articuno — O Gelo que Respira", plano
// docs/plans/2026-12-11-articuno-pixel-art.md): o feixe de luz do buraco do teto (uma faixa inclinada
// pontilhada que sobe do oval do lago para o alto-esquerda e rareia em 3 bandas) e a neve (flocos de
// 1 px de arte, alguns de 2, em duas camadas). A neve anda por um relógio próprio (`snow_t`, em px de
// arte caídos): para no ar quando ele para e volta quando ele volta. `spread` = 0 deixa a neve só no
// feixe e no oval (a luta); 1 espalha pela gruta toda (o despertar). Tudo em passos de 1 px de arte, cores
// da paleta, sem alfa parcial. Um quad só (sem ler a tela). GL Compatibility.

uniform float snow_t = 0.0;
uniform float density = 0.0;   // 0 sem neve … 1
uniform float spread = 0.0;    // 0: só no feixe e no oval; 1: a gruta inteira
uniform float beam = 1.0;      // 0 esconde o feixe
uniform float light = 1.0;
uniform vec2 oval_c = vec2(24.0, -40.0);
uniform vec2 oval_r = vec2(120.0, 84.0);
uniform float lean = 0.6;      // px para a esquerda por px de subida
uniform float beam_h = 300.0;  // altura do feixe acima do centro do oval (px de mundo)
uniform float cave_r = 372.0;
uniform vec4 c_light_a : source_color = vec4(0.949, 0.984, 1.0, 1.0); // #f2fbff
uniform vec4 c_snow : source_color = vec4(0.863, 0.925, 0.965, 1.0);  // #dcecf6
uniform vec4 c_frost1 : source_color = vec4(0.659, 0.824, 0.910, 1.0); // #a8d2e8

varying vec2 world;

void vertex() {
	world = VERTEX;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 a = floor(world / 2.0);
	vec2 oc = floor(oval_c / 2.0);
	float up = oc.y - a.y;                       // px de arte acima do centro do oval
	float k = a.x + floor(lean * up);            // constante ao longo do eixo do feixe
	float across = abs(k - oc.x) / (oval_r.x * 0.5);
	vec2 o = (world - oval_c) / oval_r;
	bool in_oval = dot(o, o) < 1.0;
	bool in_beam = up >= 0.0 && up < beam_h * 0.5 && across < 1.0;
	vec4 col = vec4(0.0);
	if (beam > 0.5 && in_beam) {
		// feixe pontilhado: uma retícula inclinada de pontos de 1 px, que rareia em 3 bandas para cima
		float pitch = up < beam_h * 0.2 ? 4.0 : (up < beam_h * 0.36 ? 6.0 : 8.0);
		if (across > 0.78) {
			pitch += 2.0;
		}
		float row = floor(a.y / pitch);
		if (mod(a.y, pitch) < 0.5 && mod(k + mod(row, 2.0) * floor(pitch * 0.5), pitch) < 0.5) {
			col = c_light_a;
		}
	}
	// a neve: cheia no feixe e no oval; no resto da gruta, só a fração `spread`
	float dens = density * (in_oval || in_beam ? 1.0 : (length(world) < cave_r ? spread : 0.0));
	if (dens > 0.01) {
		for (int layer = 0; layer < 2; layer++) {
			float fall = floor(snow_t * (layer == 0 ? 1.0 : 0.62));
			vec2 size = layer == 0 ? vec2(11.0, 13.0) : vec2(17.0, 19.0);
			vec2 q = vec2(k + float(layer) * 5.0, a.y - fall);
			vec2 cell = floor(q / size);
			vec2 l = q - cell * size;
			if (hash(cell + float(layer) * 9.7) < 0.55 * dens) {
				float dx = floor(hash(cell + 7.1) * (size.x - 1.0));
				float dy = floor(hash(cell + 3.3) * (size.y - 1.0));
				bool big = layer == 0 && hash(cell + 1.7) < 0.3;
				if (l.y == dy && (l.x == dx || (big && l.x == dx + 1.0))) {
					col = layer == 0 ? c_snow : c_frost1;
				}
			}
		}
	}
	if (col.a < 0.5) {
		discard;
	}
	COLOR = vec4(col.rgb * light, 1.0);
}
