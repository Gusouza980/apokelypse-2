extends CanvasLayer

## Painel de teste da run. Só existe em build de desenvolvimento.

var _box: Panel
var _buff_next := -1
var _wear_at := 0 ## próxima skin do atalho "Vestir próxima skin" (par = normal, ímpar = brilhante)
var _ally_next := -1
const ALLY_DEX: Array[int] = [25, 7, 1, 133, 63, 74, 94, 143, 6, 150]
var _god: Button
var _speed: Label
var _scale := 1.0
var _main: VBoxContainer
var _picker: DevMovePicker

const _SCALES: Array[float] = [0.5, 1.0, 2.0, 4.0, 8.0]


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.is_debug_build():
		queue_free()
		return
	# Canto inferior esquerdo, pequeno e meio apagado: fora do cartão do Pokémon e do dock da HUD da run
	# (plano 2026-12-03-hud-da-run). O painel abre para cima.
	var chip := Button.new()
	chip.name = "DevChip"
	chip.text = "DEV"
	chip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	chip.offset_left = 12.0
	chip.offset_right = 60.0
	chip.offset_top = -34.0
	chip.offset_bottom = -12.0
	chip.modulate = Color(1, 1, 1, 0.7)
	_paint(chip, true)
	chip.add_theme_font_size_override("font_size", 11)
	chip.pressed.connect(toggle)
	add_child(chip)
	_box = Panel.new()
	# Ocupa a altura da tela acima do botão DEV; o que não couber rola.
	_box.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_box.offset_left = 12.0
	_box.offset_right = 312.0
	_box.offset_top = 12.0
	_box.offset_bottom = -42.0
	_box.visible = false
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.07, 0.08, 0.1, 0.94)
	frame.border_color = Color("ffb020")
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(6)
	frame.content_margin_left = 12
	frame.content_margin_right = 12
	frame.content_margin_top = 10
	frame.content_margin_bottom = 10
	_box.add_theme_stylebox_override("panel", frame)
	add_child(_box)
	var scroll := ScrollContainer.new()
	scroll.name = "DevScroll"
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 12.0
	scroll.offset_right = -6.0
	scroll.offset_top = 10.0
	scroll.offset_bottom = -10.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.add_child(scroll)
	# O painel tem duas páginas no mesmo scroll: os botões e o seletor de ataques.
	var pages := VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pages)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	pages.add_child(col)
	_main = col
	_picker = DevMovePicker.new()
	_picker.name = "MovePicker"
	_picker.panel = self
	_picker.visible = false
	_picker.closed.connect(_show_main)
	pages.add_child(_picker)
	var title := Label.new()
	title.text = "DEPURAÇÃO"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("ffb020"))
	col.add_child(title)
	var hint := Label.new()
	hint.text = "F3 abre e fecha. Não vai para o jogo publicado."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.75, 0.72, 0.62))
	col.add_child(hint)
	_god = _button("Invulnerável: desligado")
	_god.pressed.connect(_toggle_god)
	col.add_child(_god)
	var level := _button("Subir de nível")
	level.pressed.connect(_level)
	col.add_child(level)
	var evo := _button("Evoluir agora")
	evo.pressed.connect(_evolve)
	col.add_child(evo)
	var rift := _button("Abrir fenda")
	rift.pressed.connect(_rift)
	col.add_child(rift)
	var mew := _button("Fenda do Mew (entrar já)")
	mew.pressed.connect(_mew_rift)
	col.add_child(mew)
	var moltres := _button("Fenda do Moltres (entrar já)")
	moltres.pressed.connect(_moltres_rift)
	col.add_child(moltres)
	var articuno := _button("Fenda do Articuno (entrar já)")
	articuno.pressed.connect(_articuno_rift)
	col.add_child(articuno)
	var zapdos := _button("Fenda do Zapdos (entrar já)")
	zapdos.pressed.connect(_zapdos_rift)
	col.add_child(zapdos)
	var heal := _button("Curar por completo")
	heal.pressed.connect(_heal)
	col.add_child(heal)
	var boss := _button("Ir ao Mewtwo")
	boss.pressed.connect(_boss)
	col.add_child(boss)
	var skip := _button("Avançar 60 segundos")
	skip.pressed.connect(_skip)
	col.add_child(skip)
	var ally := _button("Adotar companheiro")
	ally.pressed.connect(_adopt_ally)
	col.add_child(ally)
	var wear := _button("Vestir próxima skin de prêmio")
	wear.pressed.connect(_wear_next)
	col.add_child(wear)
	var stun := _button("Atordoar o mais perto")
	stun.pressed.connect(_stun_nearest)
	col.add_child(stun)
	var offer := _button("Oferecer um companheiro")
	offer.pressed.connect(_offer_ally)
	col.add_child(offer)
	var ally_mode := _button("Modo dos companheiros")
	ally_mode.pressed.connect(_cycle_ally_mode)
	col.add_child(ally_mode)
	var attack := _button("Escolher ataque")
	attack.name = "PickMove"
	attack.pressed.connect(_pick_move)
	col.add_child(attack)
	var buff := _button("Dar potenciador")
	buff.pressed.connect(_give_buff)
	col.add_child(buff)
	var wipe := _button("Matar selvagens")
	wipe.pressed.connect(_wipe)
	col.add_child(wipe)
	_speed = Label.new()
	_speed.text = "Velocidade do jogo: 1×"
	_speed.add_theme_font_size_override("font_size", 12)
	_speed.add_theme_color_override("font_color", Color("ffb020"))
	col.add_child(_speed)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	col.add_child(row)
	for scale in _SCALES:
		var pace := _button("%s×" % _num(scale))
		pace.custom_minimum_size = Vector2(48, 28)
		pace.pressed.connect(_set_speed.bind(scale))
		row.add_child(pace)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F3:
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	_box.visible = not _box.visible


func _pick_move() -> void:
	_main.visible = false
	_picker.visible = true
	_picker.open()


func _show_main() -> void:
	_picker.visible = false
	_main.visible = true


## Equipa o próximo potenciador do catálogo (ids em ordem) numa vaga livre; com as vagas cheias, troca o mais antigo.
## Só para testar o motor enquanto as cartas de nível não oferecem potenciadores (plano potenciadores, T1).
## Adota o próximo Pokémon da lista como companheiro (troca o mais antigo se o time estiver cheio). Só para testar o
## companheiro enquanto a captura não existe (plano companheiros-captura, T2).
func _adopt_ally() -> void:
	var team := AllyTeam.of(get_tree())
	if team == null:
		return
	_ally_next = (_ally_next + 1) % ALLY_DEX.size()
	team.adopt(ALLY_DEX[_ally_next], Ivs.roll(Rng.ally), -1, [] as Array[AllyTrait], 0)


## Troca só o desenho do jogador pela próxima skin de prêmio (Kanto e Johto); cada uma aparece normal e depois brilhante.
func _wear_next() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var looks: Array[Array] = []
	for sk in Skins.all():
		if str(sk.how.get("via", "")) in ["secret", "site"]:
			for d in sk.dex:
				looks.append([d, sk.id])
	var look: Array = looks[(_wear_at / 2) % looks.size()]
	player.call("debug_wear", look[0], look[1], _wear_at % 2 == 1)
	_wear_at += 1


## Abre a tela de comparação com o próximo Pokémon da lista, sem passar pela captura.
func _offer_ally() -> void:
	var capture := AllyCapture.of(get_tree())
	if capture != null:
		_ally_next = (_ally_next + 1) % ALLY_DEX.size()
		capture.debug_offer(ALLY_DEX[_ally_next])


## Derruba o inimigo mais perto e o deixa atordoado, para testar a captura.
func _stun_nearest() -> void:
	var capture := AllyCapture.of(get_tree())
	if capture != null:
		capture.debug_stun_nearest()


## Passa todos os companheiros para o próximo modo.
func _cycle_ally_mode() -> void:
	var team := AllyTeam.of(get_tree())
	if team == null:
		return
	for a in team.allies:
		a.set_mode((a.mode + 1) % RunAlly.MODE_NAMES.size())


func _give_buff() -> void:
	var player := get_tree().get_first_node_in_group("player")
	var bag: Node = player.get_node_or_null("MoveBag") if player else null
	if bag == null:
		return
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	var ids: Array[String] = []
	for id in catalog:
		if str((catalog[id] as Dictionary).get("kind", "")) == "buff":
			ids.append(str(id))
	var owned: Array = bag.get("buffs")
	while true:
		_buff_next = (_buff_next + 1) % ids.size()
		var id := ids[_buff_next]
		if owned.size() >= Balance.buff_max_slots:
			owned.pop_front()
		if bool(bag.call("try_add_buff", id)):
			break


func _toggle_god() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var on := not bool(player.get("dev_god"))
	player.set("dev_god", on)
	_god.text = "Invulnerável: ligado" if on else "Invulnerável: desligado"


func _rift() -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run and run.has_method("debug_open_rift"):
		run.call("debug_open_rift")


func _mew_rift() -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run and run.has_method("debug_mew_rift"):
		run.call("debug_mew_rift")


func _moltres_rift() -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run and run.has_method("debug_moltres_rift"):
		run.call("debug_moltres_rift")


func _articuno_rift() -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run and run.has_method("debug_articuno_rift"):
		run.call("debug_articuno_rift")


func _zapdos_rift() -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run and run.has_method("debug_zapdos_rift"):
		run.call("debug_zapdos_rift")


func _evolve() -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run and run.has_method("debug_evolve"):
		run.call("debug_evolve")


func _level() -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run and run.has_method("debug_level"):
		run.call("debug_level")


func _heal() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	player.set("hp", float(player.get("max_hp")))


func _boss() -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run and run.has_method("debug_to_boss"):
		run.call("debug_to_boss")


func _skip() -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run and run.has_method("debug_add_time"):
		run.call("debug_add_time", 60.0)


func _wipe() -> void:
	var foes := PackedInt32Array()
	foes.resize(Combat.MAX_REFS)
	var n := Combat.all(foes)
	for k in n:
		var node := Combat.node_of(foes[k])
		if node != null and (node.is_in_group("boss") or node.is_in_group("target")):
			continue
		Combat.hurt(foes[k], 999999.0, "Teste")


func _set_speed(scale: float) -> void:
	_scale = scale
	Engine.time_scale = scale
	_speed.text = "Velocidade do jogo: %s×" % _num(scale)


func _exit_tree() -> void:
	if is_equal_approx(Engine.time_scale, _scale) and not is_equal_approx(_scale, 1.0):
		Engine.time_scale = 1.0


func _num(scale: float) -> String:
	if is_equal_approx(scale, 0.5):
		return "0,5"
	return str(int(scale))


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 32)
	_paint(button, false)
	return button


func _paint(button: Button, accent: bool) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.16, 0.12, 0.08) if accent else Color(0.12, 0.13, 0.16)
	box.border_color = Color("ffb020")
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, box)
	button.add_theme_color_override("font_color", Color("ffb020"))
	button.add_theme_color_override("font_hover_color", Color(1, 0.85, 0.45))
	button.add_theme_font_size_override("font_size", 13)
