class_name SpecialField
extends RefCounted

## Liga altares, fontes e armadilhas na run (plano 2026-12-08-altares-fontes-armadilhas, P1–P2): sorteio por tile do
## web (WorldGen.special_at). Chamado uma vez no começo da run; com o mapa infinito (plano 2026-12-08-mapa-infinito)
## as peças entram e saem com os pedaços em volta do jogador (PropStream).


## 0 = nenhuma peça; 1 = tudo (padrão); 2 = só altares já apagados (mede o custo dos obstáculos sozinho; ferramenta de estresse).
static var mode := 1


static func spawn(host: Node) -> void:
	if mode == 0 or host == null:
		return
	Specials.ensure()
	var stream := PropStream.of(host)
	if stream.specials_on:
		return
	stream.specials_on = true
	stream.refresh_now()
