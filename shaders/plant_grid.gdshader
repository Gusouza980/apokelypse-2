shader_type canvas_item;
render_mode unshaded, blend_mix;

// Golpes da rede na luta final da Usina que nascem do piso (S1g; scripts/plant_moves_art.gd põe os quads e os uniforms):
// - KIND_CABLE: a corrente DENTRO da canaleta de 44 px (22 px de arte), de pilar a pilar. Aviso: as divisas dizem para onde
//   ela vai e uma centelha corre a barra como um pavio, deixando o cobre em brasa; ela chega ao fim no instante do choque.
//   Golpe: o arco vivo enche a canaleta. Eco: a barra esfria em brasa e fumaça.
// - KIND_LINK: o fio de raio que vai do pouso do mergulho ao cabo que ele energiza (não fere: fino, sem contorno).
// - KIND_POLE: Polaridade. O piso vira chapas com o sinal gravado: "+" âmbar vai descarregar, "−" verde-água é o lado
//   seguro. A carga fecha da moldura da chapa para o sinal até a descarga; os arcos saltam de chapa a chapa. Depois os sinais trocam.
// A forma é a de scripts/arena_plant.gd (mesmas contas), na grade de arte. GL Compatibility: só texelFetch.

#include "res://shaders/elite_common.gdshaderinc"

#include "res://shaders/plant_volt_common.gdshaderinc"

const int CABLES = 18;
const int KIND_CABLE = 0;
const int KIND_LINK = 1;
const int KIND_POLE = 2;
const float FULL = 0.9; // s do aviso em que a centelha corre a barra (o primeiro cabo do circuito)

uniform vec3 hero = vec3(0.0); // janela em volta do jogador quando o desenho passa por cima dele (no escuro): centro, raio
uniform vec4 seg[CABLES]; // de onde a corrente vem (xy) e para onde vai (zw)
uniform vec4 cst[CABLES]; // s até o choque, s de choque que faltam, s de eco que faltam, duração do aviso
uniform float half_w = 22.0; // meia-largura da canaleta (`cable_w` / 2)
uniform vec4 link = vec4(0.0);
uniform float clock = 0.0; // s
uniform vec4 pole = vec4(0.0); // centro (xy), raio aberto, largura da faixa
uniform vec4 pole_d = vec4(1.0, 0.0, 0.0, 0.0); // rumo das faixas (xy), lado que vai descarregar, descargas que faltam
uniform vec4 pole_t = vec4(0.0, 9.0, 0.0, 0.0); // fração do aviso, s desde a última descarga, lado dela

vec4 cable(Hz h, int e, float fr) {
	vec2 a = seg[e].xy;
	vec2 d = seg[e].zw - a;
	float len = length(d);
	d /= max(len, 1.0);
	vec2 rel = h.cw - a;
	vec2 p = vec2(dot(rel, d), dot(rel, vec2(-d.y, d.x)));
	if (p.x < 0.0 || p.x > len || abs(p.y) > half_w) {
		return vec4(0.0);
	}
	vec2 o = vec2(floor(p.x / PX), floor(p.y / PX + 0.5));
	float ay = abs(o.y);
	float wall = floor(half_w / PX) - 1.0;
	vec4 st = cst[e];
	float seed = float(e) * 1.7;
	if (st.y > 0.0) {
		// o arco vivo
		float beat = mod(o.x - fr * 7.0, 46.0);
		if (beat < 9.0 && ay <= 5.0 - abs(beat - 4.5)) {
			return vec4(1.0); // a carga que passa, em losango
		}
		int lv = pv_bolt(o, 9.0, wall - 3.0, seed + fr, 1.7);
		if (lv == 0) {
			lv = pv_bolt(o + vec2(5.0, 0.0), 13.0, wall - 2.0, seed + 5.0 + floor(fr * 0.5), 0.6);
		}
		if (lv > 0) {
			return pv_volt(lv, false);
		}
		if (ay >= wall) {
			return vec4(mod(o.x + fr * 3.0, 7.0) < 5.0 ? (ay > wall ? PV_INK : PV_PALE) : PV_GOLD, 1.0);
		}
		if (ay <= 1.0) {
			return vec4(PV_PALE, 1.0);
		}
		return bayer2(h.cell) < 0.5 ? vec4(PV_RAMP[PR_COPPER * 4 + 1], 1.0) : vec4(PV_INK, 0.8);
	}
	if (st.x > 0.0) {
		float u = clamp(1.0 - st.x / FULL, 0.0, 1.0);
		bool hot = u > 0.72 && mod(fr, 2.0) < 1.0;
		float front = len * min(1.0, u / 0.94);
		if (u > 0.0) {
			vec4 s = pv_put(h, pv_snap(a + d * front), d, mod(fr, 2.0) < 1.0 ? 8 : PV_SPARK, PR_VOLT, 0);
			if (s.a > 0.0 && abs(p.y) < half_w - PX) {
				return s;
			}
		}
		// paredes da canaleta acesas: a área exata
		if (ay >= wall) {
			bool dash = mod(o.x - fr * 2.0, 10.0) < 7.0;
			return ay > wall ? vec4(PV_INK, dash ? 1.0 : 0.6) : (dash ? vec4(hot ? PV_PALE : (p.x < front ? PV_GOLD : PV_WARN), 1.0) : vec4(0.0));
		}
		if (p.x < front) {
			// o cobre em brasa atrás da centelha
			if (ay <= 2.0) {
				return vec4(hot ? vec3(1.0) : (mod(o.x - fr * 4.0, 12.0) < 4.0 ? PV_PALE : PV_GOLD), 1.0);
			}
			if (ay == 3.0) {
				return vec4(PV_INK, 1.0);
			}
			int lv = pv_bolt(o, 7.0, 6.0, seed + fr, 0.4);
			if (lv >= 2 && front - p.x < 90.0) {
				return vec4(PV_PALE, 1.0);
			}
			return bayer4(h.cell) < 0.2 + 0.2 * u ? vec4(PV_WARN, 1.0) : vec4(0.0);
		}
		// divisas: o rumo da corrente
		float c = mod(o.x + ay - fr * 1.0, 20.0);
		if (ay <= 6.0 && c < 4.0) {
			return vec4(c < 1.0 || c >= 3.0 ? PV_INK : (u > 0.0 ? PV_GOLD : PV_WARN), 1.0);
		}
		return vec4(0.0);
	}
	if (st.z > 0.0) {
		float q = 1.0 - st.z / 0.5;
		vec2 c = a + d * (floor(p.x / 90.0) + 0.5) * 90.0;
		vec4 s = pv_smoke(h, pv_snap(c - vec2(0.0, 4.0 + q * 14.0)), min(2.0, floor(q * 3.0)));
		if (s.a > 0.0) {
			return s;
		}
		if (ay <= 2.0 && bayer4(h.cell) > q - 0.05) {
			return vec4(PV_RAMP[PR_EMBER * 4 + (q < 0.35 ? 3 : (q < 0.7 ? 2 : 1))], 1.0);
		}
	}
	return vec4(0.0);
}

vec4 linkw(Hz h, float fr) {
	vec2 d = link.zw - link.xy;
	float len = length(d);
	d /= max(len, 1.0);
	vec2 rel = h.cw - link.xy;
	vec2 o = floor(vec2(dot(rel, d), dot(rel, vec2(-d.y, d.x))) / PX + 0.5);
	if (o.x < 0.0 || o.x * PX > len || mod(o.x - fr * 4.0, 16.0) > 10.0) {
		return vec4(0.0);
	}
	int lv = pv_bolt(o, 7.0, 4.0, floor(fr * 0.5), 0.5);
	return lv >= 2 ? vec4(lv == 3 ? PV_PALE : PV_WARN, 1.0) : vec4(0.0);
}

vec4 poles(Hz h, float fr) {
	vec2 rel = h.cw - pole.xy;
	if (dot(rel, rel) > pole.z * pole.z) {
		return vec4(0.0);
	}
	vec2 ax = pole_d.xy;
	vec2 ay = vec2(-ax.y, ax.x);
	vec2 p = vec2(dot(rel, ax), dot(rel, ay));
	float k = floor(p.x / pole.w);
	float side = mod(k, 2.0);
	float edge = min(p.x - k * pole.w, (k + 1.0) * pole.w - p.x); // px até a borda da faixa
	bool live = pole_t.y < 0.3 && side == pole_t.z;
	bool on = pole_d.w > 0.5;
	bool hot = on && side == pole_d.z;
	float cs = pole.w * 0.5; // duas chapas por faixa, alinhadas a ela
	vec2 id = floor(p / cs);
	vec2 q = (p - (id + 0.5) * cs) / PX; // do meio da chapa, em px de arte
	vec2 mid = pv_snap(pole.xy + (ax * (id.x + 0.5) + ay * (id.y + 0.5)) * cs);
	float hs = cs * 0.5 / PX;
	float rim = floor(hs - max(abs(q.x), abs(q.y))); // px de arte até a junta da chapa
	vec2 east = vec2(1.0, 0.0);
	if (live) {
		float f = floor(pole_t.y * E4_FPS + 0.001);
		vec4 s = pv_put(h, mid, east, PV_PLUS_L, PR_VOLT, f < 2.0 ? 2 : 0);
		if (s.a > 0.0) {
			return s;
		}
		// arcos de chapa a chapa: cruzam pelo sinal nos dois sentidos, só dentro da faixa
		float w = f < 1.0 ? 2.4 : 1.2;
		int lv = pv_bolt(vec2(floor(p.y / PX), floor(q.x + 0.5)), 9.0, 7.0, id.x + fr, w);
		if (lv == 0) {
			lv = pv_bolt(vec2(floor(p.x / PX), floor(q.y + 0.5)), 8.0, 6.0, id.y + fr * 1.7, w * 0.7);
		}
		if (lv == 0) {
			lv = pv_bolt(vec2(floor(p.y / PX), rim - 2.0), 7.0, 3.0, id.x * 3.0 + fr, 0.6);
		}
		if (lv > 0) {
			return pv_volt(lv, f < 1.0);
		}
		if (edge < PX * 2.0) {
			return vec4(edge < PX ? PV_INK : PV_PALE, 1.0);
		}
		return bayer4(h.cell) < (f < 1.0 ? 0.7 : 0.25) ? vec4(f < 1.0 ? PV_PALE : PV_GOLD, 1.0) : vec4(0.0);
	}
	if (on) {
		float u = pole_t.x;
		bool blink = hot && u > 0.72 && mod(fr, 2.0) < 1.0;
		// a junta isolada entre as faixas: dentes âmbar do lado que vai ferir, fio verde-água do lado seguro
		if (edge < PX * 4.0) {
			if (edge < PX) {
				return vec4(PV_INK, 1.0);
			}
			if (hot) {
				return mod(floor(p.y / PX) + floor(edge / PX) - fr * 2.0, 14.0) < 8.0 ? vec4(blink ? vec3(1.0) : PV_GOLD, 1.0) : vec4(PV_INK, 1.0);
			}
			return edge < PX * 3.0 ? vec4(edge < PX * 2.0 ? PV_SAFE_L : PV_SAFE, 1.0) : vec4(0.0);
		}
		vec4 s = pv_put(h, mid, east, hot ? PV_PLUS_L : PV_MINUS, hot ? (u < 0.25 ? PR_COPPER : PR_VOLT) : PR_SAFE, blink ? 2 : 0);
		if (s.a > 0.0) {
			return s;
		}
		if (hot) {
			// a chapa: moldura acesa e a carga que fecha da junta para o sinal
			if (rim < 1.0) {
				return vec4(PV_INK, 1.0);
			}
			if (rim < 2.0) {
				return vec4(blink ? PV_PALE : PV_WARN, 1.0);
			}
			float level = floor(u * 9.0) * 2.0;
			if (rim < level + 1.0) {
				if (rim >= level) {
					return vec4(blink ? vec3(1.0) : PV_GOLD, 1.0);
				}
				return bayer4(h.cell) < 0.3 ? vec4(PV_WARN, 1.0) : vec4(0.0);
			}
			// centelhas que saltam da moldura quando está quase
			if (u > 0.5 && rim < level + 7.0 && h21(id + floor(fr * 0.5)) < 0.5) {
				int lv = pv_bolt(vec2(floor(p.y / PX), rim - level - 3.0), 5.0, 2.0, fr + id.y, 0.4);
				if (lv >= 2) {
					return vec4(PV_PALE, 1.0);
				}
			}
		}
	}
	// eco da faixa que acabou de descarregar (já do lado seguro): juntas em brasa
	if (pole_t.y < 0.8 && side == pole_t.z && rim < 2.0) {
		float z = (pole_t.y - 0.3) / 0.5;
		if (bayer4(h.cell) > z) {
			return vec4(PV_RAMP[PR_EMBER * 4 + (z < 0.4 ? 3 : 2)], 1.0);
		}
	}
	return vec4(0.0);
}

void fragment() {
	int slot = int(v_slot + 0.5);
	int kind = slot / 32;
	Hz h;
	h.cell = floor(v_world / PX);
	h.cw = (h.cell + 0.5) * PX;
	vec2 hd = h.cw - hero.xy;
	if (dot(hd, hd) < hero.z * hero.z) {
		discard;
	}
	float fr = floor(clock * E4_FPS);
	vec4 col = kind == KIND_POLE ? poles(h, fr) : (kind == KIND_LINK ? linkw(h, fr) : cable(h, slot % 32, fr));
	if (col.a <= 0.001) {
		discard;
	}
	COLOR = col;
}
