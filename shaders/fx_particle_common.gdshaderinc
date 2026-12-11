// Desenho das partículas de golpe (FxParticles; plano golpes-eletrico-normal, T3b). Pixel art: a
global uniform float attack_alpha; // opacidade dos golpes
// partícula é um bloco (ou um disco de blocos de 2 px), com alfa em degraus.
// INSTANCE_CUSTOM = (chão, idade, tamanho, vida) vindo da simulação. COLOR = cor da partícula.
// look: 0 faísca (branca quente que esfria para a cor) · 1 detrito (cor fixa, some no fim)
//       · 2 poeira (disco que cresce e se desfaz) · 3 brasa (pisca e esfria)
//       · 4 gota (disco de blocos com reflexo) · 5 folha (oval pontuda com nervura, dois tons)
//       · 6 partícula de vida (cruz que brilha e pulsa)
//       (4–6: plano visual-agua-planta-fogo, T1) · 7 bolha (anel claro com reflexo; estoura no fim)
//       · 8 pena (golpes Voadores: lâmina fina com raque escura e ponta azulada)

uniform int look = 0;

varying vec4 pc;

void vertex() {
	pc = INSTANCE_CUSTOM;
}

float steps_a(float a) {
	return a > 0.66 ? 1.0 : (a > 0.33 ? 0.66 : (a > 0.05 ? 0.33 : 0.0));
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float t = clamp(pc.y / max(pc.w, 0.001), 0.0, 1.0);
	vec3 col = COLOR.rgb;
	float a = COLOR.a;
	if (look == 0) {
		col = mix(vec3(1.0), COLOR.rgb, smoothstep(0.0, 0.45, t));
		col = mix(col, COLOR.rgb * 0.45, smoothstep(0.6, 1.0, t));
		a *= steps_a(1.0 - t * t);
	} else if (look == 1) {
		a *= t > 0.8 ? steps_a((1.0 - t) / 0.2) : 1.0;
	} else if (look == 2) {
		// Disco de blocos de 2 px que cresce (o quad já tem o tamanho final) e se desfaz em ruído.
		float cells = max(pc.z * 0.5, 1.0);
		vec2 c = floor(UV * cells);
		vec2 q = (c + 0.5) / cells - 0.5;
		float grow = 0.55 + 0.45 * sqrt(t);
		float r = length(q) * 2.0 / grow;
		if (r > 1.0) discard;
		float holes = step(t * 1.1, hash12(c + floor(pc.w * 97.0)));
		float lit = length(q + vec2(0.15, 0.2)) * 2.0 / grow;
		col = COLOR.rgb * (lit < 0.55 ? 1.15 : (r > 0.8 ? 0.78 : 1.0));
		a *= steps_a((1.0 - t) * 0.9) * holes;
	} else if (look == 4) {
		// Gota: o quad estica na direção da queda; disco em blocos, reflexo branco em cima.
		float cells = max(pc.z * 0.5, 1.0);
		vec2 c = floor(UV * vec2(max(cells * 1.6, 2.0), cells));
		vec2 q = (c + 0.5) / vec2(max(cells * 1.6, 2.0), cells) - 0.5;
		float r = length(q) * 2.0;
		if (r > 1.0) discard;
		col = COLOR.rgb;
		if (r > 0.75) col *= 0.7;
		if (length(q - vec2(0.15, -0.2)) < 0.22) col = vec3(0.92, 0.97, 1.0);
		a *= 0.9 * (t > 0.7 ? steps_a((1.0 - t) / 0.3) : 1.0);
	} else if (look == 5) {
		// Folha: oval pontuda ao longo de x, nervura escura no meio, metade de baixo mais escura.
		vec2 q = UV - 0.5;
		float half_w = 0.5 * (1.0 - pow(abs(q.x) * 2.0, 2.0));
		if (abs(q.y) > half_w || abs(q.x) > 0.5) discard;
		col = q.y > 0.0 ? COLOR.rgb * 0.72 : COLOR.rgb;
		if (abs(q.y) < 0.06 && abs(q.x) < 0.4) col = COLOR.rgb * 0.5;
		a *= t > 0.75 ? steps_a((1.0 - t) / 0.25) : 1.0;
	} else if (look == 6) {
		// Partícula de vida: cruz de blocos, núcleo branco, pulsando.
		vec2 q = abs(UV - 0.5) * 2.0;
		float arm = min(q.x, q.y);
		if (arm > 0.34 || max(q.x, q.y) > 1.0) discard;
		float pulse = 0.75 + 0.25 * sin(TIME * 18.0 + pc.w * 50.0);
		col = max(q.x, q.y) < 0.4 ? vec3(1.0) : COLOR.rgb;
		a *= pulse * steps_a(1.0 - t * t);
	} else if (look == 7) {
		// Bolha: anel de blocos com o interior quase transparente e um reflexo; nos últimos 15% da vida o
		// anel abre e some (estoura).
		float cells = max(pc.z * 0.5, 2.0);
		vec2 c = floor(UV * cells);
		vec2 q = (c + 0.5) / cells - 0.5;
		float pop = smoothstep(0.85, 1.0, t);
		float r = length(q) * 2.0 / (1.0 + 0.3 * pop);
		if (r > 1.0) discard;
		float ring = step(0.62, r);
		col = mix(COLOR.rgb, vec3(0.92, 0.97, 1.0), ring);
		a *= ring > 0.5 ? 0.95 : 0.22;
		if (length(q - vec2(-0.18, -0.2)) < 0.12) { col = vec3(1.0); a = 0.95; }
		a *= 1.0 - pop;
	} else if (look == 8) {
		// Pena: ao longo de x, larga no meio e fina nas pontas, raque escura, barbas de cima claras e ponta azulada.
		vec2 q = UV - 0.5;
		float half_w = 0.3 * pow(max(0.0, 1.0 - pow(abs(q.x + 0.05) * 2.0, 2.0)), 0.6);
		if (abs(q.y) > half_w || abs(q.x) > 0.48) discard;
		col = q.y < 0.0 ? vec3(1.0) : COLOR.rgb;
		if (q.x > 0.25) col = mix(col, vec3(0.55, 0.75, 0.93), 0.6);
		if (abs(q.y) < 0.05) col = vec3(0.31, 0.53, 0.75);
		a *= t > 0.75 ? steps_a((1.0 - t) / 0.25) : 1.0;
	} else {
		float flick = step(0.35, hash12(vec2(floor(TIME * 20.0), pc.w * 131.0)));
		col = mix(vec3(1.0, 0.95, 0.7), COLOR.rgb, t);
		a *= steps_a(1.0 - t) * mix(0.5, 1.0, flick);
	}
	if (a <= 0.01) discard;
	COLOR = vec4(col, a);
	COLOR.a *= attack_alpha;
}
