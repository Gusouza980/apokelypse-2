extends "res://scripts/hud_shiny_arrows.gd"

## Seta de elite fora da tela (plano 2026-12-08-elites, E3): a mesma peça da seta do brilhante, apontando para os nós do
## grupo "elite_mark" (o visual de cada elite vivo, EliteFx, e cada presságio em curso, EliteOmen), na cor e com o ícone do
## 1º afixo. Lê os campos `tint` e `icon` do próprio nó (sem get_node por quadro).


func _ready() -> void:
	super._ready()
	group = EliteFx.MARK_GROUP


func _color_of(node: Node2D) -> Color:
	var c: Variant = node.get("tint")
	return c if c is Color else COLOR


func _icon_of(node: Node2D) -> Texture2D:
	var t: Variant = node.get("icon")
	return t if t is Texture2D else _icon
