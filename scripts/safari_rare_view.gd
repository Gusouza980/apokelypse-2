extends "res://scripts/stunned_mon_view.gd"

## Visual do raro da Zona Safari (plano 2026-12-22-kanto-mapas-secretos, S2v). Um desenho por estado de SafariRare:
## no capim, a moita que se abre, joga palha, solta codornas e treme o chão; pastando, a Safari Ball sobre a cabeça e o anel do
## tempo; com o jogador perto demais, exclamação, suor e o anel vermelho; comendo, ele abaixa e mastiga; atordoado, as
## estrelas de sempre; fugindo, a poeira. Peça única (até 2 vivos): um _draw, animação em passos.

const ART := preload("res://assets/maps/safari_hunt.png")
const CLUMP := Vector2(48, 40)
const CELL := Vector2(32, 32)
const BALL := Rect2(128, 0, 16, 16)
const FRUIT := Rect2(144, 0, 16, 16)
const BIRDS := 3
const RIPPLE := Color("fff0b4")
const ALERT := Color("ff5a3c")

var _rare: SafariRare
var _mode := -1
var _mode_t := 0.0
var _fresh := false ## acabou de sair da moita


func bind(mon: StunnedMon) -> void:
	super.bind(mon)
	_rare = mon as SafariRare


func _process(delta: float) -> void:
	if _rare == null or not _rare.visible:
		return
	if _rare.mode != _mode:
		_fresh = _mode == SafariRare.RUSTLE
		_mode = _rare.mode
		_mode_t = 0.0
		if _sprite != null:
			_sprite.modulate = Color.WHITE
			_sprite.offset = Vector2.ZERO
	_mode_t += delta
	match _mode:
		SafariRare.STUNNED:
			super._process(delta)
			return
		SafariRare.EATING:
			# Mastiga: desce e sobe 1 px de arte, com uma pausa a cada três mordidas.
			_sprite.offset.y = 1.0 if _bite() else 0.0
		SafariRare.GRAZE:
			_sprite.offset.x = (0.5 if fmod(_mode_t * 20.0, 2.0) < 1.0 else -0.5) if _rare.hurried else 0.0
	_t += delta
	queue_redraw()


func _bite() -> bool:
	return fmod(_mode_t, 1.5) < 1.05 and fmod(_mode_t, 0.35) < 0.17


func _draw() -> void:
	if _rare == null:
		return
	match _mode:
		SafariRare.RUSTLE:
			_draw_rustle()
		SafariRare.GRAZE:
			_draw_burst()
			_draw_ring()
			if _rare.hurried:
				_draw_alarm()
			else:
				_draw_badge(BALL)
			if _rare.near:
				_draw_prompt()
		SafariRare.EATING:
			_draw_ring()
			_draw_crumbs()
			_draw_badge(FRUIT)
			if _rare.near:
				_draw_prompt()
		SafariRare.STUNNED:
			super._draw()
		SafariRare.FLEEING:
			for k in 4:
				_dust(Vector2(-_rare_dir().x, -_rare_dir().y * 0.6) * (14.0 + k * 22.0), int(_mode_t * 12.0) - k + 1)


func _rare_dir() -> Vector2:
	return _rare._dir


func _dust(at: Vector2, f: int) -> void:
	if f >= 0 and f < 6:
		draw_texture_rect_region(ART, Rect2(_snap(at) - CELL, CELL * 2.0), Rect2(Vector2(f * 32, 72), CELL))


## Dois segundos de capim mexendo. O tremor acelera; a moita tem o dobro do tamanho das touceiras em volta e é a única coisa
## verde-limão do capinzal.
func _draw_rustle() -> void:
	var u := clampf(_mode_t / maxf(_rare.hunt.rustle_s, 0.1), 0.0, 1.0)
	# O chão treme em anéis de traços que abrem.
	for k in 3:
		var w := fmod(_mode_t * 0.9 + k / 3.0, 1.0)
		for i in 20:
			var a := TAU * (float(i) + k * 0.5) / 20.0
			var p := _snap(Vector2(cos(a) * (44.0 + w * 52.0), sin(a) * (17.0 + w * 20.0)))
			var tick := Vector2(PX * (5.0 - floorf(w * 4.0)), PX)
			draw_rect(Rect2(p + Vector2(0, PX), tick), RING_OFF)
			draw_rect(Rect2(p, tick), RIPPLE if w < 0.7 else Color("d8b465"))
	var f := int(_mode_t * (9.0 + u * 5.0)) % 6
	_dust(Vector2(-34, 0), int(_mode_t * 10.0) % 8)
	_dust(Vector2(34, 0), (int(_mode_t * 10.0) + 4) % 8)
	var hop := Vector2(0, -PX if f == 2 or f == 4 else 0.0)
	draw_texture_rect_region(ART, Rect2(Vector2(-48, -72) + hop, CLUMP * 2.0), Rect2(Vector2(f * 48, 32), CLUMP))
	# Codornas espantadas: saem uma atrás da outra e somem no alto.
	for k in BIRDS:
		var t := _mode_t - 0.15 - k * 0.28
		if t < 0.0 or t > 1.1:
			continue
		var side := -1.0 if k == 1 else 1.0
		var at := _snap(Vector2(side * (10.0 + t * (92.0 + k * 18.0)), -44.0 - t * 104.0 + t * t * 22.0))
		draw_set_transform(at, 0.0, Vector2(side, 1.0))
		draw_texture_rect_region(ART, Rect2(-48, -48, 96, 96), Rect2(Vector2((int(t * 16.0) % 3) * 48, 108), Vector2(48, 48)))
		draw_set_transform(Vector2.ZERO)


## A saída: a moita se desfaz em poeira.
func _draw_burst() -> void:
	if _mode_t > 0.6 or not _fresh:
		return
	for k in 5:
		var a := TAU * k / 5.0
		_dust(Vector2(cos(a) * 34.0, sin(a) * 13.0 - 6.0), int(_mode_t * 11.0))


## Selo acima da cabeça, boiando em passos: a Safari Ball (dá para capturar) ou a fruta.
func _draw_badge(src: Rect2) -> void:
	var y := -_head - 34.0 - (PX if fmod(_t, 0.9) < 0.45 else 0.0)
	draw_texture_rect_region(ART, Rect2(_snap(Vector2(-16, y)), Vector2(32, 32)), src)


func _draw_crumbs() -> void:
	for k in 6:
		var t := fmod(_mode_t * 1.9 + k * 0.17, 1.0)
		var side := -1.0 if k % 2 == 0 else 1.0
		var p := _snap(Vector2(24.0 + side * (4.0 + t * (10.0 + k * 2.0)), -6.0 - sin(t * PI) * 16.0 + t * 14.0))
		draw_rect(Rect2(p, Vector2(PX * 1.0, PX)), Color("f0704a") if k % 3 else Color("ffe9b8"))


## Percebeu o jogador: exclamação grande, gotas de suor e três riscos de susto.
func _draw_alarm() -> void:
	var up := PX if fmod(_mode_t, 0.3) < 0.15 else 0.0
	var at := _snap(Vector2(-PX * 1.5, -_head - 34.0 - up))
	draw_rect(Rect2(at - Vector2(PX, PX), Vector2(PX * 5.0, PX * 10.0)), HudKit.INK)
	draw_rect(Rect2(at - Vector2(PX, -PX * 9.0), Vector2(PX * 5.0, PX * 5.0)), HudKit.INK)
	draw_rect(Rect2(at, Vector2(PX * 3.0, PX * 8.0)), ALERT)
	draw_rect(Rect2(at, Vector2(PX, PX * 8.0)), Color("ffb08a"))
	draw_rect(Rect2(at + Vector2(0, PX * 10.0), Vector2(PX * 3.0, PX * 3.0)), ALERT)
	for side: float in [-1.0, 1.0]:
		var t := fmod(_mode_t * 1.6 + (0.5 if side > 0.0 else 0.0), 1.0)
		var p := _snap(Vector2(side * (14.0 + t * 12.0), -_head + 6.0 + t * t * 18.0))
		draw_rect(Rect2(p - Vector2(PX, PX), Vector2(PX * 4.0, PX * 5.0)), HudKit.INK)
		draw_rect(Rect2(p, Vector2(PX * 2.0, PX * 3.0)), Color("9fe0ff"))
		draw_rect(Rect2(p, Vector2(PX, PX)), Color.WHITE)


## Anel do tempo: vermelho e piscando enquanto a pressa o gasta; verde e parado enquanto come.
func _draw_ring() -> void:
	var f := _rare.fraction()
	var col := HudKit.HP_GOOD if f > 0.5 else (HudKit.HP_MID if f > LOW else HudKit.HP_LOW)
	if _mode == SafariRare.EATING:
		col = HudKit.HP_GOOD
	elif _rare.hurried:
		col = ALERT if fmod(_mode_t, 0.24) < 0.14 else Color("ffd36b")
	var lit := int(ceilf(f * float(RING_DOTS)))
	for i in RING_DOTS:
		var a := -PI * 0.5 + TAU * float(i) / float(RING_DOTS)
		var p := _snap(Vector2(cos(a) * RING.x * 1.25, sin(a) * RING.y * 1.25))
		draw_rect(Rect2(p - Vector2(PX * 0.5, PX * 0.5), Vector2(PX * 2.0, PX * 2.0)), RING_OFF)
		if i < lit:
			draw_rect(Rect2(p, Vector2(PX, PX)), col)
