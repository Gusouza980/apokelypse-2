extends HudPiece

## Aviso da megaevolução na HUD (plano 2026-12-08-megaevolucao, M3; decisão 1 do dono: o jogador dispara). Só aparece
## quando MegaRun.ready_changed(true): no canto de baixo à direita (livre: o dock fica no meio, a bolsa e os objetos
## em cima), um anel de pixels de arco-íris que pulsa em volta da megapedra equipada, "MEGA!" em cima e a tecla da
## ação (MegaRun.ACTION, F / Y) embaixo. Clicar no anel também dispara. Some quando a mega entra (ready_changed(false)).
## Também leva o aviso da megapedra achada (MegaRun.stone_found, M4) para a fila de avisos do Journal.
##
## Custo: escondida, `tick` só confere a ligação com a MegaRun a cada POLL s. À mostra, redesenha só quando o degrau
## do pulso muda (STEP_HZ por segundo), ~90 retângulos de 2 px.

const MegaCine := preload("res://scripts/mega_cinematic.gd")
const CineKit := preload("res://scripts/cine_kit.gd")
const RIGHT := 18.0
const BOTTOM := 34.0 ## acima do contador de FPS (GameSettings)
const SIZE := Vector2(92, 112)
const CENTER := Vector2(46, 56)
const PX := HudKit.PX
const RING := 17 ## raio do anel em px de arte
const ICON := 28.0 ## megapedra 14 × 14 de arte em 28 px
const STEP_HZ := 12.0
const POP := 0.3
const POLL := 0.25
const RAINBOW: Array[Color] = [Color("ff4570"), Color("ff9438"), Color("ffe34d"), Color("6deb73"), Color("4dd6ff"), Color("737aff"), Color("db6bff")]

var redraws := 0 ## quantas vezes a peça pediu redesenho (checks)
var _run: Node
var _poll := 0.0
var _armed := false
var _t := 0.0
var _step := -1
var _icon: Texture2D
var _key := "F"
var _cells := PackedVector2Array() ## células do anel (px de arte a partir do centro)
var _cell_a := PackedFloat32Array() ## ângulo de cada célula (fração de volta)


func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -RIGHT - SIZE.x
	offset_right = -RIGHT
	offset_top = -BOTTOM - SIZE.y
	offset_bottom = -BOTTOM
	visible = false
	for y in range(-RING - 1, RING + 2):
		for x in range(-RING - 1, RING + 2):
			var d := sqrt(float(x * x + y * y))
			if d >= float(RING) - 0.5 and d < float(RING) + 0.5:
				_cells.append(Vector2(x, y))
				_cell_a.append(fposmod(atan2(float(y), float(x)) / TAU, 1.0))


## true com o anel à mostra (checks).
func shown() -> bool:
	return visible and _armed


func tick(delta: float) -> void:
	if _run == null or not is_instance_valid(_run):
		_poll -= delta
		if _poll > 0.0:
			return
		_poll = POLL
		_bind()
		return
	if not visible:
		return
	_t += delta
	var step := int(_t * STEP_HZ)
	if step != _step:
		_step = step
		redraws += 1
		queue_redraw()


func _bind() -> void:
	var p: Node = hud.player
	_run = p.get_node_or_null("MegaRun") if p else null
	if _run == null:
		return
	_run.connect("ready_changed", _on_ready_changed)
	_run.connect("stone_found", _on_stone_found)
	_key = MegaRun.action_label().to_upper()
	_on_ready_changed(bool(_run.get("armed")))


func _on_ready_changed(ready: bool) -> void:
	_armed = ready
	visible = ready
	mouse_filter = Control.MOUSE_FILTER_STOP if ready else Control.MOUSE_FILTER_IGNORE
	_t = 0.0
	_step = -1
	if ready and _icon == null:
		var stone: Dictionary = _run.get("stone")
		var slug := str(MegaEvo.stones.get(int(stone.get("dex", 0)), ""))
		var path := "res://assets/items/mega/%s.png" % slug
		if ResourceLoader.exists(path):
			_icon = MegaCine._pixelize(load(path) as Texture2D, 14, 14)
	if ready:
		queue_redraw()


## Megapedra achada (M4): aviso na fila dos avisos do diário, com o ícone da pedra e a cor da raridade.
func _on_stone_found(dex: int, tier: String) -> void:
	var journal := get_node_or_null("/root/Journal")
	if journal == null:
		return
	var sub := "%s · você tem %d" % [str(MegaEvo.tier_names.get(tier, tier)), MegaEvo.count(dex, tier)]
	journal.call("toast_item", "Megapedra: %s" % MegaEvo.stone_name(dex), sub, MegaEvo.stone_icon_path(dex), MegaEvo.tier_color(tier))


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _run != null:
		if bool(_run.call("request")):
			accept_event()


func _has_point(point: Vector2) -> bool:
	return point.distance_squared_to(CENTER) <= (float(RING) * PX + 6.0) * (float(RING) * PX + 6.0)


func _draw() -> void:
	if not _armed:
		return
	var pop := clampf(_t / POP, 0.0, 1.0)
	var beat := 0.5 + 0.5 * sin(_t * TAU * 1.2) ## ~1,2 pulso por segundo
	var swell := 1 if beat > 0.66 else 0
	var spin := _t * 0.35
	# poço escuro com a pedra
	var well := float(RING - 3) * PX
	draw_circle(CENTER, well + PX, HudKit.INK)
	draw_circle(CENTER, well, Color(0.09, 0.05, 0.16, 0.92))
	# halo pontilhado de fora, aceso no pulso
	if swell == 1:
		for i in _cells.size():
			if i % 2 == 0:
				draw_rect(Rect2(CENTER + _cells[i] * PX * (float(RING + 3) / float(RING)) - Vector2(PX, PX) * 0.5, Vector2(PX, PX)).abs(), Color(1, 0.8, 0.95, 0.55))
	# anel: tinta por fora e por dentro, arco-íris girando no meio
	var k := (float(RING + swell) / float(RING)) * (0.6 + 0.4 * CineKit.back_out(pop))
	for i in _cells.size():
		var at := (CENTER + _cells[i] * PX * k).floor()
		draw_rect(Rect2(at - Vector2(PX, PX), Vector2(PX * 3.0, PX * 3.0)), HudKit.INK)
	for i in _cells.size():
		var at := (CENTER + _cells[i] * PX * k).floor()
		var c := RAINBOW[int(fposmod(_cell_a[i] + spin, 1.0) * float(RAINBOW.size())) % RAINBOW.size()]
		if swell == 1:
			c = c.lightened(0.35)
		draw_rect(Rect2(at - Vector2(PX * 0.5, PX * 0.5), Vector2(PX * 2.0, PX * 2.0)), c)
	if _icon:
		var side := ICON if pop >= 1.0 else ICON * 0.5
		draw_texture_rect(_icon, Rect2((CENTER - Vector2(side, side) * 0.5).floor(), Vector2(side, side)), false)
	# brilho em cruz na pedra, no pulso
	if swell == 1:
		var s := CENTER + Vector2(8, -9)
		draw_rect(Rect2(s.x - PX * 2.0, s.y, PX * 5.0, PX), Color.WHITE)
		draw_rect(Rect2(s.x, s.y - PX * 2.0, PX, PX * 5.0), Color.WHITE)
	HudKit.text(self, UiStyle.bold, Vector2(CENTER.x, 12.0), "MEGA!", 10, UiStyle.GOLD, 1, 4)
	var kw := maxf(20.0, HudKit.text_width(UiStyle.bold, _key, 10) + PX * 6.0)
	HudKit.keycap(self, Vector2(roundf(CENTER.x - kw * 0.5), SIZE.y - 20.0), _key, 10)

