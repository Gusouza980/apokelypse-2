class_name PaperCard
extends Control

## Ficha de papel da Tenda de Pesquisa (plano hud-melhorias, T2): papel claro com contorno escuro, linhas de
## caderno, sombra no quadro e uma fita no alto, desenhada em código numa grade de PX px (sem imagem).
## Os filhos (ícone, textos, marcas) entram por cima; `accent` põe uma faixa de cor na borda esquerda.

const PX := 3.0
const INK := Color("1a0f08")
const PAPER := Color("efe2bd")
const PAPER_LINE := Color("d6c597")
const TAPE := Color("c9b27a")
const TAPE_EDGE := Color("8a7448")

## Fita presa no alto (o menu de pausa usa a ficha sem fita, colada às abas).
var tape := true:
	set(v):
		tape = v
		queue_redraw()
## Cor da faixa da borda esquerda (transparente = sem faixa).
var accent := Color(0, 0, 0, 0):
	set(v):
		accent = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	if size.x < PX * 8.0 or size.y < PX * 8.0:
		return
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(Rect2(r.position + Vector2(PX, PX + 1.0), r.size), Color(0, 0, 0, 0.42))
	draw_rect(r, INK)
	draw_rect(r.grow(-PX), PAPER)
	var y := PX + 30.0
	while y < size.y - PX - 6.0:
		draw_rect(Rect2(PX + 6.0, y, size.x - PX * 2.0 - 12.0, 1.0), PAPER_LINE)
		y += 24.0
	if accent.a > 0.0:
		draw_rect(Rect2(PX, PX, PX * 2.0, size.y - PX * 2.0), accent)
		draw_rect(Rect2(PX * 3.0, PX, 1.0, size.y - PX * 2.0), INK)
	# Fita presa no alto, um pouco torta de propósito não: reta, para a grade de pixels ficar limpa.
	if not tape:
		return
	var strip := Rect2(size.x * 0.5 - PX * 9.0, -PX * 2.5, PX * 18.0, PX * 5.0)
	draw_rect(strip.grow(1.0), TAPE_EDGE)
	draw_rect(strip, TAPE)
	draw_rect(Rect2(strip.position + Vector2(0, 1), Vector2(strip.size.x, 2.0)), TAPE.lightened(0.25))
