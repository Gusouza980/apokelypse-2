shader_type canvas_item;
render_mode blend_mix, unshaded;
global uniform float attack_alpha; // opacidade dos golpes (Configurações)

// Abrir Caminho evoluído (visual das evoluções): folhas em órbita achatada em volta do corpo, uma por
// acúmulo do escudo. Duas cópias do quad: `front` = 1 desenha só a metade de baixo da órbita (na frente
// do sprite), 0 a de cima (atrás). `count` folhas, `rot` ângulo da órbita, `fade` 0..1 (somem no fim),
// `hit` 0..1 (absorveu dano: as folhas brilham e se afastam). Pixel art em células de 2 px.
// Quad `quad_px` (largura × altura), centrado no meio do corpo.

uniform vec2 quad_px = vec2(96.0, 72.0);
uniform int count = 0;
uniform float rot = 0.0;
uniform float fade = 1.0;
uniform float hit = 0.0;
uniform float front = 1.0;

const vec3 G0 = vec3(0.078, 0.251, 0.059);
const vec3 G1 = vec3(0.141, 0.447, 0.118);
const vec3 G2 = vec3(0.271, 0.698, 0.235);
const vec3 G3 = vec3(0.592, 0.890, 0.424);
const vec3 G4 = vec3(0.918, 1.0, 0.816);

void fragment() {
	vec2 cell = floor((UV - 0.5) * quad_px / 2.0);
	vec2 p = (cell + 0.5) * 2.0;
	vec3 col = vec3(0.0);
	float a = 0.0;
	float rx = 30.0 + 6.0 * hit;
	float ry = 13.0 + 3.0 * hit;
	for (int i = 0; i < 6; i++) {
		if (i >= count) break;
		float ang = rot + float(i) * 6.2832 / float(count);
		float depth = sin(ang);
		if ((front > 0.5) != (depth >= 0.0)) continue;
		vec2 c = vec2(cos(ang) * rx, depth * ry + sin(TIME * 3.0 + float(i) * 1.7) * 2.0 - 4.0);
		// folha deitada na tangente, 12 × 6 px, com a nervura clara
		vec2 t = normalize(vec2(-sin(ang) * rx, cos(ang) * ry) + vec2(0.0001));
		vec2 d = p - c;
		vec2 l = vec2(dot(d, t), dot(d, vec2(-t.y, t.x)));
		float scale = 0.85 + 0.15 * depth;
		l /= scale;
		float body = (l.x * l.x) / 36.0 + (l.y * l.y) / 7.0;
		if (body < 1.0) {
			float shade = depth * 0.5 + 0.5;
			vec3 leaf = abs(l.y) < 0.9 && l.x > -4.0 ? G3 : (l.y < 0.0 ? mix(G2, G3, shade * 0.5) : mix(G1, G2, shade));
			if (body > 0.7) leaf = G0;
			leaf = mix(leaf, G4, hit * 0.8);
			col = leaf;
			a = 1.0;
		}
	}
	a *= fade > 0.66 ? 1.0 : (fade > 0.33 ? 0.66 : (fade > 0.02 ? 0.33 : 0.0));
	COLOR = vec4(col, a);
	COLOR.a *= attack_alpha;
}
