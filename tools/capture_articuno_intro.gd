extends "res://tools/capture_mew_intro.gd"

## Quadros da entrada do Articuno e da luta no Passo das Fitas
## (docs/plans/2026-12-04-articuno-fita-azul-da-nevasca.md). Mesma ferramenta do Mew, com o lendário
## 144, os instantes do roteiro do Articuno (articuno_cue.gd) e o prefixo ARTICUNOINTRO. Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_articuno_intro.gd -- --out=/pasta [--dex=4]
##         [--at=0.3,0.75,...] [--fight=3] [--bench=1]

var _hide: PackedStringArray = [] ## --hide=Storm,Floor: esconde camadas da arena (diagnóstico)
var _posts := false ## --posts=1: na luta, o parceiro na frente e atrás de uma estaca (ordem por Y)
var _posts_done := 0

const ARTICUNO_AT: Array[float] = [0.4, 1.0, 1.75, 2.35, 2.9, 3.6, 4.4, 5.2, 6.3, 7.0, 7.65, 8.4, 9.0, 9.5, 10.0, 10.4, 10.75, 11.1, 11.5, 11.85, 12.1, 12.6, 13.2, 13.6, 14.1, 14.6, 15.1, 15.6]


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
		if arg.begins_with("--posts="):
			_posts = arg.substr(8) != "0"
	super._initialize()
	if not custom_at:
		_at = ARTICUNO_AT.duplicate()
	if not custom_legend:
		_legend = 144


func _process(delta: float) -> bool:
	if not _hide.is_empty() and _scene:
		var arena := _scene.get_node_or_null("RiftArena")
		if arena:
			for n in _hide:
				var node := arena.get_node_or_null(n) as CanvasItem
				if node:
					node.visible = false
	if _posts and _scene and _fight_t >= 0.0:
		var player := _scene.get_node("Charmander") as Node2D
		var base := Vector2(1280, 640) + (load("res://scripts/articuno_pass.gd") as GDScript).get("STAKES")[2] as Vector2
		var front := _fight_t < 0.6
		player.global_position = base + (Vector2(4, 24) if front else Vector2(-2, -26))
		player.set("velocity", Vector2.ZERO)
		if _posts_done == 0 and _fight_t >= 0.45:
			_save("estaca_frente")
			_posts_done = 1
		elif _posts_done == 1 and _fight_t >= 0.95:
			_save("estaca_atras")
			_posts_done = 2
	return super._process(delta)
