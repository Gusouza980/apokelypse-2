class_name HudPiece
extends Control

## Uma peça da HUD da run (plano 2026-12-03-hud-da-run): cartão do Pokémon, relógio, chefes, dock, aviso.
## O SliceHud cria as peças do registro dele, dá a cada uma a referência `hud` (com `run`, `player`, `bag` e
## `cfg` já achados) e chama `tick(delta)` a cada quadro. A peça compara os números com os que já desenhou e
## só chama queue_redraw quando algo mudou ou enquanto uma animação curta corre; textos só são formatados
## quando o número muda.

var hud: Node


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Chamado pelo SliceHud uma vez por quadro (fora da pausa).
func tick(_delta: float) -> void:
	pass


## Tamanho da tela nas unidades da peça (plano 2026-12-08-tamanho-da-hud): com a HUD menor, a raiz das peças é maior
## que a vista (vista / escala). Sem o SliceHud (checks soltos), a própria vista.
func view_size() -> Vector2:
	return hud.call("view_size") if hud != null and hud.has_method("view_size") else get_viewport_rect().size
