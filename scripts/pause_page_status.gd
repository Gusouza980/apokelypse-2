extends HBoxContainer

## Aba "Status" do menu de pausa (plano 2026-12-03-melhorias-visuais-da-run, item 4). Três colunas no papel:
## vida e progresso da run (com as melhorias de nível empilhadas), atributos base com o IV de cada um e os
## números em combate. Mesmas informações do web (js/ui/run-ui.js paintRun: "Stats base" e "Visión
## general"), com as contas do port: charmander.gd (rebuild_stats, apply_stat_effect, hurt), Stats.play_stats
## e Combat.attack_mul.

const Offer := preload("res://scripts/level_offer.gd")
const MODE_NAME: Dictionary = preload("res://scripts/run_end_ui.gd").MODE_NAME
## Ímã sem melhoria (charmander.gd rebuild_stats).
const MAGNET_BASE := 78.0
## Até quantas melhorias da run a lista mostra a descrição; acima disso, grade compacta (plano vagas-e-repertorio, V4).
const COMPACT_AT := 3
## Raridade de cada empilhada das melhorias (plano raridade-das-cartas, R4): um quadradinho por empilhada na cor da
## raridade dela; acima de DOT_MAX empilhadas, um quadradinho por raridade com a quantidade ao lado.
const DOT_MAX := 8
const DOT_INK := Color("1b1528")
## Topo das barras dos atributos base: vida e defesas em pontos, ataques em multiplicador, velocidade em px/s.
const BAR_TOP := {"hp": 160.0, "pa": 1.6, "sa": 1.6, "df": 160.0, "sd": 160.0, "spd": 160.0}
## Atributos base: chave de Stats.play_stats, rótulo, índice do IV (Ivs), ícone.
const BASE_ROWS: Array[Array] = [
	["hp", "PS", Ivs.HP, "heart"],
	["pa", "Ataque", Ivs.ATK, "fist"],
	["sa", "At. Especial", Ivs.SPA, "shots"],
	["df", "Defesa", Ivs.DEF, "shield"],
	["sd", "Def. Especial", Ivs.SDF, "area"],
	["spd", "Velocidade", Ivs.SPD, "boot"],
]


func build(menu: Node) -> void:
	add_theme_constant_override("separation", 28)
	var player: Node = menu.call("player")
	var run: Node = menu.call("run")
	var cfg: Node = menu.call("config")
	if player == null or run == null:
		add_child(PauseTabs.body("Sem partida.", 15, PauseTabs.SOFT))
		return
	add_child(_life_column(player, run, cfg))
	add_child(_base_column(player, cfg))
	add_child(_combat_column(player))


# ---------------------------------------------------------------- coluna 1: vida, progresso, melhorias

func _life_column(player: Node, run: Node, cfg: Node) -> Control:
	var col := _column(1.0)
	col.add_child(PauseTabs.section("Vida e progresso", Color("c23a4b")))
	var hp := float(player.get("hp"))
	var max_hp := maxf(1.0, float(player.get("max_hp")))
	var frac := hp / max_hp
	col.add_child(_pair("Vida", "%d / %d" % [roundi(hp), roundi(max_hp)], PauseTabs.INK, 18))
	col.add_child(PauseTabs.bar(frac, Color("5fb35a") if frac > 0.35 else Color("d0473a"), 14.0))
	var level := int(run.get("level"))
	var xp := float(run.get("xp"))
	var need := maxf(1.0, float(run.get("xp_next")))
	col.add_child(_gap(4))
	col.add_child(_pair("Nível %d" % level, "%d / %d XP" % [roundi(xp), roundi(need)], PauseTabs.INK, 18))
	col.add_child(PauseTabs.bar(xp / need, Color("4f8fd6"), 10.0))
	col.add_child(_gap(6))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_child(_tile("Tempo", _clock(float(run.get("time")))))
	grid.add_child(_tile("Abates", UiStyle.thousands(int(run.get("kills")))))
	grid.add_child(_tile("Chefes", str(int(run.get("bosses")))))
	grid.add_child(_tile("Modo", str(MODE_NAME.get(str(cfg.get("mode")) if cfg else "easy", "Fácil"))))
	col.add_child(grid)
	col.add_child(_gap(6))
	var order: Array = player.get("stat_order")
	var stacks: Dictionary = player.get("stat_stacks")
	col.add_child(PauseTabs.section("Melhorias da run · %d/%d" % [order.size(), int(player.get("max_stat"))], Color("4f6fa8")))
	if order.is_empty():
		col.add_child(PauseTabs.body("Nenhuma ainda: escolha um atributo ao subir de nível.", 14, PauseTabs.SOFT))
	var info := _stat_info()
	var tiers: Dictionary = player.get("stat_tiers") if player.get("stat_tiers") != null else {}
	# Com mais de COMPACT_AT melhorias (vagas extras: até 7) a lista vira uma grade de duas colunas com uma linha por
	# melhoria (ícone, nome, ×n/teto) e a descrição na dica do mouse: o papel não comporta 7 linhas com descrição.
	var grid_stats: GridContainer = null
	if order.size() > COMPACT_AT:
		grid_stats = GridContainer.new()
		grid_stats.columns = 2
		grid_stats.add_theme_constant_override("h_separation", 14)
		grid_stats.add_theme_constant_override("v_separation", 3)
		grid_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(grid_stats)
	for id in order:
		var sid := str(id)
		var spec: Dictionary = info.get(sid, {})
		var n := int(stacks.get(sid, 0))
		var cap := int(spec.get("max", 0))
		var count := ("×%d/%d" % [n, cap]) if cap > 0 else "×%d" % n
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if grid_stats != null:
			row.add_theme_constant_override("separation", 6)
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.mouse_filter = Control.MOUSE_FILTER_PASS
			row.tooltip_text = "%s: %s%s" % [str(spec.get("title", sid)), str(spec.get("desc", "")), _tier_note(tiers.get(sid, []), n)]
			row.add_child(PauseTabs.icon(UiIcons.stat_icon(str(UiIcons.STAT_ICON.get(sid, "heart"))), 18.0))
			var short := PauseTabs.body(str(spec.get("title", sid)), 14, PauseTabs.INK, false)
			short.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			short.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			short.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_child(short)
			var dots_c := _tier_dots(sid, tiers.get(sid, []), n, 5.0)
			if dots_c != null:
				row.add_child(dots_c)
			row.add_child(UiStyle.label(count, UiStyle.bold, 12, PauseTabs.HEAD))
			grid_stats.add_child(row)
			continue
		row.add_child(PauseTabs.icon(UiIcons.stat_icon(str(UiIcons.STAT_ICON.get(sid, "heart"))), 24.0))
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", 0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_child(UiStyle.label(str(spec.get("title", sid)).to_upper(), UiStyle.bold, 12, PauseTabs.INK))
		# Uma linha só, com reticências, e o texto inteiro na dica do mouse: as melhorias especiais (T2 das melhorias de
		# nível) têm descrições de até ~150 letras, e três delas em várias linhas estouravam o papel.
		var desc := PauseTabs.body(str(spec.get("desc", "")), 12, PauseTabs.SOFT, false)
		desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		desc.tooltip_text = str(spec.get("desc", "")) + _tier_note(tiers.get(sid, []), n)
		desc.mouse_filter = Control.MOUSE_FILTER_PASS
		text.add_child(desc)
		row.add_child(text)
		# Na mesma linha, antes da contagem (embaixo dela a linha crescia e a 3ª melhoria saía do papel).
		var dots := _tier_dots(sid, tiers.get(sid, []), n, 8.0)
		if dots != null:
			row.add_child(dots)
		row.add_child(UiStyle.label(count, UiStyle.bold, 13, PauseTabs.HEAD))
		col.add_child(row)
	return col


## Raridade das `n` empilhadas da melhoria `sid` (stat_tiers do jogador): um quadradinho de `px` por empilhada, na cor da
## raridade; com mais de DOT_MAX, um por raridade e a quantidade ao lado. null para as melhorias sem raridade.
func _tier_dots(sid: String, list: Array, n: int, px: float) -> Control:
	if n <= 0 or Offer.NO_TIER.has(sid) or sid == "heal":
		return null
	var row := HBoxContainer.new()
	row.name = "Raridades"
	row.add_theme_constant_override("separation", 2)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var counts := PackedInt32Array()
	counts.resize(CardRarity.MAX_TIER + 1)
	for k in n:
		counts[clampi(int(list[k]) if k < list.size() else 0, 0, CardRarity.MAX_TIER)] += 1
	if n <= DOT_MAX:
		# Da mais alta para a mais baixa: as raras ficam à esquerda, onde o olho bate primeiro.
		for t in range(CardRarity.MAX_TIER, -1, -1):
			for k in counts[t]:
				row.add_child(_dot(t, px))
		return row
	for t in range(CardRarity.MAX_TIER, -1, -1):
		if counts[t] == 0:
			continue
		row.add_child(_dot(t, px))
		row.add_child(UiStyle.label("%d" % counts[t], UiStyle.bold, 10, PauseTabs.INK))
	return row


func _dot(tier: int, px: float) -> Control:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(px, px)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_theme_stylebox_override("panel", UiStyle.box(CardRarity.info(tier)["color"], DOT_INK, 1, 0))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


## " · Raridades: 1 Lendário, 2 Comum" para a dica do mouse ("" sem raridade).
func _tier_note(list: Array, n: int) -> String:
	if list.is_empty():
		return ""
	var counts := PackedInt32Array()
	counts.resize(CardRarity.MAX_TIER + 1)
	for k in mini(n, list.size()):
		counts[clampi(int(list[k]), 0, CardRarity.MAX_TIER)] += 1
	var parts: PackedStringArray = []
	for t in range(CardRarity.MAX_TIER, -1, -1):
		if counts[t] > 0:
			parts.append("%d %s" % [counts[t], str(CardRarity.info(t)["name"])])
	return "\nRaridades: " + ", ".join(parts)


# ---------------------------------------------------------------- coluna 2: atributos base e IVs

func _base_column(player: Node, cfg: Node) -> Control:
	var col := _column(1.05)
	var dex := int(player.get("species"))
	var iv: PackedInt32Array = cfg.call("iv_of", int(cfg.get("dex"))) if cfg else Ivs.neutral()
	var nat := Natures.of_dex(dex)
	var stats := Stats.play_stats(Natures.apply(Stats.mon_of(dex), nat), iv)
	col.add_child(PauseTabs.section("Atributos base · IV", Color("8a4a12")))
	col.add_child(PauseTabs.body("Da espécie, já com o IV do seu Pokémon (0 a %d)." % Ivs.max_value(), 13, PauseTabs.SOFT))
	for spec: Array in BASE_ROWS:
		var key := str(spec[0])
		var value := float(stats[key])
		var shown := ("×%s" % _n2(value)) if key == "pa" or key == "sa" else str(roundi(value))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(PauseTabs.icon(UiIcons.stat_icon(str(spec[3])), 20.0))
		var name := PauseTabs.body(str(spec[1]), 15, PauseTabs.INK, false)
		name.custom_minimum_size = Vector2(108, 0)
		row.add_child(name)
		var val := UiStyle.label(shown, UiStyle.bold, 14, PauseTabs.INK)
		val.custom_minimum_size = Vector2(56, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(val)
		row.add_child(PauseTabs.bar(value / float(BAR_TOP[key]), Color("d08a2e"), 10.0))
		var n := iv[int(spec[2])]
		var tag := UiStyle.label("IV %d" % n, UiStyle.bold, 12, _iv_color(n))
		tag.custom_minimum_size = Vector2(52, 0)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(tag)
		col.add_child(row)
	col.add_child(_gap(4))
	var total := Ivs.total(iv)
	col.add_child(_pair("IV total", "%d / %d · %d%%" % [total, Ivs.max_total(), Ivs.pct(iv)], PauseTabs.INK, 15))
	col.add_child(PauseTabs.bar(float(total) / float(Ivs.max_total()), _iv_color(roundi(float(total) / 6.0)), 10.0))
	col.add_child(_gap(4))
	# Natureza e vitaminas desta run (plano 2026-12-09-naturezas-e-vitaminas).
	col.add_child(PauseTabs.body("Natureza %s: %s" % [str(Natures.info(nat).get("name", nat)), Natures.effect_text(nat)], 13, PauseTabs.INK))
	var vit := _vitamin_text(player)
	if vit != "":
		col.add_child(PauseTabs.body("Vitaminas: " + vit, 13, Color("c2477e")))
	# Traits equipadas na linha nesta run (plano 2026-12-09-traits; as resolvidas em Traits.begin_run).
	if Traits.ids_run.is_empty():
		col.add_child(PauseTabs.body("Trait: nenhuma equipada (Coleção > Traits).", 13, PauseTabs.SOFT))
	for id in Traits.ids_run:
		var t := PauseTabs.body("Trait %s (%s): %s" % [Traits.name_of(id), Traits.rarity_name(Traits.rarity_of(id)), Traits.desc(id)], 13, Color("7a3fb0"))
		t.name = "Trait_" + id.replace(":", "_")
		col.add_child(t)
	# Com insígnias, o lembrete das defesas sai para a coluna caber no papel (até 8 insígnias e os dois marcos).
	if not _badge_rows(col):
		col.add_child(PauseTabs.body("Defesa e Defesa Especial mudam o dano que você recebe de golpes físicos e especiais.", 13, PauseTabs.SOFT))
	return col


## Insígnias desta run (plano kanto, K3 e K4): o bônus de tipo de cada uma (Regions.badge_by, resolvido no começo da run)
## e os bônus de conjunto ativos, com o Segundo Fôlego "pronto" ou "usado". Nada sem insígnia.
## Devolve se escreveu alguma linha.
func _badge_rows(col: VBoxContainer) -> bool:
	# Agrupados pelo bônus ("+8%: Pedra, Água"), para caber em poucas linhas com as 8 insígnias.
	var groups := {}
	for i in Regions.badge_by.size():
		if Regions.badge_by[i] > 1.0 and i < Mastery.TYPES.size():
			var pct := roundi((Regions.badge_by[i] - 1.0) * 100.0)
			if not groups.has(pct):
				groups[pct] = []
			(groups[pct] as Array).append(Mastery.type_name(Mastery.TYPES[i]))
	if groups.is_empty() and Regions.run_sets.is_empty():
		return false
	if not groups.is_empty():
		var parts: PackedStringArray = []
		for pct: int in groups.keys():
			parts.append("+%d%% em %s" % [pct, ", ".join(PackedStringArray(groups[pct] as Array))])
		var t := PauseTabs.body("Insígnias: " + "; ".join(parts) + ".", 12, Color("8a6a10"))
		t.name = "Insignias"
		col.add_child(t)
	# Os bônus de conjunto numa linha só ("Segundo Fôlego pronto · Campeão +1 vaga"), o texto inteiro na dica.
	var sets: PackedStringArray = []
	var tips: PackedStringArray = []
	for b in Regions.run_sets:
		var state := ""
		if b.id == Regions.SET_SECOND_WIND:
			state = "usado" if Regions.second_wind_used else "pronto"
		elif b.id == Regions.SET_CHAMPION:
			state = "+%d vaga" % b.slot_dmg
		elif b.hp_k > 0.0:
			state = "+%d%% vida" % roundi(b.hp_k * 100.0)
		elif b.dmg_k > 0.0:
			state = "+%d%% dano" % roundi(b.dmg_k * 100.0)
		sets.append("%s %s" % [b.name, state])
		tips.append("%s (%d insígnias): %s" % [b.name, b.need, b.text])
	if not sets.is_empty():
		var line := PauseTabs.body(" · ".join(sets) + ".", 12, Color("8a6a10"))
		line.name = "Conjuntos"
		line.tooltip_text = "\n".join(tips)
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		col.add_child(line)
	return true


## "Proteína ×2, Ferro ×1" (doses desta run); "" sem nenhuma.
func _vitamin_text(player: Node) -> String:
	var stacks: Variant = player.get("vit_stacks")
	if not (stacks is PackedInt32Array):
		return ""
	var parts: PackedStringArray = []
	for i in (stacks as PackedInt32Array).size():
		if stacks[i] > 0:
			parts.append("%s ×%d" % [str(Vitamins.list[i]["title"]), stacks[i]])
	var bitter := int(player.get("bitter_n")) if player.get("bitter_n") != null else 0
	if bitter > 0:
		parts.append("Baga amarga ×%d" % bitter)
	return ", ".join(parts)


# ---------------------------------------------------------------- coluna 3: em combate

func _combat_column(player: Node) -> Control:
	var col := _column(0.95)
	col.add_child(PauseTabs.section("Em combate", Color("2f7a3c")))
	col.add_child(PauseTabs.body("Os números de agora, com melhorias e cartas.", 13, PauseTabs.SOFT))
	var guard: PackedFloat32Array = player.get("guard")
	var reduce := float(player.call("reduction_now"))
	var speed := float(player.call("speed_now"))
	var rows: Array[Array] = [
		["Ataque físico", "×" + _n2(Combat.attack_mul(Stats.PHYSICAL)), 0],
		["Ataque especial", "×" + _n2(Combat.attack_mul(Stats.SPECIAL)), 0],
		["Dano físico recebido", _signed_pct(guard[Stats.PHYSICAL] * (1.0 - reduce) - 1.0), -1],
		["Dano especial recebido", _signed_pct(guard[Stats.SPECIAL] * (1.0 - reduce) - 1.0), -1],
		["Velocidade", "%d px/s" % roundi(speed), 0],
		["Recarga", _signed_pct(float(player.get("cd_mul")) - 1.0), -1],
		["Regeneração", "%s/s" % _n1(float(player.call("regen_total"))), 0],
		["Área", _signed_pct(float(player.get("radius_mul")) - 1.0), 1],
		["Projéteis extras", "+%d" % int(player.get("count_add")), 1],
		["Ímã", _signed_pct(float(player.get("magnet")) / MAGNET_BASE - 1.0), 1],
		["Experiência", _signed_pct(float(player.get("xp_mul")) - 1.0), 1],
		# Chance de crítico do jogador (melhoria de acampamento e traits; o golpe pode somar a dele no acerto).
		["Crítico", _crit_text(float(player.get("crit_chance"))), 1],
	]
	for r: Array in rows:
		var text := str(r[1])
		var good := int(r[2])
		var tone := PauseTabs.INK
		if good != 0 and text.begins_with("+") and text != "+0%" and text != "+0":
			tone = PauseTabs.GOOD if good > 0 else PauseTabs.BAD
		elif good != 0 and text.begins_with("−"):
			tone = PauseTabs.GOOD if good < 0 else PauseTabs.BAD
		col.add_child(_pair(str(r[0]), text, tone, 14))
	return col


# ---------------------------------------------------------------- peças

func _column(ratio: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = ratio
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return col


## Linha "rótulo ..... valor".
func _pair(label: String, value: String, tone: Color, size: int) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := PauseTabs.body(label, size - 1 if size > 14 else 15, PauseTabs.INK, false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(UiStyle.label(value, UiStyle.bold, size, tone))
	return row


## Quadrinho rebaixado com legenda e número (tempo, abates...).
func _tile(caption: String, value: String) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _well())
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(UiStyle.label(caption.to_upper(), UiStyle.bold, 10, PauseTabs.SOFT))
	v.add_child(UiStyle.label(value, UiStyle.bold, 17, PauseTabs.INK))
	box.add_child(v)
	return box


func _well() -> StyleBoxFlat:
	var b := UiStyle.box(PauseTabs.WELL, PauseTabs.WELL_EDGE, 2, 0).duplicate() as StyleBoxFlat
	b.content_margin_left = 8
	b.content_margin_right = 8
	b.content_margin_top = 4
	b.content_margin_bottom = 4
	return b


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _stat_info() -> Dictionary:
	var out := {}
	for spec: Dictionary in Offer.STATS:
		out[str(spec["id"])] = spec
	return out


## Cor do IV: baixo avermelhado, médio tinta, alto verde, perfeito dourado.
static func _iv_color(n: int) -> Color:
	if n >= Ivs.max_value():
		return Color("b07a10")
	if n >= 24:
		return PauseTabs.GOOD
	if n <= 8:
		return PauseTabs.BAD
	return PauseTabs.INK


static func _clock(secs: float) -> String:
	var s := int(floor(secs))
	return "%d:%02d" % [s / 60, s % 60]


## "+8% · ×1,5": chance de crítico e o multiplicador do acerto crítico (Balance.crit_mul).
static func _crit_text(chance: float) -> String:
	return "%s · ×%s" % [_signed_pct(chance), _n1(Balance.crit_mul)]


static func _n2(v: float) -> String:
	return ("%.2f" % v).replace(".", ",")


static func _n1(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")


## +12% / −8% (sinal de menos tipográfico); 0 vira "0%".
static func _signed_pct(v: float) -> String:
	var p := roundi(v * 100.0)
	if p == 0:
		return "0%"
	return ("+%d%%" % p) if p > 0 else ("−%d%%" % -p)
