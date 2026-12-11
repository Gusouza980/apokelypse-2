extends "res://tools/capture_mew_intro.gd"

## Quadros da entrada do Articuno e da luta na Câmara Funda das Ilhas Espuma (roteiro "O Gelo que
## Respira", docs/plans/2026-12-11-articuno-pixel-art.md). Mesma ferramenta do Mew, com o lendário 144, os
## instantes do roteiro do Articuno (articuno_cue.gd) e o prefixo ARTICUNOINTRO. Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_articuno_intro.gd -- --out=/pasta [--dex=4]
##         [--at=0.6,2.0,...] [--fight=5] [--bench=1] [--pillars=1] [--hide=Air,Ice]
## --pillars=1: na luta, as 4 colunas nos 4 estados (limpa, com geada, rachada, quebrada) com o parceiro na
## frente e atrás de uma delas (ordem por Y), e depois uma coluna rachando e quebrando com as lascas.

var _hide: PackedStringArray = [] ## --hide=Air,Ice: esconde camadas da arena (diagnóstico)
var _pillars := false
var _pillars_done := 0

## Cachoeira com a sombra, rampa, anel do gelo, geada e corrente, expiração, corrente parada e neve no
## feixe, batida, olho, rachaduras 1–3, clarão, estouro e congelado, degelo, asas, neve, volta, sobre o
## parceiro, pairando e título.
const ARTICUNO_AT: Array[float] = [0.6, 2.0, 3.5, 5.0, 6.4, 7.25, 7.72, 8.82, 9.4, 9.8, 10.1, 10.42, 10.5, 10.9, 11.25, 11.9, 12.8, 13.4, 14.45, 15.0]


func _initialize() -> void:
	_tag = "articuno"
	_legend = 144
	_label = "ARTICUNOINTRO"
	var custom_at := false
	var custom_legend := false
	for arg in OS.get_cmdline_user_args():
		custom_at = custom_at or arg.begins_with("--at=")
		custom_legend = custom_legend or arg.begins_with("--legend=")
		if arg.begins_with("--tag="):
			_tag = arg.substr(6)
		if arg.begins_with("--hide="):
			_hide = arg.substr(7).split(",")
		if arg.begins_with("--pillars="):
			_pillars = arg.substr(10) != "0"
	super._initialize()
	if not custom_at:
		_at = ARTICUNO_AT.duplicate()
	if not custom_legend:
		_legend = 144


func _process(delta: float) -> bool:
	var arena := _scene.get_node_or_null("RiftArena") if _scene else null
	if not _hide.is_empty() and arena:
		for n in _hide:
			var node := arena.get_node_or_null(n) as CanvasItem
			if node:
				node.visible = false
	if _pillars and arena and _fight_t >= 0.3:
		var player := _scene.get_node("Charmander") as Node2D
		var feet: PackedVector2Array = arena.call("pillars")
		var base := Vector2(1280, 640) + feet[1]
		if _pillars_done == 0:
			# sem os perigos, a arena não relê a vida das colunas: os 4 estados lado a lado
			arena.set("_hazards", null)
			for i in 4:
				arena.call("_set_pillar", i, i, false)
			_pillars_done = 1
		if _pillars_done < 3:
			player.global_position = base + (Vector2(6, 38) if _pillars_done == 1 else Vector2(-4, -38))
			player.set("velocity", Vector2.ZERO)
		if _pillars_done == 1 and _fight_t >= 0.8:
			_save("colunas_frente")
			_pillars_done = 2
		elif _pillars_done == 2 and _fight_t >= 1.3:
			_save("colunas_atras")
			_pillars_done = 3
			player.global_position = Vector2(1280, 640) + Vector2(60, 60)
			arena.call("_set_pillar", 1, 2, true)
		elif _pillars_done == 3 and _fight_t >= 1.5:
			_save("coluna_racha")
			_pillars_done = 4
			arena.call("_set_pillar", 1, 3, true)
		elif _pillars_done == 4 and _fight_t >= 1.72:
			_save("coluna_quebra")
			_pillars_done = 5
	return super._process(delta)
