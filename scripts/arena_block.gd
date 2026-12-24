class_name ArenaBlock
extends Node2D

## Uma peça de pedra da arena do ginásio (plano docs/plans/2026-12-09-kanto.md, fatia K3): rocha fixa ('#') ou muro de
## um grupo que abre e fecha (letra do layout). Peça única do mapa (nó permitido, CLAUDE.md 1.1: uma arena tem ~15).
## Fica no mundo com Y-sort pelo pé (a borda de baixo do retângulo de tiles), então quem passa atrás é coberto. A colisão
## não é daqui: é a ArenaGrid (tiles). O desenho é pixel art pintado uma vez numa Image (px de arte = 2 px de mundo):
## topo com pedras e luz, frente com fiadas de pedra, rachas e pé escuro; a rocha fixa tem o topo irregular. O muro sobe
## do chão (`rise` 0..1 mostra a parte de cima da imagem acima do chão) e treme enquanto sobe.
## Estilos da arena Elétrica (fatia K5b; `style` da peça em `arena.pieces` nos dados), paleta = 4 tons do aço, o amarelo de
## segurança e a lâmpada:
## - "machine": transformador de aço (isoladores no topo, aletas, placa de perigo, faixa no pé) com lâmpada que pisca;
## - "coil": bobina de Tesla (pedestal de aço, enrolamento de cobre e o toroide no alto);
## - "can": a lata do ginásio de Vermilion (tampa, gomos, faixa amarela com o raio).
## `set_charge` (0..1) acende a peça quando a mecânica a energiza (halo e brilho; a bobina e o transformador).
## Estilos da arena de Planta (fatia K5c), paleta = 4 tons das folhas, a pétala, o miolo e a madeira:
## - "bloom": flor gigante (pétalas com pintas em volta do miolo de pólen, folhas largas na base); `set_charge` = a flor
##   puxando o ar antes de soprar o pólen (halo amarelo);
## - "bed": canteiro de madeira com terra, tulipas e brotos de trepadeira; `set_charge` = a trepadeira saindo (halo verde e
##   o canteiro tremendo).
## Estilos da arena de Veneno (fatia K5d), paleta = laca preta, laca, madeira, madeira clara, papel, roxo do veneno, verde da
## gosma e ferro dos aros:
## - "screen": biombo laqueado de painéis dobrados em zigue-zague, papel com a montanha e a névoa pintadas a tinta roxa;
## - "barrel": barris de veneno (aduelas, aros de ferro, tampa com a gosma roxa transbordando, gota pintada); `set_charge` =
##   o barril chiando antes de soltar o gás (a tampa pula, o barril treme, brilho roxo e verde).
## Estilos da arena Psíquica (fatia K5e), paleta = madeira escura, madeira, madeira clara, dourado, 3 capas de livro, cristal,
## cristal claro, mármore e mármore escuro:
## - "shelf": estante de madeira escura com a cornija dourada e prateleiras de livros (com vãos: os livros que voaram);
## - "crystal": cristais rosados que crescem de um estrado de mármore com aro dourado; o brilho pulsa em volta;
## - "spoon": a estátua da colher torta (prata) sobre o pedestal de mármore com a faixa dourada e o olho psíquico.
## Estilos da arena de Fogo (fatia K5f), paleta = fuligem, tijolo escuro, tijolo, tijolo claro, mármore do friso, obsidiana
## escura, obsidiana, brilho da obsidiana, magma, enxofre e cinza mineral:
## - "ruin": muro em ruínas da mansão de Cinnabar (tijolos chamuscados, friso de mármore quebrado, alto desmoronado e a
##   janela em arco com a brasa lá dentro);
## - "obsidian": agulhas de obsidiana (lascas pretas e vítreas, angulosas, com o brilho violeta) e a racha de magma no pé,
##   que pulsa;
## - "geyser": o cone de minerais do gêiser (degraus de enxofre, ferrugem e cinza) com a boca quente; `set_charge` = o
##   gêiser chiando antes de explodir (a boca acende, treme e solta vapor).
## Estilos da arena de Terra (fatia K5g), paleta = amarelo da máquina, amarelo escuro, aço escuro, aço, aço claro, madeira
## escura, madeira, madeira clara, vermelho Rocket, vidro, cinza e preto:
## - "digger": escavadeira parada na obra (esteiras, cabine amarela com a faixa de perigo e o vidro, o braço com a caçamba
##   de dentes para o norte) e o giroflex âmbar que gira;
## - "vault": cofre de aço do chefe (porta grossa com o disco do segredo, o volante de três raios, dobradiças e rebites);
## - "crate": caixotes da Equipe Rocket (tábuas, cantoneiras de aço, o X de reforço e o R vermelho pintado);
## - "scaffold": andaime baixo de tubos (pranchas em cima, montantes e diagonais vazados na frente).
## Estilo do final da Usina (plano 2026-12-23-zapdos-usina-entrada, S1f):
## Estilo do final das Ilhas Espuma (S3f): "tidewall", muro de grupo pintado em assets/arena/frost/wall.png
## (tools/paint_frost_arena.py); o estado (inteira, rachada) é do FrostArenaArt.
## - "pylon": isolador de porcelana sobre bloco de concreto. Não é pintado aqui: os quadros vêm de
##   assets/arena/plant/pylon.png (tools/paint_plant_arena.gd) e `set_frame` escolhe o estado (0 livre, 1 e 2 carregado,
##   3 e 4 queimado). A sombra e o colar estão pintados no piso.

const PX := 2
const TILE := 32

## Retângulo em tiles do mundo.
var tiles := Rect2i()
var gate := false
var letter := ""
## Altura da frente em px de mundo.
var height := 40.0
## 0 = no chão (aberto), 1 = de pé.
var rise := 1.0
var _tex: Texture2D
var _w := 0 ## px de arte
var _top := 0
var _face := 0
var _shake := 0.0
var style := ""
## Caractere da peça no layout ('' = muro ou rocha '#'), para a mecânica achar as peças dela.
var piece := ""
var charge := 0.0
var _lamp := Color(1.0, 0.3, 0.2)
var _lamp_on := false
var _blink := 0.0
var _glow := Color(1.0, 0.6, 0.85)
## Quadro da folha (só o estilo "pylon").
var frame := 0
const PYLON := preload("res://assets/arena/plant/pylon.png")
## Pilha de pedras do recinto da Safari (estilo "boulder"): quadros maiores que o tile, com o pé em BOULDER_FOOT.
const BOULDER := preload("res://assets/arena/paddock/rock.png")
const BOULDER_CELL := Vector2(64, 72)
const BOULDER_FOOT := Vector2(32, 58)
## Muralha do Articuno (estilo "tidewall"): crista de gelo do mar que rompe a junta do basalto. Em cima da folha, 2 quadros
## deitada (inteira, rachada); embaixo, 2 de pé. Os quadros têm folga em volta da área sólida (a silhueta passa uns px dela)
## e TIDEWALL_FOOT linhas abaixo do pé. `set_frame` escolhe; a sombra e a geada do chão são do FrostArenaArt.
## Poste da arena do Ancião Li (estilo "sproutpost"; tools/paint_sprout_arena.gd): inteiro e rachado (já serviu).
const SPROUTPOST := preload("res://assets/arena/sprout/post.png")
const SPROUTPOST_CELL := Vector2(64, 88)
const SPROUTPOST_FOOT := Vector2(32, 80)
## Obelisco da arena do Enxame (estilo "alphpost"; tools/paint_alph.py): os mesmos quadros e pé em meio da célula.
const ALPHPOST := preload("res://assets/arena/alph/post.png")
const ALPHPOST_CELL := Vector2(64, 100)
const ALPHPOST_FOOT := Vector2(32, 92)
## Pilar espelhado da arena da Whitney (estilo "goldenrodpost"; tools/paint_goldenrod.py): aceso e rachado, apagado.
const GOLDENRODPOST := preload("res://assets/arena/goldenrod/post.png")
const GOLDENRODPOST_CELL := Vector2(64, 88)
const GOLDENRODPOST_FOOT := Vector2(32, 80)
## Castiçal da arena do Morty (estilo "ecruteakpost"; tools/paint_ecruteak.py): apagado e aceso (as chamas são da mecânica).
const ECRUTEAKPOST := preload("res://assets/arena/ecruteak/post.png")
## Alavanca da arena do Chuck (estilo "cianwoodpost"; tools/paint_cianwood.py): pronta, puxada e em descanso.
const CIANWOODPOST := preload("res://assets/arena/cianwood/post.png")
## Braseiro da arena do Pryce (estilo "mahoganypost"; tools/paint_mahogany.py): em brasa e apagado (o fogo é do MahoganyFire).
const MAHOGANYPOST := preload("res://assets/arena/mahogany/post.png")
## Arena do Bugsy (tools/paint_azalea.py): poste de teia (estilo "azaleapost": inteiro, cortado) e o tronco caído (estilo
## "azaleatrunk": inteiro, rachado, com o alvo entalhado).
const AZALEAPOST := preload("res://assets/arena/azalea/post.png")
const AZALEAPOST_CELL := Vector2(64, 88)
const AZALEAPOST_FOOT := Vector2(32, 80)
const AZALEATRUNK := preload("res://assets/arena/azalea/trunk.png")
const AZALEATRUNK_CELL := Vector2(144, 112)
const AZALEATRUNK_FOOT := Vector2(72, 100)
## Arena da Torre Queimada (tools/paint_burned.py): encaixe de pedra das vigas (estilo "burnedpost"). A viga, de pé ou caída, é do
## BurnedBeams: o muro dela tem o estilo "hidden", que só tem colisão.
const BURNEDPOST := preload("res://assets/arena/burned/socket.png")
const BURNEDPOST_CELL := Vector2(48, 56)
const BURNEDPOST_FOOT := Vector2(24, 48)
## Arena da Jasmine (tools/paint_olivine.py): o espelho do farol num bloco de pedra (estilo "olivinepost"). O disco que gira é do
## OlivineMirrorView.
const OLIVINEPOST := preload("res://assets/arena/olivine/post.png")
const OLIVINEPOST_CELL := Vector2(64, 88)
const OLIVINEPOST_FOOT := Vector2(32, 79)
## Arena da Clair (tools/paint_blackthorn.py): a estátua que cospe, virada para o meio (estilos "blackthornpost_e" e "blackthornpost_w").
const BLACKTHORNPOST := preload("res://assets/arena/blackthorn/post.png")
const BLACKTHORNPOST_CELL := Vector2(64, 88)
const BLACKTHORNPOST_FOOT := Vector2(32, 79)
const TIDEWALL := preload("res://assets/arena/frost/wall.png")
const TIDEWALL_LYING := Vector2i(160, 78)
const TIDEWALL_STANDING := Vector2i(48, 190)
const TIDEWALL_FOOT := 6
## Coluna de lava do Moltres (estilo "lavacol", S4f; tools/paint_pyre_sprites.py): 3 quadros quente (a lava escorre e as labaredas da coroa trocam, em passos)
## e 1 fria. Sai da boca do encaixe em LAVACOL_STEPS degraus e afunda do mesmo jeito (só desenho: a colisão é a do grupo).
## `set_frame(1)` mostra a fria. O chão em volta é do PyreArenaArt.
const LAVACOL := preload("res://assets/arena/pyre/column.png")
const LAVACOL_CELL := Vector2i(56, 128)
const LAVACOL_FOOT := 8 ## linhas abaixo do pé da área sólida
const LAVACOL_FRONT := 115 ## linha da frente da boca: daqui para baixo a coluna ainda está dentro dela
const LAVACOL_TALL := 62.0 ## altura do corpo no desenho, em px de arte (mais alta que a frente dos muros comuns)
const LAVACOL_STEPS := 5.0
var _vis := 0.0
var _anim := 0


## `pal`: 4 tons da pedra, do escuro ao claro, e a cor da junta.
func setup(rect: Rect2i, is_gate: bool, group: String, face_px: float, pal: PackedColorArray, ink: Color, look := "") -> void:
	tiles = rect
	style = look
	if style == "machine":
		_lamp = pal[5] if pal.size() > 5 else _lamp
		_blink = PmdHash.unit(rect.position.x, rect.position.y, 541) # cada peça na sua fase
	elif style == "crystal":
		_glow = pal[8] if pal.size() > 8 else _glow
		_blink = PmdHash.unit(rect.position.x, rect.position.y, 542) * TAU
	elif style == "obsidian" or style == "ruin":
		_glow = pal[8] if pal.size() > 8 else Color("#ff6a1e")
		_blink = PmdHash.unit(rect.position.x, rect.position.y, 543) * TAU
	elif style == "digger":
		_glow = Color("#ffae2a")
		_blink = PmdHash.unit(rect.position.x, rect.position.y, 544) * TAU
	gate = is_gate
	letter = group
	height = face_px
	rise = 0.0 if gate else 1.0
	# Pé: meio da borda de baixo do retângulo.
	position = Vector2((rect.position.x + rect.size.x * 0.5) * TILE, (rect.position.y + rect.size.y) * TILE)
	_w = rect.size.x * TILE / PX
	_top = rect.size.y * TILE / PX
	_face = int(face_px) / PX
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if style == "pylon":
		_tex = PYLON
		return
	if style == "boulder":
		_tex = BOULDER
		add_to_group("arena_block") # BodyHalo: a pilha tampa o jogador
		return
	if style == "sproutpost":
		_tex = SPROUTPOST
		add_to_group("arena_block")
		return
	if style == "mahoganypost":
		_tex = MAHOGANYPOST
		add_to_group("arena_block")
		return
	if style == "cianwoodpost":
		_tex = CIANWOODPOST
		add_to_group("arena_block")
		return
	if style == "ecruteakpost":
		_tex = ECRUTEAKPOST
		add_to_group("arena_block")
		return
	if style == "goldenrodpost":
		_tex = GOLDENRODPOST
		add_to_group("arena_block")
		return
	if style == "alphpost":
		_tex = ALPHPOST
		add_to_group("arena_block")
		return
	if style == "azaleapost" or style == "azaleatrunk":
		_tex = AZALEAPOST if style == "azaleapost" else AZALEATRUNK
		add_to_group("arena_block")
		return
	if style == "hidden":
		return
	if style.begins_with("blackthornpost"):
		_tex = BLACKTHORNPOST
		frame = 1 if style.ends_with("_w") else 0
		add_to_group("arena_block")
		return
	if style == "olivinepost":
		_tex = OLIVINEPOST
		add_to_group("arena_block")
		return
	if style == "burnedpost":
		_tex = BURNEDPOST
		return
	if style == "tidewall":
		_tex = TIDEWALL
		return
	if style == "lavacol":
		_tex = LAVACOL
		return
	var img: Image
	match style:
		"machine":
			img = _paint_machine(pal, ink)
		"coil":
			img = _paint_coil(pal, ink)
		"can":
			img = _paint_can(pal, ink)
		"bloom":
			img = _paint_bloom(pal, ink)
		"bed":
			img = _paint_bed(pal, ink)
		"screen":
			img = _paint_screen(pal, ink)
		"barrel":
			img = _paint_barrel(pal, ink)
		"shelf":
			img = _paint_shelf(pal, ink)
		"crystal":
			img = _paint_crystal(pal, ink)
		"spoon":
			img = _paint_spoon(pal, ink)
		"ruin":
			img = _paint_ruin(pal, ink)
		"obsidian":
			img = _paint_obsidian(pal, ink)
		"geyser":
			img = _paint_geyser(pal, ink)
		"digger":
			img = _paint_digger(pal, ink)
		"vault":
			img = _paint_vault(pal, ink)
		"crate":
			img = _paint_crate(pal, ink)
		"scaffold":
			img = _paint_scaffold(pal, ink)
		_:
			img = _paint(pal, ink)
	_tex = ImageTexture.create_from_image(img)


func set_frame(f: int) -> void:
	if f != frame:
		frame = f
		queue_redraw()


## A mecânica energiza a peça (0 apagada .. 1 carregada).
func set_charge(v: float) -> void:
	var nv := clampf(v, 0.0, 1.0)
	if absf(nv - charge) > 0.01 or (nv == 0.0) != (charge == 0.0):
		charge = nv
		queue_redraw()


## Ponto de onde saem os raios da peça (o toroide da bobina, os isoladores do transformador), no mundo.
func top_point() -> Vector2:
	return global_position + Vector2(0.0, -float((_face + 10) * PX))


## Pancada: a peça treme por um instante.
func jolt() -> void:
	_shake = 2.0


func set_rise(v: float) -> void:
	var nv := clampf(v, 0.0, 1.0)
	if nv != rise:
		if nv > rise and nv < 1.0:
			_shake = 1.0
		rise = nv
		if style == "lavacol" and get_tree().paused:
			_vis = nv # a entrada, com a árvore parada, manda os degraus ela mesma
		queue_redraw()


func _process(delta: float) -> void:
	if style == "lavacol":
		if _vis != rise:
			_vis = move_toward(_vis, rise, delta * 3.6)
			queue_redraw()
		if _vis > 0.0:
			_blink = fmod(_blink + delta * 5.0, 3.0)
			if int(_blink) != _anim:
				_anim = int(_blink)
				queue_redraw()
		return
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 4.0)
		queue_redraw()
	if style == "machine":
		_blink = fmod(_blink + delta * 0.9, 1.0)
		var on := _blink < 0.5
		if on != _lamp_on:
			_lamp_on = on
			queue_redraw()
	elif style == "crystal" or style == "obsidian" or style == "ruin":
		_blink = fmod(_blink + delta * 0.7, TAU)
		queue_redraw()
	elif style == "digger":
		_blink = fmod(_blink + delta * 5.5, TAU) # o giroflex gira
		queue_redraw()
	elif style == "geyser" and charge > 0.0:
		queue_redraw()


func _draw() -> void:
	if style == "lavacol":
		# Sobe de dentro da boca: a coroa aparece primeiro, no nível do chão, e o corpo vem atrás.
		var v := ceilf(_vis * LAVACOL_STEPS) / LAVACOL_STEPS
		if v > 0.0:
			var sunk := roundf(LAVACOL_TALL * (1.0 - v))
			var rows := float(LAVACOL_FRONT) - sunk
			var cold := frame == 1 or rise <= 0.0
			draw_texture_rect_region(_tex, Rect2(-float(LAVACOL_CELL.x * PX) * 0.5, (sunk - float(LAVACOL_CELL.y - LAVACOL_FOOT)) * PX, float(LAVACOL_CELL.x * PX), rows * PX),
				Rect2((3 if cold else _anim) * LAVACOL_CELL.x, 0, LAVACOL_CELL.x, rows))
		return
	if _tex == null or rise <= 0.0:
		return
	var w := float(_w * PX)
	var top := float(_top * PX)
	var face := float(_face * PX) * rise
	var x0 := -w * 0.5
	var jitter := roundf(sin(float(Engine.get_process_frames()) * 1.7) * 2.0 * _shake)
	# Sombra no chão, para baixo e à direita (sol de cima-esquerda, como as árvores); a lata e a bobina são redondas.
	if style == "boulder":
		draw_texture_rect_region(_tex, Rect2(-BOULDER_FOOT * PX, BOULDER_CELL * PX), Rect2(Vector2(frame * BOULDER_CELL.x, 0), BOULDER_CELL))
		return
	if style == "sproutpost":
		draw_texture_rect_region(_tex, Rect2(-SPROUTPOST_FOOT * PX, SPROUTPOST_CELL * PX), Rect2(Vector2(frame * SPROUTPOST_CELL.x, 0), SPROUTPOST_CELL))
		return
	if style == "ecruteakpost" or style == "cianwoodpost" or style == "mahoganypost":
		draw_texture_rect_region(_tex, Rect2(-GOLDENRODPOST_FOOT * PX, GOLDENRODPOST_CELL * PX), Rect2(Vector2(frame * GOLDENRODPOST_CELL.x, 0), GOLDENRODPOST_CELL))
		return
	if style == "goldenrodpost":
		draw_texture_rect_region(_tex, Rect2(-GOLDENRODPOST_FOOT * PX, GOLDENRODPOST_CELL * PX), Rect2(Vector2(frame * GOLDENRODPOST_CELL.x, 0), GOLDENRODPOST_CELL))
		return
	if style == "alphpost":
		draw_texture_rect_region(_tex, Rect2(-ALPHPOST_FOOT * PX, ALPHPOST_CELL * PX), Rect2(Vector2(frame * ALPHPOST_CELL.x, 0), ALPHPOST_CELL))
		return
	if style == "burnedpost":
		draw_texture_rect_region(_tex, Rect2(-BURNEDPOST_FOOT * PX, BURNEDPOST_CELL * PX), Rect2(Vector2.ZERO, BURNEDPOST_CELL))
		return
	if style.begins_with("blackthornpost"):
		draw_texture_rect_region(_tex, Rect2(-BLACKTHORNPOST_FOOT * PX, BLACKTHORNPOST_CELL * PX), Rect2(Vector2(frame * BLACKTHORNPOST_CELL.x, 0), BLACKTHORNPOST_CELL))
		return
	if style == "olivinepost":
		draw_texture_rect_region(_tex, Rect2(-OLIVINEPOST_FOOT * PX, OLIVINEPOST_CELL * PX), Rect2(Vector2.ZERO, OLIVINEPOST_CELL))
		return
	if style == "azaleapost":
		draw_texture_rect_region(_tex, Rect2(-AZALEAPOST_FOOT * PX, AZALEAPOST_CELL * PX), Rect2(Vector2(frame * AZALEAPOST_CELL.x, 0), AZALEAPOST_CELL))
		return
	if style == "azaleatrunk":
		draw_texture_rect_region(_tex, Rect2(-AZALEATRUNK_FOOT * PX + Vector2(jitter, 0), AZALEATRUNK_CELL * PX), Rect2(Vector2(frame * AZALEATRUNK_CELL.x, 0), AZALEATRUNK_CELL))
		return
	if style == "pylon":
		draw_texture_rect_region(_tex, Rect2(x0, -float((_top + _face) * PX), w, float((_top + _face) * PX)), Rect2(frame * _w, 0, _w, _top + _face))
		return
	if style == "tidewall":
		# Sai da junta: aparece de cima para baixo, com o pé no lugar.
		var lying := tiles.size.x >= tiles.size.y
		var cell := TIDEWALL_LYING if lying else TIDEWALL_STANDING
		var rows := roundf(float(cell.y) * rise)
		draw_texture_rect_region(_tex, Rect2(-float(cell.x * PX) * 0.5 + jitter, float(TIDEWALL_FOOT * PX) - rows * PX, float(cell.x * PX), rows * PX),
			Rect2(frame * cell.x, 0 if lying else TIDEWALL_LYING.y, cell.x, rows))
		return
	if style == "can" or style == "coil" or style == "bloom" or style == "barrel" or style == "crystal" or style == "spoon" or style == "obsidian" or style == "geyser":
		draw_circle(Vector2(4.0, -top * 0.3 + 2.0), w * 0.45, Color(0.05, 0.04, 0.03, 0.35 * rise))
	else:
		draw_rect(Rect2(x0 + 6.0, -top + 6.0, w, top), Color(0.05, 0.04, 0.03, 0.35 * rise))
	# A imagem: topo (altura `top`) + frente (`face` cheia); com `rise` < 1 mostra só o alto dela acima do chão.
	var shown := float(_top + _face) * PX - (float(_face * PX) - face)
	var src := Rect2(0, 0, _w, shown / PX)
	if (style == "bed" or style == "barrel" or style == "geyser") and charge > 0.0:
		jitter = roundf(sin(float(Engine.get_process_frames()) * 2.3) * 1.5 * charge) # a trepadeira mexe a terra; o barril e o gêiser chiam
	var dst := Rect2(x0 + jitter, -shown, w, shown)
	if style == "crystal" and rise >= 1.0:
		# Brilho do cristal: halo rosa que pulsa atrás e por cima da peça.
		var pulse := 0.6 + 0.4 * sin(_blink + float(tiles.position.x) * 0.7)
		var glow := pal_glow()
		draw_circle(Vector2(0.0, -shown * 0.55), w * 0.95, Color(glow, 0.10 * pulse))
		draw_circle(Vector2(0.0, -shown * 0.6), w * 0.55, Color(glow, 0.16 * pulse))
	if style == "obsidian" and rise >= 1.0:
		# A racha de magma no pé da agulha: brilho laranja que pulsa no chão.
		var pulse := 0.6 + 0.4 * sin(_blink * 1.6 + float(tiles.position.y))
		draw_set_transform(Vector2(0.0, -4.0), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, w * 0.7, Color(_glow, 0.16 * pulse))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_texture_rect_region(_tex, dst, src)
	if style == "ruin" and rise >= 1.0 and _w >= 32:
		# A brasa que arde dentro da janela da mansão (a luz pisca devagar).
		var flick := 0.65 + 0.35 * sin(_blink * 2.3) * sin(_blink * 0.7 + 1.0)
		var win := Vector2(0.0, -shown + float(_top + 13) * PX)
		draw_circle(win, 10.0, Color(_glow, 0.22 * flick))
	if style == "digger" and rise >= 1.0:
		# Giroflex âmbar no teto da cabine: o facho gira (um leque claro) e a lâmpada pisca.
		var lamp := Vector2(x0 + w * 0.3, -shown + float(_top / 2 + 2) * PX)
		var beam := Vector2.from_angle(_blink) * 34.0
		draw_colored_polygon(PackedVector2Array([lamp, lamp + beam.rotated(-0.32), lamp + beam.rotated(0.32)]), Color(_glow, 0.16))
		draw_circle(lamp, 5.0, Color(_glow, 0.35 + 0.3 * absf(sin(_blink))))
		draw_rect(Rect2(lamp - Vector2(2, 2), Vector2(4, 4)), _glow.lightened(0.3))
	if charge > 0.0 and rise >= 1.0 and style == "geyser":
		# Chiando: a boca acende em branco quente, o vapor começa a escapar em bolos que sobem.
		var fr := float(Engine.get_process_frames())
		var mouth := Vector2(0.0, -shown + 6.0)
		draw_circle(mouth, 6.0 + 6.0 * charge, Color(1.0, 0.75, 0.4, 0.3 * charge))
		draw_circle(mouth, 3.0 + 2.0 * charge, Color(1.0, 0.97, 0.85, 0.6 * charge))
		for k in 3:
			var ph := fmod(fr * 0.03 + float(k) / 3.0, 1.0)
			var at := mouth + Vector2(sin(ph * 9.0 + float(k)) * 4.0, -ph * 34.0 * (0.5 + charge))
			draw_circle(at, 4.0 + ph * 8.0, Color(0.95, 0.93, 0.9, 0.35 * charge * (1.0 - ph)))
	if charge > 0.0 and rise >= 1.0 and style == "barrel":
		# Chiando: brilho roxo no corpo, a gosma da tampa acende em verde e um véu de gás começa a subir.
		var flick := 0.75 + 0.25 * sin(float(Engine.get_process_frames()) * 1.3)
		var lid := Vector2(0.0, -shown + 6.0 - 3.0 * charge * absf(sin(float(Engine.get_process_frames()) * 0.9)))
		draw_rect(Rect2(x0, -shown, w, shown), Color(0.62, 0.3, 0.85, 0.14 * charge * flick))
		draw_circle(lid, 12.0 + 16.0 * charge, Color(0.7, 0.92, 0.35, 0.16 * charge * flick))
		draw_circle(lid + Vector2(0.0, -10.0 * charge), 8.0 + 22.0 * charge, Color(0.6, 0.35, 0.8, 0.12 * charge))
	elif charge > 0.0 and rise >= 1.0 and style == "bed":
		# Trepadeira saindo: brilho verde rente à terra.
		var flick := 0.8 + 0.2 * sin(float(Engine.get_process_frames()) * 1.9)
		draw_rect(Rect2(x0, -shown, w, top), Color(0.55, 0.95, 0.4, 0.16 * charge * flick))
		draw_circle(Vector2(0.0, -shown + top * 0.5), 10.0 + 18.0 * charge, Color(0.6, 1.0, 0.45, 0.12 * charge * flick))
	elif charge > 0.0 and rise >= 1.0:
		# Energizada: halo amarelo em volta do ponto dos raios e um clarão branco por cima.
		var tp := Vector2(0.0, -float((_face + 10) * PX))
		var flick := 0.8 + 0.2 * sin(float(Engine.get_process_frames()) * 1.9)
		draw_circle(tp, 18.0 + 22.0 * charge, Color(1.0, 0.86, 0.3, 0.14 * charge * flick))
		draw_circle(tp, 8.0 + 8.0 * charge, Color(1.0, 0.98, 0.85, 0.35 * charge * flick))
	if style == "machine" and rise >= 1.0:
		# Lâmpada no canto de cima, à direita: acesa com halo, apagada escura.
		var at := Vector2(x0 + w - 12.0, -shown + 8.0)
		if _lamp_on:
			draw_circle(at + Vector2(3, 3), 11.0, Color(_lamp, 0.18))
			draw_rect(Rect2(at, Vector2(6, 6)), _lamp)
			draw_rect(Rect2(at + Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 0.9))
		else:
			draw_rect(Rect2(at, Vector2(6, 6)), _lamp.darkened(0.65))


## Cor do brilho do cristal (o cristal claro da paleta).
func pal_glow() -> Color:
	return _glow


func _paint(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var seed := tiles.position.x * 73 + tiles.position.y * 151
	# Contorno do topo: a rocha fixa tem o alto irregular (a pedra é bruta); o muro é reto e de fiadas.
	var bump := PackedInt32Array()
	bump.resize(_w)
	for x in _w:
		var v := 0
		if not gate:
			v = int(PmdHash.unit(x / 5, seed, 501) * 4.0) + (1 if x < 3 or x > _w - 4 else 0) * 2
		bump[x] = v
	for x in _w:
		for y in range(bump[x], h):
			var c: Color
			if y < _top:
				c = _top_px(x, y, seed, pal)
			else:
				c = _face_px(x, y - _top, seed, pal, ink)
			img.set_pixel(x, y, c)
	# Contorno escuro de 1 px em volta (estilo do mato e das árvores).
	for x in _w:
		img.set_pixel(x, bump[x], ink)
		img.set_pixel(x, h - 1, ink)
	for y in h:
		if y >= bump[0]:
			img.set_pixel(0, y, ink)
		if y >= bump[_w - 1]:
			img.set_pixel(_w - 1, y, ink)
	# Aresta entre topo e frente: luz clara de 1 px.
	for x in range(1, _w - 1):
		img.set_pixel(x, _top, pal[3] if gate else pal[2])
	return img


func _top_px(x: int, y: int, seed: int, pal: PackedColorArray) -> Color:
	# Pedras do topo em células de 6 × 4 px desencontradas, luz em cima.
	var row := y / 4
	var sh := (row & 1) * 3
	var cx := (x + sh) / 6
	var lx := (x + sh) % 6
	var ly := y % 4
	var t := PmdHash.unit(cx + seed, row, 511)
	var c: Color = pal[2] if t < 0.55 else pal[3]
	if lx == 5 or ly == 3:
		c = pal[1]
	elif ly == 0 and lx < 4:
		c = pal[3].lightened(0.08)
	if PmdHash.unit(x + seed, y, 512) < 0.05:
		c = pal[1]
	return c


func _face_px(x: int, y: int, seed: int, pal: PackedColorArray, ink: Color) -> Color:
	var c: Color
	if gate:
		# Fiadas de blocos de 8 × 5 px com junta escura.
		var row := y / 5
		var sh := (row & 1) * 4
		var lx := (x + sh) % 8
		var ly := y % 5
		var t := PmdHash.unit((x + sh) / 8 + seed, row, 521)
		c = pal[1] if t < 0.5 else pal[2]
		if lx == 7 or ly == 4:
			c = pal[0]
		elif ly == 0:
			c = pal[2] if t < 0.5 else pal[3]
	else:
		# Rocha bruta: veios verticais e faixas de estrato.
		var v := PmdHash.unit(x / 3 + seed, 0, 531)
		var band := (y + int(v * 3.0)) / 6
		c = pal[2] if (band & 1) == 0 else pal[1]
		if v < 0.22:
			c = pal[1]
		if x % 7 == 0 and PmdHash.unit(x + seed, y / 4, 532) < 0.6:
			c = pal[0]
	# Rachas e o pé mais escuro (oclusão no chão).
	if PmdHash.unit(x + seed, y, 533) < 0.03:
		c = pal[0]
	var depth := float(y) / float(maxi(1, _face))
	if depth > 0.75:
		c = c.lerp(pal[0], 0.45)
	if y == _face - 1:
		c = ink
	return c


## Transformador (estilo "machine"): topo de chapa com borda de faixa de perigo, rebites e três isoladores de porcelana com
## ponta de cobre; frente de aletas verticais, placa amarela com o raio no meio e a faixa amarela e preta no pé.
func _paint_machine(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var yellow := pal[4] if pal.size() > 4 else Color("#f2c230")
	var porcelain := [Color("#8e959c"), Color("#c9ced3"), Color("#eef1f3")]
	var copper := Color("#c07a3a")
	for y in h:
		for x in _w:
			var c: Color
			if y < _top:
				c = pal[2] if (x / 12 + y / 12) % 2 == 0 else pal[3].darkened(0.08)
				if x % 12 == 0 or y % 12 == 0:
					c = pal[1]
				if (x % 12 == 2 or x % 12 == 9) and (y % 12 == 2 or y % 12 == 9):
					c = pal[3].lightened(0.25)
				if x < 2 or y < 2 or x >= _w - 2 or y >= _top - 2:
					c = yellow if ((x + y) / 2) % 2 == 0 else ink
			else:
				var fy := y - _top
				c = pal[2] if (x / 2) % 2 == 0 else pal[1]
				if x % 4 == 0:
					c = pal[3]
				if fy >= _face - 5 and fy < _face - 1:
					c = yellow if ((x + fy) / 2) % 2 == 0 else ink
				if fy < 2:
					c = pal[3]
			img.set_pixel(x, y, c)
	# Isoladores no topo: círculos de porcelana em degraus, ponta de cobre.
	for k in 3:
		var cx := float(_w) * (0.25 + 0.25 * float(k))
		var cy := float(_top) * 0.42
		for y in range(int(cy) - 6, int(cy) + 7):
			for x in range(int(cx) - 6, int(cx) + 7):
				var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
				if d > 5.5:
					continue
				var c: Color = porcelain[0] if d > 4.2 else (porcelain[1] if d > 2.4 else porcelain[2])
				if d < 1.3:
					c = copper
				img.set_pixel(x, y, c)
		# Sombra do isolador para baixo.
		for x in range(int(cx) - 4, int(cx) + 5):
			if int(cy) + 6 < _top - 2:
				img.set_pixel(x, int(cy) + 6, pal[0])
	# Placa de perigo na frente: triângulo amarelo com o raio.
	var sx := _w / 2
	var sy := _top + maxi(3, _face / 2 - 6)
	for r in 9:
		var half := r * 5 / 8
		for x in range(sx - half - 1, sx + half + 1):
			var edge := x == sx - half - 1 or x == sx + half or r == 8
			if sy + r < h:
				img.set_pixel(x, sy + r, ink if edge else yellow)
	for v: Vector2i in [Vector2i(0, 2), Vector2i(-1, 3), Vector2i(0, 3), Vector2i(0, 4), Vector2i(1, 4), Vector2i(0, 5), Vector2i(-1, 6)]:
		if sy + v.y < h:
			img.set_pixel(sx + v.x, sy + v.y, ink)
	# Contorno e aresta clara entre o topo e a frente.
	for x in _w:
		img.set_pixel(x, 0, ink)
		img.set_pixel(x, h - 1, ink)
	for y in h:
		img.set_pixel(0, y, ink)
		img.set_pixel(_w - 1, y, ink)
	for x in range(1, _w - 1):
		img.set_pixel(x, _top, pal[3].lightened(0.15))
	return img


## Bobina de Tesla (estilo "coil"): o topo mostra o toroide de alumínio visto de cima-frente; a frente, o enrolamento de cobre
## numa coluna, o pedestal de aço com a faixa de perigo embaixo. Fora da silhueta, transparente.
func _paint_coil(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var yellow := pal[4] if pal.size() > 4 else Color("#f2c230")
	var cu: Array[Color] = [Color("#6d3f1c"), Color("#b56f34"), Color("#f0b06a")]
	var cx := float(_w) * 0.5
	# Toroide: anel elíptico no pé do topo (a frente começa logo abaixo).
	var ty := float(_top) - 10.0
	for y in range(maxi(0, int(ty) - 9), mini(h, int(ty) + 10)):
		for x in _w:
			var d := Vector2((x + 0.5 - cx) / (float(_w) * 0.46), (y + 0.5 - ty) / 8.5)
			var r := d.length()
			if r > 1.0 or r < 0.42:
				continue
			var c: Color = pal[3] if d.y < -0.2 else (pal[2] if d.y < 0.35 else pal[1])
			if r > 0.9 or r < 0.5:
				c = pal[1]
			if d.y < -0.45 and absf(d.x) < 0.5:
				c = Color(0.95, 0.97, 1.0)
			img.set_pixel(x, y, c)
	# Coluna de cobre: do toroide até o pedestal.
	var col_half := maxi(4, _w / 5)
	var base_h := mini(10, _face / 3)
	for y in range(int(ty) + 6, h - base_h):
		for x in range(int(cx) - col_half, int(cx) + col_half):
			var c: Color = cu[1] if (y & 1) == 0 else cu[0]
			if x == int(cx) - col_half:
				c = cu[2] if (y & 1) == 0 else cu[1]
			elif x == int(cx) + col_half - 1:
				c = cu[0]
			img.set_pixel(x, y, c)
	# Pedestal: caixa de aço mais larga com a faixa de perigo.
	for y in range(h - base_h, h):
		for x in range(2, _w - 2):
			var c: Color = pal[2] if y < h - base_h + 2 else pal[1]
			if y >= h - 5 and y < h - 2:
				c = yellow if ((x + y) / 2) % 2 == 0 else ink
			img.set_pixel(x, y, c)
	_outline(img, ink)
	return img


## A lata (estilo "can"): tampa elíptica em cima, corpo com gomos verticais, faixa amarela com um raio e pé escuro.
func _paint_can(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var yellow := pal[4] if pal.size() > 4 else Color("#f2c230")
	var cx := float(_w) * 0.5
	var lid := float(_top) - 4.0
	var half := float(_w) * 0.42
	for y in range(int(lid) - 4, h):
		for x in _w:
			var dx := (x + 0.5 - cx) / half
			if absf(dx) > 1.0:
				continue
			var c: Color
			var dy := (y + 0.5 - lid) / 3.6
			if y < int(lid) + 1 and dx * dx + dy * dy > 1.0:
				continue
			if dx * dx + dy * dy <= 1.0:
				# Tampa: aro claro, meio mais escuro, alça.
				c = pal[3] if dx * dx + dy * dy > 0.55 else pal[2]
				if absf(dx) < 0.25 and absf(dy) < 0.3:
					c = pal[1]
			else:
				var band := y - int(lid)
				c = pal[2] if (x % 3) != 0 else pal[1]
				if x < int(cx - half * 0.55):
					c = pal[3]
				if band >= _face / 3 and band < _face / 3 + 4:
					c = yellow
				if y >= h - 2:
					c = pal[0]
			img.set_pixel(x, y, c)
	# Raio na faixa.
	var by := int(lid) + _face / 3
	for v: Vector2i in [Vector2i(0, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 3)]:
		var px := int(cx) + v.x
		var py := by + v.y
		if py < h:
			img.set_pixel(px, py, ink)
	_outline(img, ink)
	return img


## Flor gigante (estilo "bloom", fatia K5c): folhas largas em leque na base (a frente) e a flor em cima, achatada: cinco
## pétalas com pintas claras em volta do miolo escuro com os grãos de pólen. Fora da silhueta, transparente.
func _paint_bloom(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var petal := pal[4] if pal.size() > 4 else Color("#e2457a")
	var core := pal[5] if pal.size() > 5 else Color("#ffd34e")
	var cx := float(_w) * 0.5
	# Folhas: leque de 5 folhas pontudas saindo do pé.
	var base := Vector2(cx, float(h) - 2.0)
	for y in h:
		for x in _w:
			var q := Vector2(x + 0.5, y + 0.5) - base
			var dist := q.length()
			if dist < 1.0 or q.y > 1.0:
				continue
			var ang := atan2(q.y, q.x) # -PI (esquerda) .. 0 (direita), para cima é -PI/2
			var best := 99.0
			var tone := 0
			for k in 5:
				var la := -PI + PI * (0.12 + 0.19 * float(k))
				var span := 0.24
				var da := absf(ang - la)
				var length := float(h) * (0.62 if k == 2 else 0.5)
				var u := dist / length
				if u > 1.0:
					continue
				var width := span * sin(u * PI) * (1.0 - u * 0.3)
				if da < width and da / maxf(width, 0.01) < best:
					best = da / maxf(width, 0.01)
					tone = 2 if (ang - la) < 0.0 else 1
					if best < 0.12:
						tone = 3 # nervura
			if best < 1.0:
				var c: Color = pal[tone]
				if best > 0.82:
					c = pal[0]
				img.set_pixel(x, y, c)
	# Flor: cinco pétalas achatadas (a vista de cima-frente), miolo escuro com o pólen.
	var fc := Vector2(cx, float(_top) * 0.58)
	var rx := float(_w) * 0.49
	var ry := float(_top) * 0.5
	for y in h:
		for x in _w:
			var q := (Vector2(x + 0.5, y + 0.5) - fc) / Vector2(rx, ry)
			var r := q.length()
			if r > 1.0:
				continue
			var ang := atan2(q.y, q.x)
			var lobe := 0.7 + 0.3 * absf(cos(ang * 2.5 + 0.3))
			if r > lobe:
				continue
			var c: Color
			if r < 0.3:
				c = Color("#5a1630") if r > 0.22 else Color("#3a0e1f")
				if r < 0.24 and PmdHash.unit(x, y, 561) < 0.5:
					c = core
				if r < 0.08:
					c = core.lightened(0.3)
			else:
				var lit := -q.x * 0.5 - q.y * 0.85
				c = petal.darkened(0.25) if lit < -0.3 else (petal if lit < 0.35 else petal.lightened(0.18))
				if r > lobe - 0.08:
					c = petal.darkened(0.4)
				# Pintas claras (verrugas) e os sulcos entre as pétalas.
				if PmdHash.unit(x / 2, y / 2, 562) < 0.11 and r < lobe - 0.12:
					c = Color("#ffe6ec")
				if absf(cos(ang * 2.5 + 0.3)) < 0.1 and r > 0.4:
					c = petal.darkened(0.45)
			img.set_pixel(x, y, c)
	_outline(img, ink)
	return img


## Canteiro (estilo "bed", fatia K5c): moldura de tábuas, terra escura com fileiras de tulipas e folhas, brotos de
## trepadeira enrolados e a frente de tábuas com uma trepadeira caindo pela borda.
func _paint_bed(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var wood := pal[6] if pal.size() > 6 else Color("#7a5232")
	var soil := [Color("#3a2618"), Color("#4c3220"), Color("#5e3f28")]
	var tulips := [Color("#e2457a"), Color("#ffd34e"), Color("#f2f0ff"), Color("#ff7a3a")]
	var seed := tiles.position.x * 37 + tiles.position.y * 91
	var tall := _top > _w
	for y in h:
		for x in _w:
			var c: Color
			if y < _top:
				# Moldura de 2 px e a terra.
				if x < 2 or y < 2 or x >= _w - 2 or y >= _top - 2:
					c = wood.lightened(0.15) if (x < 2 or y < 2) else wood
					if (x + y) % 7 == 0:
						c = wood.darkened(0.3)
				else:
					c = soil[int(PmdHash.unit(x / 2 + seed, y / 2, 571) * 3.0)]
			else:
				var fy := y - _top
				c = wood if (fy / 3) % 2 == 0 else wood.darkened(0.15)
				if fy % 3 == 2:
					c = wood.darkened(0.4)
				if x % 16 == 0:
					c = wood.darkened(0.45)
				if fy == 0:
					c = wood.lightened(0.25)
			img.set_pixel(x, y, c)
	# Fileiras de tulipas (caule, folhas e a flor de 2 × 2) na terra.
	var step_ := 4
	var lo := 4
	var hi := (_w - 4) if not tall else (_top - 4)
	for k in range(lo, hi, step_):
		var fx := k if not tall else _w / 2 - 2 + (k / step_ % 2) * 4
		var fy := _top / 2 + ((k / step_) % 2) * 3 - 2 if not tall else k
		if fx < 3 or fx > _w - 4 or fy < 3 or fy > _top - 3:
			continue
		var col: Color = tulips[int(PmdHash.unit(k, seed, 572) * 4.0)]
		img.set_pixel(fx, fy + 1, pal[1])
		img.set_pixel(fx - 1, fy + 2, pal[2])
		img.set_pixel(fx + 1, fy + 2, pal[2])
		img.set_pixel(fx, fy - 1, col)
		img.set_pixel(fx + 1, fy - 1, col.darkened(0.2))
		img.set_pixel(fx, fy, col.darkened(0.15))
		img.set_pixel(fx + 1, fy, col.darkened(0.3))
	# Brotos de trepadeira enrolados (espirais de 1 px) e uma trepadeira caindo pela frente.
	for k in 3:
		var bx := int(float(_w) * (0.2 + 0.3 * float(k)))
		var by := _top / 2
		for a in 9:
			var ang := float(a) * 0.8
			var rr := 1.0 + float(a) * 0.35
			var px := bx + int(roundf(cos(ang) * rr))
			var py := by + int(roundf(sin(ang) * rr * 0.7))
			if px > 1 and px < _w - 2 and py > 1 and py < _top - 1:
				img.set_pixel(px, py, pal[3] if a > 6 else pal[2])
	var vx := _w / 3
	for y in range(_top - 2, h - 1):
		var px := vx + int(roundf(sin(float(y) * 0.9) * 1.5))
		img.set_pixel(px, y, pal[1])
		if y % 3 == 0:
			img.set_pixel(px + 1, y, pal[3])
	_outline(img, ink)
	return img


## Contorno de 1 px em volta da silhueta (pixels transparentes que encostam nela).
func _outline(img: Image, ink: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var marks: Array[Vector2i] = []
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.5:
				continue
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and img.get_pixel(q.x, q.y).a > 0.5:
					marks.append(Vector2i(x, y))
					break
	for m in marks:
		img.set_pixel(m.x, m.y, ink)


## Biombo (estilo "screen", fatia K5d): painéis de 10 px de arte dobrados em zigue-zague (os pares recuados 2 px e mais
## escuros), moldura de laca preta com o topo laqueado, papel com a montanha, a névoa e uma lua pintadas em roxo que
## atravessam os painéis, e os pezinhos. O biombo fica de pé no fundo do tile (o resto é transparente).
func _paint_screen(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var paper := pal[4] if pal.size() > 4 else Color("#eadcbc")
	var violet := pal[5] if pal.size() > 5 else Color("#8d3fbe")
	var y0 := maxi(0, _top - 8) # topo do painel
	var foot := h - 2
	var panel := 10
	for x in _w:
		var k := x / panel
		var lx := x % panel
		var back := k % 2 == 1
		var top := y0 + (2 if back else 0)
		for y in range(top, foot):
			var c: Color
			var fy := y - top
			if fy < 2:
				c = pal[1] if fy == 0 else pal[0] # topo laqueado
			elif lx == 0 or lx == panel - 1 or y >= foot - 2:
				c = pal[0] if not back else pal[0].lightened(0.04)
			else:
				# Papel: a montanha (perfil por seno, contínuo pelos painéis), a névoa em faixas e a lua.
				c = paper
				var u := float(x) / float(_w)
				var ridge := float(y0) + float(_face) * (0.55 - 0.28 * absf(sin(u * 7.0 + 0.6)) - 0.1 * sin(u * 19.0))
				if float(y) > ridge:
					c = paper.lerp(violet, 0.55 if float(y) < ridge + 3.0 else 0.35)
				if absf(float(y) - (float(y0) + float(_face) * 0.7) - sin(u * 11.0) * 2.0) < 1.0:
					c = paper.lerp(violet, 0.15) # faixa de névoa
				var moon := Vector2(float(_w) * 0.72, float(y0) + 7.0)
				if Vector2(x, y).distance_to(moon) < 3.2:
					c = paper.lerp(Color("#fff6e0"), 0.6)
				if PmdHash.unit(x, y, 581) < 0.03:
					c = c.darkened(0.06) # fibra do papel
			if back:
				c = c.darkened(0.16)
			img.set_pixel(x, y, c)
		# Pés de laca a cada painel.
		if lx == 2 or lx == panel - 3:
			img.set_pixel(x, foot, pal[0])
			img.set_pixel(x, foot + 1, pal[0])
	_outline(img, ink)
	return img


## Barris de veneno (estilo "barrel", fatia K5d): um barril a cada 16 px de arte da peça, de aduelas com luz à esquerda, dois
## aros de ferro, a tampa aberta com a gosma roxa e as bolhas verdes, escorridos pela frente e a gota branca pintada.
func _paint_barrel(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var wood := pal[2] if pal.size() > 2 else Color("#6a4a2e")
	var wood_l := pal[3] if pal.size() > 3 else Color("#946d45")
	var goo := pal[5] if pal.size() > 5 else Color("#8d3fbe")
	var slime := pal[6] if pal.size() > 6 else Color("#b4e65a")
	var iron := pal[7] if pal.size() > 7 else Color("#7c7a86")
	var n := maxi(1, _w / 16)
	var span := float(_w) / float(n)
	var lid_y := float(_top) - 5.0
	for k in n:
		var cx := span * (float(k) + 0.5)
		var half := span * 0.44
		for y in range(int(lid_y) - 4, h):
			for x in range(int(cx - half) - 1, int(cx + half) + 2):
				if x < 0 or x >= _w:
					continue
				var dx := (float(x) + 0.5 - cx) / half
				var bulge := 1.0 + 0.08 * sin(clampf((float(y) - lid_y) / float(maxi(1, h - int(lid_y))), 0.0, 1.0) * PI)
				if absf(dx) > bulge:
					continue
				var dy := (float(y) + 0.5 - lid_y) / 3.4
				var c: Color
				if dx * dx + dy * dy <= 1.0:
					# Tampa aberta: aro de madeira e a gosma dentro, com bolhas.
					c = wood_l if dx * dx + dy * dy > 0.62 else goo
					if dx * dx + dy * dy <= 0.62 and dy < -0.1:
						c = goo.lightened(0.25)
					if PmdHash.unit(x, y + k * 7, 591) < 0.12 and dx * dx + dy * dy < 0.5:
						c = slime
				elif float(y) < lid_y:
					continue
				else:
					var fy := float(y) - lid_y
					c = wood_l if dx < -0.5 else (wood if dx < 0.4 else wood.darkened(0.3))
					if int(floor((dx + 1.0) * 3.5)) % 2 == 0 and dx > -0.5:
						c = c.darkened(0.12) # aduelas
					var hoop_a := int(float(h - int(lid_y)) * 0.22)
					var hoop_b := int(float(h - int(lid_y)) * 0.72)
					if int(fy) == hoop_a or int(fy) == hoop_a + 1 or int(fy) == hoop_b or int(fy) == hoop_b + 1:
						c = iron.lightened(0.25) if dx < -0.3 else (iron if dx < 0.4 else iron.darkened(0.35))
					if y >= h - 2:
						c = pal[0]
				img.set_pixel(x, y, c)
		# Escorridos de gosma pela frente e a gota branca.
		for d: Vector2i in [Vector2i(-4, 0), Vector2i(-4, 1), Vector2i(-4, 2), Vector2i(-4, 3), Vector2i(3, 0), Vector2i(3, 1), Vector2i(4, 2)]:
			var px := int(cx) + d.x
			var py := int(lid_y) + 2 + d.y
			if px >= 0 and px < _w and py < h:
				img.set_pixel(px, py, goo if d.y < 2 else goo.darkened(0.25))
		var gy := int(lid_y) + int(float(h - int(lid_y)) * 0.42)
		for d: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(-1, 2), Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 3)]:
			var px := int(cx) + d.x
			if gy + d.y < h - 2:
				img.set_pixel(px, gy + d.y, Color("#efe6f6"))
	_outline(img, ink)
	return img


## Estante (estilo "shelf", fatia K5e): tampo de madeira escura com o friso dourado; na frente, as laterais, a cornija
## dourada e prateleiras a cada 8 px de arte com lombadas de livros coloridas (alturas e cores por hash, faixas douradas,
## um livro tombado e vãos onde faltam livros: os que voaram). O tampo é raso (o resto do tile acima é transparente).
func _paint_shelf(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var gold := pal[3] if pal.size() > 3 else Color("#d9b25a")
	var books: Array[Color] = []
	for k in range(4, 7):
		books.append(pal[k] if pal.size() > k else Color("#c0486e"))
	var y0 := maxi(0, _top - 7)
	var seed := tiles.position.x * 31 + tiles.position.y * 17
	# Tampo.
	for y in range(y0, _top):
		for x in _w:
			var c: Color = pal[1] if (y - y0) < 2 else pal[0].lerp(pal[1], 0.5)
			if y == _top - 1:
				c = gold
			if PmdHash.unit(x / 3 + seed, y, 1801) < 0.08:
				c = c.lightened(0.08)
			img.set_pixel(x, y, c)
	# Frente.
	for y in range(_top, h):
		var fy := y - _top
		for x in _w:
			var c: Color = pal[0]
			var side := x < 2 or x >= _w - 2
			if side:
				c = pal[2] if x == 0 else pal[1]
			elif fy < 2:
				c = gold if fy == 0 else gold.darkened(0.35) # cornija
			elif y >= h - 2:
				c = pal[0].darkened(0.2)
			else:
				var row := (fy - 2) / 8
				var ly := (fy - 2) % 8
				if ly == 7:
					c = pal[2] # prateleira
				else:
					# Lombadas: largura 2, altura 5..7, cor e faixa por hash; vãos de 4 px de vez em quando.
					var bx := (x - 2) / 2
					var hsh := PmdHash.unit(bx + seed, row, 1802)
					var tall := 5 + int(hsh * 3.0)
					var gap := PmdHash.unit((x - 2) / 4 + seed, row, 1803) < 0.16
					if gap or 7 - ly > tall:
						c = pal[0].darkened(0.35)
					else:
						c = books[int(hsh * 9.0) % 3]
						if (x - 2) % 2 == 1:
							c = c.darkened(0.25)
						if ly == 7 - tall + 1 or ly == 5:
							c = gold if hsh > 0.4 else c.lightened(0.2)
			img.set_pixel(x, y, c)
	_outline(img, ink)
	return img


## Cristais (estilo "crystal", fatia K5e): estrado de mármore com aro dourado e, crescendo dele, três prismas rosados (o do
## meio mais alto), com a face da esquerda clara, a da direita escura e o veio de luz no meio.
func _paint_crystal(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var gold := pal[3] if pal.size() > 3 else Color("#d9b25a")
	var cr := pal[7] if pal.size() > 7 else Color("#ff9ad5")
	var cl := pal[8] if pal.size() > 8 else Color("#ffe2f4")
	var mb := pal[9] if pal.size() > 9 else Color("#e6dff0")
	var md := pal[10] if pal.size() > 10 else Color("#9f93b5")
	var cx := float(_w) * 0.5
	# Estrado: elipse de mármore com o aro dourado e a beirada escura.
	var dy0 := float(h) - 5.0
	for y in range(h - 9, h):
		for x in _w:
			var q := Vector2((float(x) + 0.5 - cx) / (cx - 0.5), (float(y) + 0.5 - dy0) / 3.6)
			if q.length() > 1.0 and float(y) < dy0:
				continue
			if absf(q.x) > 1.0:
				continue
			var c: Color = mb if q.x < 0.2 else md
			if float(y) >= dy0:
				c = md.darkened(0.25) if q.x > 0.0 else md
			if absf(q.length() - 0.92) < 0.1 and float(y) < dy0:
				c = gold
			img.set_pixel(x, y, c)
	# Prismas: (pé x, largura, altura, inclinação).
	var prisms := [[cx - 4.0, 3.0, float(h) * 0.55, -0.35], [cx + 4.0, 3.0, float(h) * 0.48, 0.3], [cx, 4.0, float(h) * 0.86, 0.0]]
	for pr: Array in prisms:
		var px := float(pr[0])
		var half := float(pr[1])
		var tall := float(pr[2])
		var lean := float(pr[3])
		var base := dy0 - 1.0
		for i in int(tall):
			var y := int(base) - i
			var u := float(i) / tall
			var w2 := half * (1.0 if u < 0.7 else (1.0 - u) / 0.3)
			var mid := px + lean * float(i)
			for x in range(int(mid - w2 - 1.0), int(mid + w2 + 1.0)):
				if x < 0 or x >= _w or y < 0:
					continue
				var dx := float(x) + 0.5 - mid
				if absf(dx) > w2:
					continue
				var c: Color = cl if dx < -w2 * 0.2 else (cr if dx < w2 * 0.45 else cr.darkened(0.35))
				if absf(dx + w2 * 0.2) < 0.6:
					c = Color(1, 1, 1)
				img.set_pixel(x, y, c)
	_outline(img, ink)
	return img


## Estátua da colher (estilo "spoon", fatia K5e): pedestal de mármore (tampo, faixa dourada e o olho psíquico entalhado na
## frente) e, em cima, a colher de prata torta no meio do cabo, de concha para cima, com o brilho e o reflexo.
func _paint_spoon(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var gold := pal[3] if pal.size() > 3 else Color("#d9b25a")
	var mb := pal[9] if pal.size() > 9 else Color("#e6dff0")
	var md := pal[10] if pal.size() > 10 else Color("#9f93b5")
	var cr := pal[7] if pal.size() > 7 else Color("#ff9ad5")
	var silver: Array[Color] = [Color("#5e627a"), Color("#9ea3b8"), Color("#d8dbe8"), Color("#ffffff")]
	var cx := float(_w) * 0.5
	var foot := h - 1
	var ph := 15 # frente do pedestal
	var pt := 9 # tampo do pedestal
	var pw := float(_w) * 0.42
	# Pedestal.
	for y in range(foot - ph - pt, foot + 1):
		for x in _w:
			var dx := float(x) + 0.5 - cx
			if absf(dx) > pw:
				continue
			var c: Color
			if y < foot - ph:
				c = mb if dx < pw * 0.3 else md # tampo
				if y == foot - ph - pt:
					c = mb.lightened(0.2)
			else:
				var fy := y - (foot - ph)
				c = mb if dx < -pw * 0.5 else (mb.lerp(md, 0.4) if dx < pw * 0.5 else md)
				if fy == 0 or fy == 1:
					c = gold if fy == 0 else gold.darkened(0.3)
				elif fy >= ph - 2:
					c = md.darkened(0.25)
			img.set_pixel(x, y, c)
	# Olho psíquico entalhado na frente do pedestal.
	var ey := float(foot - ph / 2)
	for y in range(foot - ph + 2, foot - 1):
		for x in _w:
			var e := Vector2((float(x) + 0.5 - cx) / 6.0, (float(y) + 0.5 - ey) / 3.2)
			var al := absf(e.y) - (1.0 - e.x * e.x) * 0.95
			if absf(e.x) < 1.0 and absf(al) < 0.22:
				img.set_pixel(x, y, gold)
			elif e.length() < 0.42:
				img.set_pixel(x, y, cr)
	# A colher: cabo grosso do pedestal até a dobra (perto do meio) e dali, torto, até a concha em cima, de lado (dobrada
	# pela mente).
	var top_y := float(foot - ph - pt) - 1.0
	var bend := Vector2(cx - 2.0, top_y - (top_y - 14.0) * 0.45)
	var tip := Vector2(cx + 8.0, 11.0)
	for i in 220:
		var u := float(i) / 219.0
		var at: Vector2
		if u < 0.5:
			at = Vector2(cx, top_y).lerp(bend, u * 2.0)
		else:
			at = bend.lerp(tip + Vector2(-2.0, 9.0), (u - 0.5) * 2.0)
		var thick := 2 if u < 0.85 else 1
		for w in range(-thick, thick + 1):
			var x := int(at.x) + w
			var y := int(at.y)
			if x >= 0 and x < _w and y >= 0 and y < h:
				img.set_pixel(x, y, silver[3] if w == -thick else (silver[2] if w < 0 else (silver[1] if w < thick else silver[0])))
	# Concha: elipse de 7 × 10 px com o brilho na esquerda e o reflexo rosa no fundo.
	for y in range(int(tip.y) - 11, int(tip.y) + 11):
		for x in range(int(tip.x) - 8, int(tip.x) + 9):
			if x < 0 or x >= _w or y < 0 or y >= h:
				continue
			var q := Vector2((float(x) + 0.5 - tip.x) / 7.0, (float(y) + 0.5 - tip.y) / 10.0)
			if q.length() > 1.0:
				continue
			var c: Color = silver[2] if q.x < -0.2 else (silver[1] if q.x < 0.5 else silver[0])
			if q.length() < 0.55 and q.y > -0.15:
				c = silver[1].lerp(cr, 0.45)
			if Vector2(q.x + 0.45, q.y + 0.4).length() < 0.25:
				c = silver[3]
			if q.length() > 0.86:
				c = silver[0] if q.x > 0.0 else silver[2]
			img.set_pixel(x, y, c)
	# Base dourada do cabo no tampo.
	for x in range(int(cx) - 3, int(cx) + 4):
		img.set_pixel(x, int(top_y), gold)
		img.set_pixel(x, int(top_y) - 1, gold.darkened(0.25))
	_outline(img, ink)
	return img


## Muro em ruínas da mansão de Cinnabar (estilo "ruin", fatia K5f): o alto desmoronado em degraus (cada coluna de 3 px de
## arte numa altura sorteada por hash), o topo de tijolo com cinza, a frente de tijolos de 8 × 4 px desencontrados com a
## fuligem subindo do pé e descendo do alto, o friso de mármore claro quebrado, a janela em arco escura (a brasa é desenhada
## por cima no `_draw`) e tijolos caídos no pé.
func _paint_ruin(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var soot := pal[0]
	var bricks: Array[Color] = [pal[1], pal[2], pal[3]]
	var marble := pal[4] if pal.size() > 4 else Color("#cfc6b8")
	var glow := pal[8] if pal.size() > 8 else Color("#ff6a1e")
	var seed := tiles.position.x * 41 + tiles.position.y * 23
	var y_wall := maxi(0, _top - 6) # o alto do muro (o tampo raso)
	var win := _w >= 32
	var wx := _w / 2
	for x in _w:
		# Alto quebrado: degraus por colunas de 3 px; as pontas caem mais.
		var drop := int(PmdHash.unit(x / 3 + seed, 0, 2101) * 9.0)
		if x < 4 or x >= _w - 4:
			drop += 4
		var top := y_wall + drop
		for y in range(top, h):
			var c: Color
			if y < _top + (drop / 2):
				# Tampo: tijolo à mostra com cinza.
				c = bricks[2] if PmdHash.unit(x, y + seed, 2102) < 0.5 else bricks[1]
				if PmdHash.unit(x + seed, y, 2103) < 0.25:
					c = Color("#8a817a")
				if y == top:
					c = c.lightened(0.15)
			else:
				var fy := y - _top
				var row := fy / 4
				var sh := (row & 1) * 4
				var lx := (x + sh) % 8
				var ly := fy % 4
				var tn := PmdHash.unit((x + sh) / 8 + seed, row, 2104)
				c = bricks[0] if tn < 0.3 else (bricks[1] if tn < 0.75 else bricks[2])
				if lx == 7 or ly == 3:
					c = soot.lightened(0.08) # argamassa escura
				elif ly == 0 and lx < 6:
					c = c.lightened(0.1)
				# Friso de mármore (quebrado em pedaços).
				var band := int(float(_face) * 0.3)
				if (fy == band or fy == band + 1) and PmdHash.unit(x / 5 + seed, 1, 2105) < 0.75:
					c = marble if fy == band else marble.darkened(0.3)
				# Fuligem: sobe do pé e desce do alto quebrado.
				var sootk := clampf(float(fy) / float(maxi(1, _face)) - 0.55, 0.0, 1.0) * 1.6 + clampf(1.0 - float(y - top) / 6.0, 0.0, 1.0) * 0.5
				if PmdHash.unit(x, y + seed, 2106) < sootk:
					c = c.lerp(soot, 0.6)
				if y >= h - 2:
					c = soot
			# Janela em arco no meio da frente: vão escuro com a brasa no fundo.
			if win:
				var fy2 := y - _top - 4
				var dx := absi(x - wx)
				if fy2 >= 0 and fy2 < 11 and dx <= 3 and (fy2 > 2 or dx * dx + (3 - fy2) * (3 - fy2) <= 10):
					c = soot.darkened(0.4)
					if fy2 >= 8:
						c = glow.darkened(0.25) if dx <= 1 else glow.darkened(0.55)
				elif fy2 >= -1 and fy2 < 12 and dx == 4:
					c = marble.darkened(0.15) # moldura
			img.set_pixel(x, y, c)
	# Tijolos caídos no pé.
	for k in maxi(1, _w / 12):
		var bx := int(PmdHash.unit(k + seed, 3, 2107) * float(_w - 5))
		for dx in 4:
			for dy in 2:
				img.set_pixel(bx + dx, h - 2 - dy, bricks[1] if dy == 0 else bricks[2])
	_outline(img, ink)
	return img


## Agulhas de obsidiana (estilo "obsidian", fatia K5f): quatro lascas angulosas e vítreas que saem do chão (a do meio mais
## alta, as outras inclinadas), cada uma com a face da esquerda no brilho violeta, a do meio preta-azulada e a da direita
## quase preta, a aresta de luz e uma racha de magma no pé.
func _paint_obsidian(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var dark := pal[5] if pal.size() > 5 else Color("#0d0b14")
	var mid := pal[6] if pal.size() > 6 else Color("#2a2440")
	var sheen := pal[7] if pal.size() > 7 else Color("#8a80c8")
	var magma := pal[8] if pal.size() > 8 else Color("#ff6a1e")
	var cx := float(_w) * 0.5
	var base := float(h) - 3.0
	# (pé x, meia largura, altura, inclinação por px de altura)
	var shards := [[cx - 4.0, 3.2, float(h) * 0.5, -0.22], [cx + 4.5, 2.8, float(h) * 0.62, 0.18], [cx + 1.0, 4.0, float(h) * 0.93, 0.05], [cx - 1.5, 2.2, float(h) * 0.35, -0.5]]
	for sd: Array in shards:
		var px := float(sd[0])
		var half := float(sd[1])
		var tall := float(sd[2])
		var lean := float(sd[3])
		for i in int(tall):
			var y := int(base) - i
			var u := float(i) / tall
			# Lasca: alarga no pé, afina em ponta com um degrau (quebra) a 60%.
			var w2 := half * (1.0 - u) * (1.0 if u < 0.6 else 0.8)
			var mid_x := px + lean * float(i)
			for x in range(int(mid_x - w2 - 1.0), int(mid_x + w2 + 2.0)):
				if x < 0 or x >= _w or y < 0:
					continue
				var dx := float(x) + 0.5 - mid_x
				if absf(dx) > w2 + 0.3:
					continue
				var c: Color = sheen.darkened(0.25) if dx < -w2 * 0.35 else (mid if dx < w2 * 0.3 else dark)
				if absf(dx + w2 * 0.35) < 0.6:
					c = sheen # aresta de luz
				if PmdHash.unit(x, y, 2111) < 0.05:
					c = sheen.lightened(0.3) # reflexo pontual
				img.set_pixel(x, y, c)
	# Pé: pedra escura com a racha de magma.
	for y in range(int(base), h):
		for x in range(int(cx - 7.0), int(cx + 8.0)):
			if x < 0 or x >= _w:
				continue
			var c := mid.darkened(0.3)
			if y == int(base) + 1 and absi(x - int(cx)) < 5 and PmdHash.unit(x, 0, 2112) < 0.7:
				c = magma
			img.set_pixel(x, y, c)
	_outline(img, ink)
	return img


## Gêiser (estilo "geyser", fatia K5f): cone baixo de degraus de minerais (enxofre amarelo, ferrugem e cinza mineral em
## faixas que escorrem), a boca escura no alto com a borda quente e as gotas de enxofre.
func _paint_geyser(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var sulfur := pal[9] if pal.size() > 9 else Color("#e6c84a")
	var grey := pal[10] if pal.size() > 10 else Color("#7a7068")
	var rust := pal[2] if pal.size() > 2 else Color("#5e3326")
	var hot := pal[8] if pal.size() > 8 else Color("#ff6a1e")
	var cx := float(_w) * 0.5
	var foot := float(h) - 1.0
	var tall := float(_face) + 5.0
	for y in range(int(foot - tall), h):
		var u := (foot - float(y)) / tall # 0 no pé, 1 no alto
		var half := cx * (0.98 - 0.62 * u)
		for x in _w:
			var dx := float(x) + 0.5 - cx
			if absf(dx) > half:
				continue
			# Degraus (terraços) de 3 px com a borda clara; faixas que escorrem por x.
			var step_i := int(float(y) / 3.0)
			var flow := PmdHash.unit(x / 2, 7, 2121)
			var c: Color = grey if (step_i + int(flow * 3.0)) % 3 == 0 else (rust if flow < 0.45 else sulfur.darkened(0.25))
			if y % 3 == 0:
				c = c.lightened(0.18)
			if dx < -half * 0.4:
				c = c.lightened(0.1)
			elif dx > half * 0.45:
				c = c.darkened(0.2)
			img.set_pixel(x, y, c)
	# A boca: elipse escura com a borda de enxofre quente.
	var my := foot - tall + 2.0
	for y in range(int(my) - 2, int(my) + 3):
		for x in _w:
			var q := Vector2((float(x) + 0.5 - cx) / 4.0, (float(y) + 0.5 - my) / 1.8)
			if q.length() <= 1.0:
				img.set_pixel(x, y, hot.darkened(0.55) if q.length() < 0.6 else sulfur)
	for k in 3:
		var dxp := int(cx) - 3 + k * 3
		img.set_pixel(dxp, int(my) + 3, sulfur)
		img.set_pixel(dxp, int(my) + 4, sulfur.darkened(0.2))
	_outline(img, ink)
	return img


## Escavadeira (estilo "digger", fatia K5g): vista de cima e um pouco de frente. As duas esteiras escuras com as sapatas
## nas beiras, a cabine amarela no meio (luz no alto à esquerda, sombra à direita) com o vidro, o contrapeso atrás com a
## faixa de perigo, o braço que sai para o norte com o pistão de aço e a caçamba de dentes no alto; na frente, as rodas
## dentadas das esteiras e a cara da cabine com a faixa vermelha.
func _paint_digger(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var yel := pal[0]
	var yel_d := pal[1]
	var st_d := pal[2]
	var st := pal[3]
	var st_l := pal[4]
	var red := pal[8] if pal.size() > 8 else Color("#c8202b")
	var glass := pal[9] if pal.size() > 9 else Color("#6fa2b8")
	var blk := pal[11] if pal.size() > 11 else Color("#101014")
	var tw := maxi(5, _w / 5) # largura da esteira
	var y_body := _top / 3
	for y in range(y_body - 2, h):
		for x in _w:
			var c := Color(0, 0, 0, 0)
			var track := x < tw or x >= _w - tw
			if track:
				# Esteira: sapatas de 3 px com a junta escura; a frente mostra a roda dentada.
				c = st_d if (y % 3) != 0 else blk
				if x == 0 or x == _w - 1:
					c = blk
				elif (x == 1 or x == _w - tw) and y % 3 == 1:
					c = st
				if y >= _top:
					var fy := y - _top
					var cxw := float(tw) * 0.5 if x < tw else float(_w) - float(tw) * 0.5
					var r := Vector2(float(x) + 0.5 - cxw, float(fy) - float(_face) * 0.45).length()
					c = st if r < float(tw) * 0.45 else (blk if r < float(tw) * 0.55 else st_d)
			elif y >= y_body:
				if y < _top:
					# Topo da cabine: luz no alto à esquerda, sombra à direita; o contrapeso (o quarto de baixo) mais escuro.
					var u := float(x - tw) / float(maxi(1, _w - 2 * tw))
					c = yel if u < 0.7 else yel_d
					if y == y_body or x == tw:
						c = yel.lightened(0.25)
					if y > _top - _top / 4:
						c = yel_d.darkened(0.1)
						if (x + y) % 4 < 2 and y > _top - 4:
							c = blk # faixa de perigo do contrapeso
					# Vidro da cabine (à direita, perto da frente do braço).
					if x >= _w / 2 and x < _w - tw - 2 and y >= y_body + 3 and y < y_body + 11:
						c = glass if (x + y) % 7 != 0 else glass.lightened(0.4)
						if y == y_body + 3:
							c = st_d
					# Escape (cano escuro) à esquerda.
					if x == tw + 3 and y >= y_body + 2 and y < y_body + 5:
						c = blk
				else:
					# Cara da cabine: amarelo, a faixa vermelha e a grade.
					var fy := y - _top
					c = yel_d if fy > 2 else yel
					if fy >= _face / 3 and fy < _face / 3 + 2:
						c = red
					if fy > _face - 4:
						c = st_d
					if fy > _face / 2 and fy < _face - 5 and (x % 3) == 0:
						c = yel_d.darkened(0.3)
			if c.a > 0.0:
				img.set_pixel(x, y, c)
	# Braço: sai do meio da cabine para o norte, com o pistão; a caçamba com os dentes no alto.
	var ax := _w / 2 - 3
	for y in range(5, y_body + 4):
		for x in range(ax, ax + 6):
			var c: Color = yel if x < ax + 4 else yel_d
			if x == ax + 2 and y > 8:
				c = st_l # pistão
			if x == ax:
				c = yel.lightened(0.2)
			img.set_pixel(x, y, c)
	for y in range(0, 7):
		for x in range(ax - 4, ax + 10):
			if x < 0 or x >= _w:
				continue
			var c: Color = st if y > 1 else st_l
			if x == ax - 4 or x == ax + 9:
				c = st_d
			if y == 0 and (x % 2) == 0:
				continue # dentes
			img.set_pixel(x, y, c)
	_outline(img, ink)
	return img


## Cofre do chefe (estilo "vault", fatia K5g): topo de chapa clara com rebites na beira; na frente, a porta grossa (moldura
## escura), o disco do segredo, o volante de três raios, as dobradiças à esquerda e a plaquinha vermelha.
func _paint_vault(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var st_d := pal[2]
	var st := pal[3]
	var st_l := pal[4]
	var red := pal[8] if pal.size() > 8 else Color("#c8202b")
	var blk := pal[11] if pal.size() > 11 else Color("#101014")
	var y0 := _top / 3
	var cx := float(_w) * 0.62
	var cy := float(_face) * 0.48
	for y in range(y0, h):
		for x in _w:
			var c: Color
			if y < _top:
				c = st_l if y < y0 + 2 else st
				if x == 0 or y == y0:
					c = st_l.lightened(0.2)
				elif x == _w - 1:
					c = st_d
				if (x == 2 or x == _w - 3) and (y - y0) % 4 == 2:
					c = st_d # rebite
			else:
				var fy := y - _top
				c = st_d.lerp(st, 0.35)
				if x >= 3 and x < _w - 3 and fy >= 2 and fy < _face - 2:
					c = st
					if x == 3 or fy == 2:
						c = st_l
					elif x == _w - 4 or fy == _face - 3:
						c = st_d
				# Disco do segredo e o volante.
				var r := Vector2(float(x) + 0.5 - cx, float(fy) + 0.5 - cy).length()
				if r < 4.5:
					c = st_l if r < 3.2 else blk
					if r < 1.2:
						c = st_d
				else:
					var a := atan2(float(fy) + 0.5 - cy, float(x) + 0.5 - cx)
					if r < 7.5 and absf(fmod(a + TAU, TAU / 3.0) - TAU / 6.0) < 0.22:
						c = st_l.darkened(0.1) # raios do volante
				# Dobradiças.
				if x >= 1 and x < 3 and (fy == 4 or fy == _face - 6):
					c = blk
				# Plaquinha vermelha no alto da porta.
				if fy >= 3 and fy < 5 and x >= _w / 2 - 6 and x < _w / 2:
					c = red
				if fy >= _face - 1:
					c = blk
			img.set_pixel(x, y, c)
	_outline(img, ink)
	return img


## Caixotes da Equipe Rocket (estilo "crate", fatia K5g): topo de tábuas com as cantoneiras de aço; na frente, as tábuas
## deitadas e o X de reforço; o R vermelho pintado num círculo (na frente do caixote largo, no tampo do pequeno).
func _paint_crate(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var wd_d := pal[5]
	var wd := pal[6]
	var wd_l := pal[7]
	var st := pal[3]
	var red := pal[8] if pal.size() > 8 else Color("#c8202b")
	var seed := tiles.position.x * 31 + tiles.position.y * 17
	var y0 := _top / 4
	for y in range(y0, h):
		for x in _w:
			var c: Color
			if y < _top:
				# Tábuas do tampo (4 px), com a fresta.
				var plank := (x + 1) / 4
				c = wd_l if PmdHash.unit(plank + seed, 1, 2201) < 0.5 else wd
				if (x + 1) % 4 == 0:
					c = wd_d
				if y == y0:
					c = wd_l.lightened(0.15)
			else:
				var fy := y - _top
				var row := fy / 4
				c = wd if PmdHash.unit(row + seed, 2, 2202) < 0.55 else wd_d.lerp(wd, 0.5)
				if fy % 4 == 3:
					c = wd_d
				# X de reforço.
				var u := float(x) / float(maxi(1, _w - 1))
				var v := float(fy) / float(maxi(1, _face - 1))
				if absf(u - v) < 0.06 or absf(u - (1.0 - v)) < 0.06:
					c = wd_l
				if fy == 0:
					c = wd_l
			# Cantoneiras de aço.
			if (x < 2 or x >= _w - 2) and (y < y0 + 2 or y >= h - 3 or (y >= _top and y < _top + 2)):
				c = st
			img.set_pixel(x, y, c)
	var big := _w >= 24
	var cx := _w / 2
	var cy := _top + _face / 2 if big else y0 + (_top - y0) / 2
	var rr := 5 if big else 4
	for y in range(cy - rr - 1, cy + rr + 2):
		for x in range(cx - rr - 1, cx + rr + 2):
			if x < 0 or y < 0 or x >= _w or y >= h:
				continue
			if absf(Vector2(x - cx, y - cy).length() - float(rr)) < 0.7:
				img.set_pixel(x, y, red)
	# O R em 3 × 5 px.
	var glyph: Array[String] = ["##.", "#.#", "##.", "#.#", "#.#"]
	for gy in 5:
		for gx in 3:
			if glyph[gy][gx] == "#":
				img.set_pixel(cx - 1 + gx, cy - 2 + gy, red)
	_outline(img, ink)
	return img


## Andaime baixo (estilo "scaffold", fatia K5g): em cima, dois tubos compridos com as travessas e as pranchas de madeira
## (uma ou outra faltando); na frente, os montantes até o chão com as diagonais e os acoplamentos, vazados.
func _paint_scaffold(pal: PackedColorArray, ink: Color) -> Image:
	var h := _top + _face
	var img := Image.create(_w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var st_d := pal[2]
	var st := pal[3]
	var st_l := pal[4]
	var wd := pal[6]
	var wd_l := pal[7]
	var seed := tiles.position.x * 13 + tiles.position.y * 7
	var y0 := _top / 4
	for y in range(y0, h):
		for x in _w:
			var c := Color(0, 0, 0, 0)
			if y < _top:
				if y > y0 + 1 and y < _top - 2:
					var plank := (y - y0) / 3
					if PmdHash.unit(plank + seed, x / 12, 2301) < 0.85:
						c = wd_l if (y - y0) % 3 != 2 else wd
				if y == y0 or y == y0 + 1 or y == _top - 2 or y == _top - 1:
					c = st_l if (y == y0 or y == _top - 2) else st # tubos compridos
				if x % 12 == 1 or x % 12 == 2:
					c = st if y > y0 else st_l # travessas
			else:
				var fy := y - _top
				var lx := x % 12
				if lx == 1 or lx == 2:
					c = st_l if lx == 1 else st # montantes
				elif lx > 2 and lx == 3 + (fy * 8) / maxi(1, _face - 1):
					c = st_d # diagonal
				if fy == 0 or fy == 1:
					c = st_l if fy == 0 else st
				if fy == _face - 3:
					c = st_d
				if (lx == 1 or lx == 2) and (fy == 2 or fy == _face / 2):
					c = Color(0.08, 0.08, 0.09) # acoplamento
			if c.a > 0.0:
				img.set_pixel(x, y, c)
	_outline(img, ink)
	return img
