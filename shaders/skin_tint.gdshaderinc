// Cor dos ataques com a skin do jogador (plano 2026-12-12-skins-e-shinies-do-web, F2; web skins.js attackTint e
// combat.js castLook). A skin traz 5 paradas por tipo (contorno, escuro, médio, claro, brilho); aqui a cor final do
// desenho é trocada pela parada da mesma luminosidade, então o golpe mantém forma, luz e sombra e muda de paleta.
// Até dois tipos por skin (a Giratina Halloween pinta Fantasma e Dragão): `skin_a` e `skin_b`. Quem desenha manda qual
// (0 = nenhuma, 1 = a, 2 = b) por instância; os tiros de companheiros nunca levam skin.
uniform vec4 skin_a[5];
uniform vec4 skin_b[5];

vec3 skin_ramp(float l, bool second) {
	float t = clamp(l, 0.0, 1.0) * 4.0;
	int i = int(min(floor(t), 3.0));
	float f = t - float(i);
	vec3 lo = second ? skin_b[i].rgb : skin_a[i].rgb;
	vec3 hi = second ? skin_b[i + 1].rgb : skin_a[i + 1].rgb;
	return mix(lo, hi, f);
}

// `which` 1 ou 2; luminosidade com um empurrão para o meio da paleta (o desenho de fogo vive nas cores quentes e claras).
vec3 skin_tint(vec3 c, float which) {
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	l = clamp(l * 1.08, 0.0, 1.0);
	return skin_ramp(l, which > 1.5);
}
