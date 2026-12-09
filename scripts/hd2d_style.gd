class_name Hd2dStyle
extends Node

## Interruptor do estilo visual HD-2D (plano 2026-12-09-hd2d-nivel-1, T1). Fica na clareira, ouve o ajuste
## `visual_style` de GameSettings e expõe `active`. Os efeitos (T2–T4) se ligam ao sinal `toggled`.
## Clássico = nenhum efeito instanciado, custo zero.

signal toggled(active: bool)

var active := false


func _ready() -> void:
	var store := get_node_or_null("/root/GameSettings")
	if store == null:
		return
	store.connect("visual_style_changed", _on_style_changed)
	_on_style_changed(str(store.call("get_visual_style")))


func _on_style_changed(style: String) -> void:
	var now := style == "hd2d"
	if now == active:
		return
	active = now
	toggled.emit(active)
