shader_type canvas_item;

// Quads de MultiMesh que leem um pedaço do atlas: INSTANCE_CUSTOM = (u, v, largura, altura) normalizados.
// Folhas, seixos e pegadas do Jardim das Pegadas num lote só cada. GL Compatibility.

void vertex() {
	UV = INSTANCE_CUSTOM.xy + UV * INSTANCE_CUSTOM.zw;
}
