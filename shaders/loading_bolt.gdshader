shader_type canvas_item;
render_mode blend_mix, unshaded;

// Choque do Trovão da tela de loading (plano 2026-12-03-loading-pikachu): raios em ziguezague pixelados
// das bochechas do Pikachu (`from`) até a bobina da bateria (`to`), refeitos 20 vezes por segundo, com
// halo, um galho, a estrela do impacto, estalos nas bochechas e faíscas que caem do impacto e quicam
// no chão. Tudo em px de arte (`art` px de tela) relativos ao canto deste retângulo; paleta electric
// do jogo (electric_common).

#include "res://shaders/electric_common.gdshaderinc"

uniform vec2 rect_size = vec2(330.0, 240.0);
uniform float art = 4.0;
uniform float clock = 0.0;
uniform vec2 from = vec2(10.0, 50.0);
uniform vec2 to = vec2(80.0, 30.0);
uniform float ground = 78.0;
uniform float power = 1.0; // 0 = sem raio; 1 = raio cheio
uniform float cheek = 0.0; // 1 = estalos nas bochechas (pose de carga)
uniform float sparks = 1.0;

const float SPARKS = 7.0;
const float SPARK_T = 0.7;
const float GRAV = 260.0;

// Uma faísca: nasce no impacto, voa para a frente do Pikachu e quica no chão (restituição 0,45).
vec2 spark_pos(float i, float t, float seed, out float vy_out) {
	float vx = mix(-45.0, 14.0, hash3(i, seed, 3.0));
	float vy = -mix(25.0, 65.0, hash3(i, seed, 4.0));
	vec2 o = to;
	float drop = ground - 1.0 - o.y;
	// Primeiro toque no chão: o.y + vy t + g t²/2 = ground.
	float tb = (-vy + sqrt(vy * vy + 2.0 * GRAV * drop)) / GRAV;
	float y;
	if (t < tb) {
		y = o.y + vy * t + 0.5 * GRAV * t * t;
		vy_out = vy + GRAV * t;
	} else {
		float v2 = -(vy + GRAV * tb) * 0.45;
		float t2 = t - tb;
		y = min(ground - 1.0, ground - 1.0 + v2 * t2 + 0.5 * GRAV * t2 * t2);
		vy_out = v2 + GRAV * t2;
	}
	float x = o.x + vx * t * (t < tb ? 1.0 : 0.8);
	return vec2(x, y);
}

void fragment() {
	vec2 p = floor(UV * rect_size / art);
	vec2 c = p + 0.5;
	vec4 outc = vec4(0.0);
	float frame = floor(clock * 20.0);
	if (power > 0.0) {
		// Raio principal e um segundo, mais fino, com outra semente.
		for (int b = 0; b < 2; b++) {
			float seed = frame * 2.0 + float(b);
			if (b == 1 && hash3(frame, 5.0, 1.0) > power * 0.8) continue;
			float al; float sd; float last; vec2 p2;
			float amp = b == 0 ? 7.0 : 5.0;
			float dd = jag(c, from, to, seed, amp, 0.5, frame, al, sd, last, p2);
			// Galho curto saindo do 2º ponto.
			vec2 bdir = normalize(to - from);
			vec2 tip = p2 + vec2(bdir.y, -bdir.x) * (hash3(seed, 9.0, 2.0) < 0.5 ? -7.0 : 7.0) + bdir * 5.0;
			float bal; float bsd;
			float bd = seg_d(c, p2, tip, bal, bsd);
			float core = b == 0 ? 0.9 : 0.55;
			float k = power;
			if (dd < core) outc = vec4(C5, 1.0);
			else if (dd < core + 1.0 && outc.a < 1.0) outc = vec4(b == 0 ? C4 : C3, 1.0);
			else if (dd < core + 2.2 && outc.a < 0.9) outc = vec4(C3, 0.55 * k);
			else if (dd < core + 4.0 && outc.a < 0.4 && mod(p.x + p.y, 2.0) == 0.0) outc = vec4(C2, 0.35 * k);
			if (b == 0 && bd < 0.7 && outc.a < 1.0) outc = vec4(C4, 1.0);
		}
		// Estrela do impacto na bobina.
		vec2 q = p - floor(to);
		float r = 3.0 + floor(hash3(frame, 2.0, 7.0) * 3.0) * power;
		float aq = max(abs(q.x), abs(q.y));
		if ((q.x == 0.0 || q.y == 0.0 || abs(q.x) == abs(q.y)) && aq <= r) {
			outc = vec4(aq < 2.0 ? C5 : C4, 1.0);
		} else if (length(q) < 3.5 && outc.a < 0.5) {
			outc = vec4(C4, 0.6 * power);
		}
	}
	// Estalos nas bochechas: dois rabiscos de 3 px em volta do ponto de saída.
	float ck = max(cheek, power * 0.6);
	if (ck > 0.0) {
		for (int s = 0; s < 3; s++) {
			float ang = hash3(frame, float(s), 11.0) * 6.2832;
			vec2 o = floor(from + vec2(cos(ang), sin(ang)) * (3.0 + hash3(frame, float(s), 12.0) * 3.0));
			vec2 dq = p - o;
			float step_x = floor(hash3(frame, float(s), 13.0) * 3.0) - 1.0;
			if ((dq.y == 0.0 && abs(dq.x) <= 1.0) || (dq.y == -1.0 && dq.x == step_x + 1.0)) {
				if (hash3(frame, float(s), 14.0) < ck) outc = vec4(dq.x == 0.0 ? C5 : C4, 1.0);
			}
		}
	}
	// Faíscas que quicam.
	if (sparks > 0.0) {
		for (int i = 0; i < int(SPARKS); i++) {
			float fi = float(i);
			float tt = clock + fi * SPARK_T / SPARKS;
			float gen = floor(tt / SPARK_T);
			float age = tt - gen * SPARK_T;
			float vy;
			vec2 sp = floor(spark_pos(fi, age, gen, vy));
			float life = 1.0 - age / SPARK_T;
			if (p == sp) outc = vec4(life > 0.5 ? C5 : C4, 1.0);
			else if (p == sp - vec2(0.0, sign(vy)) && life > 0.3) outc = vec4(C3, 0.8);
		}
	}
	COLOR = outc;
}
