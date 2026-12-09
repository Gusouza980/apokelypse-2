extends CanvasLayer

## Tela de subida de nível (plano hud-subida-de-nivel). Continua clicável com a árvore pausada.
## Faixa de título com o retrato do Pokémon, três cartas lado a lado (selo, emblema ou ícone, nome,
## mudança, pontos de nível, tecla) e uma ficha da carta em foco embaixo. Foco por teclado (1–3,
## setas), mouse e controle (ações ui_*); nos primeiros GUARD s nenhuma escolha do jogador vale
## (js/ui/run-ui.js GUARD), porque a tela abre no meio do combate.
## Montada em código, como o camp_menu.gd (desvio do plano, que previa .tscn: a UI do port é toda
## em código, e as cores e tamanhos ficam juntos aqui).

const OfferScript := preload("res://scripts/level_offer.gd")

const GUARD := 0.6 ## s sem escolha depois de abrir (run-ui.js:8)
const CARD_W := 240.0
const CARD_H := 190.0 ## 172 → 190 no T2 das melhorias especiais: descrições longas (Frenesi, ~150 letras) cabem
const CARD_GAP := 24.0
const LIFT := 10.0 ## a carta em foco sobe
const MAX_CARDS := 3
## A oferta normal pode ter 4 cartas (Oferta extra da Tenda, plano cartas-de-nivel): até OFFER_MAX cartas a fila
## mantém o espaço largo CARD_GAP e as teclas [1]..[4].
const OFFER_MAX := 4
## Na troca "vagas cheias" há uma carta por golpe/potenciador/melhoria que você tem (até o teto de vagas: 7
## melhorias). Com mais de MAX_CARDS cartas a fila aperta o espaço entre elas e, se ainda não couber, estreita as
## cartas para caber na tela (plano vagas-e-repertorio, V4).
const SWAP_GAP := 12.0
const SIDE_PAD := 24.0
const MAX_PIPS := 12 ## pontos: até 5 níveis de golpe ou até 12 acúmulos de atributo (acima disso, só o número)
const ICON_BOX := 44.0 ## quadro do ícone ao lado do nome
const PIP := 10.0 ## lado do ponto de nível (px)
const SHEET_ROWS := 12 ## linhas pré-montadas da tabela da ficha
const SHEET_H := 184.0 ## 196 → 184 no T2 das melhorias especiais (as cartas cresceram 18 px)
const RED := UiStyle.RED
## Animação (tudo com o jogo pausado na entrada; a saída corre com o jogo já solto).
const IN_FADE := 0.12 ## fundo e faixa
const IN_CARD := 0.16 ## cada carta sobe e aparece
const IN_STAGGER := 0.05 ## atraso entre cartas
const IN_SLIDE := 16.0 ## a coluna desce estes px ao abrir
const FOCUS_TIME := 0.08 ## a carta em foco sobe
const GLOW_TIME := 0.45 ## meia volta do brilho da borda em foco
const OUT_TIME := 0.2 ## saída ao confirmar
## Cartas de nível do Treinador (plano 2026-12-08-cartas-de-nivel, C4): rodapé com Trocar e Vetar, modo veto (cartas
## com borda vermelha, como o ban-pick do web) e a faixa da segunda escolha.
const BAN_EDGE := Color("a83a3a") ## borda das cartas fora de foco no modo veto
const BAN_HINT := Color("ffb0a8")
const FOOT_FONT := 11
const FOOT_PAD := Vector2(10, 4) ## margem do texto dos botões do rodapé

## Paleta do bosque (a mesma família de cores do HUD e do acampamento).
const DIM := UiStyle.DIM
const PANEL := UiStyle.PANEL
const PANEL_HI := UiStyle.PANEL_HI
const EDGE := UiStyle.EDGE
const EDGE_HI := UiStyle.EDGE_HI
const TEXT := UiStyle.TEXT
const MUTED := UiStyle.MUTED
const GOLD := UiStyle.GOLD
const GREEN := UiStyle.GREEN
const SHADE := UiStyle.SHADE
## Selo de cada tipo de carta: fundo e texto.
const SEAL := {
	"new": [Color("7a5a12"), Color("ffe9b0"), "Novo"],
	"up": [Color("2f6b2a"), Color("d9f7c9"), "Melhora"],
	"evo": [Color("a07a10"), Color("fff4c2"), "Evolução"],
	"stat": [Color("3a4a5e"), Color("d7e3f2"), "Atributo"],
	"drop": [Color("6b2a2a"), Color("f7d0d0"), "Soltar"],
	"swap": [Color("8a4a12"), Color("ffd9b0"), "Trocar"], ## novo, mas com as vagas cheias
	"vitamin": [Color("7a2f5a"), Color("ffd6ea"), "Vitamina"], ## ao pular a carta (plano naturezas-e-vitaminas)
	"identity": [Color("3a5a2a"), Color("dff7c9"), "Extra"], ## troca, veto ou baga no lugar das vitaminas
}
## Pular a carta (run-ui.js skip; plano 2026-12-09-naturezas-e-vitaminas): faixa e borda rosadas da escolha de vitamina.
const VIT_TONE := Color("ff8fc0")
const STAT_COLOR := Color("8fa3c4")
## Melhoria especial (com `tags`, plano 2026-12-04-ataques-erros-e-evolucao, T2): emblemas dos golpes do jogador
## que ela afeta, no rodapé da carta (até AFFECT_MAX, 16 px em escala 1) e os nomes na ficha ("Vale para").
## Espaços (T2 das melhorias especiais, para a carta maior caber em 720 px de altura): coluna 14 → 10, margem da
## carta 12 → 10, entre as faixas da carta 8 → 6.
const COL_GAP := 10
const CARD_PAD := 10
const CARD_SEP := 6
const AFFECT_MAX := 2 ## MoveBag.MAX_DMG: potenciador não tem forma nem etiqueta de ataque
## Linha da carta: [tamanho da letra, espaço entre linhas], do mais folgado ao mais apertado; o texto encolhe até
## caber (Frenesi tem ~150 caracteres). Se nem no último couber, corta com reticências (a ficha mostra o texto todo).
const LINE_FITS: Array[Vector2i] = [Vector2i(12, 3), Vector2i(11, 3), Vector2i(10, 3), Vector2i(10, 1)]
const AFFECT_TINT := Color("b8c8e0")
## Raridade das cartas (plano 2026-12-08-raridade-das-cartas, R4; web css tier-chip / card.tier-N): selo "Nome ×1,1"
## ao lado do tipo de carta, fundo e borda puxados para a cor da raridade e um halo em volta (Comum fica como era).
## O Lendário respira: o halo pulsa, um reflexo passa pela carta e três faíscas piscam (um tween só, LEGEND_CYCLE s).
const BagScript := preload("res://scripts/move_bag.gd")
const RARITY_INK := Color("10131c") ## texto do selo com a cor cheia
const COMMON_CHIP := Color(0.624, 0.694, 0.788, 0.28) ## selo do Comum: cinza discreto
const COMMON_CHIP_INK := Color("dfe7f4")
const RARITY_FILL: Array[float] = [0.0, 0.06, 0.09, 0.13, 0.16] ## quanto o fundo da carta puxa para a cor
const RARITY_HALO: Array[int] = [0, 3, 5, 8, 10] ## px do halo
const RARITY_HALO_A: Array[float] = [0.0, 0.22, 0.3, 0.42, 0.5] ## opacidade do halo
const CHIP_FONTS: Array[int] = [10, 9, 8] ## o selo encolhe até caber na faixa de cima; senão sai o "×"
const LEGEND := 4
const LEGEND_CYCLE := 2.6 ## s de uma volta do brilho do Lendário
const LEGEND_SHINE := 0.55 ## fração da volta em que o reflexo atravessa a carta
const LEGEND_HALO_GROW := 6.0 ## px a mais no pico do halo
const SHINE_W := 0.32 ## largura do reflexo (fração da carta)
const SHINE_TILT := 0.35 ## rad
const SPARK := 4.0 ## px de cada faísca
const SPARK_AT: Array[Vector2] = [Vector2(0.18, 0.22), Vector2(0.56, 0.7), Vector2(0.84, 0.28)] ## fração da carta
const SPARK_TINT := Color("fff6c8")
const LEGEND_NAME := Color("ffe9a6")
## Ficha: bloco da raridade (run-ui.js tierBlockHtml) com cada número sem → com raridade. [campo, rótulo, formato].
const TIER_ROWS: Array[Array] = [["dmg", "Dano base", "%d"], ["cd", "Recarga", "%.2f s"], ["radius", "Área", "%d"],
	["dur", "Duração", "%.1f s"], ["width", "Largura", "%d"], ["speed", "Velocidade", "%d"]]

var _cards: Array[Dictionary] = []
var _title: Label
var _skip: Button
var _swapping: Dictionary = {}
var _swap_ids: Array[String] = []
var _swap_from := 0 ## carta que abriu a troca (o foco volta para ela)

var _bold: Font
var _reg: Font
var _root: Control
var _kicker: Label ## "Subiu de nível!" ou "Vagas cheias"
var _bar: ColorRect
var _incoming: Label ## na troca: o que entra
var _back: Button
var _hint: Label
var _panels: Array[PanelContainer] = []
var _views: Array[Dictionary] = [] ## o que cada carta mostra (cor, nome, linha...), para a ficha
var _sheet_title: Label
var _sheet_meta: Label
var _sheet_desc: Label
var _sheet_change: RichTextLabel
var _sheet_fx_head: Label
var _sheet_fx: RichTextLabel
var _sheet_evo: RichTextLabel
var _sheet_rows: Array[HBoxContainer] = []
var _focus := 0
var _opened_ms := 0
var _book: Dictionary = {}
var _stat_info: Dictionary = {}
var _dim: ColorRect
var _slider: Control ## suporte livre da coluna (os contêineres não deixam animar posição)
var _anim: Tween
var _glow: Tween
var _glow_box: StyleBoxFlat ## borda da carta em foco (própria, para pulsar sem mexer no cache)
var _lifts: Array[float] = [] ## quanto cada carta está erguida (0..LIFT), para animar
var _row: HBoxContainer
var _lift_tweens: Array[Tween] = []
var _name_size := 14 ## letra dos nomes das cartas à vista
var _card_w := CARD_W ## largura das cartas à vista (a troca com muitas cartas estreita)
var _closing := false
var _picked := -1
var _rank := 1
var _reroll: Button
var _ban: Button
var _ban_mode := false ## o próximo clique/Enter numa carta veta em vez de escolher
var _second := false ## a oferta à vista é a 2ª da escolha dupla
var _vit := false ## pulou a carta: as cartas à vista são vitaminas (vale só nesta run)
var _deal: Tween ## entrada das cartas (separada da do fundo: trocar e vetar só redistribuem as cartas)
var _halos: Array[Panel] = [] ## halo atrás de cada carta (fora dela: a carta recorta o que está dentro)
var _halo_boxes: Array[StyleBoxFlat] = []
var _legend_fx: Tween ## brilho dos Lendários à vista
var _shine_tex: GradientTexture2D
var _sheet_tier: PanelContainer
var _sheet_tier_text: RichTextLabel
var _tier_box: StyleBoxFlat


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	visible = false
	_bold = load("res://assets/fonts/Silkscreen-Bold.ttf")
	_reg = load("res://assets/fonts/Silkscreen-Regular.ttf")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	if parsed is Dictionary:
		_book = parsed
	for stat: Dictionary in OfferScript.STATS:
		_stat_info[str(stat["id"])] = stat
	_build()



# ---------------------------------------------------------------- montagem (uma vez)

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)
	_dim = ColorRect.new()
	_dim.color = DIM
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_dim)
	_slider = Control.new()
	_slider.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_slider)
	_glow_box = StyleBoxFlat.new()
	_glow_box.bg_color = PANEL_HI
	_glow_box.set_border_width_all(3)
	# Reflexo do Lendário: faixa clara com as bordas transparentes (feita uma vez, igual para todas as cartas).
	var shine := Gradient.new()
	shine.set_color(0, Color(1, 1, 1, 0))
	shine.set_color(1, Color(1, 1, 1, 0))
	shine.add_point(0.5, Color(1.0, 0.97, 0.85, 0.42))
	_shine_tex = GradientTexture2D.new()
	_shine_tex.gradient = shine
	_shine_tex.width = 32
	_shine_tex.height = 4
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_CENTER)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	var width := CARD_W * MAX_CARDS + CARD_GAP * (MAX_CARDS - 1)
	column.custom_minimum_size = Vector2(width, 0)
	column.add_theme_constant_override("separation", COL_GAP)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slider.add_child(column)
	column.add_child(_banner())
	column.add_child(_card_row())
	column.add_child(_sheet())
	column.add_child(_footer())


## Faixa: só a mensagem de subida de nível, centrada (o jogador sabe com qual Pokémon joga; pedido
## do dono depois do T5). Na troca, vira "Soltar qual golpe?" com o que entra.
func _banner() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kicker = _label("Subiu de nível!", _bold, 12, GREEN)
	_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_kicker.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_kicker)
	_title = _label("Nível 1", _bold, 32, GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_outline_color", SHADE)
	_title.add_theme_constant_override("outline_size", 8)
	box.add_child(_title)
	_bar = ColorRect.new()
	_bar.color = GREEN
	_bar.custom_minimum_size = Vector2(220, 4)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_bar)
	_incoming = _label("", _reg, 12, GOLD)
	_incoming.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_incoming.visible = false
	box.add_child(_incoming)
	return box


func _card_row() -> Control:
	var row := HBoxContainer.new()
	_row = row
	row.add_theme_constant_override("separation", int(CARD_GAP))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.custom_minimum_size = Vector2(0, CARD_H + LIFT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var slots: Dictionary = Balance.slots
	var most := maxi(OFFER_MAX, maxi(int(slots.get("dmg_cap", 0)), maxi(int(slots.get("buf_cap", 0)), int(slots.get("stat_cap", 0)))))
	for i in most:
		# Cada carta fica num suporte de tamanho fixo; a carta em foco sobe pela margem (sem mexer na
		# fila). O suporte é um contêiner para a carta ganhar largura antes de medir os textos com
		# quebra (fora de contêiner, a altura mínima deles estoura).
		var holder := MarginContainer.new()
		holder.custom_minimum_size = Vector2(CARD_W, CARD_H + LIFT)
		holder.add_theme_constant_override("margin_top", int(LIFT))
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(holder)
		# Halo da raridade: um painel do tamanho da carta, atrás dela, que só desenha a sombra colorida.
		var halo := Panel.new()
		halo.name = "Halo"
		halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var halo_box := StyleBoxFlat.new()
		halo_box.bg_color = Color(0, 0, 0, 0)
		halo.add_theme_stylebox_override("panel", halo_box)
		holder.add_child(halo)
		_halos.append(halo)
		_halo_boxes.append(halo_box)
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(CARD_W, CARD_H)
		card.clip_contents = true
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_entered.connect(_hover.bind(i))
		card.gui_input.connect(_card_input.bind(i))
		holder.add_child(card)
		# Brilho do Lendário, atrás do texto e recortado pela carta: o reflexo e as faíscas, soltos (fora de contêiner).
		var fx := Control.new()
		fx.name = "Brilho"
		fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx.visible = false
		card.add_child(fx)
		var streak := TextureRect.new()
		streak.name = "Reflexo"
		streak.texture = _shine_tex
		streak.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		streak.stretch_mode = TextureRect.STRETCH_SCALE
		streak.size = Vector2(CARD_W * SHINE_W, CARD_H * 1.6)
		streak.rotation = SHINE_TILT
		streak.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx.add_child(streak)
		for k in SPARK_AT.size():
			var spark := ColorRect.new()
			spark.name = "Faisca%d" % k
			spark.color = SPARK_TINT
			spark.size = Vector2(SPARK, SPARK)
			spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fx.add_child(spark)
		var pad := MarginContainer.new()
		for side in ["left", "right", "top", "bottom"]:
			pad.add_theme_constant_override("margin_" + side, CARD_PAD)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(pad)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", CARD_SEP)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_child(box)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(top)
		var seal := _label("", _bold, 11, TEXT)
		seal.name = "Selo"
		top.add_child(seal)
		var rarity := _label("", _bold, CHIP_FONTS[0], RARITY_INK)
		rarity.name = "Raridade"
		rarity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rarity.visible = false
		top.add_child(rarity)
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(spacer)
		var key := _label("[%d]" % (i + 1), _bold, 12, MUTED)
		key.name = "Tecla"
		top.add_child(key)
		# Ícone pequeno ao lado do nome (pedido do dono: o de 64 px era grande demais).
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 10)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(head)
		var icon_bg := PanelContainer.new()
		icon_bg.name = "FundoIcone"
		icon_bg.custom_minimum_size = Vector2(ICON_BOX, ICON_BOX)
		icon_bg.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		icon_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(icon_bg)
		var icon := TextureRect.new()
		icon.name = "Icone"
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_bg.add_child(icon)
		var title := _label("", _bold, 14, TEXT, true)
		title.name = "Nome"
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(title)
		var line := _label("", _reg, 12, MUTED, true)
		line.name = "Linha"
		line.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(line)
		# Pontos de nível desenhados (a Silkscreen não tem ■ □).
		var foot := HBoxContainer.new()
		foot.name = "Rodape"
		foot.add_theme_constant_override("separation", 8)
		foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(foot)
		var pips := HBoxContainer.new()
		pips.name = "Pontos"
		pips.add_theme_constant_override("separation", 3)
		pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for k in MAX_PIPS:
			var pip := Panel.new()
			pip.custom_minimum_size = Vector2(PIP, PIP)
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pips.add_child(pip)
		foot.add_child(pips)
		var count := _label("", _bold, 11, MUTED)
		count.name = "Contagem"
		foot.add_child(count)
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		foot.add_child(gap)
		var affects := HBoxContainer.new()
		affects.name = "Afeta"
		affects.add_theme_constant_override("separation", 2)
		affects.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		affects.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tag := _label("afeta", _reg, 9, MUTED)
		tag.name = "Rotulo"
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		affects.add_child(tag)
		for k in AFFECT_MAX:
			var em := TextureRect.new()
			em.custom_minimum_size = Vector2(16, 16)
			em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			em.stretch_mode = TextureRect.STRETCH_SCALE
			em.mouse_filter = Control.MOUSE_FILTER_IGNORE
			affects.add_child(em)
		foot.add_child(affects)
		_panels.append(card)
		_lifts.append(0.0)
	return row


func _sheet() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(PANEL, EDGE, 2, 0))
	panel.custom_minimum_size = Vector2(0, SHEET_H)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 14 if side in ["left", "right"] else 10)
	panel.add_child(pad)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	pad.add_child(cols)
	# Esquerda: o que é o golpe e o que esta carta muda.
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 5)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.15
	cols.add_child(left)
	# Hierarquia (pedido do dono): nome grande; meta apagada; descrição clara; cada bloco com um
	# rótulo em negrito e colorido ("Esta melhora", "Ao acertar", o nome de cada efeito) e o detalhe
	# em texto normal ao lado.
	_sheet_title = _label("", _bold, 16, Color.WHITE, true)
	left.add_child(_sheet_title)
	_sheet_meta = _label("", _reg, 11, MUTED, true)
	left.add_child(_sheet_meta)
	_sheet_desc = _label("", _reg, 12, Color("cfe3c6"), true)
	left.add_child(_sheet_desc)
	_sheet_change = _rich()
	left.add_child(_sheet_change)
	# Raridade (run-ui.js tierBlockHtml): faixa com a borda esquerda na cor da raridade.
	_tier_box = StyleBoxFlat.new()
	_tier_box.border_width_left = 3
	_tier_box.content_margin_left = 8
	_tier_box.content_margin_top = 2
	_tier_box.content_margin_bottom = 2
	_sheet_tier = PanelContainer.new()
	_sheet_tier.name = "Raridade"
	_sheet_tier.add_theme_stylebox_override("panel", _tier_box)
	_sheet_tier.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet_tier.visible = false
	left.add_child(_sheet_tier)
	_sheet_tier_text = UiStyle.rich(10)
	_sheet_tier.add_child(_sheet_tier_text)
	_sheet_fx_head = _label("Ao acertar", _bold, 10, MUTED)
	left.add_child(_sheet_fx_head)
	_sheet_fx = _rich()
	left.add_child(_sheet_fx)
	_sheet_evo = _rich()
	left.add_child(_sheet_evo)
	# Direita: números atual » próximo (run-ui.js ldRow).
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 2)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	for k in SHEET_ROWS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var name := _label("", _reg, 11, MUTED)
		name.name = "Rotulo"
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name)
		var cur := _label("", _reg, 11, MUTED)
		cur.name = "Atual"
		row.add_child(cur)
		var arrow := _label("»", _bold, 11, MUTED)
		arrow.name = "Seta"
		row.add_child(arrow)
		var next := _label("", _bold, 11, TEXT)
		next.name = "Proximo"
		row.add_child(next)
		right.add_child(row)
		_sheet_rows.append(row)
	return panel


func _footer() -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint = _label("", _reg, 11, MUTED, true)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_hint)
	row.add_theme_constant_override("separation", CARD_SEP)
	# Voltar da troca: o mesmo que [Esc], para quem joga com o mouse.
	_back = _foot_button("Voltar [Esc]", EDGE_HI, _cancel_swap)
	row.add_child(_back)
	# Trocar e Vetar (run-ui.js lvl-reroll / lvl-ban): somem sem troca/veto sobrando e durante a troca "vagas cheias".
	_reroll = _foot_button("Trocar", GREEN, reroll)
	_reroll.name = "Trocar"
	row.add_child(_reroll)
	_ban = _foot_button("Vetar", RED, toggle_ban)
	_ban.name = "Vetar"
	row.add_child(_ban)
	# Pular (run-ui.js lvl-skip, [Espaço] como no web; Select/Back no controle): troca a carta por uma vitamina.
	_skip = _foot_button("Pular [Espaço]", VIT_TONE, skip_card)
	_skip.name = "Pular"
	row.add_child(_skip)
	return row


## Botão do rodapé: fora do foco do teclado (as setas andam pelas cartas), borda na cor da ação.
func _foot_button(text: String, edge: Color, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", _reg)
	b.add_theme_font_size_override("font_size", FOOT_FONT)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.visible = false
	b.focus_mode = Control.FOCUS_NONE
	_paint_foot(b, edge, false)
	b.pressed.connect(action)
	return b


## `lit`: aceso (modo veto ligado), com o fundo na cor da ação e o texto escuro.
func _paint_foot(b: Button, edge: Color, lit: bool) -> void:
	var fill := edge.darkened(0.15) if lit else PANEL
	var ink := PANEL if lit else TEXT
	for state in ["normal", "hover", "pressed"]:
		var box := _box(fill.lightened(0.12) if state == "hover" else fill, edge.lightened(0.3) if state != "normal" else edge, 2, 0)
		box.content_margin_left = FOOT_PAD.x
		box.content_margin_right = FOOT_PAD.x
		box.content_margin_top = FOOT_PAD.y
		box.content_margin_bottom = FOOT_PAD.y
		b.add_theme_stylebox_override(state, box)
	for which in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(which, ink)


# ---------------------------------------------------------------- abrir e fechar

func open_cards(rank: int, cards: Array) -> void:
	var incoming: Array[Dictionary] = []
	for card in cards:
		if card is Dictionary:
			incoming.append(card)
	_cards = incoming
	_swapping = {}
	_swap_ids.clear()
	_ban_mode = false
	_second = false
	_vit = false
	_rank = rank
	_title.text = "Nível %d" % rank
	var views: Array[Dictionary] = []
	for card in _cards:
		views.append(_card_view(card))
	_show(views, _pick_hint(views.size()))
	_opened_ms = Time.get_ticks_msec()
	visible = true
	_paint_banner()
	_refresh_actions()
	_play_in()


## Cartas novas na mesma tela (troca, veto, segunda escolha): só as cartas entram de novo, sem apagar o fundo.
func _present(cards: Array) -> void:
	var incoming: Array[Dictionary] = []
	for card in cards:
		if card is Dictionary:
			incoming.append(card)
	_cards = incoming
	_swapping = {}
	_swap_ids.clear()
	_title.text = "Nível %d" % _rank
	var views: Array[Dictionary] = []
	for card in _cards:
		views.append(_card_view(card))
	_show(views, _pick_hint(views.size()))
	_paint_banner()
	_refresh_actions()
	_deal_in(0.0)


func _pick_hint(n: int) -> String:
	return "%s escolher · [setas] navegar · [Enter] confirmar" % _keys(n)


func set_rank(rank: int) -> void:
	_rank = rank
	if _swapping.is_empty():
		_title.text = "Nível %d" % rank


## Trocar (botão, [R] ou X do controle): refaz as cartas gastando uma troca (run_director.reroll_cards).
func reroll() -> void:
	if not is_open() or not _swapping.is_empty() or _vit:
		return
	var run := get_tree().get_first_node_in_group("run")
	if run == null or not run.has_method("reroll_cards"):
		return
	var fresh: Array = run.call("reroll_cards")
	if fresh.is_empty():
		_refresh_actions()
		return
	_ban_mode = false
	_present(fresh)


## Vetar (botão, [V] ou Y do controle): liga ou desliga o modo veto; [Esc]/B também desliga.
func toggle_ban() -> void:
	if not is_open() or not _swapping.is_empty() or _vit:
		return
	_ban_mode = not _ban_mode and _ban.visible
	_refresh_actions()


## Veta a carta `idx` (run_director.ban_card): ela sai e as outras entram de novo; o modo veto desliga.
func _ban_card(idx: int) -> void:
	var run := get_tree().get_first_node_in_group("run")
	_ban_mode = false
	if run == null or not run.has_method("ban_card") or idx < 0 or idx >= _cards.size():
		_refresh_actions()
		return
	var left: Array = run.call("ban_card", _cards, idx)
	if left.size() == _cards.size():
		_refresh_actions()
		return
	_present(left)


## Escolha dupla (run_director.needs_second / begin_second): com a 1ª carta já aplicada, a tela fica aberta e mostra a
## 2ª oferta com a faixa "Segunda escolha". Devolve false quando não há 2ª oferta (aí a tela fecha como sempre).
func _open_second(run: Node) -> bool:
	if run == null or not run.has_method("needs_second") or not bool(run.call("needs_second")):
		return false
	var next: Array = run.call("begin_second")
	if next.is_empty():
		return false
	_second = true
	_ban_mode = false
	_present(next)
	# Proteção de GUARD s, como ao abrir: um clique duplo não escolhe a 2ª carta sem querer (desvio do web, que não protege).
	_opened_ms = Time.get_ticks_msec()
	return true


## Mostra e conta Trocar (n) e Vetar (n) e repinta o modo veto (dica e bordas das cartas).
func _refresh_actions() -> void:
	var run := get_tree().get_first_node_in_group("run")
	var can := run != null and _swapping.is_empty() and not _cards.is_empty() and run.has_method("rerolls_left") and not _vit
	var rr := int(run.call("rerolls_left")) if can else 0
	var bans := int(run.call("bans_left")) if can else 0
	var show_ban := can and bans > 0 and _cards.size() > 1
	if _ban_mode and not show_ban:
		_ban_mode = false
	_reroll.visible = can and rr > 0
	_reroll.text = "Trocar (%d) [R]" % rr
	_ban.visible = show_ban
	_ban.text = "Cancelar veto [V]" if _ban_mode else "Vetar (%d) [V]" % bans
	_paint_foot(_ban, RED, _ban_mode)
	_skip.visible = can and run.has_method("skip_offer")
	if not _swapping.is_empty():
		return
	_hint.text = ("Toque numa carta para vetá-la · %s · [V] ou [Esc] cancela" % _keys(_views.size())) if _ban_mode else _pick_hint(_views.size())
	_hint.add_theme_color_override("font_color", BAN_HINT if _ban_mode else MUTED)
	_set_focus(_focus)


func ban_mode() -> bool:
	return _ban_mode


func second_pick() -> bool:
	return _second


## Texto da faixa (para os checks e as capturas).
func kicker_text() -> String:
	return _kicker.text


## Pular (botão, [Espaço] ou Select do controle): a carta não vale e saem duas vitaminas (run_director.skip_offer); a
## escolhida entra pelo _choose. Fora da oferta normal (troca aberta, já nas vitaminas) não faz nada.
func skip_card() -> void:
	if not is_open() or not _swapping.is_empty() or _vit or _cards.is_empty():
		return
	var run := get_tree().get_first_node_in_group("run")
	if run == null or not run.has_method("skip_offer"):
		return
	var offer: Array = run.call("skip_offer")
	if offer.is_empty():
		return
	Sfx.ui(Sfx.CONFIRM)
	_vit = true
	_ban_mode = false
	_second = false
	_present(offer)
	# Proteção de GUARD s: um toque duplo não escolhe a vitamina sem querer.
	_opened_ms = Time.get_ticks_msec()


func vitamin_pick() -> bool:
	return _vit


## Fecha a tela. A escolha já foi aplicada e o jogo pode estar correndo de novo: a saída é só
## visual (OUT_TIME s, sem entrada e sem bloquear o mouse). `instant` pula a animação.
func close_cards(instant := false) -> void:
	if not visible:
		return
	_skip.visible = false
	_reroll.visible = false
	_ban.visible = false
	_ban_mode = false
	_second = false
	_vit = false
	_cards.clear()
	if instant or not is_inside_tree():
		_hide_now()
		return
	_play_out()


## Aberta e aceitando escolha (durante a saída, `visible` ainda é true).
func is_open() -> bool:
	return visible and not _closing


## Textos das cartas à vista (nome e linha), para os checks.
func shown_texts() -> Array[String]:
	var out: Array[String] = []
	for v in _views:
		out.append("%s\n%s" % [str(v["name"]), str(v["line"])])
	return out


func focused() -> int:
	return _focus


# ---------------------------------------------------------------- entrada

func _guarded() -> bool:
	return Time.get_ticks_msec() - _opened_ms < int(GUARD * 1000.0)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open():
		return
	if event.is_action_pressed("ui_cancel") and not _swapping.is_empty():
		_cancel_swap()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") and _ban_mode:
		toggle_ban()
		get_viewport().set_input_as_handled()
		return
	# Pular vem antes do ui_accept: no Godot o Espaço também confirma, e no web ele pula.
	var space := event as InputEventKey
	if space and space.pressed and not space.echo and space.keycode == KEY_SPACE:
		skip_card()
		get_viewport().set_input_as_handled()
		return
	# Controle: X troca, Y liga/desliga o veto (A confirma e B volta, pelas ações ui_*).
	var pad := event as InputEventJoypadButton
	if pad and pad.pressed:
		if pad.button_index == JOY_BUTTON_X:
			reroll()
			get_viewport().set_input_as_handled()
			return
		if pad.button_index == JOY_BUTTON_Y:
			toggle_ban()
			get_viewport().set_input_as_handled()
			return
		if pad.button_index == JOY_BUTTON_BACK:
			skip_card()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_left"):
		_set_focus(_focus - 1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_right"):
		_set_focus(_focus + 1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept"):
		_player_pick(_focus)
		get_viewport().set_input_as_handled()
		return
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == KEY_R:
		reroll()
		get_viewport().set_input_as_handled()
		return
	if key_event.keycode == KEY_V:
		toggle_ban()
		get_viewport().set_input_as_handled()
		return
	# [1]..[9]: uma tecla por carta à vista (a troca pode ter até 7).
	var idx := -1
	if key_event.keycode >= KEY_1 and key_event.keycode <= KEY_9:
		idx = int(key_event.keycode - KEY_1)
	elif key_event.keycode >= KEY_KP_1 and key_event.keycode <= KEY_KP_9:
		idx = int(key_event.keycode - KEY_KP_1)
	if idx < 0:
		return
	_player_pick(idx)
	get_viewport().set_input_as_handled()


func _hover(idx: int) -> void:
	if is_open() and idx < _views.size():
		_set_focus(idx)


func _card_input(event: InputEvent, idx: int) -> void:
	if not is_open():
		return
	var mouse := event as InputEventMouseButton
	if mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
		_set_focus(idx)
		_player_pick(idx)


## Escolha vinda do jogador (tecla, clique, controle): respeita a proteção de GUARD s.
func _player_pick(idx: int) -> void:
	# Vetar não escolhe nada: vale mesmo na proteção (run-ui.js pick: `guarded() && !banMode`).
	if (_guarded() and not _ban_mode) or idx < 0 or idx >= _views.size():
		return
	_choose(idx)


func _choose(idx: int) -> void:
	if not is_open():
		return
	Sfx.ui(Sfx.CONFIRM)
	if _ban_mode and _swapping.is_empty():
		_ban_card(idx)
		return
	if not _swapping.is_empty():
		if idx < 0 or idx >= _swap_ids.size():
			return
		var run := get_tree().get_first_node_in_group("run")
		if run and run.has_method("replace_with"):
			if not bool(run.call("replace_with", _swapping, _swap_ids[idx])):
				return
		_swapping = {}
		_swap_ids.clear()
		_picked = idx
		# Escolha dupla também depois da troca "vagas cheias": a 2ª oferta abre e finish_card fica para o fim.
		if _open_second(run):
			return
		close_cards()
		if run and run.has_method("finish_card"):
			run.finish_card()
		return
	if idx < 0 or idx >= _cards.size():
		return
	var card: Dictionary = _cards[idx]
	if _vit:
		var giver := get_tree().get_first_node_in_group("run")
		if giver == null or not giver.has_method("apply_vitamin") or not bool(giver.call("apply_vitamin", card)):
			return
		_picked = idx
		close_cards()
		if giver.has_method("finish_card"):
			giver.finish_card()
		return
	if bool(card.get("replace", false)):
		_swap_from = idx
		_open_swap(card)
		return
	var director := get_tree().get_first_node_in_group("run")
	if director and director.has_method("apply_card"):
		var ok: bool = bool(director.call("apply_card", card))
		if not ok:
			return
	_picked = idx
	if _open_second(director):
		return
	close_cards()
	if director and director.has_method("finish_card"):
		director.finish_card()


# ---------------------------------------------------------------- troca

func _open_swap(card: Dictionary) -> void:
	_swapping = card
	_ban_mode = false
	_swap_ids.clear()
	var views: Array[Dictionary] = []
	var player := get_tree().get_first_node_in_group("player")
	if str(card.get("kind", "")) == "new" and player:
		var bag: Node = player.get_node_or_null("MoveBag")
		var into_buffs := str(card.get("slot", "")) == "buff"
		_title.text = "Soltar qual potenciador?" if into_buffs else "Soltar qual golpe?"
		var owned: Variant = bag.get(("buffs" if into_buffs else "moves")) if bag else []
		if owned is Array:
			for item in owned:
				var move: Dictionary = item
				_swap_ids.append(str(move.get("id", "")))
				views.append(_drop_move_view(move))
	else:
		_title.text = "Soltar qual melhoria?"
		var order: Array = player.get("stat_order") if player else []
		var stacks: Dictionary = player.get("stat_stacks") if player else {}
		for stat_id in order:
			_swap_ids.append(str(stat_id))
			views.append(_drop_stat_view(str(stat_id), int(stacks.get(stat_id, 0))))
	_show(views, "%s soltar · [setas] navegar · [Enter] confirmar · [Esc] voltar" % _keys(views.size()))
	_set_focus(0)
	var lvl_note := " · nível 1" if str(card.get("kind", "")) == "new" else ""
	_incoming.text = "Entra: %s%s" % [_incoming_name(card), lvl_note]
	_paint_banner()
	_refresh_actions()
	# A troca abre na hora do clique: a mesma proteção evita que um clique duplo solte um golpe.
	_opened_ms = Time.get_ticks_msec()


## Faixa e rodapé. Troca (run-ui.js setReplaceLook): barra vermelha, "Entra: …", botão Voltar. Segunda escolha
## (run-ui.js lvl-second): selo dourado "Segunda escolha" e a barra dourada. Na 1ª oferta com escolha dupla
## sorteada, a faixa avisa que vêm duas cartas.
func _paint_banner() -> void:
	var swap := not _swapping.is_empty()
	var run := get_tree().get_first_node_in_group("run")
	var double := not swap and not _second and run != null and run.has_method("needs_second") and bool(run.call("needs_second"))
	var tone := RED if swap else (GOLD if _second else (VIT_TONE if _vit else GREEN))
	_bar.color = tone
	if _vit:
		_title.text = "Escolha uma vitamina"
	if swap:
		_kicker.text = "Vagas cheias"
	elif _vit:
		_kicker.text = "Melhoria pulada · vale só nesta run"
	elif _second:
		_kicker.text = " Segunda escolha "
	else:
		_kicker.text = "Subiu de nível! · Escolha dupla" if double else "Subiu de nível!"
	_kicker.add_theme_color_override("font_color", PANEL if _second and not swap else tone)
	if _second and not swap:
		_kicker.add_theme_stylebox_override("normal", _box(GOLD, GOLD.darkened(0.4), 2, 0))
	else:
		_kicker.remove_theme_stylebox_override("normal")
	_incoming.visible = swap or _second
	if _second and not swap:
		_incoming.text = "A 1ª carta já valeu: escolha mais uma."
	_back.visible = swap


func _incoming_name(card: Dictionary) -> String:
	var id := str(card.get("id", ""))
	if str(card.get("kind", "")) == "stat":
		return str((_stat_info.get(id, {}) as Dictionary).get("title", card.get("title", id)))
	return str((_book.get(id, {}) as Dictionary).get("name", card.get("title", id)))


## "[1][2]…" com uma tecla por carta à vista.
func _keys(n: int) -> String:
	var out := ""
	for k in n:
		out += "[%d]" % (k + 1)
	return out


func _cancel_swap() -> void:
	if _swapping.is_empty():
		return
	var kept: Array[Dictionary] = _cards.duplicate()
	var was_second := _second
	_swapping = {}
	_swap_ids.clear()
	var run := get_tree().get_first_node_in_group("run")
	var rank := int(run.level) if run else 1
	open_cards(rank, kept)
	if was_second:
		_second = true
		_paint_banner()
	# Voltar é uma ação de propósito: sem nova proteção, e o foco volta à carta que abriu a troca.
	_opened_ms = Time.get_ticks_msec() - int(GUARD * 1000.0)
	_set_focus(_swap_from)


# ---------------------------------------------------------------- o que cada carta mostra

## {seal, icon, tint, name, line, lvl, max, meta, desc, change}
func _card_view(card: Dictionary) -> Dictionary:
	var kind := str(card.get("kind", ""))
	var id := str(card.get("id", ""))
	if kind == "vitamin":
		return _vitamin_view(id)
	# Raridade (R4): o selo só nas cartas com `show_tier`; os números do texto já saem × a raridade.
	var tier := clampi(int(card.get("tier", 0)), 0, CardRarity.MAX_TIER)
	var show_tier := bool(card.get("show_tier", false))
	var t_mult := CardRarity.mult(tier)
	if kind == "stat":
		var info: Dictionary = _stat_info.get(id, {})
		var stacks: Dictionary = _player_get("stat_stacks", {})
		var n := int(stacks.get(id, 0))
		var cap := int(info.get("max", 0))
		var hit: Variant = _affected(id)
		var desc := str(card.get("desc", ""))
		var shown := CardRarity.stat_desc(id, desc, t_mult)
		var tier_rows: Array = []
		if tier > 0 and shown != desc:
			tier_rows.append(["Efeito", CardRarity.first_amount(desc), CardRarity.first_amount(shown)])
		return {
			"tier": tier, "show_tier": show_tier, "tier_rows": tier_rows,
			"seal": "swap" if bool(card.get("replace", false)) else "stat",
			"icon": UiIcons.stat_icon(str(UiIcons.STAT_ICON.get(id, "heart"))), "tint": STAT_COLOR,
			"name": str(card.get("title", "")), "line": shown,
			"lvl": n, "max": cap, "is_stat": true,
			"count": ("%d/%d" % [n, cap]) if cap > 0 else ("×%d · sem limite" % n if id != "heal" else ""),
			"meta": "Atributo · você tem ×%d%s" % [n, ("/%d" % cap) if cap > 0 else ""],
			"desc": shown,
			"change": "Ao trocar, um atributo que você tem sai." if bool(card.get("replace", false)) else "",
			# run-ui.js: "Lo llevas ×n/máx → ×n+1". A Fruta cura na hora e não acumula.
			"rows": [] if id == "heal" else [{"label": "Você tem", "cur": "×%d" % n,
				"next": "×%d%s" % [n + 1, ("/%d" % cap) if cap > 0 else ""], "dir": 1}],
			"fx": [], "evo": "", "affects": hit,
		}
	var move := _move_of(id)
	# Golpe novo com raridade: a ficha mostra os números que ele terá (MoveBag.apply_tier_base numa cópia).
	if kind == "new" and tier > 0:
		move = move.duplicate(true)
		BagScript.apply_tier_base(move, tier)
	var type_id := str(move.get("type", "normal"))
	var dmg_mul := Combat.attack_mul(Combat.cat_of(move), str(move.get("type", "")))
	var cd_mul := float(_player_get("cd_mul", 1.0))
	var multi := int(_player_get("multi_add", 0))
	var lvl := int(move.get("lvl", 0))
	var top := int(move.get("max_lvl", 5))
	var view := {
		"seal": kind, "icon": UiIcons.emblem(type_id, str(move.get("kind", ""))),
		"tint": UiIcons.type_color(type_id), "name": str(move.get("name", card.get("title", id))),
		"lvl": lvl, "max": top, "desc": str(_book.get(id, {}).get("desc", "")), "change": "",
		"tier": tier, "show_tier": show_tier, "tier_rows": [],
	}
	var meta := "%s · %s" % [MoveText.type_name(type_id), MoveText.kind_name(str(move.get("kind", "")))]
	view["evo"] = _evo_line(move)
	view["fx"] = MoveSheet.effects(move)
	view["rows"] = MoveSheet.rows({}, move, dmg_mul, cd_mul, multi)
	if kind == "new":
		view["line"] = meta
		view["meta"] = "%s · Nv 1/%d" % [meta, top]
		view["lvl"] = 0
		if tier > 0:
			# Golpe novo: as linhas da direita não têm "atual"; nelas vai o número sem raridade » com raridade.
			view["rows"] = _with_plain(view["rows"], MoveSheet.rows({}, _plain_move(id, 1), dmg_mul, cd_mul, multi))
			view["tier_merged"] = true
		if bool(card.get("replace", false)):
			view["seal"] = "swap"
			view["change"] = "Vagas cheias: ao escolher, você decide qual golpe sai."
	elif kind == "up":
		var ups: Array = move.get("ups", [])
		var step := str((ups[lvl - 1] as Dictionary).get("text", "")) if lvl >= 1 and lvl - 1 < ups.size() else ""
		step = CardRarity.tier_text(step, t_mult)
		view["line"] = step
		view["meta"] = "%s · Nv %d » %d/%d" % [meta, lvl, lvl + 1, top]
		view["change"] = "Esta melhora: " + step
		var next := MoveSheet.next_of(move)
		if not next.is_empty():
			view["rows"] = MoveSheet.rows(move, next, dmg_mul, cd_mul, multi)
			view["fx"] = MoveSheet.effects(next)
			if tier > 0:
				view["tier_rows"] = _tier_rows(_plain_move(id, lvl + 1), next, cd_mul)
	else:
		# A carta já é a evolução: o texto dela diz o que dá, e a ficha mostra os números antes » depois (evo_mods
		# aplicado numa cópia, MoveSheet.evolved_of; o golpe do jogador só muda ao escolher).
		var grown := MoveSheet.evolved_of(move)
		var gives := CardRarity.tier_text(str(card.get("desc", "")), t_mult)
		view["line"] = gives
		view["meta"] = "%s · Nv %d/%d » Evoluído" % [meta, lvl, top]
		view["evo"] = ""
		view["change"] = "Evolução: " + gives
		if not grown.is_empty():
			view["rows"] = MoveSheet.rows(move, grown, dmg_mul, cd_mul, multi)
			view["fx"] = MoveSheet.effects(grown)
			if tier > 0:
				view["tier_rows"] = _tier_rows(MoveSheet.evolved_of(_plain_move(id, lvl)), grown, cd_mul)
	return view


## Carta de vitamina (run-ui.js renderVitaminCards): ícone do web, doses tomadas/teto e, na ficha, o atributo antes »
## depois. As de identidade (troca, veto, baga) usam o desenho de UiIcons.
func _vitamin_view(id: String) -> Dictionary:
	var info := Vitamins.info(id)
	var i := Vitamins.index_of(id)
	var tint := Color(str(info.get("color", "#ff8fc0")))
	var view := {
		"seal": "vitamin" if i >= 0 else "identity", "icon": Vitamins.icon(id), "tint": tint,
		"name": str(info.get("title", id)), "line": str(info.get("desc", "")), "desc": str(info.get("desc", "")),
		"lvl": 0, "max": 0, "is_stat": true, "count": "", "rows": [], "fx": [], "evo": "",
		"meta": "Extra · no lugar da carta de nível", "change": "",
	}
	if i < 0:
		return view
	var stacks: PackedInt32Array = _player_get("vit_stacks", PackedInt32Array())
	var n := stacks[i] if i < stacks.size() else 0
	view["lvl"] = n
	view["max"] = Vitamins.cap
	view["count"] = "%d/%d" % [n, Vitamins.cap]
	view["meta"] = "Vitamina · só nesta run · você tem ×%d/%d" % [n, Vitamins.cap]
	view["change"] = "Pular: esta vitamina entra no lugar da carta."
	view["rows"] = _vitamin_rows(i, n)
	return view


## Ficha da vitamina: o atributo de agora » com mais uma dose (e as doses tomadas).
func _vitamin_rows(i: int, n: int) -> Array:
	var player := get_tree().get_first_node_in_group("player")
	var rows: Array = [{"label": "Doses", "cur": "×%d" % n, "next": "×%d/%d" % [n + 1, Vitamins.cap], "dir": 1}]
	if player == null:
		return rows
	var amt := Vitamins.amount(i)
	var side: Dictionary = player.call("side_stats") if player.has_method("side_stats") else {}
	match i:
		Vitamins.HP:
			var top := float(player.get("max_hp"))
			rows.append({"label": "Vida máxima", "cur": "%d" % roundi(top), "next": "%d" % roundi(top + amt * float(player.get("mega_mul"))), "dir": 1})
		Vitamins.PA, Vitamins.SA:
			var key := "pa" if i == Vitamins.PA else "sa"
			var cur := float(side.get(key, 1.0))
			var base := cur / (1.0 + float(n) * amt)
			rows.append({"label": "Ataque" if key == "pa" else "At. Especial", "cur": ("×%.2f" % cur).replace(".", ","),
				"next": ("×%.2f" % (base * (1.0 + float(n + 1) * amt))).replace(".", ","), "dir": 1})
		Vitamins.DF, Vitamins.SD:
			var key := "df" if i == Vitamins.DF else "sd"
			var cur := float(side.get(key, Stats.DEFAULT_DEF))
			rows.append({"label": "Defesa" if key == "df" else "Def. Especial", "cur": "%d" % roundi(cur), "next": "%d" % roundi(cur + amt), "dir": 1})
			var g0 := Stats.guard(cur)
			var g1 := Stats.guard(cur + amt)
			rows.append({"label": "Dano físico recebido" if key == "df" else "Dano especial recebido",
				"cur": "×%s" % ("%.2f" % g0).replace(".", ","), "next": "×%s" % ("%.2f" % g1).replace(".", ","), "dir": 1 if g1 < g0 else 0})
		Vitamins.SPD:
			rows.append({"label": "Velocidade", "cur": "+%d%%" % roundi(float(n) * amt * 100.0), "next": "+%d%%" % roundi(float(n + 1) * amt * 100.0), "dir": 1})
	return rows


func _drop_move_view(move: Dictionary) -> Dictionary:
	var type_id := str(move.get("type", "normal"))
	return {
		"seal": "drop", "icon": UiIcons.emblem(type_id, str(move.get("kind", ""))),
		"tint": UiIcons.type_color(type_id), "name": str(move.get("name", "")),
		"line": "Nv %d/%d" % [int(move.get("lvl", 1)), int(move.get("max_lvl", 5))],
		"lvl": int(move.get("lvl", 1)), "max": int(move.get("max_lvl", 5)),
		"meta": "%s · %s" % [MoveText.type_name(type_id), MoveText.kind_name(str(move.get("kind", "")))],
		"desc": str(_book.get(str(move.get("id", "")), {}).get("desc", "")),
		"change": "Este golpe sai, e o novo entra no nível 1.",
		"rows": MoveSheet.rows({}, move, Combat.attack_mul(Combat.cat_of(move), str(move.get("type", ""))), float(_player_get("cd_mul", 1.0)), int(_player_get("multi_add", 0))),
		"fx": MoveSheet.effects(move), "evo": "",
	}


func _drop_stat_view(id: String, n: int) -> Dictionary:
	var info: Dictionary = _stat_info.get(id, {})
	return {
		"seal": "drop", "icon": UiIcons.stat_icon(str(UiIcons.STAT_ICON.get(id, "heart"))),
		"tint": STAT_COLOR, "name": str(info.get("title", id)), "line": "×%d" % n,
		"lvl": 0, "max": 0, "meta": "Atributo · você tem ×%d" % n, "desc": str(info.get("desc", "")),
		"change": "Esta melhoria sai, e a nova entra.",
		"rows": [], "fx": [], "evo": "", "affects": _affected(id),
	}


## Com que atributo o golpe evolui (MoveSheet.evo_line).
func _evo_line(move: Dictionary) -> String:
	return MoveSheet.evo_line(move, _player_get("stat_stacks", {}))


## O golpe `id` sem raridade no nível `lvl`, para comparar com o do jogador: o de moves.json com tier 0 e os mesmos passos
## de `ups` (MoveBag.leveled), sem mexer em nada do jogador.
func _plain_move(id: String, lvl: int) -> Dictionary:
	var item: Dictionary = (_book.get(id, {}) as Dictionary).duplicate(true)
	if item.is_empty():
		return {}
	item["id"] = id
	item["lvl"] = 1
	item["evolved"] = false
	BagScript.apply_tier_base(item, 0)
	while int(item.get("lvl", 1)) < lvl:
		var next := BagScript.leveled(item)
		if next.is_empty():
			break
		item = next
	return item


## Linhas da ficha de um golpe novo com raridade: em cada número que a raridade muda, o "atual" vira o valor sem
## raridade (a seta sai na cor da raridade, `rare`). Mesmas linhas de MoveSheet.rows, casadas pelo rótulo.
func _with_plain(rows: Array, plain_rows: Array) -> Array:
	var plain := {}
	for r: Dictionary in plain_rows:
		plain[str(r["label"])] = str(r["next"])
	var out: Array = []
	for r: Dictionary in rows:
		var row := r.duplicate()
		var was := str(plain.get(str(r["label"]), ""))
		if str(r["cur"]) == "" and was != "" and was != str(r["next"]):
			row["cur"] = was
			row["rare"] = true
		out.append(row)
	return out


## Linhas [rótulo, sem raridade, com raridade] dos números que a raridade muda (run-ui.js tierBlockHtml: dano base,
## recarga, área, duração, largura e velocidade; potenciador só a recarga). A recarga já com a do jogador.
func _tier_rows(plain: Dictionary, tiered: Dictionary, cd_mul: float) -> Array:
	var out: Array = []
	if plain.is_empty() or tiered.is_empty():
		return out
	var buff := str(tiered.get("kind", "")) == "buff"
	for spec: Array in TIER_ROWS:
		var key := str(spec[0])
		if buff and key != "cd" and key != "dur":
			continue
		var k := cd_mul if key == "cd" else 1.0
		var a := float(plain.get(key, 0.0)) * k
		var b := float(tiered.get(key, 0.0)) * k
		if a <= 0.0 or b <= 0.0:
			continue
		var a_text := MoveSheet._fmt(str(spec[2]), a)
		var b_text := MoveSheet._fmt(str(spec[2]), b)
		if a_text != b_text:
			out.append([str(spec[1]), a_text, b_text])
	return out


## Golpes do jogador que a melhoria `id` afeta (para "afeta" na carta e "Vale para" na ficha), ou null quando ela
## vale para tudo (Potência, Reflexos...). Melhoria especial: pelas `tags` (LevelOffer.tags_of, a mesma conta que
## decide se a carta sai); Cobertura: golpes de dano fora do tipo principal (charmander.gd cover_mul); Extensão,
## Saraivada e Órbita extra: pelas formas de `needs` (LevelOffer.build).
func _affected(id: String) -> Variant:
	var info: Dictionary = _stat_info.get(id, {})
	var kinds: Array = []
	match str(info.get("needs", "")):
		"area":
			kinds = ["jet", "orbit", "pulse", "nova", "aura"]
		"ember":
			kinds = ["projectile"]
		"fire-spin":
			kinds = ["orbit"]
	var tags: Array = info.get("tags", [])
	if tags.is_empty() and kinds.is_empty() and id != "syn_cover":
		return null
	var player := get_tree().get_first_node_in_group("player")
	var bag: Node = player.get_node_or_null("MoveBag") if player else null
	var out: Array[Dictionary] = []
	if bag == null:
		return out
	var primary := ""
	if id == "syn_cover" and player.has_method("_mon"):
		var types: Array = (player.call("_mon", int(player.get("species"))) as Dictionary).get("types", [])
		primary = str(types[0]) if not types.is_empty() else ""
	for list: Variant in [bag.get("moves"), bag.get("buffs")]:
		if not (list is Array):
			continue
		for item in list:
			var move: Dictionary = item
			var ok := false
			if id == "syn_cover":
				ok = str(move.get("kind", "")) != "buff" and str(move.get("type", "")) != primary
			elif not kinds.is_empty():
				ok = kinds.has(str(move.get("kind", "")))
			else:
				var own := OfferScript.tags_of(move)
				for t in tags:
					if own.has(str(t)):
						ok = true
						break
			if ok:
				out.append(move)
	return out


## O golpe como o jogador tem (com nível) ou, se ainda não tem, como está em moves.json.
func _move_of(id: String) -> Dictionary:
	var player := get_tree().get_first_node_in_group("player")
	var bag: Node = player.get_node_or_null("MoveBag") if player else null
	if bag and bool(bag.call("has", id)):
		return bag.call("get_move", id)
	var base: Dictionary = (_book.get(id, {}) as Dictionary).duplicate()
	base["id"] = id
	base["lvl"] = 0
	return base


func _player_get(prop: String, fallback: Variant) -> Variant:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return fallback
	var v: Variant = player.get(prop)
	return fallback if v == null else v


# ---------------------------------------------------------------- pintura

func _show(views: Array[Dictionary], hint: String) -> void:
	_views = views
	_hint.text = hint
	_layout_row(views.size())
	# Uma letra só para os nomes da fila: a do nome que mais aperta.
	_name_size = 14
	for v in views:
		_name_size = mini(_name_size, _name_px(str(v["name"])))
	for i in _panels.size():
		var holder := _panels[i].get_parent() as Control
		holder.visible = i < _views.size()
		if i < _views.size():
			_fill(i)
		else:
			_halos[i].visible = false
	_set_focus(clampi(1 if _views.size() >= 3 else 0, 0, maxi(0, _views.size() - 1)))
	_start_legend()


## Largura das cartas e espaço entre elas para `n` cartas caberem na largura da tela.
func _layout_row(n: int) -> void:
	var gap := CARD_GAP if n <= OFFER_MAX else SWAP_GAP
	var avail := get_viewport().get_visible_rect().size.x - SIDE_PAD * 2.0
	_card_w = minf(CARD_W, floorf((avail - gap * float(maxi(0, n - 1))) / float(maxi(1, n))))
	_row.add_theme_constant_override("separation", int(gap))
	for card in _panels:
		card.custom_minimum_size.x = _card_w
		(card.get_parent() as Control).custom_minimum_size.x = _card_w


## Tamanho da letra do nome: 14, ou menor até a palavra mais longa caber ao lado do ícone (cartas estreitas da troca:
## "Redemoinho extra" não pode quebrar no meio da palavra).
func _name_px(text: String) -> int:
	var room := _line_w() - ICON_BOX - 10.0
	var px := 14
	while px > 9:
		var fits := true
		for word in text.split(" ", false):
			if _bold.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
				fits = false
				break
		if fits:
			break
		px -= 1
	return px


## Largura do texto da carta: margens e a borda da carta em foco (3).
func _line_w() -> float:
	return _card_w - float(CARD_PAD) * 2.0 - 6.0


func _fill(i: int) -> void:
	var v := _views[i]
	var card := _panels[i]
	var seal_spec: Array = SEAL.get(str(v["seal"]), SEAL["stat"])
	var seal := card.find_child("Selo", true, false) as Label
	seal.text = " %s " % str(seal_spec[2])
	seal.add_theme_color_override("font_color", seal_spec[1])
	seal.add_theme_stylebox_override("normal", _box(seal_spec[0], seal_spec[0], 0, 0))
	_paint_rarity(i, v)
	var tint: Color = v["tint"]
	(card.find_child("FundoIcone", true, false) as PanelContainer).add_theme_stylebox_override("panel", _box(Color(tint, 0.22), Color(tint, 0.5), 2, 0))
	# Escala inteira (pixel art nítida): emblema 16 px × 2, ícone de atributo 12 px × 3.
	var icon := card.find_child("Icone", true, false) as TextureRect
	var tex: Texture2D = v["icon"]
	icon.texture = tex
	var k := maxi(1, int(floor((ICON_BOX - 8.0) / float(maxi(1, tex.get_width())))))
	icon.custom_minimum_size = Vector2(tex.get_width() * k, tex.get_height() * k)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	var title := card.find_child("Nome", true, false) as Label
	title.text = str(v["name"])
	title.add_theme_font_size_override("font_size", _name_size)
	_paint_pips(card.find_child("Pontos", true, false) as HBoxContainer, int(v["lvl"]), int(v["max"]), str(v["seal"]), bool(v.get("is_stat", false)))
	(card.find_child("Contagem", true, false) as Label).text = str(v.get("count", ""))
	_paint_affects(card.find_child("Afeta", true, false) as HBoxContainer, v.get("affects", null))
	_fit_line(card, card.find_child("Linha", true, false) as Label, str(v["line"]))


## Selo da raridade na faixa de cima ("Lendário ×1,4"; o Comum em cinza discreto, os outros na cor cheia com o texto
## escuro), o halo atrás da carta e o brilho do Lendário. A letra do selo desce até caber ao lado do tipo e da tecla;
## numa carta estreita demais, sai o "×".
func _paint_rarity(i: int, v: Dictionary) -> void:
	var card := _panels[i]
	var tier := int(v.get("tier", 0))
	var chip := card.find_child("Raridade", true, false) as Label
	chip.visible = bool(v.get("show_tier", false))
	if chip.visible:
		var color: Color = CardRarity.info(tier)["color"]
		var fill := COMMON_CHIP if tier == 0 else color
		chip.add_theme_stylebox_override("normal", _box(fill, fill if tier < LEGEND else color.lightened(0.5), 1, 0))
		chip.add_theme_color_override("font_color", COMMON_CHIP_INK if tier == 0 else RARITY_INK)
		var seal := card.find_child("Selo", true, false) as Label
		var key := card.find_child("Tecla", true, false) as Label
		var sep := float((chip.get_parent() as HBoxContainer).get_theme_constant("separation"))
		var room := _line_w() - _bold.get_string_size(seal.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x \
			- _bold.get_string_size(key.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x - sep * 3.0
		var text := " %s " % CardRarity.label(tier)
		var px := CHIP_FONTS[CHIP_FONTS.size() - 1]
		for f in CHIP_FONTS:
			if _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x <= room:
				px = f
				break
		if _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
			text = " %s " % str(CardRarity.info(tier)["name"])
		chip.text = text
		chip.add_theme_font_size_override("font_size", px)
	var fx := card.find_child("Brilho", true, false) as Control
	fx.visible = tier == LEGEND
	if fx.visible:
		var streak := fx.get_node("Reflexo") as TextureRect
		streak.size = Vector2(_card_w * SHINE_W, CARD_H * 1.6)
		streak.position = Vector2(-_card_w, -CARD_H * 0.3)
		for k in SPARK_AT.size():
			var spark := fx.get_node("Faisca%d" % k) as ColorRect
			spark.position = Vector2(_card_w, CARD_H) * SPARK_AT[k]
			spark.modulate.a = 0.0
	_paint_halo(i, tier, 0.0)


## Halo da raridade em volta da carta `i`; `pulse` (0..1) aumenta o do Lendário. Some no modo veto (as bordas vermelhas
## mandam) e no Comum.
func _paint_halo(i: int, tier: int, pulse: float) -> void:
	var box := _halo_boxes[i]
	var on := tier > 0 and not _ban_mode
	_halos[i].visible = on
	if not on:
		return
	var color: Color = CardRarity.info(tier)["color"]
	box.shadow_color = Color(color, RARITY_HALO_A[tier] + (1.0 - RARITY_HALO_A[tier]) * 0.45 * pulse)
	box.shadow_size = RARITY_HALO[tier] + roundi(LEGEND_HALO_GROW * pulse)


## Emblemas dos golpes que a melhoria afeta, no rodapé (some quando ela vale para tudo, quando nenhum golpe seu é
## afetado agora, o que a ficha diz por extenso, ou quando a carta não é de atributo).
func _paint_affects(row: HBoxContainer, affects: Variant) -> void:
	var list: Array = affects if affects is Array else []
	row.visible = not list.is_empty()
	if not row.visible:
		return
	for k in AFFECT_MAX:
		var em := row.get_child(k + 1) as TextureRect
		em.visible = k < list.size()
		if k < list.size():
			var move: Dictionary = list[k]
			em.texture = UiIcons.emblem(str(move.get("type", "normal")), str(move.get("kind", "")))


## Linha da carta: o maior tamanho de LINE_SIZES em que o texto cabe no espaço que sobra na carta; se nem no menor
## couber, corta por palavra com reticências (a ficha embaixo mostra o texto inteiro).
func _fit_line(card: PanelContainer, line: Label, text: String) -> void:
	# Altura do resto da carta, calculada (antes do layout, a altura mínima de um texto com quebra não vale):
	# faixa do selo, cabeça (ícone ou o nome em até duas linhas) e rodapé, mais os espaços entre eles.
	var box := line.get_parent() as VBoxContainer
	var title := card.find_child("Nome", true, false) as Label
	var head := maxf(ICON_BOX, _text_h(title.text, _line_w() - ICON_BOX - 10.0, _name_size, _bold))
	var top := (card.find_child("Selo", true, false).get_parent() as Control).get_combined_minimum_size().y
	var foot := (card.find_child("Rodape", true, false) as Control).get_combined_minimum_size().y
	var sep := float(box.get_theme_constant("separation"))
	var room := CARD_H - float(CARD_PAD) * 2.0 - top - head - foot - sep * 3.0
	var shown := text
	var fit: Vector2i = LINE_FITS[LINE_FITS.size() - 1]
	for f in LINE_FITS:
		if _text_h(text, _line_w(), f.x, _reg, f.y) <= room:
			fit = f
			break
	if _text_h(text, _line_w(), fit.x, _reg, fit.y) > room:
		var words := text.split(" ")
		while words.size() > 1:
			words.remove_at(words.size() - 1)
			shown = " ".join(words) + "..."
			if _text_h(shown, _line_w(), fit.x, _reg, fit.y) <= room:
				break
	line.add_theme_font_size_override("font_size", fit.x)
	line.add_theme_constant_override("line_spacing", fit.y)
	line.text = shown
	card.tooltip_text = text if shown != text else ""


## Altura do texto quebrado em `width`, com `gap` px entre linhas (line_spacing do Label; 3 no tema padrão).
func _text_h(text: String, width: float, size: int, font: Font = null, gap := 3) -> float:
	var f: Font = font if font else _reg
	var h := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, size, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y
	var lines := maxi(1, roundi(h / maxf(1.0, f.get_height(size))))
	return h + float(lines - 1) * float(gap)


## Pontos: cheio (verde) o que já tem, dourado o que esta carta dá, vazio o que falta. Golpe: os
## níveis até o máximo. Atributo (pedido do dono): os acúmulos até o teto, quando o teto cabe em
## MAX_PIPS; acima disso ou sem teto, só a contagem em texto.
func _paint_pips(row: HBoxContainer, lvl: int, top: int, seal: String, is_stat: bool) -> void:
	var show := top > 0 and top <= MAX_PIPS and (seal in ["new", "up", "swap", "vitamin"] or (is_stat and seal == "stat"))
	row.visible = show
	if not show:
		return
	var side := PIP if top <= 6 else PIP - 2.0
	for k in row.get_child_count():
		var pip := row.get_child(k) as Panel
		pip.visible = k < top
		pip.custom_minimum_size = Vector2(side, side)
		var style := _box(Color("1a2a1e"), EDGE_HI, 2, 0)
		if k < lvl:
			style = _box(GREEN, Color("2f6b2a"), 2, 0)
		elif k == lvl:
			style = _box(GOLD, Color("a07a10"), 2, 0)
		pip.add_theme_stylebox_override("panel", style)


func _set_focus(idx: int) -> void:
	if _views.is_empty():
		return
	_focus = clampi(idx, 0, _views.size() - 1)
	for i in _views.size():
		var on := i == _focus
		var tint: Color = _views[i]["tint"]
		# Raridade: fundo puxado para a cor dela e a borda (e o brilho do foco) na cor dela.
		var tier := int(_views[i].get("tier", 0))
		var rare: Color = CardRarity.info(tier)["color"]
		if tier > 0:
			tint = rare
		if str(_views[i]["seal"]) == "evo":
			tint = GOLD
		elif str(_views[i]["seal"]) == "drop" or _ban_mode:
			tint = RED
		if on:
			_glow_box.bg_color = PANEL_HI.lerp(rare, RARITY_FILL[tier])
			_panels[i].add_theme_stylebox_override("panel", _glow_box)
			_start_glow(tint)
		else:
			var edge := BAN_EDGE if _ban_mode else (rare.darkened(0.2) if tier > 0 else EDGE_HI)
			_panels[i].add_theme_stylebox_override("panel", _box(PANEL.lerp(rare, RARITY_FILL[tier]), edge, 2, 0))
		_paint_halo(i, tier, 0.0)
		_lift_to(i, LIFT if on else 0.0)
		var ink := LEGEND_NAME if tier == LEGEND else TEXT
		(_panels[i].find_child("Nome", true, false) as Label).add_theme_color_override("font_color", Color.WHITE if on else ink)
		(_panels[i].find_child("Tecla", true, false) as Label).add_theme_color_override("font_color", GOLD if on else MUTED)
	_paint_sheet(_views[_focus])


# ---------------------------------------------------------------- animação

## Entrada: fundo e faixa acendem, a coluna desce IN_SLIDE px e as cartas sobem uma a uma.
func _play_in() -> void:
	_kill(_anim)
	_closing = false
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.modulate.a = 0.0
	_slider.position.y = -IN_SLIDE
	_anim = create_tween().set_parallel(true)
	_anim.tween_property(_root, "modulate:a", 1.0, IN_FADE)
	_anim.tween_property(_slider, "position:y", 0.0, IN_FADE * 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_deal_in(IN_FADE * 0.5)


## As cartas à vista sobem e aparecem uma a uma, a partir de `start` s.
func _deal_in(start: float) -> void:
	_kill(_deal)
	if _views.is_empty():
		return
	_deal = create_tween().set_parallel(true)
	for i in _views.size():
		var card := _panels[i]
		card.pivot_offset = Vector2(_card_w, CARD_H) * 0.5
		card.scale = Vector2(0.9, 0.9)
		card.modulate.a = 0.0
		var delay := start + IN_STAGGER * float(i)
		_deal.tween_property(card, "scale", Vector2.ONE, IN_CARD).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_deal.tween_property(card, "modulate:a", 1.0, IN_CARD * 0.7).set_delay(delay)
		_halos[i].modulate.a = 0.0
		_deal.tween_property(_halos[i], "modulate:a", 1.0, IN_CARD).set_delay(delay + IN_CARD * 0.5)


## Saída: a carta escolhida pulsa e as outras apagam junto com o fundo; depois esconde.
func _play_out() -> void:
	_kill(_anim)
	_kill(_deal)
	_kill(_glow)
	_kill(_legend_fx)
	for halo in _halos:
		halo.visible = false
	_closing = true
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anim = create_tween().set_parallel(true)
	for i in _views.size():
		var card := _panels[i]
		card.pivot_offset = Vector2(_card_w, CARD_H) * 0.5
		if i == _picked:
			_anim.tween_property(card, "scale", Vector2(1.08, 1.08), OUT_TIME * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			_anim.tween_property(card, "modulate:a", 0.0, OUT_TIME * 0.5)
	_anim.tween_property(_root, "modulate:a", 0.0, OUT_TIME * 0.6).set_delay(OUT_TIME * 0.4)
	_anim.chain().tween_callback(_hide_now)


func _hide_now() -> void:
	_kill(_anim)
	_kill(_deal)
	_kill(_glow)
	_kill(_legend_fx)
	visible = false
	_closing = false
	_picked = -1
	_root.modulate.a = 1.0
	_slider.position.y = 0.0
	for card in _panels:
		card.scale = Vector2.ONE
		card.modulate.a = 1.0
	for halo in _halos:
		halo.modulate.a = 1.0


## Borda da carta em foco pulsando entre a cor do tipo e um tom mais claro.
func _start_glow(tint: Color) -> void:
	_kill(_glow)
	_glow_box.border_color = tint
	_glow = create_tween().set_loops()
	_glow.tween_property(_glow_box, "border_color", tint.lightened(0.45), GLOW_TIME).set_trans(Tween.TRANS_SINE)
	_glow.tween_property(_glow_box, "border_color", tint, GLOW_TIME).set_trans(Tween.TRANS_SINE)


## Brilho dos Lendários à vista (css tier-glow / tier-shine / tier-spark): um tween em laço, como o brilho do foco
## (a tela fica aberta com a árvore pausada e processa sempre). Sem Lendário, nada roda.
func _start_legend() -> void:
	_kill(_legend_fx)
	var any := false
	for v in _views:
		any = any or int(v.get("tier", 0)) == LEGEND
	if not any:
		return
	_legend_fx = create_tween().set_loops()
	_legend_fx.tween_method(_legend_phase, 0.0, 1.0, LEGEND_CYCLE)


## Uma volta do brilho em `t` (0..1): o reflexo atravessa a carta no começo, o halo respira e as faíscas piscam cada
## uma na sua vez.
func _legend_phase(t: float) -> void:
	var pulse := 0.5 - 0.5 * cos(t * TAU)
	for i in _views.size():
		if int(_views[i].get("tier", 0)) != LEGEND:
			continue
		var fx := _panels[i].get_node("Brilho") as Control
		var streak := fx.get_node("Reflexo") as TextureRect
		var run := clampf(t / LEGEND_SHINE, 0.0, 1.0)
		streak.position.x = lerpf(-_card_w * 0.6, _card_w * 1.1, run)
		for k in SPARK_AT.size():
			var phase := fposmod(t - float(k) / float(SPARK_AT.size()), 1.0)
			(fx.get_node("Faisca%d" % k) as ColorRect).modulate.a = maxf(0.0, sin(phase * TAU))
		_paint_halo(i, LEGEND, pulse)


## A carta sobe (ou desce) suave até `target` px de altura, pela margem do suporte.
func _lift_to(i: int, target: float) -> void:
	# Um tween por carta: um anterior ainda rodando (o foco pulou de carta na mesma hora, como ao abrir a troca)
	# deixava a carta erguida sem foco.
	if i < _lift_tweens.size():
		_kill(_lift_tweens[i])
	if absf(_lifts[i] - target) < 0.01:
		_set_lift(target, i)
		return
	var tw := create_tween()
	while _lift_tweens.size() <= i:
		_lift_tweens.append(null)
	_lift_tweens[i] = tw
	tw.tween_method(_set_lift.bind(i), _lifts[i], target, FOCUS_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_lift(v: float, i: int) -> void:
	_lifts[i] = v
	var holder := _panels[i].get_parent() as MarginContainer
	holder.add_theme_constant_override("margin_top", int(LIFT - v))
	holder.add_theme_constant_override("margin_bottom", int(v))


func _kill(tw: Tween) -> void:
	if tw and tw.is_valid():
		tw.kill()


func _paint_sheet(v: Dictionary) -> void:
	_sheet_title.text = str(v["name"])
	_sheet_meta.text = str(v["meta"])
	_sheet_desc.text = str(v["desc"])
	var change := str(v["change"])
	var parts: PackedStringArray = []
	if change != "":
		parts.append(_lead(change, GOLD))
	var affects: Variant = v.get("affects", null)
	if affects is Array:
		var names: PackedStringArray = []
		for item in affects:
			names.append(str((item as Dictionary).get("name", "")))
		var who := ", ".join(names) if not names.is_empty() else "nenhum golpe seu agora"
		parts.append(_lead("Vale para: " + who, AFFECT_TINT))
	_sheet_change.text = "\n".join(parts)
	_sheet_change.visible = not parts.is_empty()
	_paint_tier_block(v)
	# Cada efeito vem como "Nome: detalhe" (MoveSheet.effects): o nome em negrito na cor do tipo.
	var fx: Array = v.get("fx", [])
	var tint: Color = v["tint"]
	var lines: PackedStringArray = []
	for line in fx:
		lines.append("[color=#%s]•[/color] %s" % [MUTED.to_html(false), _lead(str(line), tint.lightened(0.25))])
	_sheet_fx.text = "\n".join(lines)
	_sheet_fx.visible = not fx.is_empty()
	_sheet_fx_head.visible = not fx.is_empty()
	var evo := str(v.get("evo", ""))
	_sheet_evo.text = "[b][color=#%s]EVOLUÇÃO[/color][/b] %s" % [GOLD.to_html(false), _esc(evo)] if evo != "" else ""
	_sheet_evo.visible = evo != ""
	var rows: Array = _fit_rows(v.get("rows", []))
	for k in _sheet_rows.size():
		var row := _sheet_rows[k]
		row.visible = k < rows.size()
		if k >= rows.size():
			continue
		var r: Dictionary = rows[k]
		(row.get_node("Rotulo") as Label).text = str(r["label"])
		var changed := str(r["cur"]) != ""
		(row.get_node("Atual") as Label).text = str(r["cur"])
		(row.get_node("Atual") as Label).visible = changed
		(row.get_node("Seta") as Label).visible = changed
		var next := row.get_node("Proximo") as Label
		next.text = str(r["next"])
		var dir := int(r["dir"])
		var rare := bool(r.get("rare", false))
		next.add_theme_color_override("font_color", GREEN if dir > 0 or rare else (RED if dir < 0 else TEXT))
		var arrow_tint: Color = CardRarity.info(int(v.get("tier", 0)))["color"] if rare else MUTED
		(row.get_node("Seta") as Label).add_theme_color_override("font_color", arrow_tint)


## Bloco da raridade na ficha (run-ui.js tierBlockHtml): "Raridade: nome · todos os números base e de melhoria ×X" e cada
## número que ela muda, sem raridade → com raridade. Só para raridade acima de Comum.
func _paint_tier_block(v: Dictionary) -> void:
	var tier := int(v.get("tier", 0))
	_sheet_tier.visible = tier > 0
	if tier == 0:
		_sheet_tier_text.text = ""
		return
	var r := CardRarity.info(tier)
	var color: Color = r["color"]
	_tier_box.border_color = color
	_tier_box.bg_color = Color(color, 0.08)
	var head := "[b]Raridade:[/b] [b][color=#%s]%s[/color][/b] · todos os números base e de melhoria %s" % [
		color.to_html(false), str(r["name"]), CardRarity.mult_text(tier)]
	if bool(v.get("tier_merged", false)):
		head += " [color=#%s](à direita: sem » com)[/color]" % MUTED.to_html(false)
	var cells: PackedStringArray = []
	for row: Array in v.get("tier_rows", []):
		cells.append("%s [color=#%s]%s[/color] → [b][color=#%s]%s[/color][/b]" % [_esc(str(row[0])), MUTED.to_html(false),
			_esc(str(row[1])), GREEN.to_html(false), _esc(str(row[2]))])
	_sheet_tier_text.text = head + (" — " + " · ".join(cells) if not cells.is_empty() else "")


## Ficha em texto (título, bloco da raridade), para os checks.
func sheet_texts() -> Dictionary:
	return {"title": _sheet_title.text, "tier": _sheet_tier_text.get_parsed_text() if _sheet_tier.visible else ""}


## O que a carta `i` à vista mostra da raridade: o texto do selo ("" sem selo), se tem halo e se o brilho do Lendário
## está ligado (para os checks).
func card_rarity(i: int) -> Dictionary:
	var card := _panels[i]
	var chip := card.find_child("Raridade", true, false) as Label
	return {"chip": chip.text.strip_edges() if chip.visible else "", "halo": _halos[i].visible,
		"legend": (card.find_child("Brilho", true, false) as Control).visible,
		"line": (card.find_child("Linha", true, false) as Label).text}


## Até SHEET_ROWS linhas; se passar, as que mudam (com "atual") ficam e as fixas saem do fim, na ordem original.
func _fit_rows(rows: Array) -> Array:
	if rows.size() <= SHEET_ROWS:
		return rows
	var spare := SHEET_ROWS
	for r: Dictionary in rows:
		if str(r["cur"]) != "":
			spare -= 1
	var out: Array = []
	for r: Dictionary in rows:
		if str(r["cur"]) != "":
			out.append(r)
		elif spare > 0:
			out.append(r)
			spare -= 1
	return out.slice(0, SHEET_ROWS)


## "Rótulo: resto" com o rótulo em negrito e colorido; sem ":", o texto todo normal.
func _lead(text: String, color: Color) -> String:
	return UiStyle.lead(text, color)


func _esc(text: String) -> String:
	return UiStyle.esc(text)


func _rich() -> RichTextLabel:
	return UiStyle.rich(11)


func _label(text: String, font: Font, size: int, color: Color, wrap := false) -> Label:
	return UiStyle.label(text, font, size, color, wrap)


func _box(fill: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	return UiStyle.box(fill, border, width, radius)
