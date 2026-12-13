class_name HudKit
extends RefCounted

## Peças de desenho da HUD da run (plano 2026-12-03-hud-da-run): placa de madeira, poço, barra com dano
## recente, chip, keycap e texto com contorno, em grade de PX px (1 px de arte = 2 × 2 px de tela). Funções
## estáticas que desenham num CanvasItem dentro do _draw dele; nada aloca além das chamadas de desenho.
## As tintas da madeira são as do quadro do menu de pausa (pause_menu.gd, Board) e da Tenda de Pesquisa.
##
## Passadas: o renderizador junta comandos seguidos que usam a mesma textura numa chamada de desenho, e cada
## tamanho de fonte (e cada contorno) tem a sua. Por isso uma peça desenha em PASSES: primeiro as formas e
## ícones, depois todos os contornos de texto, depois os textos, um tamanho de fonte por vez (`paint` abaixo).
## Fora de `paint` (pass_id = ALL), cada função desenha tudo de uma vez.

const PX := 2.0
const INK := Color("1a0f08")
const WOOD := Color("57391c")
const WOOD_HI := Color("7d5230")
const WOOD_LO := Color("2e1d0f")
const GRAIN := Color("3d2815")
const RIVET := UiStyle.GOLD
## Miolo das placas: o verde-escuro do bosque (UiStyle.PANEL) quase opaco, para ler sobre chão claro e escuro.
const PANEL := Color(0.063, 0.11, 0.078, 0.95)
const PANEL_HI := Color("1b3322")
const WELL := Color("08100b")
const SHADOW := Color(0, 0, 0, 0.42)
## Vida: verde → amarelo → vermelho (limites em HP_MID_AT e HP_LOW_AT da fração de vida).
const HP_GOOD := Color("5fd068")
const HP_MID := Color("f2c23a")
const HP_LOW := Color("ff5a4a")
const HP_MID_AT := 0.5
const HP_LOW_AT := 0.25
## Trecho de dano recente que escoa atrás da barra.
const TRAIL := Color("fff1c9")
const XP_FILL := Color("5ab8ff")
const XP_FILL_HI := Color("a98bff")

enum { ALL, SHAPES, OUTLINE, FILL }
## Tamanhos de fonte da HUD; na passada dos textos, um de cada vez.
const SIZES: Array[int] = [8, 10, 12, 16, 20, 24]
static var pass_id := ALL
static var pass_size := 0


## Desenha `painter` (o _paint de uma peça) nas passadas, em ordem: formas, contornos, textos por tamanho.
static func paint(painter: Callable) -> void:
	pass_id = SHAPES
	painter.call()
	pass_id = OUTLINE
	painter.call()
	pass_id = FILL
	for fs in SIZES:
		pass_size = fs
		painter.call()
	pass_id = ALL
	pass_size = 0


## true na passada dos textos deste tamanho (ou fora das passadas).
static func fills(font_size: int) -> bool:
	return pass_id == ALL or (pass_id == FILL and (pass_size == 0 or pass_size == font_size))


## true na passada das formas (retângulos, polígonos, ícones).
static func shapes() -> bool:
	return pass_id == ALL or pass_id == SHAPES


## Placa de madeira: sombra, contorno de tinta, moldura de madeira com luz em cima e sombra embaixo,
## rebites dourados e o miolo. Devolve o retângulo do miolo (8 px para dentro).
static func plate(ci: CanvasItem, r: Rect2, inner: Color = PANEL, rivets := true) -> Rect2:
	var core := r.grow(-PX * 3.0)
	if not shapes():
		return core
	ci.draw_rect(Rect2(r.position + Vector2(PX, PX + 1.0), r.size), SHADOW)
	ci.draw_rect(r, INK)
	ci.draw_rect(r.grow(-PX), WOOD)
	ci.draw_rect(Rect2(r.position.x + PX, r.position.y + PX, r.size.x - PX * 2.0, PX), WOOD_HI)
	ci.draw_rect(Rect2(r.position.x + PX, r.end.y - PX * 2.0, r.size.x - PX * 2.0, PX), WOOD_LO)
	# Veios curtos nas laterais da moldura.
	var y := r.position.y + PX * 4.0
	while y < r.end.y - PX * 4.0:
		ci.draw_rect(Rect2(r.position.x + PX, y, PX, PX * 2.0), GRAIN)
		ci.draw_rect(Rect2(r.end.x - PX * 2.0, y + PX * 3.0, PX, PX * 2.0), GRAIN)
		y += PX * 9.0
	ci.draw_rect(core.grow(PX), INK)
	ci.draw_rect(core, inner)
	ci.draw_rect(Rect2(core.position, Vector2(core.size.x, PX)), Color(PANEL_HI, inner.a))
	if rivets:
		var dot := Vector2(PX, PX)
		ci.draw_rect(Rect2(r.position + dot, dot), RIVET)
		ci.draw_rect(Rect2(Vector2(r.end.x - PX * 2.0, r.position.y + PX), dot), RIVET)
		ci.draw_rect(Rect2(Vector2(r.position.x + PX, r.end.y - PX * 2.0), dot), RIVET)
		ci.draw_rect(Rect2(r.end - dot * 2.0, dot), RIVET)
	return core


## Poço rebaixado (vaga do dock, retrato): contorno de tinta, fundo escuro e sombra interna em cima.
static func well(ci: CanvasItem, r: Rect2, fill: Color = WELL, edge: Color = INK) -> void:
	if not shapes():
		return
	ci.draw_rect(r, edge)
	ci.draw_rect(r.grow(-PX), fill)
	ci.draw_rect(Rect2(r.position + Vector2(PX, PX), Vector2(r.size.x - PX * 2.0, PX)), Color(0, 0, 0, 0.45))


## Chip de cor (tipo, modo): contorno de tinta, cor e um fio de luz em cima. Devolve a largura usada.
static func chip(ci: CanvasItem, pos: Vector2, text: String, font_size: int, fill: Color, ink: Color = Color.WHITE, h := 16.0) -> float:
	var w := text_width(UiStyle.bold, text, font_size) + PX * 6.0
	if shapes():
		var r := Rect2(pos, Vector2(w, h))
		ci.draw_rect(r, INK)
		ci.draw_rect(r.grow(-PX), fill)
		ci.draw_rect(Rect2(r.position + Vector2(PX, PX), Vector2(w - PX * 2.0, PX)), fill.lightened(0.3))
	if fills(font_size):
		var base := roundf(pos.y + (h + float(font_size) * 0.72) * 0.5)
		ci.draw_string(UiStyle.bold, Vector2(pos.x + PX * 3.0, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
	return w


## Barra grossa com dano recente: `trail` (≥ frac) é o trecho claro que ainda não escoou; `flash` (0–1)
## clareia o preenchimento logo depois do golpe; `notches` riscos de divisão (0 = nenhum).
static func bar(ci: CanvasItem, r: Rect2, frac: float, trail: float, fill: Color, flash := 0.0, notches := 0) -> void:
	if not shapes():
		return
	ci.draw_rect(r, INK)
	var well_r := r.grow(-PX)
	ci.draw_rect(well_r, WELL)
	var full := well_r.size.x
	var tw := floorf(full * clampf(trail, 0.0, 1.0) / PX) * PX
	var fw := floorf(full * clampf(frac, 0.0, 1.0) / PX) * PX
	if frac > 0.0 and fw < PX:
		fw = PX
	if tw > fw:
		ci.draw_rect(Rect2(well_r.position.x + fw, well_r.position.y, tw - fw, well_r.size.y), TRAIL)
	if fw > 0.0:
		var col := fill.lerp(Color.WHITE, clampf(flash, 0.0, 1.0) * 0.7)
		ci.draw_rect(Rect2(well_r.position, Vector2(fw, well_r.size.y)), col)
		ci.draw_rect(Rect2(well_r.position, Vector2(fw, PX)), col.lightened(0.35))
		if well_r.size.y >= PX * 4.0:
			ci.draw_rect(Rect2(well_r.position.x, well_r.end.y - PX, fw, PX), col.darkened(0.3))
	if notches > 1:
		for i in range(1, notches):
			var x := well_r.position.x + floorf(full * float(i) / float(notches) / PX) * PX
			ci.draw_rect(Rect2(x, well_r.position.y + PX, PX * 0.5, well_r.size.y - PX * 2.0), Color(INK, 0.35))


## Cor da vida pela fração (verde, amarelo, vermelho).
static func hp_color(frac: float) -> Color:
	if frac <= HP_LOW_AT:
		return HP_LOW
	if frac <= HP_MID_AT:
		return HP_MID
	return HP_GOOD


## Texto com contorno de tinta (legível sobre chão claro e escuro). `align`: 0 esquerda, 1 centro, 2 direita
## em relação a pos.x; pos.y é a linha de base.
static func text(ci: CanvasItem, font: Font, pos: Vector2, s: String, font_size: int, color: Color, align := 0, outline := 4, edge: Color = INK) -> void:
	if pass_id == SHAPES or (pass_id == OUTLINE and outline <= 0):
		return
	var at := pos
	if align != 0:
		var w := text_width(font, s, font_size)
		at.x -= w * (0.5 if align == 1 else 1.0)
	at = at.round()
	if outline > 0 and pass_id != FILL:
		ci.draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, edge)
	if pass_id != OUTLINE and fills(font_size):
		ci.draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static func text_width(font: Font, s: String, font_size: int) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## Keycap (como o rodapé do menu de pausa): tecla em relevo com a letra. Devolve a largura.
static func keycap(ci: CanvasItem, pos: Vector2, key: String, font_size := 10) -> float:
	var kw := text_width(UiStyle.bold, key, font_size)
	var w := maxf(20.0, kw + PX * 6.0)
	if shapes():
		var r := Rect2(pos, Vector2(w, 20.0))
		ci.draw_rect(r, INK)
		ci.draw_rect(Rect2(r.position + Vector2(PX, PX), Vector2(w - PX * 2.0, 20.0 - PX * 2.0)), UiStyle.EDGE)
		ci.draw_rect(Rect2(r.position + Vector2(PX, PX), Vector2(w - PX * 2.0, 20.0 - PX * 4.0)), UiStyle.PANEL_HI)
		ci.draw_rect(Rect2(r.position + Vector2(PX, PX), Vector2(w - PX * 2.0, PX)), UiStyle.EDGE_HI)
	if fills(font_size):
		ci.draw_string(UiStyle.bold, Vector2(pos.x + (w - kw) * 0.5, pos.y + 13.0).round(), key,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UiStyle.TEXT)
	return w


## Ícone de pixel ampliado inteiro (12 × 12 → 24 × 24, 16 × 16 → 32 × 32) sem borrar.
static func icon(ci: CanvasItem, tex: Texture2D, pos: Vector2, side: float, tint: Color = Color.WHITE) -> void:
	if tex and shapes():
		ci.draw_texture_rect(tex, Rect2(pos.round(), Vector2(side, side)), false, tint)


## "m:ss" (sem alocar nada além da String devolvida; chamar só quando o segundo muda).
static func mmss(secs: int) -> String:
	var s := maxi(0, secs)
	return "%d:%02d" % [floori(s / 60.0), s % 60]


static var _portraits: Dictionary = {} ## dex (negativo = brilhante) -> AtlasTexture (ou null)


## Retrato de HUD da espécie `dex`: o quadro 0 da folha Idle (de frente) recortado no que tem pixel, como AtlasTexture
## (cartão do parceiro, cartões dos companheiros, aba Companheiros). Lido uma vez por espécie; null se não há folha.
## `shiny`: a folha brilhante (só o Pokémon que o jogador joga; sem folha brilhante, a normal).
## `skin`: a skin do jogador (Skins; plano skins-e-shinies-do-web, F2), com a geometria própria quando a skin tem.
static func idle_portrait(dex: int, shiny := false, skin := "") -> AtlasTexture:
	var lit := shiny and PokemonSprites.has_shiny(dex)
	var eff := Skins.effective(skin, shiny) if skin != "" and Skins.dex_has(dex, skin) else ""
	var key: Variant = (-dex if lit else dex) if eff == "" else "%d/%s/%d" % [dex, eff, int(shiny)]
	if _portraits.has(key):
		return _portraits[key] as AtlasTexture
	_portraits[key] = null
	var path := Skins.sheet_path(dex, eff, "Idle", shiny) if eff != "" else PokemonSprites.icon_path(dex, lit)
	if not ResourceLoader.exists(path):
		return null
	var meta: Dictionary = (Skins.book(dex, eff).get("Idle", {}) as Dictionary) if eff != "" else {}
	if meta.is_empty() and dex == 4:
		meta = PmdSprite.SHEETS.get("Idle", {})
	if meta.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
		if parsed is Dictionary:
			meta = ((parsed as Dictionary).get(str(dex), {}) as Dictionary).get("Idle", {})
	if meta.is_empty():
		return null
	var tex := load(path) as Texture2D
	if tex == null:
		return null
	var frame := Rect2i(0, 0, int(meta.get("w", 32)), int(meta.get("h", 32)))
	var used := frame
	var img := tex.get_image()
	if img:
		if img.is_compressed():
			img.decompress()
		var cut := img.get_region(frame).get_used_rect()
		if cut.size.x > 0 and cut.size.y > 0:
			used = Rect2i(frame.position + cut.position, cut.size)
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(used)
	_portraits[key] = atlas
	return atlas


## Onde desenhar `portrait` dentro de `box` (escala inteira de 1 a `max_k` que cabe, pés a `foot` px do fundo).
static func portrait_rect(portrait: Texture2D, box: Rect2, pad: float, foot: float, max_k := 3.0) -> Rect2:
	var used := portrait.get_size()
	var room := box.size - Vector2(pad, pad)
	var k := clampf(floorf(minf(room.x / used.x, room.y / used.y)), 1.0, max_k)
	if used.x > room.x or used.y > room.y:
		k = minf(room.x / used.x, room.y / used.y)
	var dst := used * k
	return Rect2(Vector2(box.position.x + (box.size.x - dst.x) * 0.5, box.end.y - foot - dst.y).round(), dst)
