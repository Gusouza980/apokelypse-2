shader_type canvas_item;

// Marcador de apoio da horda (web: js/entities/enemy.js draw; plano 2026-12-03-melhorias-visuais-da-run, item 1):
// losango em pixel-art acima da cabeça do escudeiro (azul) e do invocador (roxo), na cor da instância.
// O quad (HordeRender.MARK_SIZE px) é uma grade de 7 x 7 px de arte: contorno escuro, miolo na cor e um
// brilho no canto de cima.

const float GRID = 7.0;

void fragment() {
	vec2 cell = floor(UV * GRID);
	vec2 m = abs(cell - vec2(3.0));
	float d = m.x + m.y;
	vec3 col = COLOR.rgb;
	float a = 0.0;
	if (d <= 3.0) {
		a = 1.0;
		col = vec3(0.07, 0.06, 0.14); // contorno
	}
	if (d <= 2.0) {
		col = COLOR.rgb * (cell.y >= 3.0 ? 0.72 : 1.0);
	}
	if (d <= 1.0 && cell.y <= 3.0 && cell.x <= 3.0) {
		col = mix(COLOR.rgb, vec3(1.0), 0.65);
	}
	COLOR = vec4(col, a);
}
