extends HudPiece

## Aviso de medalha de maestria durante a run (plano 2026-12-09-maestria, "Ajustes pós-aprovação", B). No web a medalha só
## sai no fim da run (mastery.js endRun) e aqui também: este aviso só conta que os abates desta run já passaram do
## limiar, e diz que a medalha está garantida no fim. Plaquinha de madeira no canto de cima à direita, abaixo do clima
## (hud_weather.gd: 150 + 44), encostada na direita: as 3 medalhas do tipo (a nova com aro dourado), "Medalha de Fogo!"
## na cor do tipo (secundário: "Medalha de Voador · secundário") e "Maestria Nv. 4 · garantida ao fim da run". Entra
## deslizando da direita, fica HOLD s e sai; vários na fila, um de cada vez. Não pausa nada. Som: Sfx.LEVELUP.
##
## Custo: os limiares saem de Mastery.run_goals uma vez, quando a run e o RunConfig aparecem (simula o end_run numa
## cópia do save). Por quadro, uma comparação de inteiro (abates da run contra o próximo limiar); só redesenha durante
## a entrada e a saída.

const RIGHT := 10.0
const TOP := 202.0 ## abaixo do indicador do clima (150 + 44) com folga
const H := 50.0
const PX := HudKit.PX
const TITLE_FONT := 12
const SUB_FONT := 10
const IN_TIME := 0.28
const OUT_TIME := 0.22
const HOLD := 4.5
const SLIDE := 40.0 ## px que a placa desliza ao entrar e sair
const PAD := 12.0

var shown := 0 ## quantos avisos já entraram na tela (checks)
var _goals: Array[Dictionary] = []
var _next := 0
var _armed := false
var _queue: Array[Dictionary] = []
var _cur: Dictionary = {}
var _phase := "" ## "", "in", "hold", "out"
var _t := 0.0
var _title := ""
var _sub := ""
var _tint := Color.WHITE
var _w := 0.0


func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	offset_top = TOP
	offset_bottom = TOP + H
	visible = false


## Limiares desta run (checks).
func goals() -> Array[Dictionary]:
	return _goals


## Título do aviso na tela ("" sem aviso), para os checks.
func shown_title() -> String:
	return _title if _phase == "in" or _phase == "hold" else ""


func shown_sub() -> String:
	return _sub if _phase == "in" or _phase == "hold" else ""


func tick(delta: float) -> void:
	if not _armed:
		if hud.run == null or hud.cfg == null or int(hud.cfg.get("dex")) <= 0:
			return
		_armed = true
		_goals = Mastery.run_goals(int(hud.cfg.get("dex")))
	if _next < _goals.size():
		var kills := int(hud.run.get("kills"))
		while _next < _goals.size() and kills >= int(_goals[_next]["gain"]):
			_queue.append(_goals[_next])
			_next += 1
	if _phase == "":
		if _queue.is_empty():
			return
		_open(_queue.pop_front())
	if get_tree().paused:
		return # o aviso espera a subida de nível e a pausa: o jogador precisa vê-lo
	_t += delta
	if _phase == "in":
		if _t >= IN_TIME:
			_phase = "hold"
			_t = 0.0
		queue_redraw()
	elif _phase == "hold":
		if _t >= HOLD:
			_phase = "out"
			_t = 0.0
	elif _phase == "out":
		if _t >= OUT_TIME:
			_phase = ""
			_t = 0.0
			visible = false
		queue_redraw()
	modulate.a = _open_k()


func _open(g: Dictionary) -> void:
	_cur = g
	var t := str(g["type"])
	_tint = UiIcons.type_color(t)
	_title = ("Medalha de %s · secundário" if bool(g["sec"]) else "Medalha de %s!") % Mastery.type_name(t)
	_sub = "Maestria Nv. %d · garantida ao fim da run" % int(g["lv"])
	var medals := MasteryKit.MEDAL * 3.0 + MasteryKit.MEDAL_GAP * 2.0
	var text_w := maxf(HudKit.text_width(UiStyle.bold, _title, TITLE_FONT), HudKit.text_width(UiStyle.regular, _sub, SUB_FONT))
	_w = ceilf((PAD + medals + PAD + text_w + PAD + PX * 2.0) / PX) * PX
	offset_left = -RIGHT - _w
	offset_right = -RIGHT
	_phase = "in"
	_t = 0.0
	visible = true
	shown += 1
	Sfx.ui(Sfx.LEVELUP)
	queue_redraw()


## 0 fechado, 1 aberto (entrada com freio, saída linear).
func _open_k() -> float:
	if _phase == "in":
		var u := clampf(_t / IN_TIME, 0.0, 1.0)
		return 1.0 - (1.0 - u) * (1.0 - u)
	if _phase == "out":
		return 1.0 - clampf(_t / OUT_TIME, 0.0, 1.0)
	return 1.0


func _draw() -> void:
	if _phase == "":
		return
	HudKit.paint(_paint)


func _paint() -> void:
	var k := _open_k()
	var dx := roundf((1.0 - k) * SLIDE / PX) * PX
	draw_set_transform(Vector2(dx, 0.0))
	var r := Rect2(0, 0, _w, H)
	var inner := HudKit.plate(self, r)
	var mid := inner.position.y + inner.size.y * 0.5
	if HudKit.shapes():
		# Fio na cor do tipo na beira esquerda do miolo.
		draw_rect(Rect2(inner.position, Vector2(PX, inner.size.y)), _tint)
		MasteryKit.draw_medals(self, Vector2(PAD, mid), int(_cur["idx"]) + 1, 1, _tint, Mastery.max_medals)
	var x := PAD + MasteryKit.MEDAL * 3.0 + MasteryKit.MEDAL_GAP * 2.0 + PAD
	HudKit.text(self, UiStyle.bold, Vector2(x, mid - 3.0), _title, TITLE_FONT, _tint.lightened(0.25), 0, 4)
	HudKit.text(self, UiStyle.regular, Vector2(x, mid + 12.0), _sub, SUB_FONT, UiStyle.GOLD, 0, 4)
	draw_set_transform(Vector2.ZERO)
