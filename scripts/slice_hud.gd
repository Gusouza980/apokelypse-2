extends CanvasLayer

## HUD da run (plano 2026-12-03-hud-da-run). Monta as peças do registro PIECES, acha uma vez as fontes dos
## números (RunDirector, jogador, MoveBag, RunConfig, fenda) e chama `tick` de cada peça por quadro. Cada peça
## é um HudPiece que só redesenha quando o número dela muda (ou enquanto anima).
##
## Para ACRESCENTAR uma peça (companheiros, itens...): crie um script que estende HudPiece e ponha uma linha
## em PIECES. A ordem da lista é a ordem de desenho (a última fica por cima).
##
## Avisos: RunDirector chama show_banner(texto, tom); "" fecha o aviso.
##
## Tamanho (plano 2026-12-08-tamanho-da-hud): as peças são filhas de uma raiz Control ("Scaled") com `scale = k` e
## `size = vista / k`, então âncoras e offsets das peças seguem valendo e tudo encolhe rumo ao próprio canto. O clima,
## a vinheta do elite e o clarão dos ativos ficam fora da raiz (efeitos do mundo, em tela cheia). Peças que precisam do
## tamanho da tela usam `view_size()` (o virtual, em unidades da raiz), não get_viewport_rect().

const PIECES: Array[Dictionary] = [
	{"name": "PartnerCard", "script": preload("res://scripts/hud_partner_card.gd")},
	{"name": "Radar", "script": preload("res://scripts/hud_radar.gd")},
	{"name": "Allies", "script": preload("res://scripts/hud_allies.gd")},
	{"name": "Clock", "script": preload("res://scripts/hud_clock.gd")},
	{"name": "Bosses", "script": preload("res://scripts/hud_bosses.gd")},
	{"name": "Elites", "script": preload("res://scripts/hud_elites.gd")},
	{"name": "Hints", "script": preload("res://scripts/hud_hints.gd")},
	{"name": "Dock", "script": preload("res://scripts/hud_dock.gd")},
	# Barra de Sintonia das reações com companheiros (plano 2026-12-14-reacoes-implementacao): no meio, acima do dock.
	{"name": "Sintonia", "script": preload("res://scripts/hud_sintonia.gd")},
	{"name": "ShinyArrows", "script": preload("res://scripts/hud_shiny_arrows.gd")},
	{"name": "Actives", "script": preload("res://scripts/hud_actives.gd")},
	{"name": "Held", "script": preload("res://scripts/hud_held.gd")},
	{"name": "Mega", "script": preload("res://scripts/hud_mega.gd")},
	{"name": "Weather", "script": preload("res://scripts/hud_weather.gd")},
	# Painel de buffs ativos (plano 2026-12-11-correcoes-2, item 3): coluna à direita, abaixo do clima e da medalha.
	{"name": "Buffs", "script": preload("res://scripts/hud_buffs.gd")},
	# Seta do elite por cima dos cartões do canto (o indicador do clima, à direita, cobria a seta perto do topo).
	{"name": "EliteArrows", "script": preload("res://scripts/hud_elite_arrows.gd")},
	# Aviso de medalha de maestria (plano 2026-12-09-maestria, ajustes pós-aprovação): canto de cima à direita, abaixo do clima.
	{"name": "Medal", "script": preload("res://scripts/hud_medal.gd")},
	{"name": "Banner", "script": preload("res://scripts/hud_banner.gd")},
]

var banner_text := ""
var banner_tone := ""
## Fontes dos números, lidas pelas peças.
var run: Node
var player: Node
var bag: Node
var cfg: Node
var rift: Node
var finale_up := false

var _pieces: Array[HudPiece] = []
var _root: Control ## raiz escalada das peças
var _scale := 1.0
var _seen_view := Vector2.ZERO
var _ended := false ## fim de run: peças escondidas e paradas


func _ready() -> void:
	# Segue atualizando com a árvore pausada (subida de nível, pausa, viagem da fenda): as dicas somem e os
	# avisos terminam de abrir ou fechar.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Camada do clima (plano 2026-12-08-clima, W3): efeito do mundo como a vinheta, logo acima dela e embaixo das peças.
	add_child(WeatherFx.new())
	# Vinheta e clarão da chegada do elite (plano 2026-12-08-elites, E3): também efeito do mundo, embaixo das peças.
	add_child(EliteScreenFx.new())
	_root = Control.new()
	_root.name = "Scaled"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var settings := get_node_or_null("/root/GameSettings")
	if settings != null:
		_scale = float(settings.call("hud_scale"))
		settings.connect("hud_size_changed", set_hud_scale)
	_fit()
	for spec: Dictionary in PIECES:
		var piece: HudPiece = (spec["script"] as GDScript).new()
		piece.name = str(spec["name"])
		piece.hud = self
		_root.add_child(piece)
		_pieces.append(piece)


## Escala das peças (1 = Grande). Vale na hora: a raiz muda e as âncoras das peças se refazem.
func set_hud_scale(k: float) -> void:
	_scale = k
	_fit()


func hud_scale() -> float:
	return _scale


## Tamanho da tela nas unidades das peças (vista / escala).
func view_size() -> Vector2:
	return _root.size


## Leva um ponto da tela (pixels da vista) para as coordenadas das peças.
func screen_to_view() -> Transform2D:
	return _root.get_transform().affine_inverse()


func _fit() -> void:
	_seen_view = get_viewport().get_visible_rect().size
	_root.position = Vector2.ZERO
	_root.scale = Vector2(_scale, _scale)
	_root.size = _seen_view / _scale


func show_banner(text: String, tone := "") -> void:
	banner_text = text
	banner_tone = tone


## Fim de run (RunDirector.hide_for_end): toda peça some e para de atualizar; só o resumo fica na tela. A vinheta
## (efeito do mundo, filha desta camada na cena) fica. Não precisa voltar: o resumo só fecha trocando de cena.
func hide_for_end() -> void:
	_ended = true
	for piece_node in _pieces:
		piece_node.visible = false


func is_hidden_for_end() -> bool:
	return _ended


## Peça pelo nome do registro (para checks e ferramentas).
func piece(piece_name: String) -> HudPiece:
	return _root.get_node_or_null(piece_name) as HudPiece if _root != null else null


func _process(delta: float) -> void:
	# A janela mudou de tamanho: a raiz acompanha (comparar um Vector2 por quadro é mais simples que ordenar sinais).
	if get_viewport().get_visible_rect().size != _seen_view:
		_fit()
	if _ended:
		return
	_find_sources()
	for piece_node in _pieces:
		piece_node.tick(delta)


func _find_sources() -> void:
	if not is_instance_valid(run):
		run = get_tree().get_first_node_in_group("run")
		rift = run.get_node_or_null("Rift") if run else null
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		bag = null
	if player and not is_instance_valid(bag):
		bag = player.get_node_or_null("MoveBag")
	if cfg == null:
		cfg = get_node_or_null("/root/RunConfig")
	finale_up = run != null and get_tree().get_first_node_in_group("finale") != null
