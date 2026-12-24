extends CanvasLayer

## Fim da run: vitória ou derrota (plano hud-fim-de-run). Continua clicável com a árvore pausada.
## Cabeçalho (dificuldade e tempo, título, faixa), quatro números (tempo, nível, derrotados, chefes),
## golpes da run, recompensas (moedas com parcelas, recorde, ticket, teto) e dois botões: Jogar de
## novo (mesmo Pokémon e dificuldade) e Acampamento (título). Teclado, mouse e controle (ações ui_*);
## nos primeiros GUARD s nada é escolhido, porque a tela abre no meio do combate.
## Montada em código, como level_ui.gd; nós criados uma vez, só preenchidos ao abrir.
## Companheiros capturados (plano companheiros-captura, T6): com `payout["allies"]`, uma seção DENTRO da coluna, entre
## as recompensas e os botões, com um cartão por captura (retrato animado da forma inicial, nome, vínculo, traits,
## estado): primeiro todas as novas, dois por linha e da mesma altura; depois os repetidos, um por linha, cada um
## largo com o cartão de IV (IvCard) dentro e os botões Manter o novo IV / Manter o meu. A coluna inteira (do título aos botões) rola quando passa da tela: roda do
## mouse em qualquer ponto, arrastar a barra, ↑↓ (seguem o foco; sem botão para onde ir, rolam) e PgUp/PgDn; um aviso
## embaixo diz que há mais. ↑↓ passa da linha de botões de um cartão para outro e para os botões de baixo; ←→ troca
## dentro da linha. Ao abrir, a HUD da partida some (RunDirector.hide_for_end). Cores e tempos em data/allies.json
## ("end"; vínculo e traits em "hud").

const GUARD := 0.8 ## s sem escolha depois de abrir
## Animação de entrada (tudo com o jogo pausado; o CanvasLayer roda sempre).
const IN_FADE := 0.25 ## fundo
const TITLE_TIME := 0.35 ## o título cai de 140% e assenta
const PANEL_STAGGER := 0.06 ## atraso entre os quadros de número
const COIN_TIME := 0.8 ## moedas contando
const DESAT := 0.65 ## quanto a cena perde de cor na derrota
const WIDTH := 660.0
const GRID_GAP := 8.0 ## vão entre os cartões de captura
const SECTION_PAD := 10 ## margem interna da seção dos capturados
const LIST_W := WIDTH - SECTION_PAD * 2.0 ## largura útil da seção (o cartão do repetido ocupa toda)
const CARD_W := (LIST_W - GRID_GAP) * 0.5 ## cartão de captura nova (dois por linha)
const BAR_W := 10.0 ## barra de rolagem
const BAR_GAP := 14.0 ## vão entre a coluna e a barra
const PORTRAIT := 60.0
const DOT := 9.0 ## pontinho de trait
const LEGEND_TINT := Color("ffcb3d") ## lendário capturado (plano 2026-12-09-captura-de-lendarios; cor de data/allies.json cine.legend_color)
const DMG_ROWS := 6 ## linhas de dano por golpe (as maiores); o resto entra em "Outros"
## Cor da barra dos danos que não são golpe (estados e itens).
const DOT_TYPE := {"Queimadura": "fire", "Veneno": "poison", "Drenado": "grass", "Bomba": "normal"}
const MODE_NAME := {"easy": "Fácil", "normal": "Normal", "hard": "Difícil"}
## Tema de cada resultado: [fundo, painel, borda, texto apagado, destaque].
const WIN_LOOK := [Color(0.016, 0.04, 0.024, 0.78), Color("101c14"), Color("2e4a36"), Color("9fb59a"), Color("ffe27a")]
const LOSE_LOOK := [Color(0.03, 0.025, 0.05, 0.82), Color("14121a"), Color("3a3346"), Color("9a8fa8"), Color("ff7a6b")]

var _title: Label
var _kicker: Label
var _bar: ColorRect
var _dim: ColorRect
var _root: Control
var _slider: Control ## suporte livre da coluna (contêineres não deixam animar posição)
var _desat: ColorRect ## cena sem cor atrás, só na derrota
var _sparks: CPUParticles2D ## faíscas douradas da vitória
var _anim: Tween
var _coin_target := 0
var _stat_panels: Array[PanelContainer] = []
var _stat_values: Array[Label] = []
var _stat_names: Array[Label] = []
var _moves_head: Label
var _moves_box: VBoxContainer
var _reward_panel: PanelContainer
var _tcg_chest: TcgVictoryChest
var _coins: Label
var _total: Label
var _parts: Label
var _badges: HFlowContainer ## quebra a linha quando os selos não cabem (recorde, ticket, teto, maestria)
var _buttons: Array[Button] = []
var _focus := 0
var _opened_ms := 0
var _won := false
var _reward_lines: Array[String] = []
var _chosen := -1 ## última escolha aceita (0 jogar de novo, 1 acampamento), para os checks
var _look: Array = WIN_LOOK
# Rolagem do resumo inteiro.
var _scroll: ScrollContainer
var _column: VBoxContainer
var _edge := 20.0 ## margem em cima e embaixo da coluna
var _scroll_step := 64.0
var _more: PanelContainer ## aviso "role para baixo", fixo no pé da tela
var _fade: TextureRect ## sombra no pé da tela atrás do aviso (o resumo continua embaixo)
var _fade_grad: Gradient
var _more_text: Label
var _more_kind := -1 ## 0 = capturados abaixo, 1 = botões abaixo
var _more_t := 0.0
var _bob := 1.1
# Companheiros capturados (T6).
var _allies_panel: PanelContainer
## Megaevolução (plano 2026-12-08-megaevolucao, M4): se megaevoluiu (e os derrotados na forma) e as megapedras achadas.
var _mega_panel: PanelContainer
var _mega_head: Label
var _mega_line: Label
var _mega_list: VBoxContainer
var _mega_lines: Array[String] = []
## Maestria (plano maestria): abates da run na linha do Pokémon, níveis do tipo e medalhas (payout["mastery"]).
var _mastery_panel: PanelContainer
var _mastery_head: Label
var _mastery_sub: Label
var _mastery_list: VBoxContainer
var _mastery_lines: Array[String] = []
var _allies_head: Label
var _allies_hint: Label
var _allies_list: VBoxContainer
var _iv_cards: Array[IvCard] = [] ## por entrada: o cartão de IV dentro do cartão (null se não é repetido)
var _card_styles: Array[StyleBoxFlat] = [] ## por entrada: a caixa do cartão (a borda acende no repetido em foco)
var _card_edges: Array[Color] = [] ## por entrada: a cor da borda apagada
var _entries: Array = [] ## as entradas de AllyTeam.settle (os mesmos dicionários: keep_iv grava nelas)
var _cards: Array[Control] = [] ## um por entrada
var _order: Array[int] = [] ## entradas na ordem da tela: novas primeiro, repetidos depois
var _pair_row: Array[Control] = [] ## por entrada: a linha dos dois botões (null se não é repetido)
var _result: Array[Label] = [] ## por entrada: "IV novo mantido" / "IV antigo mantido" (null se não é repetido)
var _cbtn: Array[Button] = [] ## botões dos cartões, aos pares: [novo, meu] de cada repetido
var _cbtn_entry := PackedInt32Array() ## entrada de cada botão
var _sprites: Array[PmdSprite] = []
var _iv_entry := -1 ## repetido em destaque (foco ou mouse)
var _end_cfg: Dictionary = {}
var _bond_colors: Array[Color] = []
var _trait_colors: Array[Color] = []
static var _books: Dictionary = {} ## data/sprites_meta.json, lido uma vez


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	visible = false
	_build()


# ---------------------------------------------------------------- montagem (uma vez)

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)
	_root = root
	_desat = ColorRect.new()
	_desat.set_anchors_preset(Control.PRESET_FULL_RECT)
	_desat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ui_desaturate.gdshader")
	_desat.material = mat
	_desat.visible = false
	root.add_child(_desat)
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_dim)
	_end_cfg = AllyRoll.data().get("end", {})
	_edge = float(_end_cfg.get("scroll_edge", 20.0))
	_scroll_step = float(_end_cfg.get("scroll_step", 64.0))
	_bob = maxf(0.1, float(_end_cfg.get("hint_bob", 1.1)))
	_slider = Control.new()
	_slider.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_slider)
	# Uma rolagem só para o resumo inteiro, da largura da coluna mais a barra (a barra fica colada à coluna).
	# A vaga da barra fica reservada mesmo sem rolagem (RESERVE) e a margem esquerda a compensa: a coluna fica
	# sempre no centro da tela, com ou sem barra. Conteúdo menor que a tela fica centrado, como antes do T6.
	_scroll = ScrollContainer.new()
	_scroll.name = "Rolagem"
	var half := WIDTH * 0.5 + BAR_GAP + BAR_W
	_scroll.anchor_left = 0.5
	_scroll.anchor_right = 0.5
	_scroll.anchor_top = 0.0
	_scroll.anchor_bottom = 1.0
	_scroll.offset_left = -half
	_scroll.offset_right = half
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	_scroll.follow_focus = false
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_scroll.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_slider.add_child(_scroll)
	_scroll.get_v_scroll_bar().custom_minimum_size = Vector2(BAR_W, 0)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(center)
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", int(BAR_GAP + BAR_W))
	pad.add_theme_constant_override("margin_right", int(BAR_GAP))
	pad.add_theme_constant_override("margin_top", int(_edge))
	pad.add_theme_constant_override("margin_bottom", int(_edge))
	center.add_child(pad)
	var column := VBoxContainer.new()
	column.name = "Coluna"
	column.custom_minimum_size = Vector2(WIDTH, 0)
	column.add_theme_constant_override("separation", 12)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(column)
	_column = column
	_sparks = _make_sparks()
	root.add_child(_sparks)
	_build_more(root)
	# Cabeçalho.
	_kicker = UiStyle.label("", UiStyle.bold, 12, UiStyle.MUTED)
	_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_kicker)
	_title = UiStyle.label("", UiStyle.bold, 36, UiStyle.GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_outline_color", UiStyle.SHADE)
	_title.add_theme_constant_override("outline_size", 8)
	column.add_child(_title)
	_bar = ColorRect.new()
	_bar.custom_minimum_size = Vector2(180, 4)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_bar)
	# Quatro números.
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 10)
	column.add_child(stats)
	for name_ in ["Tempo", "Nível", "Derrotados", "Chefes"]:
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats.add_child(panel)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		panel.add_child(box)
		var n := UiStyle.label(name_, UiStyle.regular, 11, UiStyle.MUTED)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(n)
		var v := UiStyle.label("", UiStyle.bold, 22, UiStyle.TEXT)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(v)
		_stat_panels.append(panel)
		_stat_names.append(n)
		_stat_values.append(v)
	# Dano por golpe (DamageMeter): o resumo da build.
	_moves_head = UiStyle.label("Dano por golpe", UiStyle.bold, 11, UiStyle.MUTED)
	column.add_child(_moves_head)
	_moves_box = VBoxContainer.new()
	_moves_box.add_theme_constant_override("separation", 4)
	column.add_child(_moves_box)
	# Recompensas.
	_reward_panel = PanelContainer.new()
	column.add_child(_reward_panel)
	var rbox := VBoxContainer.new()
	rbox.add_theme_constant_override("separation", 4)
	_reward_panel.add_child(rbox)
	var top := HBoxContainer.new()
	rbox.add_child(top)
	_coins = UiStyle.label("", UiStyle.bold, 16, UiStyle.GOLD)
	_coins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_coins)
	_total = UiStyle.label("", UiStyle.regular, 11, UiStyle.MUTED)
	_total.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_total)
	_parts = UiStyle.label("", UiStyle.regular, 11, UiStyle.MUTED, true)
	rbox.add_child(_parts)
	_badges = HFlowContainer.new()
	_badges.add_theme_constant_override("h_separation", 6)
	_badges.add_theme_constant_override("v_separation", 4)
	rbox.add_child(_badges)
	# Baú de Vitória TCG (plano 2026-12-09-album-tcg): só aparece na vitória.
	_tcg_chest = TcgVictoryChest.new()
	_tcg_chest.name = "BauVitoriaTCG"
	column.add_child(_tcg_chest)
	# Maestria do Pokémon jogado (entre as recompensas e a megaevolução).
	_build_mastery()
	# Megaevolução e megapedras (entre as recompensas e os capturados).
	_build_mega()
	# Companheiros capturados (entre as recompensas e os botões).
	_build_allies()
	# Botões.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	for i in 2:
		var b := Button.new()
		b.name = "Jogar" if i == 0 else "Acampamento"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 40)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", UiStyle.bold)
		b.add_theme_font_size_override("font_size", 13)
		b.mouse_entered.connect(_set_focus.bind(i))
		b.pressed.connect(_press.bind(i))
		row.add_child(b)
		_buttons.append(b)


# ---------------------------------------------------------------- abrir

## `payout`: o resumo de SaveGame.record_run (moedas, parcelas, recorde, ticket; `cap` quando a
## vitória sobe o teto). Vazio = sem pagamento.
func show_result(victory: bool, clock: String, rank: int, kills: int, payout: Dictionary = {}) -> void:
	_won = victory
	_look = WIN_LOOK if victory else LOSE_LOOK
	var accent: Color = _look[4]
	var mode := _mode_name()
	_kicker.text = ("%s · %s" % [mode, clock]) if victory else ("%s · caiu aos %s" % [mode, clock])
	_kicker.add_theme_color_override("font_color", _look[3])
	# Sem "…": na Silkscreen a reticência sai como um traço embaixo.
	_title.text = "Vitória!" if victory else "Você caiu"
	_title.add_theme_color_override("font_color", accent)
	_bar.color = accent
	_dim.color = _look[0]
	var run := get_tree().get_first_node_in_group("run")
	# Só o resumo fica na tela: a HUD da partida, o painel DEV, avisos e marcadores em campo somem.
	if run and run.has_method("hide_for_end"):
		run.call("hide_for_end")
	var bosses := int(run.get("bosses")) if run and run.get("bosses") != null else 0
	var values: Array[String] = [clock, str(rank), UiStyle.thousands(kills), str(bosses)]
	for i in _stat_panels.size():
		_stat_panels[i].add_theme_stylebox_override("panel", _pad(UiStyle.box(_look[1], _look[2], 2, 0), 8))
		_stat_names[i].add_theme_color_override("font_color", _look[3])
		_stat_values[i].text = values[i]
	_paint_damage()
	_paint_rewards(payout)
	if _tcg_chest != null:
		if victory and payout.has("tcg_chest"):
			_tcg_chest.setup(payout.get("tcg_chest", {}) as Dictionary)
		else:
			_tcg_chest.setup({})
	_paint_mastery(payout.get("mastery", {}) as Dictionary)
	_paint_mega()
	_paint_allies(payout.get("allies", []) as Array if payout.has("allies") else [])
	_paint_bar()
	_scroll.scroll_vertical = 0
	_more_kind = -1
	_more.visible = false
	_fade.visible = false
	_buttons[0].text = "[Enter] %s" % ("Jogar de novo" if victory else "Tentar de novo")
	_buttons[1].text = "[Esc] Acampamento"
	_set_focus(0)
	_opened_ms = Time.get_ticks_msec()
	visible = true
	_play_in(int(payout.get("coins", 0)))


## Uma linha por golpe ou estado que causou dano na run (DamageMeter), do maior para o menor:
## emblema e nível quando é um golpe que o jogador tem; barra proporcional ao maior; total e %. Golpes
## da bolsa que não causaram dano entram no fim, com zero.
func _paint_damage() -> void:
	for child in _moves_box.get_children():
		_moves_box.remove_child(child) # fora já, para a altura da coluna (faíscas, rolagem) não contar as linhas velhas
		child.queue_free()
	_moves_head.add_theme_color_override("font_color", _look[3])
	var player := get_tree().get_first_node_in_group("player")
	var bag: Node = player.get_node_or_null("MoveBag") if player else null
	var owned: Array = bag.get("moves") if bag and bag.get("moves") is Array else []
	var by_name := {}
	for item in owned:
		by_name[str((item as Dictionary).get("name", ""))] = item
	var order: Array[int] = []
	for k in DamageMeter.names.size():
		order.append(k)
	order.sort_custom(func(x: int, y: int) -> bool: return DamageMeter.totals[x] > DamageMeter.totals[y])
	var sum := DamageMeter.total()
	var top := DamageMeter.totals[order[0]] if not order.is_empty() else 0.0
	var shown := 0
	var rest := 0.0
	for k in order:
		if shown >= DMG_ROWS:
			rest += DamageMeter.totals[k]
			continue
		var nome := DamageMeter.names[k]
		_damage_row(nome, by_name.get(nome, {}), DamageMeter.totals[k], top, sum)
		by_name.erase(nome)
		shown += 1
	if rest > 0.0:
		_damage_row("Outros", {}, rest, top, sum)
	for nome in by_name:
		_damage_row(str(nome), by_name[nome], 0.0, top, sum)
	if _moves_box.get_child_count() == 0:
		_moves_box.add_child(UiStyle.label("Nenhum dano registrado.", UiStyle.regular, 11, _look[3]))


func _damage_row(nome: String, move: Dictionary, amount: float, top: float, sum: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var type_id := str(move.get("type", DOT_TYPE.get(nome, "")))
	var tint: Color = UiIcons.type_color(type_id) if type_id != "" else _look[3]
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(24, 24)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	if not move.is_empty():
		icon.texture = UiIcons.emblem(type_id, str(move.get("kind", "")))
	row.add_child(icon)
	var label := nome
	if not move.is_empty():
		label += "  Nv %d" % int(move.get("lvl", 1))
	var name_ := UiStyle.label(label, UiStyle.bold, 11, UiStyle.TEXT if amount > 0.0 else _look[3])
	name_.custom_minimum_size = Vector2(210, 0)
	name_.clip_text = true
	name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_)
	# Barra: cheia na proporção do maior dano.
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size = Vector2(0, 8)
	var frac := clampf(amount / top, 0.0, 1.0) if top > 0.0 else 0.0
	var fill := ColorRect.new()
	fill.color = tint
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fill.size_flags_stretch_ratio = maxf(frac, 0.0001)
	fill.custom_minimum_size = Vector2(0, 8)
	var empty := ColorRect.new()
	empty.color = Color(_look[2]).darkened(0.3)
	empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty.size_flags_stretch_ratio = maxf(1.0 - frac, 0.0001)
	empty.custom_minimum_size = Vector2(0, 8)
	bar.add_child(fill)
	bar.add_child(empty)
	row.add_child(bar)
	var pct := roundi(amount / sum * 100.0) if sum > 0.0 else 0
	var value := UiStyle.label("%s · %d%%" % [UiStyle.thousands(roundi(amount)), pct], UiStyle.regular, 11, _look[3])
	value.custom_minimum_size = Vector2(110, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(value)
	_moves_box.add_child(row)


## Linhas do dano por golpe (nome e total), para os checks.
func damage_rows() -> Array[String]:
	var out: Array[String] = []
	for row in _moves_box.get_children():
		if row.is_queued_for_deletion() or row.get_child_count() < 4:
			continue
		out.append("%s|%s" % [(row.get_child(1) as Label).text, (row.get_child(3) as Label).text])
	return out


func _paint_rewards(payout: Dictionary) -> void:
	_reward_panel.add_theme_stylebox_override("panel", _pad(UiStyle.box(Color(_look[1]).lerp(Color("2a2410"), 0.5), Color("6b5a14"), 2, 0), 10))
	for child in _badges.get_children():
		child.queue_free()
	_reward_lines.clear()
	if payout.is_empty():
		_reward_panel.visible = false
		return
	_reward_panel.visible = true
	var coins := int(payout.get("coins", 0))
	_coins.text = "+%s moedas" % UiStyle.thousands(coins)
	_coin_target = coins
	_total.text = "total %s" % UiStyle.thousands(int(payout.get("total_coins", 0)))
	_reward_lines.append("+%d moedas (total %d)" % [coins, int(payout.get("total_coins", 0))])
	var parts: Dictionary = payout.get("parts", {})
	var bits: Array[String] = []
	for spec: Array in [["time", "tempo"], ["kills", "derrotados"], ["bosses", "chefes"], ["start", "arranque"]]:
		var n := int(parts.get(spec[0], 0))
		if n > 0 or spec[0] == "time":
			bits.append("%s %d" % [spec[1], n])
	_parts.text = " · ".join(bits)
	_parts.add_theme_color_override("font_color", _look[3])
	if bool(payout.get("record", false)):
		_badge("Novo recorde de tempo")
	var tickets := int(payout.get("ticket", 0))
	if tickets > 0:
		_badge("+%d ticket%s" % [tickets, "s" if tickets > 1 else ""])
	# Ticket ×10 da vitória no Difícil (data/difficulty.json reward.win_ticket10; plano dificuldades).
	if int(payout.get("mode_t10", 0)) > 0:
		_badge("+%d ticket ×10 do %s" % [int(payout["mode_t10"]), _mode_name()])
	if payout.has("cap"):
		_badge("Teto de melhorias da linha: %d" % int(payout["cap"]))
	# Itens-chave achados na run (KeyItems): valem mesmo na derrota.
	for id: String in payout.get("key_items", []):
		_badge("Item-chave encontrado: %s" % KeyItems.of(id).name, UiIcons.key_icon(id))
	# Local do mapa regional vencido (Regions.record_win; plano kanto, K1).
	var site: Dictionary = payout.get("site", {})
	if not site.is_empty():
		if bool(site["first"]):
			_badge("Local vencido: %s" % str(site["name"]))
		elif bool(site["best_up"]):
			_badge("%s: nova melhor dificuldade" % str(site["name"]))
		if str(site["badge"]) != "":
			# Insígnia nova (plano kanto, K3): o desenho dela e o bônus de tipo que passa a valer.
			var b_type := str(site.get("badge_type", ""))
			var bonus := str(site.get("badge_bonus", ""))
			_badge(str(site["badge"]) + (" · " + bonus if bonus != "" else ""), UiIcons.badge(b_type) if b_type != "" else null)
		# Marco de insígnias atingido agora (plano kanto, K4): "Segundo Fôlego desbloqueado".
		for set_name in site.get("sets_new", []):
			_badge("%s desbloqueado" % str(set_name))
		# Final da região (plano kanto, K7): o selo de campeão, a mecânica liberada e o aviso da região seguinte.
		if str(site.get("champion", "")) != "":
			_badge(str(site["champion"]), UiIcons.champion_seal())
		if str(site.get("done_text", "")) != "":
			_badge(str(site["done_text"]))
		if str(site.get("next_text", "")) != "":
			_badge(str(site["next_text"]))
		# Recompensa única do local (plano kanto, K2): só na vitória que a entregou.
		if str(site.get("tm", "")) != "":
			_badge("MT %s na Mochila" % str(site["tm_name"]))
		if int(site.get("coins", 0)) > 0:
			_badge("+%d moedas do local" % int(site["coins"]))
		if int(site.get("ticket10", 0)) > 0:
			_badge("+%d ticket ×10 do local" % int(site["ticket10"]))
		for key: String in ["skin", "hard_skin"]:
			if str(site.get(key, "")) != "":
				var look_dex := int(site[key + "_dex"])
				_badge("Visual %s: %s" % [Skins.display_name(str(site[key])), str(Stats.mon_of(look_dex).get("name", ""))], null,
					_look_niche(look_dex, str(site[key])))
		if payout.has("capture_locked"):
			_badge("A captura de %s se libera na Caverna Cerúlea" % str(payout["capture_locked"]))
		if not (site.get("keys", []) as Array).is_empty() and bool(site.get("world_hint", false)):
			_badge("Novo boato no mapa-múndi")
		if bool(site.get("rumor", false)):
			_badge("Novo boato no mapa de Kanto")
		# Vitória numa dificuldade que não entrega o prêmio do local (Fácil): ele fica guardado (plano dificuldades).
		if bool(site.get("gift_held", false)):
			_badge("Prêmio do local guardado: vença no %s" % gift_modes_text())


# ---------------------------------------------------------------- animação

## Entrada: o fundo escurece (e, na derrota, a cena perde cor), a coluna desce, o título cai de 140%
## e assenta, os quadros de número aparecem um a um, as moedas sobem contando e os selos acendem
## depois. Na vitória, faíscas douradas saem de trás do título.
func _play_in(coins: int) -> void:
	if _anim and _anim.is_valid():
		_anim.kill()
	_root.modulate.a = 0.0
	_slider.position.y = -14.0
	_desat.visible = not _won
	(_desat.material as ShaderMaterial).set_shader_parameter("amount", 0.0)
	var col_w := _column.custom_minimum_size.x
	_title.pivot_offset = Vector2(col_w * 0.5, 22.0)
	_title.scale = Vector2(1.4, 1.4)
	_title.modulate.a = 0.0
	_anim = create_tween().set_parallel(true)
	_anim.tween_property(_root, "modulate:a", 1.0, IN_FADE)
	_anim.tween_property(_slider, "position:y", 0.0, IN_FADE * 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not _won:
		_anim.tween_method(_set_desat, 0.0, DESAT, IN_FADE * 2.0)
	_anim.tween_property(_title, "scale", Vector2.ONE, TITLE_TIME).set_delay(IN_FADE * 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anim.tween_property(_title, "modulate:a", 1.0, TITLE_TIME * 0.5).set_delay(IN_FADE * 0.5)
	for i in _stat_panels.size():
		var panel := _stat_panels[i]
		panel.modulate.a = 0.0
		_anim.tween_property(panel, "modulate:a", 1.0, 0.15).set_delay(IN_FADE + TITLE_TIME * 0.5 + PANEL_STAGGER * float(i))
	var after := IN_FADE + TITLE_TIME * 0.5 + PANEL_STAGGER * float(_stat_panels.size())
	_badges.modulate.a = 0.0
	if coins > 0:
		_set_coins(0.0)
		_anim.tween_method(_set_coins, 0.0, float(coins), COIN_TIME).set_delay(after).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim.tween_property(_badges, "modulate:a", 1.0, 0.2).set_delay(after + COIN_TIME * 0.8)
	if _mastery_panel.visible:
		_mastery_panel.modulate.a = 0.0
		_anim.tween_property(_mastery_panel, "modulate:a", 1.0, 0.25).set_delay(after + COIN_TIME * 0.5)
	if _allies_panel.visible:
		var pd := float(_end_cfg.get("panel_delay", 0.35))
		var cin := float(_end_cfg.get("card_in", 0.2))
		var stagger := float(_end_cfg.get("card_stagger", 0.07))
		var fill := float(_end_cfg.get("iv_fill", 0.35))
		_allies_panel.modulate.a = 0.0
		_anim.tween_property(_allies_panel, "modulate:a", 1.0, cin).set_delay(pd)
		for i in _order.size():
			var k := _order[i]
			var at := pd + cin * 0.5 + stagger * float(i)
			_cards[k].modulate.a = 0.0
			_anim.tween_property(_cards[k], "modulate:a", 1.0, cin).set_delay(at)
			if _iv_cards[k] != null:
				_anim.tween_property(_iv_cards[k], "progress", 1.0, fill).set_delay(at + cin).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _won:
		# O título fica no topo do conteúdo: centrado quando cabe na tela, na margem de cima quando rola.
		var vp := get_viewport().get_visible_rect().size
		var content_h := _column.get_combined_minimum_size().y + _edge * 2.0
		var top := maxf(0.0, (vp.y - content_h) * 0.5) + _edge
		_sparks.position = Vector2(vp.x * 0.5, top + _kicker.get_combined_minimum_size().y + 30.0)
		_sparks.restart()
		_sparks.emitting = true


func _set_coins(v: float) -> void:
	_coins.text = "+%s moedas" % UiStyle.thousands(roundi(v))


func _set_desat(v: float) -> void:
	(_desat.material as ShaderMaterial).set_shader_parameter("amount", v)


func _make_sparks() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 36
	p.lifetime = 1.4
	p.explosiveness = 0.85
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(150, 10)
	p.direction = Vector2(0, -1)
	p.spread = 70.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 170.0
	p.gravity = Vector2(0, 140)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	var fade := Gradient.new()
	fade.colors = PackedColorArray([UiStyle.GOLD, Color(UiStyle.GOLD, 0.0)])
	p.color_ramp = fade
	return p


## Nome da dificuldade da run (RunConfig.mode), como no cabeçalho.
func _mode_name() -> String:
	var cfg := get_node_or_null("/root/RunConfig")
	return str(MODE_NAME.get(str(cfg.get("mode")) if cfg else "easy", "Fácil"))


## "Normal ou Difícil": as dificuldades cuja vitória entrega o prêmio do local (difficulty.json reward.site_gift).
## Também usado pelo painel do mapa regional.
static func gift_modes_text() -> String:
	var names: Array[String] = []
	for m: String in Difficulty.MODES:
		if Difficulty.of(m).site_gift:
			names.append(str(MODE_NAME[m]))
	return " ou ".join(names)


## Nicho do visual ganho: o Pokémon parado, de frente, já com ele. Escala inteira (o Lapras é grande e sai em 1×).
func _look_niche(dex: int, skin: String) -> Control:
	var tex := HudKit.idle_portrait(dex, false, skin)
	if tex == null:
		return null
	var box := PanelContainer.new()
	var style := UiStyle.box(Color("4a4a2c"), UiStyle.GOLD, 2, 0).duplicate() as StyleBoxFlat
	style.set_content_margin_all(6)
	box.add_theme_stylebox_override("panel", style)
	var pic := TextureRect.new()
	pic.texture = tex
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.custom_minimum_size = Vector2(tex.get_size()) * (2.0 if tex.get_height() <= 28 else 1.0)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(pic)
	return box


## Selo dourado de recompensa. `icon` ou `side` (um quadro pronto) fica à esquerda dele.
func _badge(text: String, icon: Texture2D = null, side: Control = null) -> void:
	_reward_lines.append(text)
	var l := UiStyle.label(" %s " % text, UiStyle.bold, 11, Color("2a1f05"))
	l.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.GOLD, UiStyle.GOLD, 0, 0))
	if icon == null and side == null:
		_badges.add_child(l)
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if side != null:
		row.add_child(side)
		row.add_child(l)
		_badges.add_child(row)
		return
	var pic := TextureRect.new()
	pic.texture = icon
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# O ícone de 12 px (itens-chave) sai em 3×: em 40 os pixels ficavam de tamanhos diferentes.
	pic.custom_minimum_size = Vector2.ONE * (36.0 if icon.get_width() == 12 else 40.0)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(pic)
	row.add_child(l)
	_badges.add_child(row)


## Recompensas em texto (moedas e selos), para os checks.
func reward_text() -> String:
	return "\n".join(_reward_lines)


func is_open() -> bool:
	return visible


func tcg_chest() -> TcgVictoryChest:
	return _tcg_chest


# ---------------------------------------------------------------- entrada

func _guarded() -> bool:
	return Time.get_ticks_msec() - _opened_ms < int(GUARD * 1000.0)


## Roda do mouse em qualquer ponto da tela rola o resumo (por cima de botões e cartões também).
func _input(event: InputEvent) -> void:
	if not visible:
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		var f := mb.factor if mb.factor > 0.0 else 1.0
		scroll_by((-_scroll_step if mb.button_index == MOUSE_BUTTON_WHEEL_UP else _scroll_step) * f)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _tcg_chest != null and _tcg_chest.is_pending_open():
		var k_open := false
		var key := event as InputEventKey
		if key and key.pressed and not key.echo and key.keycode == KEY_F:
			k_open = true
		var pad := event as InputEventJoypadButton
		if pad and pad.pressed and pad.button_index == JOY_BUTTON_Y:
			k_open = true
		if k_open:
			get_viewport().set_input_as_handled()
			if not _guarded():
				_tcg_chest.open_chest()
			return
	var choice := -1
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		if _focus < _buttons.size():
			_set_focus(1 - _focus)
		else:
			_set_focus(_buttons.size() + ((_focus - _buttons.size()) ^ 1))
		_follow_focus()
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		var step := -1 if event.is_action_pressed("ui_up") else 1
		# Sem linha de botões para onde ir, a seta rola o resumo (com só capturas novas, é o jeito de vê-las).
		if _move_row(step):
			_follow_focus()
		else:
			scroll_by(_scroll_step * float(step))
	elif event.is_action_pressed("ui_page_up") or event.is_action_pressed("ui_page_down"):
		var page := _scroll.size.y - _edge * 4.0
		scroll_by(-page if event.is_action_pressed("ui_page_up") else page)
	elif event.is_action_pressed("ui_accept"):
		if _focus >= _buttons.size():
			get_viewport().set_input_as_handled()
			_choose_iv(_focus - _buttons.size(), true)
			return
		choice = _focus
	elif event.is_action_pressed("ui_cancel"):
		choice = 1
	else:
		return
	# Marca a tecla antes de escolher: escolher troca de cena, e depois disso a tela já não tem
	# viewport (visto na partida do T4).
	get_viewport().set_input_as_handled()
	if choice >= 0:
		_press(choice)


func _set_focus(i: int) -> void:
	_focus = clampi(i, 0, _buttons.size() + _cbtn.size() - 1)
	var accent: Color = _look[4]
	_paint_card_buttons()
	for k in _buttons.size():
		var on := k == _focus
		var edge: Color = accent if on else _look[2]
		var fill: Color = Color(_look[1]).lightened(0.06) if on else _look[1]
		for state in ["normal", "hover", "pressed", "focus"]:
			_buttons[k].add_theme_stylebox_override(state, UiStyle.box(fill, edge, 2, 0))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			_buttons[k].add_theme_color_override(state, accent if on else UiStyle.TEXT)


## Rola o resumo `px` (positivo = para baixo), dentro dos limites.
func scroll_by(px: float) -> void:
	var bar := _scroll.get_v_scroll_bar()
	var limit := maxf(0.0, bar.max_value - bar.page)
	_scroll.scroll_vertical = int(clampf(float(_scroll.scroll_vertical) + px, 0.0, limit))


## Quanto falta rolar até o fim (px), para o aviso e os checks.
func scroll_left() -> float:
	var bar := _scroll.get_v_scroll_bar()
	return maxf(0.0, bar.max_value - bar.page - float(_scroll.scroll_vertical))


## Foco mudou pelo teclado: a rolagem vai até ele (os botões de baixo são o fim do resumo). O mouse não rola.
func _follow_focus() -> void:
	if _focus < _buttons.size():
		var bar := _scroll.get_v_scroll_bar()
		_scroll.scroll_vertical = int(maxf(0.0, bar.max_value - bar.page))
		return
	var k := _cbtn_entry[_focus - _buttons.size()]
	if k < _cards.size() and _cards[k].is_inside_tree():
		_reveal(_cards[k])


## Rola o mínimo para `c` caber na tela, com folga em cima e embaixo (o aviso de rolar fica no pé). Conta pela
## posição dentro do conteúdo, que não depende de a rolagem já ter reposicionado os filhos neste quadro.
func _reveal(c: Control) -> void:
	var content := _scroll.get_child(0) as Control
	var y := c.get_global_rect().position.y - content.get_global_rect().position.y
	var h := c.size.y
	var view := _scroll.size.y
	var v := float(_scroll.scroll_vertical)
	var low := _edge * 3.0 ## folga embaixo: o aviso de rolar
	if y + h > v + view - low:
		v = y + h - view + low
	if y < v + _edge:
		v = y - _edge
	var bar := _scroll.get_v_scroll_bar()
	_scroll.scroll_vertical = int(clampf(v, 0.0, maxf(0.0, bar.max_value - bar.page)))


## Barra de rolagem no estilo das caixas do jogo: trilho escuro, pegador na cor do resultado.
func _paint_bar() -> void:
	var bar := _scroll.get_v_scroll_bar()
	var accent: Color = _look[4]
	var track := UiStyle.box(Color(_look[1]).darkened(0.25), _look[2], 1, 0).duplicate() as StyleBoxFlat
	track.content_margin_left = BAR_W * 0.5
	track.content_margin_right = BAR_W * 0.5
	for state in ["scroll", "scroll_focus"]:
		bar.add_theme_stylebox_override(state, track)
	var looks: Array[Color] = [accent.darkened(0.3), accent.darkened(0.1), accent]
	var states: Array[String] = ["grabber", "grabber_highlight", "grabber_pressed"]
	for i in states.size():
		var grab := UiStyle.box(looks[i], accent.lightened(0.2), 1, 0).duplicate() as StyleBoxFlat
		grab.content_margin_top = 14.0
		grab.content_margin_bottom = 14.0
		bar.add_theme_stylebox_override(states[i], grab)


## Aviso fixo no pé da tela enquanto há resumo abaixo: "role para ver os capturados" / "role até os botões".
func _build_more(root: Control) -> void:
	_fade_grad = Gradient.new()
	var tex := GradientTexture2D.new()
	tex.gradient = _fade_grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 64
	_fade = TextureRect.new()
	_fade.name = "SombraRolagem"
	_fade.texture = tex
	_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fade.stretch_mode = TextureRect.STRETCH_SCALE
	_fade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_fade.offset_top = -72.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.visible = false
	root.add_child(_fade)
	_more = PanelContainer.new()
	_more.name = "AvisoRolagem"
	_more.anchor_left = 0.5
	_more.anchor_right = 0.5
	_more.anchor_top = 1.0
	_more.anchor_bottom = 1.0
	_more.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_more.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_more.offset_bottom = -10.0
	_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_more.visible = false
	root.add_child(_more)
	_more_text = UiStyle.label("", UiStyle.bold, 11, UiStyle.TEXT)
	_more_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_more.add_child(_more_text)


## Mostra, troca o texto e balança o aviso; só mexe no texto quando o caso muda.
func _update_more(delta: float) -> void:
	var left := scroll_left()
	var kind := -1
	if left > 8.0:
		var vp_h := get_viewport().get_visible_rect().size.y
		kind = 0 if _allies_panel.visible and _allies_panel.get_global_rect().position.y > vp_h - 60.0 else 1
	if kind != _more_kind:
		_more_kind = kind
		_more.visible = kind >= 0
		_fade.visible = kind >= 0
		if kind >= 0:
			var shade := Color(_look[0]).darkened(0.4)
			_fade_grad.colors = PackedColorArray([Color(shade, 0.0), Color(shade, 0.92)])
			_more_text.text = "↓  role para ver os capturados  ↓" if kind == 0 else "↓  role até os botões  ↓"
			_more_text.add_theme_color_override("font_color", _look[4])
			_more.add_theme_stylebox_override("panel", _pad(UiStyle.box(Color(_look[1], 0.94), _look[4], 2, 0), 8))
	if kind < 0:
		return
	_more_t = fmod(_more_t + delta, _bob)
	_more.position.y = get_viewport().get_visible_rect().size.y - 10.0 - _more.size.y - roundf(2.0 + 2.0 * sin(_more_t / _bob * TAU))


## 0 = jogar de novo (mesmo Pokémon e dificuldade); 1 = acampamento (título).
func _press(i: int) -> void:
	if not visible or _guarded():
		return
	_set_focus(i)
	_chosen = i
	var run := get_tree().get_first_node_in_group("run")
	if run and run.has_method("play_again"):
		run.call("play_again", i == 0)


## Cópia da caixa com margem interna (a de UiStyle.box é compartilhada e não pode mudar).
static func _pad(src: StyleBoxFlat, px: int) -> StyleBoxFlat:
	var b := src.duplicate() as StyleBoxFlat
	b.content_margin_left = px
	b.content_margin_right = px
	b.content_margin_top = px * 0.75
	b.content_margin_bottom = px * 0.75
	return b


# ---------------------------------------------------------------- maestria

const MASTERY_ROW_H := 40.0
const MASTERY_CHIP_W := 96.0
const MASTERY_ROLE_W := 84.0
const MASTERY_LEVEL_W := 112.0
const MASTERY_COUNT_W := 116.0


func _build_mastery() -> void:
	_mastery_panel = PanelContainer.new()
	_mastery_panel.name = "Maestria"
	_mastery_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mastery_panel.visible = false
	_column.add_child(_mastery_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mastery_panel.add_child(box)
	_mastery_head = UiStyle.label("", UiStyle.bold, 13, UiStyle.GOLD)
	box.add_child(_mastery_head)
	_mastery_sub = UiStyle.label("", UiStyle.regular, 11, UiStyle.MUTED)
	box.add_child(_mastery_sub)
	_mastery_list = VBoxContainer.new()
	_mastery_list.add_theme_constant_override("separation", 4)
	_mastery_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_mastery_list)


## Cabeçalho (Pokémon, derrotados da run e o total da linha) e uma linha por tipo da forma inicial: cor e nome do
## tipo, "secundário", nível (a → b quando subiu), as 3 medalhas (as desta run com aro dourado) e a barra até a
## próxima medalha (ou "Maestria máxima"). Os selos de medalha nova e de nível entram junto dos das recompensas.
func _paint_mastery(m: Dictionary) -> void:
	for child in _mastery_list.get_children():
		_mastery_list.remove_child(child)
		child.queue_free()
	_mastery_lines.clear()
	if m.is_empty() or (m.get("rows", []) as Array).is_empty():
		_mastery_panel.visible = false
		return
	_mastery_panel.visible = true
	_mastery_panel.add_theme_stylebox_override("panel", _pad(UiStyle.box(_look[1], _look[2], 2, 0), SECTION_PAD))
	_mastery_head.text = "Maestria · %s" % str(m.get("name", ""))
	_mastery_head.add_theme_color_override("font_color", _look[4])
	_mastery_sub.text = "+%s derrotados nesta run · total %s" % [UiStyle.thousands(int(m.get("kills", 0))), UiStyle.thousands(int(m.get("total", 0)))]
	_mastery_sub.add_theme_color_override("font_color", _look[3])
	_mastery_lines.append(_mastery_head.text)
	_mastery_lines.append(_mastery_sub.text)
	var got: Array = m.get("medals", [])
	for row: Dictionary in (m.get("rows", []) as Array):
		var fresh := 0
		for g: Dictionary in got:
			if str(g.get("type", "")) == str(row.get("type", "")) and bool(g.get("sec", false)) == bool(row.get("sec", false)):
				fresh += 1
		_mastery_list.add_child(_mastery_row(row, fresh))
	# Selos: medalha nova e nível novo do tipo (só com as recompensas na tela, que é onde os selos moram).
	if not _reward_panel.visible:
		return
	if not got.is_empty():
		_badge("Nova medalha!" if got.size() == 1 else "%d novas medalhas!" % got.size())
	for row: Dictionary in (m.get("rows", []) as Array):
		if int(row.get("lv_to", 0)) > int(row.get("lv_from", 0)):
			_badge("Maestria de %s Nv. %d!" % [Mastery.type_name(str(row["type"])), int(row["lv_to"])])


func _mastery_row(row: Dictionary, fresh: int) -> Control:
	var t := str(row.get("type", ""))
	var sec := bool(row.get("sec", false))
	var tint := UiIcons.type_color(t)
	var count := int(row.get("count", 0))
	var have := int(row.get("have", 0))
	var need := int(row.get("need", 0))
	var lv_from := int(row.get("lv_from", 0))
	var lv_to := int(row.get("lv_to", 0))
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(0, MASTERY_ROW_H)
	var style := UiStyle.box(Color(_look[1]).lightened(0.05), tint.darkened(0.2), 2, 0).duplicate() as StyleBoxFlat
	style.border_width_left = 5
	style.content_margin_left = 6
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	if lv_to > lv_from:
		style.border_color = UiStyle.GOLD.darkened(0.15)
		style.border_width_left = 5
	card.add_theme_stylebox_override("panel", style)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(line)
	var chip := UiStyle.label(Mastery.type_name(t).to_upper(), UiStyle.bold, 11, Color("12081a"))
	chip.custom_minimum_size = Vector2(MASTERY_CHIP_W, 20)
	chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.add_theme_stylebox_override("normal", UiStyle.box(tint, tint.darkened(0.4), 1, 0))
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(chip)
	var role := UiStyle.label("secundário" if sec else "", UiStyle.regular, 10, _look[3])
	role.custom_minimum_size = Vector2(MASTERY_ROLE_W, 0)
	role.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(role)
	var up := lv_to > lv_from
	var lv := UiStyle.label("Nv. %d → %d" % [lv_from, lv_to] if up else "Nv. %d" % lv_to, UiStyle.bold if up else UiStyle.regular, 12, UiStyle.GOLD if up else UiStyle.TEXT)
	lv.custom_minimum_size = Vector2(MASTERY_LEVEL_W, 0)
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(lv)
	line.add_child(MasteryKit.medals(count, fresh, tint, Mastery.max_medals))
	var tail := ""
	if need <= 0:
		var done := UiStyle.label("Maestria máxima", UiStyle.bold, 11, UiStyle.GOLD)
		done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(done)
		tail = "max"
	else:
		var bar := MasteryKit.bar(MasteryKit.frac_of(have, need), tint, 8.0)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(bar)
		var n := UiStyle.label(MasteryKit.count_text(have, need), UiStyle.regular, 10, _look[3])
		n.custom_minimum_size = Vector2(MASTERY_COUNT_W, 0)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(n)
		tail = n.text
	_mastery_lines.append("%s|%s|%s|%d|%d|%s" % [t, "sec" if sec else "prim", lv.text, count, fresh, tail])
	return card


## Linhas da seção Maestria (cabeçalho, derrotados e "tipo|papel|nível|medalhas|novas|barra" por tipo), para os checks.
func mastery_lines() -> Array[String]:
	return _mastery_lines.duplicate()


# ---------------------------------------------------------------- companheiros capturados (T6)

func _build_mega() -> void:
	_mega_panel = PanelContainer.new()
	_mega_panel.name = "Mega"
	_mega_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mega_panel.visible = false
	_column.add_child(_mega_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mega_panel.add_child(box)
	_mega_head = UiStyle.label("", UiStyle.bold, 13, UiStyle.GOLD)
	box.add_child(_mega_head)
	_mega_line = UiStyle.label("", UiStyle.regular, 11, UiStyle.TEXT, true)
	box.add_child(_mega_line)
	_mega_list = VBoxContainer.new()
	_mega_list.add_theme_constant_override("separation", 4)
	_mega_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_mega_list)


## A linha da mega (megaevoluiu como X e derrotou N na forma; ou quanto faltou) e uma linha por megapedra achada
## (MegaEvo.run_loot), todas da mesma altura, em coluna única. Sem pedra equipada e sem pedras achadas, some.
func _paint_mega() -> void:
	for child in _mega_list.get_children():
		_mega_list.remove_child(child)
		child.queue_free()
	_mega_lines.clear()
	var mr := MegaRun.of(get_tree())
	var loot: Array[Dictionary] = MegaEvo.run_loot
	var has_stone := mr != null and not mr.stone.is_empty()
	if loot.is_empty() and not has_stone:
		_mega_panel.visible = false
		return
	_mega_panel.visible = true
	_mega_panel.add_theme_stylebox_override("panel", _pad(UiStyle.box(_look[1], _look[2], 2, 0), SECTION_PAD))
	_mega_head.text = "Megaevolução"
	_mega_head.add_theme_color_override("font_color", _look[4])
	var line := ""
	if mr != null and mr.is_mega:
		line = "Megaevoluiu: %s · %s derrotados na forma mega" % [MegaEvo.form_name(int(mr.stone["dex"])), UiStyle.thousands(mr.mega_kills)]
		_mega_line.add_theme_color_override("font_color", UiStyle.TEXT)
	elif has_stone:
		line = "Não megaevoluiu · %d/%d derrotados na forma final" % [mini(mr.kills, MegaEvo.kills_need), MegaEvo.kills_need]
		_mega_line.add_theme_color_override("font_color", _look[3])
	_mega_line.text = line
	_mega_line.visible = line != ""
	if line != "":
		_mega_lines.append(line)
	if loot.is_empty():
		return
	var total := 0
	for row in loot:
		total += int(row["n"])
	_mega_list.add_child(_group_head("Megapedras encontradas · %d" % total))
	# Da raridade mais alta para a mais baixa.
	var order := loot.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return MegaEvo.tiers.find(str(a["tier"])) > MegaEvo.tiers.find(str(b["tier"])))
	for row: Dictionary in order:
		_mega_list.add_child(_stone_card(int(row["dex"]), str(row["tier"]), int(row["n"])))


func _stone_card(dex: int, tier: String, n: int) -> Control:
	var tint := MegaEvo.tier_color(tier)
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(0, 40)
	var style := UiStyle.box(Color(_look[1]).lightened(0.05), tint.darkened(0.2), 2, 0).duplicate() as StyleBoxFlat
	style.border_width_left = 5
	style.content_margin_left = 6
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	card.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(30, 30)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var path := MegaEvo.stone_icon_path(dex)
	if ResourceLoader.exists(path):
		icon.texture = load(path) as Texture2D
	row.add_child(icon)
	var name_ := UiStyle.label(MegaEvo.stone_name(dex), UiStyle.bold, 12, UiStyle.TEXT)
	name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_)
	var tier_name := str(MegaEvo.tier_names.get(tier, tier))
	row.add_child(_chip(tier_name.to_upper(), tint))
	var form := UiStyle.label(MegaEvo.form_name(dex), UiStyle.regular, 10, _look[3])
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(form)
	var count := UiStyle.label("×%d" % n, UiStyle.bold, 14, tint.lightened(0.2))
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(count)
	_mega_lines.append("%s|%s|%d" % [MegaEvo.stone_name(dex), tier_name, n])
	return card


## Linhas da seção Mega (a da megaevolução e "pedra|raridade|n" por pedra), para os checks.
func mega_lines() -> Array[String]:
	return _mega_lines.duplicate()


func _build_allies() -> void:
	var hud: Dictionary = AllyRoll.data().get("hud", {})
	for c in (hud.get("bond_colors", []) as Array):
		_bond_colors.append(Color(str(c)))
	for c in (hud.get("trait_colors", []) as Array):
		_trait_colors.append(Color(str(c)))
	_allies_panel = PanelContainer.new()
	_allies_panel.name = "Capturados"
	_allies_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_allies_panel.visible = false
	_column.add_child(_allies_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_allies_panel.add_child(box)
	_allies_head = UiStyle.label("", UiStyle.bold, 13, UiStyle.GOLD)
	box.add_child(_allies_head)
	_allies_hint = UiStyle.label("A forma inicial de cada um vai para a sua coleção.", UiStyle.regular, 10, UiStyle.MUTED)
	box.add_child(_allies_hint)
	_allies_list = VBoxContainer.new()
	_allies_list.add_theme_constant_override("separation", int(GRID_GAP))
	_allies_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_allies_list)


## Um cartão por captura: primeiro as novas (dois por linha, todas da mesma altura), depois os repetidos (um por
## linha, com o cartão de IV). Sem capturas a seção some e o resumo fica como antes do T6.
func _paint_allies(entries: Array) -> void:
	for child in _allies_list.get_children():
		_allies_list.remove_child(child)
		child.queue_free()
	_entries = entries
	_cards.clear()
	_pair_row.clear()
	_result.clear()
	_cbtn.clear()
	_cbtn_entry.clear()
	_sprites.clear()
	_iv_cards.clear()
	_card_styles.clear()
	_card_edges.clear()
	_iv_entry = -1
	if entries.is_empty():
		_allies_panel.visible = false
		return
	_allies_panel.visible = true
	# Painel um pouco mais claro que o fundo e com margem: separa a seção das recompensas acima.
	_allies_panel.add_theme_stylebox_override("panel", _pad(UiStyle.box(_look[1], _look[2], 2, 0), SECTION_PAD))
	var any_legend := false
	for e: Dictionary in entries:
		any_legend = any_legend or bool(e.get("legend", false))
	# Com lendário (plano 2026-12-09-captura-de-lendarios) a seção não é só de companheiros.
	_allies_head.text = ("Capturados na run · %d" if any_legend else "Companheiros capturados · %d") % entries.size()
	_allies_head.add_theme_color_override("font_color", _look[4])
	_allies_hint.add_theme_color_override("font_color", _look[3])
	# Cartões na ordem das entradas (índice k); na tela, primeiro todas as novas (grade de 2, mesma altura) e depois
	# os repetidos (um por linha), cada grupo na ordem das entradas e com o seu subtítulo; sem grupo vazio.
	var fresh: Array[int] = []
	var dups: Array[int] = []
	for k in entries.size():
		var entry: Dictionary = entries[k]
		_cards.append(_ally_card(entry, k))
		if bool(entry.get("new", true)):
			fresh.append(k)
		else:
			dups.append(k)
	_order.clear()
	if not fresh.is_empty():
		_allies_list.add_child(_group_head("Novos na coleção · %d" % fresh.size()))
		var row: HBoxContainer = null
		for k in fresh:
			if row == null or row.get_child_count() >= 2:
				row = HBoxContainer.new()
				row.add_theme_constant_override("separation", int(GRID_GAP))
				row.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_allies_list.add_child(row)
			row.add_child(_cards[k])
			_order.append(k)
		# Mesma altura em todas as novas (medida já na árvore, com as fontes do tema resolvidas).
		var tallest := 0.0
		for k in fresh:
			tallest = maxf(tallest, _cards[k].get_combined_minimum_size().y)
		for k in fresh:
			_cards[k].custom_minimum_size.y = tallest
	if not dups.is_empty():
		_allies_list.add_child(_group_head("Repetidos: escolha o IV · %d" % dups.size()))
		for k in dups:
			_allies_list.add_child(_cards[k])
			_order.append(k)
	# O cartão de IV monta os rótulos no _ready: só depois de entrar na árvore dá para preenchê-lo.
	for k in entries.size():
		var ivc := _iv_cards[k]
		if ivc == null:
			continue
		var entry: Dictionary = entries[k]
		var tint := _tint_of(entry)
		ivc.show_for(0, false, entry["iv"], entry["owned_iv"])
		ivc.restyle(tint, HudKit.idle_portrait(int(entry.get("dex", 0))), "IV: %s" % str(entry.get("name", "")).to_upper())
		ivc.set_choice_visible(false)


func _group_head(text: String) -> Label:
	var l := UiStyle.label(text.to_upper(), UiStyle.bold, 10, _look[3])
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Cor do cartão: a do vínculo; lendário (sem vínculo) em dourado.
func _tint_of(entry: Dictionary) -> Color:
	if bool(entry.get("legend", false)):
		return LEGEND_TINT
	var bond := int(entry.get("bond", 0))
	return _bond_colors[clampi(bond, 0, _bond_colors.size() - 1)] if not _bond_colors.is_empty() else UiStyle.MUTED


func _ally_card(entry: Dictionary, k: int) -> Control:
	var bond := int(entry.get("bond", 0))
	var legend := bool(entry.get("legend", false))
	var tint := _tint_of(entry)
	var colors: Dictionary = _end_cfg.get("status_colors", {})
	var is_new := bool(entry.get("new", true))
	var card := PanelContainer.new()
	var style := UiStyle.box(Color(_look[1]).lightened(0.05), tint.darkened(0.2), 2, 0).duplicate() as StyleBoxFlat
	style.border_width_left = 5
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	card.add_theme_stylebox_override("panel", style)
	card.custom_minimum_size = Vector2(CARD_W if is_new else LIST_W, 0)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	_card_styles.append(style)
	_card_edges.append(tint.darkened(0.2))
	var traits: Array = entry.get("traits", [])
	var tip: Array[String] = []
	for t: AllyTrait in traits:
		tip.append(AllyRoll.trait_name(t))
	card.tooltip_text = "\n".join(tip) if not tip.is_empty() else ("Lendário: vai para a sua coleção" if legend else "Sem traits")
	# Repetido: a ficha à esquerda e o cartão de IV à direita, dentro do mesmo cartão.
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(body)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 4)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(outer)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(row)
	row.add_child(_portrait(int(entry.get("dex", 0)), tint))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(info)
	# Nome e selo do vínculo.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top)
	var name_ := UiStyle.label(str(entry.get("name", "")), UiStyle.bold, 13, UiStyle.TEXT)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_.clip_text = true
	name_.custom_minimum_size = Vector2(20, 0)
	top.add_child(name_)
	var bond_names: Array = AllyRoll.data()["bond_rarity"]["names"]
	top.add_child(_chip("LENDÁRIO" if legend else str(bond_names[clampi(bond, 0, bond_names.size() - 1)]).to_upper(), tint))
	# Traits: um pontinho por trait na cor da raridade.
	var dots := HBoxContainer.new()
	dots.add_theme_constant_override("separation", 3)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(dots)
	for t: AllyTrait in traits:
		var d := Panel.new()
		var tc := _trait_colors[clampi(t.rarity, 0, _trait_colors.size() - 1)] if not _trait_colors.is_empty() else UiStyle.MUTED
		d.add_theme_stylebox_override("panel", UiStyle.box(tc, tc.darkened(0.5), 1, 0))
		d.custom_minimum_size = Vector2(DOT, DOT)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dots.add_child(d)
	var n_traits := traits.size()
	if legend:
		dots.add_child(UiStyle.label(_legend_origin(entry), UiStyle.regular, 9, _look[3]))
	else:
		dots.add_child(UiStyle.label("%d trait%s" % [n_traits, "" if n_traits == 1 else "s"] if n_traits > 0 else "sem traits", UiStyle.regular, 9, _look[3]))
	# Estado.
	var status := HBoxContainer.new()
	status.add_theme_constant_override("separation", 4)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(status)
	status.add_child(_chip("NOVO NA COLEÇÃO" if is_new else "REPETIDO", Color(str(colors.get("new" if is_new else "dup", "#9fb1c9")))))
	var in_team := bool(entry.get("in_team", false))
	# Lendário: não tem time (o selo LENDÁRIO e a origem já estão acima).
	if not legend:
		status.add_child(_chip("NO TIME" if in_team else "SOLTO", Color(str(colors.get("team" if in_team else "free", "#8a8fa0")))))
	# Trait de espécie que a captura deu (plano 2026-12-09-traits-captura), na cor da raridade; repetida apagada.
	var emblem := str(entry.get("emblem", ""))
	if emblem != "":
		var fresh := bool(entry.get("emblem_new", false))
		var ecol := Traits.rarity_color(Traits.rarity_of(emblem))
		var el := UiStyle.label("Trait %s: %s%s" % [Traits.rarity_name(Traits.rarity_of(emblem)), Traits.name_of(emblem), "" if fresh else " (já tinha)"],
				UiStyle.bold, 10, ecol if fresh else _look[3])
		el.name = "TraitDaCaptura"
		el.clip_text = true
		info.add_child(el)
		card.tooltip_text += "\nTrait %s: %s" % [Traits.full_name(emblem), Traits.desc(emblem)]
	var captured := int(entry.get("captured_dex", 0))
	var final := int(entry.get("final_dex", captured))
	if captured != int(entry.get("dex", 0)):
		info.add_child(UiStyle.label("capturado como %s" % _mon_name(captured), UiStyle.regular, 10, _look[3]))
	# Só quem ficou no time evolui (a linha de um solto da mesma espécie não herda a evolução do outro).
	if final != captured and in_team:
		info.add_child(UiStyle.label("evoluiu até %s" % _mon_name(final), UiStyle.bold, 10, Color(str(colors.get("evo", "#c47bff")))))
	# Repetido: veredito do IV e a escolha.
	var pair: Control = null
	var result: Label = null
	if not is_new:
		card.mouse_entered.connect(_show_iv.bind(k))
		var verdict := _verdict(entry)
		var vrow := HBoxContainer.new()
		vrow.add_theme_constant_override("separation", 6)
		vrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		outer.add_child(vrow)
		vrow.add_child(UiStyle.label("IV da captura:", UiStyle.regular, 10, _look[3]))
		vrow.add_child(UiStyle.label(str(verdict[0]), UiStyle.bold, 11, verdict[1] as Color))
		var how := UiStyle.label("O traço branco é o IV que você tem. Escolha qual fica na sua coleção.", UiStyle.regular, 10, _look[3], true)
		how.custom_minimum_size = Vector2(LIST_W - IvCard.W - 60.0, 0)
		outer.add_child(how)
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		outer.add_child(gap)
		# Um embaixo do outro: ao lado do cartão de IV não cabem os dois na mesma linha.
		var buttons := VBoxContainer.new()
		buttons.add_theme_constant_override("separation", 6)
		outer.add_child(buttons)
		pair = buttons
		for keep_new in [true, false]:
			var b := Button.new()
			b.text = "Manter o novo IV" if keep_new else "Manter o meu"
			b.focus_mode = Control.FOCUS_NONE
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, 28)
			b.add_theme_font_override("font", UiStyle.bold)
			b.add_theme_font_size_override("font_size", 10)
			var idx := _cbtn.size()
			b.mouse_entered.connect(_set_focus.bind(_buttons.size() + idx))
			b.pressed.connect(_choose_iv.bind(idx))
			buttons.add_child(b)
			_cbtn.append(b)
			_cbtn_entry.append(k)
		result = UiStyle.label("", UiStyle.bold, 11, UiStyle.TEXT)
		result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		result.visible = false
		outer.add_child(result)
		var ivc := IvCard.new()
		ivc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		ivc.mouse_filter = Control.MOUSE_FILTER_PASS
		body.add_child(ivc)
		_iv_cards.append(ivc)
	else:
		_iv_cards.append(null)
	_pair_row.append(pair)
	_result.append(result)
	if not is_new:
		_mark_decided(k)
	return card


## Nicho com o Pokémon animado (folha Idle de frente) sobre um chão na cor do vínculo.
func _portrait(dex: int, tint: Color) -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box(Color(_look[1]).darkened(0.35), tint.darkened(0.35), 2, 0))
	frame.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_contents = true
	var stage := Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(stage)
	var glow := ColorRect.new()
	glow.color = Color(tint, 0.2)
	glow.position = Vector2(2, PORTRAIT * 0.5)
	glow.size = Vector2(PORTRAIT - 4, PORTRAIT * 0.5 - 2)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(glow)
	var ground := ColorRect.new()
	ground.color = Color(0, 0, 0, 0.35)
	ground.position = Vector2(PORTRAIT * 0.5 - 16, PORTRAIT - 12)
	ground.size = Vector2(32, 4)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(ground)
	if _books.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
		_books = parsed if parsed is Dictionary else {"_": {}}
	var book: Dictionary = _books.get(str(dex), {})
	if (book.is_empty() and dex != 4) or not ResourceLoader.exists("res://assets/pokemon/%d/Idle.png" % dex):
		return frame
	var holder := Node2D.new()
	holder.position = Vector2(PORTRAIT * 0.5, PORTRAIT - 10)
	stage.add_child(holder)
	var sprite := PmdSprite.new()
	holder.add_child(sprite)
	sprite.use_line(dex, book)
	sprite.facing = 0
	var frame_h := float((book.get("Idle", PmdSprite.SHEETS.get("Idle", {})) as Dictionary).get("h", 32))
	# Folhas do PMD com folga em volta do corpo: escala inteira mais perto.
	var k := clampf(roundf(PORTRAIT * 1.45 / frame_h), 1.0, 3.0)
	holder.scale = Vector2.ONE * k / PmdSprite.ART
	_sprites.append(sprite)
	return frame


## De onde veio o lendário (`from` do save: "rift", "cave" (Caverna Cerúlea, fatia K7) ou "hard" (saves de antes da K7)).
func _legend_origin(entry: Dictionary) -> String:
	match str(entry.get("from", "")):
		"cave":
			return "venceu na Caverna Cerúlea"
		"secret":
			return "venceu no ninho da ave"
		"hard":
			return "venceu no Difícil"
	return "capturado na fenda"


func _chip(text: String, col: Color) -> Label:
	var l := UiStyle.label(text, UiStyle.bold, 9, Color("12081a"))
	var b := UiStyle.box(col, col.darkened(0.4), 1, 0).duplicate() as StyleBoxFlat
	b.content_margin_left = 4
	b.content_margin_right = 4
	l.add_theme_stylebox_override("normal", b)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _mon_name(dex: int) -> String:
	return str(Stats.mon_of(dex).get("name", "#%d" % dex))


## [texto, cor] do IV novo contra o que o jogador tem, como no IvCard.
func _verdict(entry: Dictionary) -> Array:
	var iv: PackedInt32Array = entry.get("iv", PackedInt32Array())
	var ref: PackedInt32Array = entry.get("owned_iv", PackedInt32Array())
	if iv.size() != Ivs.KEYS.size() or ref.size() != Ivs.KEYS.size():
		return ["?", _look[3]]
	var tn := Ivs.total(iv)
	var to := Ivs.total(ref)
	var dp := Ivs.pct(iv) - Ivs.pct(ref)
	var mag := "%d%%" % absi(dp) if dp != 0 else "%d PT" % absi(tn - to)
	if tn > to:
		return ["MELHOR +%s" % mag, IvCard.UP]
	if tn < to:
		return ["PIOR -%s" % mag, IvCard.DOWN]
	return ["IGUAL", IvCard.SAME]


## Repetido `k` em destaque (foco do teclado ou mouse): a borda do cartão acende e as barras do IV enchem de novo.
func _show_iv(k: int) -> void:
	if k == _iv_entry or k < 0 or k >= _entries.size() or _iv_cards[k] == null:
		return
	if _iv_entry >= 0 and _iv_entry < _card_styles.size():
		_card_styles[_iv_entry].border_color = _card_edges[_iv_entry]
	_iv_entry = k
	_card_styles[k].border_color = _look[4]
	var ivc := _iv_cards[k]
	ivc.progress = 0.0
	var fill := create_tween()
	fill.tween_property(ivc, "progress", 1.0, float(_end_cfg.get("iv_fill", 0.35))).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _paint_card_buttons() -> void:
	var accent: Color = _look[4]
	var colors: Dictionary = _end_cfg.get("status_colors", {})
	for j in _cbtn.size():
		var on := j + _buttons.size() == _focus
		var base := Color(str(colors.get("kept_new" if j % 2 == 0 else "kept_old", "#9fb1c9")))
		var edge: Color = accent if on else base.darkened(0.3)
		var fill: Color = Color(_look[1]).lerp(base, 0.28 if on else 0.12)
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			_cbtn[j].add_theme_stylebox_override(state, UiStyle.box(fill, edge, 2, 0))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			_cbtn[j].add_theme_color_override(state, accent if on else UiStyle.TEXT)
	if _focus >= _buttons.size():
		_show_iv(_cbtn_entry[_focus - _buttons.size()])


## ↑↓: linhas = cada repetido ainda sem escolha, depois os botões de baixo. Falso se não há linha para onde ir.
func _move_row(step: int) -> bool:
	var rows: Array[int] = [] ## primeiro botão do par; -1 = linha de baixo
	for j in range(0, _cbtn.size(), 2):
		if _cbtn[j].visible:
			rows.append(j)
	rows.append(-1)
	var side := 0
	var cur := rows.size() - 1
	if _focus >= _buttons.size():
		var j := _focus - _buttons.size()
		side = j % 2
		cur = maxi(0, rows.find(j - side))
	else:
		side = _focus
	var nxt := clampi(cur + step, 0, rows.size() - 1)
	if nxt == cur:
		return false
	if rows[nxt] < 0:
		_set_focus(side)
	else:
		_set_focus(_buttons.size() + rows[nxt] + side)
	return true


## Botão `j` de um cartão: grava a escolha do IV (AllyTeam.keep_iv) e mostra o resultado no cartão. `keys`: veio do
## teclado (a rolagem segue o foco novo; com o mouse a tela fica onde está).
func _choose_iv(j: int, keys := false) -> void:
	if not visible or _guarded() or j < 0 or j >= _cbtn.size() or not _cbtn[j].visible:
		return
	var k := _cbtn_entry[j]
	var team := AllyTeam.of(get_tree())
	if team == null:
		return
	team.keep_iv(_entries[k], j % 2 == 0)
	_mark_decided(k)
	# Foco no próximo repetido pendente; sem nenhum, nos botões de baixo.
	var next := -1
	for q in range(0, _cbtn.size(), 2):
		if _cbtn[q].visible:
			next = q
			if q > j:
				break
	_set_focus(0 if next < 0 else _buttons.size() + next)
	if keys:
		_follow_focus()


## Já escolhido: some a linha de botões e aparece o resultado.
func _mark_decided(k: int) -> void:
	var decision := str((_entries[k] as Dictionary).get("decision", ""))
	if decision != "keep" and decision != "discard":
		return
	var colors: Dictionary = _end_cfg.get("status_colors", {})
	if _pair_row[k]:
		_pair_row[k].visible = false
	for j in _cbtn.size():
		if _cbtn_entry[j] == k:
			_cbtn[j].visible = false
	var lbl := _result[k]
	if lbl:
		lbl.text = "IV novo mantido" if decision == "keep" else "IV antigo mantido"
		lbl.add_theme_color_override("font_color", Color(str(colors.get("kept_new" if decision == "keep" else "kept_old", "#9fb1c9"))))
		lbl.visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	for s in _sprites:
		s.advance(delta)
	_update_more(delta)


## Cartões dos capturados em texto (nome|estado|time|linha|escolha), para os checks.
func ally_cards() -> Array[String]:
	var out: Array[String] = []
	for k in _entries.size():
		var e: Dictionary = _entries[k]
		var evo := ""
		if int(e.get("final_dex", 0)) != int(e.get("captured_dex", 0)) and bool(e.get("in_team", false)):
			evo = "evoluiu até %s" % _mon_name(int(e["final_dex"]))
		var res := _result[k].text if _result[k] and _result[k].visible else ""
		var team := "NO TIME" if bool(e.get("in_team", false)) else "SOLTO"
		if bool(e.get("legend", false)):
			team = "LENDÁRIO"
		out.append("%s|%s|%s|%s|%s" % [e.get("name", ""), "NOVO NA COLEÇÃO" if bool(e.get("new", true)) else "REPETIDO",
			team, evo, res])
	return out
