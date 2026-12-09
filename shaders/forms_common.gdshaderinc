// Peças comuns dos desenhos das formas corrigidas (plano 2026-12-04-ataques-erros-e-evolucao, T3):
// paletas de Dragão, Voador, Inseto, Terra e Normal em células de 2 px, hash e ruído. Usado por
// fx_forms.gdshader, fx_signal_beam.gdshader e shot_blob.gdshader (tiros do leque).
// Cor por índice (fm_col): 0..5 Dragão (contorno → branco-lilás), 10..14 Voador, 20..25 Inseto,
// 30..34 Terra (+35/36 ouro da Magnitude 10), 40..44 Normal (+45 amarelo do impacto), 50/51 prata.
// T4: 60..65 Lutador (luva), 70..75 Gelo, 80..84 Pedra, 90..97 Fantasma (95/96 língua, 97 brilho),
// 100..107 boneco do Substituto (contorno, costura, saco, palha, retalho vermelho e azul, palha amarela).

const float FM_PX = 2.0;

vec3 fm_col(int r) {
	if (r < 10) {
		if (r <= 0) return vec3(0.106, 0.063, 0.251); // #1b1040
		if (r == 1) return vec3(0.208, 0.141, 0.541); // #35248a
		if (r == 2) return vec3(0.353, 0.275, 0.820); // #5a46d1
		if (r == 3) return vec3(0.541, 0.482, 1.0);   // #8a7bff
		if (r == 4) return vec3(0.769, 0.714, 1.0);   // #c4b6ff
		return vec3(0.949, 0.929, 1.0);               // #f2edff
	}
	if (r < 20) {
		if (r == 10) return vec3(0.122, 0.247, 0.400); // #1f3f66
		if (r == 11) return vec3(0.310, 0.525, 0.749); // #4f86bf
		if (r == 12) return vec3(0.549, 0.753, 0.925); // #8cc0ec
		if (r == 13) return vec3(0.812, 0.910, 1.0);   // #cfe8ff
		return vec3(1.0);
	}
	if (r < 30) {
		if (r == 20) return vec3(0.133, 0.196, 0.039); // #22320a
		if (r == 21) return vec3(0.298, 0.420, 0.071); // #4c6b12
		if (r == 22) return vec3(0.518, 0.659, 0.137); // #84a823
		if (r == 23) return vec3(0.737, 0.835, 0.271); // #bcd545
		if (r == 24) return vec3(0.914, 0.961, 0.604); // #e9f59a
		return vec3(0.984, 1.0, 0.847);                // #fbffd8
	}
	if (r < 40) {
		if (r == 30) return vec3(0.180, 0.110, 0.047); // #2e1c0c
		if (r == 31) return vec3(0.361, 0.231, 0.102); // #5c3b1a
		if (r == 32) return vec3(0.561, 0.380, 0.157); // #8f6128
		if (r == 33) return vec3(0.769, 0.569, 0.290); // #c4914a
		if (r == 34) return vec3(0.910, 0.780, 0.533); // #e8c788
		if (r == 35) return vec3(1.0, 0.847, 0.290);   // #ffd84a
		return vec3(1.0, 0.945, 0.659);                // #fff1a8
	}
	if (r < 50) {
		if (r == 40) return vec3(0.243, 0.220, 0.200); // #3e3833
		if (r == 41) return vec3(0.541, 0.498, 0.447); // #8a7f72
		if (r == 42) return vec3(0.851, 0.816, 0.753); // #d9d0c0
		if (r == 43) return vec3(0.965, 0.945, 0.902); // #f6f1e6
		if (r == 44) return vec3(1.0);
		return vec3(1.0, 0.882, 0.302);                // #ffe14d
	}
	if (r < 60) {
		if (r == 50) return vec3(0.875, 0.902, 0.918); // #dfe6ea
		return vec3(0.667, 0.722, 0.753);              // #aab8c0
	}
	if (r < 70) {
		if (r == 60) return vec3(0.227, 0.059, 0.039); // #3a0f0a
		if (r == 61) return vec3(0.561, 0.141, 0.094); // #8f2418
		if (r == 62) return vec3(0.878, 0.325, 0.239); // #e0533d
		if (r == 63) return vec3(1.0, 0.541, 0.361);   // #ff8a5c
		if (r == 64) return vec3(1.0, 0.816, 0.659);   // #ffd0a8
		return vec3(1.0, 0.957, 0.878);                // #fff4e0
	}
	if (r < 80) {
		if (r == 70) return vec3(0.059, 0.2, 0.251);   // #0f3340
		if (r == 71) return vec3(0.165, 0.478, 0.549); // #2a7a8c
		if (r == 72) return vec3(0.373, 0.769, 0.831); // #5fc4d4
		if (r == 73) return vec3(0.659, 0.941, 0.941); // #a8f0f0
		if (r == 74) return vec3(0.878, 1.0, 1.0);     // #e0ffff
		return vec3(1.0);
	}
	if (r < 90) {
		if (r == 80) return vec3(0.169, 0.141, 0.098); // #2b2419
		if (r == 81) return vec3(0.353, 0.298, 0.212); // #5a4c36
		if (r == 82) return vec3(0.541, 0.463, 0.337); // #8a7656
		if (r == 83) return vec3(0.749, 0.663, 0.42);  // #bfa96b
		return vec3(0.878, 0.824, 0.643);              // #e0d2a4
	}
	if (r < 100) {
		if (r == 90) return vec3(0.118, 0.078, 0.2);   // #1e1433
		if (r == 91) return vec3(0.239, 0.169, 0.42);  // #3d2b6b
		if (r == 92) return vec3(0.416, 0.349, 0.722); // #6a59b8
		if (r == 93) return vec3(0.616, 0.561, 0.878); // #9d8fe0
		if (r == 94) return vec3(0.847, 0.816, 1.0);   // #d8d0ff
		if (r == 95) return vec3(1.0, 0.478, 0.659);   // #ff7aa8
		if (r == 96) return vec3(0.722, 0.251, 0.431); // #b8406e
		return vec3(1.0, 0.973, 1.0);                  // #fff8ff
	}
	if (r == 100) return vec3(0.18, 0.122, 0.071); // #2e1f12
	if (r == 101) return vec3(0.42, 0.29, 0.165);  // #6b4a2a
	if (r == 102) return vec3(0.659, 0.51, 0.31);  // #a8824f
	if (r == 103) return vec3(0.812, 0.659, 0.424); // #cfa86c
	if (r == 104) return vec3(0.925, 0.835, 0.604); // #ecd59a
	if (r == 105) return vec3(0.69, 0.227, 0.18);  // #b03a2e
	if (r == 106) return vec3(0.247, 0.435, 0.659); // #3f6fa8
	return vec3(0.91, 0.698, 0.227);               // #e8b23a
}

float fm_hash(float a, float b, float c) {
	return fract(sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453);
}

float fm_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fm_hash(i.x, i.y, 5.0);
	float b = fm_hash(i.x + 1.0, i.y, 5.0);
	float c = fm_hash(i.x, i.y + 1.0, 5.0);
	float d = fm_hash(i.x + 1.0, i.y + 1.0, 5.0);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fm_bayer(vec2 c) {
	ivec2 p = ivec2(mod(c, 4.0));
	int idx = p.x + p.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

// Distância de p ao segmento a–b; `t` = 0..1 ao longo dele.
float fm_seg(vec2 p, vec2 a, vec2 b, out float t) {
	vec2 ab = b - a;
	t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
	return length(p - (a + ab * t));
}
