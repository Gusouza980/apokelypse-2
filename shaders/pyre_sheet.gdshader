shader_type canvas_item;
render_mode unshaded, blend_mix;

// O sol do Sol Descendente (assets/vfx/pyre_sun.png), em cor e reto na grade: o alfa do vértice o desfaz em pontilhado, o
// vermelho > 0,5 clareia um tom (o quadro da batida) e `hero` abre uma janela em volta do jogador (raio 0: fechada).
uniform vec3 hero = vec3(0.0);

varying vec2 v_world;
varying flat vec4 v_c;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_c = COLOR;
}

float b2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

void fragment() {
	vec4 t = texelFetch(TEXTURE, ivec2(UV / TEXTURE_PIXEL_SIZE), 0);
	vec2 cell = floor(v_world / 2.0);
	float b = b2(cell * 0.5) * 0.25 + b2(cell);
	if (t.a < 0.5 || b >= v_c.a) {
		discard;
	}
	float away = distance((cell + 0.5) * 2.0, hero.xy);
	if (away < hero.z || (away < hero.z + 14.0 && b < 0.5)) {
		discard;
	}
	COLOR = vec4(v_c.r > 0.5 && t.g > 0.3 ? min(t.rgb + vec3(0.10, 0.18, 0.34), vec3(1.0)) : t.rgb, 1.0);
}
