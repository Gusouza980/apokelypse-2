extends HudPiece

## Cartões dos companheiros (HUD da run, plano 2026-12-03-companheiros-captura, T5): um cartão por companheiro do time
## (0 a 2), na coluna da esquerda, abaixo do cartão do parceiro. Cada cartão, na madeira dos outros (HudKit.plate):
## retrato (quadro de frente da folha Idle) num palco da cor do vínculo, nome, nível, o selo do vínculo (losango na cor
## da raridade e o nome dela), as traits como pontinhos na cor da raridade, a barra de experiência, o MODO (tecla de
## troca, ícone e rótulo na cor do modo) e os golpes: 2 ataques e 2 potenciadores com o nível em pontos (como o dock).
## Sem companheiros, nada é desenhado.
##
## Por quadro, só números baratos de cada companheiro (espécie, nível, modo, degrau da barra de XP) entram numa
## assinatura; o cartão só remonta e redesenha quando ela muda, quando o modo pisca (troca) ou durante a entrada.
## Cores, ícones e teclas em data/allies.json, seção "hud".

const MoveBagScript := preload("res://scripts/move_bag.gd")
const Radar := preload("res://scripts/hud_radar.gd")
const CARD := Vector2(296, 100)
const GAP := 6.0
const LEFT := 10.0
const PORTRAIT := Rect2(10, 10, 46, 46)
const NAME_AT := Vector2(64, 25)
const NAME_MAX_W := 150.0
const BOND_AT := Vector2(64, 31)
const XP_BAR := Rect2(64, 46, 222, 8)
const MODE_BOX := Rect2(10, 60, 132, 32)
const SLOT := 32.0
const SLOT_GAP := 2.0
const SLOTS_X := 148.0
const SLOTS_Y := 60.0
const GROUP_SEP := 6.0 ## entre ataques e potenciadores
const DOT := 8.0 ## pontinho de trait (com o contorno)
const ENTER_TIME := 0.25 ## o cartão novo desliza da esquerda
const MODE_GLOW := 0.6 ## brilho da caixa do modo ao trocar
const POLL := 0.25 ## de quanto em quanto tempo procura o time quando ainda não existe

var _team: AllyTeam
var _poll := 0.0
var _cfg: Dictionary = {}
var _mode_colors: Array[Color] = []
var _mode_icons: Array[Texture2D] = []
var _mode_labels: Array[String] = []
var _mode_keys: Array[String] = []
var _bond_colors: Array[Color] = []
var _trait_colors: Array[Color] = []

# Um registro por cartão (no máximo AllyTeam.max_allies), refeito só quando a composição muda.
var _allies: Array[RunAlly] = []
var _sig := PackedInt64Array()
var _xp_step := PackedInt32Array()
var _mode := PackedInt32Array()
var _glow := PackedFloat32Array()
var _enter := PackedFloat32Array()
var _name := PackedStringArray()
var _name_size := PackedInt32Array()
var _level_text := PackedStringArray()
var _bond := PackedInt32Array()
var _bond_name := PackedStringArray()
var _portrait: Array[Texture2D] = []
var _portrait_dst: Array[Rect2] = []
var _traits: Array[PackedInt32Array] = [] ## raridade de cada trait
# Golpes: por cartão, MoveBag.MAX_DMG + Balance.buff_max_slots vagas (a base: os companheiros de run não têm melhorias nem vínculos de vaga).
var _slot_icon: Array[Texture2D] = []
var _slot_tint := PackedColorArray()
var _slot_lvl := PackedInt32Array()
var _slot_max := PackedInt32Array()
var _slot_buff := PackedByteArray()
var _slots_per := 0
var _up: Node


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	_up = get_node_or_null("/root/Upgrades")
	_cfg = AllyRoll.data().get("hud", {})
	position = Vector2(LEFT, float(_cfg.get("top", 126.0)))
	size = Vector2(CARD.x, 0.0)
	for c in (_cfg.get("mode_colors", []) as Array):
		_mode_colors.append(Color(str(c)))
	for n in (_cfg.get("mode_icons", []) as Array):
		_mode_icons.append(UiIcons.stat_icon(str(n)))
	for label in RunAlly.MODE_NAMES:
		_mode_labels.append(label.to_upper())
	for k in (_cfg.get("mode_keys", []) as Array):
		_mode_keys.append(str(k))
	for c in (_cfg.get("bond_colors", []) as Array):
		_bond_colors.append(Color(str(c)))
	for c in (_cfg.get("trait_colors", []) as Array):
		_trait_colors.append(Color(str(c)))
	_slots_per = MoveBagScript.MAX_DMG + Balance.buff_max_slots


## Quantos cartões estão à mostra (para os checks).
func shown() -> int:
	return _allies.size()


## Texto do modo do cartão `i` (para os checks): "AGRESSIVO", "DEFENSOR" ou "SUPORTE".
func mode_text(i: int) -> String:
	return _mode_labels[_mode[i]] if i >= 0 and i < _mode.size() else ""


func tick(delta: float) -> void:
	# Com o radar do Mapa do tesouro (hud_radar.gd) no canto, os cartões descem para baixo dele.
	var top := maxf(float(_cfg.get("top", 126.0)), Radar.bottom_for(_up, view_size().y))
	if position.y != top:
		position.y = top
	if not is_instance_valid(_team):
		_team = null
		_poll -= delta
		if _poll > 0.0:
			return
		_poll = POLL
		var world := get_tree().get_first_node_in_group("world")
		_team = world.get_node_or_null("AllyTeam") as AllyTeam if world else null
		if _team == null:
			if not _allies.is_empty():
				_set_team([])
			return
	var list: Array[RunAlly] = _team.allies
	var dirty := false
	if list.size() != _allies.size():
		_set_team(list)
		dirty = true
	else:
		for i in list.size():
			if list[i] != _allies[i]:
				_set_team(list)
				dirty = true
				break
	for i in _allies.size():
		var a := _allies[i]
		var sig := (int(a.dex) * 1000 + a.level) * 4 + int(a.bond)
		if sig != _sig[i]:
			_sig[i] = sig
			_fill(i)
			dirty = true
		var step := floori(a.xp_fraction() * (XP_BAR.size.x - HudKit.PX * 2.0) / HudKit.PX)
		if step != _xp_step[i]:
			_xp_step[i] = step
			dirty = true
		if int(a.mode) != _mode[i]:
			_mode[i] = int(a.mode)
			_glow[i] = MODE_GLOW
			dirty = true
		if _glow[i] > 0.0:
			_glow[i] = maxf(0.0, _glow[i] - delta)
			dirty = true
		if _enter[i] > 0.0:
			_enter[i] = maxf(0.0, _enter[i] - delta)
			dirty = true
	if dirty:
		queue_redraw()


## O time mudou (entrou, saiu, trocou): remonta os registros. Quem já estava não refaz a entrada.
func _set_team(list: Array[RunAlly]) -> void:
	var before := _allies.duplicate()
	_allies.assign(list)
	var n := _allies.size()
	_sig.resize(n)
	_xp_step.resize(n)
	_mode.resize(n)
	_glow.resize(n)
	_enter.resize(n)
	_name.resize(n)
	_name_size.resize(n)
	_level_text.resize(n)
	_bond.resize(n)
	_bond_name.resize(n)
	_portrait.resize(n)
	_portrait_dst.resize(n)
	_traits.resize(n)
	_slot_icon.resize(n * _slots_per)
	_slot_tint.resize(n * _slots_per)
	_slot_lvl.resize(n * _slots_per)
	_slot_max.resize(n * _slots_per)
	_slot_buff.resize(n * _slots_per)
	for i in n:
		_sig[i] = -1
		_xp_step[i] = -1
		_mode[i] = int(_allies[i].mode)
		_glow[i] = 0.0
		_enter[i] = 0.0 if before.has(_allies[i]) else ENTER_TIME
		_fill(i)
	size = Vector2(CARD.x, float(n) * (CARD.y + GAP))


## Remonta o cartão `i` (espécie, nível, vínculo, traits e golpes): só quando a assinatura muda.
func _fill(i: int) -> void:
	var a := _allies[i]
	var mon := Stats.mon_of(a.dex)
	_name[i] = str(mon.get("name", "Pokémon")).to_upper()
	var fs := 16 # só tamanhos de HudKit.SIZES (cada um tem a sua passada)
	while fs > 8 and HudKit.text_width(UiStyle.bold, _name[i], fs) > NAME_MAX_W:
		fs = 12 if fs == 16 else fs - 2
	_name_size[i] = fs
	_level_text[i] = str(a.level)
	_bond[i] = a.bond
	_bond_name[i] = AllySheet.bond_name(a.bond).to_upper()
	_portrait[i] = HudKit.idle_portrait(a.dex)
	_portrait_dst[i] = HudKit.portrait_rect(_portrait[i], PORTRAIT, 8.0, 5.0, 2.0) if _portrait[i] else Rect2()
	var rar := PackedInt32Array()
	for t in a.traits:
		rar.append(t.rarity)
	_traits[i] = rar
	var base := i * _slots_per
	for k in _slots_per:
		_slot_icon[base + k] = null
		_slot_lvl[base + k] = 0
		_slot_max[base + k] = 0
		_slot_buff[base + k] = 1 if k >= MoveBagScript.MAX_DMG else 0
	var lists: Array = [a.bag.get("moves"), a.bag.get("buffs")]
	for g in 2:
		var first := 0 if g == 0 else MoveBagScript.MAX_DMG
		var cap := MoveBagScript.MAX_DMG if g == 0 else Balance.buff_max_slots
		var n := 0
		for item in (lists[g] as Array):
			if n >= cap:
				break
			var move: Dictionary = item
			var type_id := str(move.get("type", "normal"))
			var at := base + first + n
			_slot_icon[at] = UiIcons.emblem(type_id, str(move.get("kind", "")))
			_slot_tint[at] = UiIcons.type_color(type_id)
			_slot_lvl[at] = int(move.get("lvl", 1))
			_slot_max[at] = int(move.get("max_lvl", 1))
			n += 1


func _color(list: Array[Color], i: int) -> Color:
	return list[clampi(i, 0, list.size() - 1)] if not list.is_empty() else Color.WHITE


func _draw() -> void:
	if _allies.is_empty():
		return
	HudKit.paint(_paint)


## Uma passada (HudKit.pass_id): formas, contornos ou textos. As texturas (retratos, ícones) vão no fim da passada das
## formas, depois de todos os retângulos, para não quebrar o lote em várias chamadas de desenho.
func _paint() -> void:
	for i in _allies.size():
		_paint_card(i, _card_origin(i))
	if HudKit.shapes():
		for i in _allies.size():
			_paint_textures(i, _card_origin(i))


func _card_origin(i: int) -> Vector2:
	var slide := _enter[i] / ENTER_TIME
	return Vector2(roundf(-(CARD.x + LEFT) * slide * slide / HudKit.PX) * HudKit.PX, float(i) * (CARD.y + GAP))


func _paint_card(i: int, o: Vector2) -> void:
	var bond_col := _color(_bond_colors, _bond[i])
	var mode_col := _color(_mode_colors, _mode[i])
	HudKit.plate(self, Rect2(o, CARD))
	# Retrato num palco da cor do vínculo.
	var pr := Rect2(o + PORTRAIT.position, PORTRAIT.size)
	if HudKit.shapes():
		HudKit.well(self, pr, bond_col.darkened(0.78))
		var floor_r := Rect2(pr.position.x + HudKit.PX, pr.end.y - 12.0, pr.size.x - HudKit.PX * 2.0, 10.0)
		draw_rect(floor_r, bond_col.darkened(0.6))
		draw_rect(Rect2(floor_r.position, Vector2(floor_r.size.x, HudKit.PX)), bond_col.darkened(0.4))
		if _portrait[i]:
			var dst := _portrait_dst[i]
			draw_rect(Rect2(o.x + dst.position.x + dst.size.x * 0.2, o.y + dst.end.y - 3.0, dst.size.x * 0.6, 4.0), Color(0, 0, 0, 0.35))
		# Número da vaga no canto do retrato.
		draw_rect(Rect2(pr.position, Vector2(12, 14)), HudKit.INK)
	HudKit.text(self, UiStyle.bold, pr.position + Vector2(3, 11), str(i + 1), 10, UiStyle.GOLD, 0, 0)
	# Nome e nível.
	HudKit.text(self, UiStyle.bold, o + NAME_AT, _name[i], _name_size[i], UiStyle.TEXT, 0, 0)
	var right := o.x + CARD.x - 10.0
	HudKit.text(self, UiStyle.bold, Vector2(right, o.y + NAME_AT.y), _level_text[i], 12, UiStyle.GOLD, 2, 0)
	var lw := HudKit.text_width(UiStyle.bold, _level_text[i], 12)
	HudKit.text(self, UiStyle.bold, Vector2(right - lw - 3.0, o.y + NAME_AT.y - 1.0), "NV", 8, UiStyle.MUTED, 2, 0)
	# Selo do vínculo: losango na cor da raridade e o nome; depois, as traits em pontinhos.
	var b := o + BOND_AT
	if HudKit.shapes():
		_diamond(b + Vector2(0, 1), bond_col)
	HudKit.text(self, UiStyle.bold, b + Vector2(14, 10), _bond_name[i], 8, bond_col, 0, 0)
	var x := b.x + 14.0 + HudKit.text_width(UiStyle.bold, _bond_name[i], 8) + 8.0
	if HudKit.shapes():
		var rar := _traits[i]
		for k in rar.size():
			var c := _color(_trait_colors, rar[k])
			var r := Rect2(x + float(k) * (DOT + HudKit.PX), b.y + 2.0, DOT, DOT)
			draw_rect(r, HudKit.INK)
			draw_rect(r.grow(-HudKit.PX), c)
			draw_rect(Rect2(r.position + Vector2(HudKit.PX, HudKit.PX), Vector2(HudKit.PX, HudKit.PX)), c.lightened(0.5))
	# Experiência (degraus de 2 px).
	var xr := Rect2(o + XP_BAR.position, XP_BAR.size)
	var frac := float(_xp_step[i]) * HudKit.PX / (XP_BAR.size.x - HudKit.PX * 2.0)
	HudKit.bar(self, xr, frac, frac, HudKit.XP_FILL)
	# Modo: caixa na cor do modo, tecla, ícone (na passada das texturas) e rótulo.
	var mb := Rect2(o + MODE_BOX.position, MODE_BOX.size)
	if HudKit.shapes():
		HudKit.well(self, mb, mode_col.darkened(0.78))
		draw_rect(Rect2(mb.position.x + HudKit.PX, mb.end.y - HudKit.PX * 2.0, mb.size.x - HudKit.PX * 2.0, HudKit.PX), mode_col.darkened(0.3))
		if _glow[i] > 0.0:
			var u := _glow[i] / MODE_GLOW
			draw_rect(mb.grow(-HudKit.PX), Color(mode_col.lightened(0.5), u * 0.35))
			draw_rect(mb.grow(HudKit.PX * (1.0 - u)), Color(1, 1, 1, u), false, HudKit.PX)
	if i < _mode_keys.size():
		HudKit.keycap(self, mb.position + Vector2(5, 6), _mode_keys[i], 10)
	HudKit.text(self, UiStyle.bold, mb.position + Vector2(54, 13), "MODO", 8, UiStyle.MUTED, 0, 0)
	HudKit.text(self, UiStyle.bold, mb.position + Vector2(54, 25), _mode_labels[_mode[i]], 10, mode_col.lightened(0.25), 0, 0)
	# Golpes: fundos, divisória e níveis em pontos (ícones na passada das texturas).
	if HudKit.shapes():
		var base := i * _slots_per
		for k in _slots_per:
			var r := _slot_rect(o, k)
			var at := base + k
			if _slot_icon[at] == null:
				HudKit.well(self, r, Color(HudKit.WELL, 0.75))
				var c := r.get_center()
				draw_rect(Rect2(c.x - HudKit.PX * 2.0, c.y - HudKit.PX * 0.5, HudKit.PX * 4.0, HudKit.PX), Color(UiStyle.EDGE, 0.8))
				draw_rect(Rect2(c.x - HudKit.PX * 0.5, c.y - HudKit.PX * 2.0, HudKit.PX, HudKit.PX * 4.0), Color(UiStyle.EDGE, 0.8))
			else:
				HudKit.well(self, r, _slot_tint[at].darkened(0.78))
		var sx := o.x + SLOTS_X + float(MoveBagScript.MAX_DMG) * (SLOT + SLOT_GAP) - SLOT_GAP + GROUP_SEP * 0.5 - HudKit.PX
		draw_rect(Rect2(sx - HudKit.PX * 0.5, o.y + SLOTS_Y + HudKit.PX, HudKit.PX * 2.0, SLOT - HudKit.PX * 2.0), HudKit.WOOD_LO)


## Ícones, retratos e os pontos de nível por cima dos ícones (passada das formas, depois dos retângulos).
func _paint_textures(i: int, o: Vector2) -> void:
	if _portrait[i]:
		draw_texture_rect(_portrait[i], Rect2(o + _portrait_dst[i].position, _portrait_dst[i].size), false)
	if _mode[i] < _mode_icons.size():
		HudKit.icon(self, _mode_icons[_mode[i]], o + MODE_BOX.position + Vector2(27, 4), 24.0)
	var base := i * _slots_per
	for k in _slots_per:
		var at := base + k
		if _slot_icon[at] == null:
			continue
		var r := _slot_rect(o, k)
		HudKit.icon(self, _slot_icon[at], r.position, SLOT, Color.WHITE)
	# Pontos de nível depois de todos os ícones (retângulos juntos).
	for k in _slots_per:
		var at := base + k
		var top := _slot_max[at]
		if _slot_icon[at] == null or top <= 0:
			continue
		var r := _slot_rect(o, k)
		var shown := mini(top, 6)
		var pw := 4.0 if shown > 4 else 5.0
		var total := float(shown) * (pw + HudKit.PX) - HudKit.PX
		var px0 := roundf(r.position.x + (r.size.x - total) * 0.5)
		var py := r.end.y - 6.0
		draw_rect(Rect2(px0 - HudKit.PX, py - HudKit.PX, total + HudKit.PX * 2.0, 3.0 + HudKit.PX * 2.0), HudKit.INK)
		var lit := int(ceilf(float(_slot_lvl[at]) * float(shown) / float(top)))
		var on := _slot_tint[at].lightened(0.3) if _slot_buff[at] == 1 else UiStyle.GOLD
		for n in shown:
			draw_rect(Rect2(px0 + float(n) * (pw + HudKit.PX), py, pw, 3.0), on if n < lit else Color("3a3328"))


func _slot_rect(o: Vector2, k: int) -> Rect2:
	var x := o.x + SLOTS_X + float(k) * (SLOT + SLOT_GAP)
	if k >= MoveBagScript.MAX_DMG:
		x += GROUP_SEP
	return Rect2(x, o.y + SLOTS_Y, SLOT, SLOT)


## Losango de 5 × 5 px de arte com contorno de tinta (selo do vínculo).
func _diamond(at: Vector2, col: Color) -> void:
	var p := HudKit.PX
	for row in 5:
		var w := float(5 - absi(row - 2) * 2)
		var x := at.x + (5.0 - w) * 0.5 * p
		draw_rect(Rect2(x - p, at.y + float(row) * p, (w + 2.0) * p, p), HudKit.INK)
	draw_rect(Rect2(at.x + p * 2.0, at.y - p, p, p), HudKit.INK)
	draw_rect(Rect2(at.x + p * 2.0, at.y + p * 5.0, p, p), HudKit.INK)
	for row in 5:
		var w := float(5 - absi(row - 2) * 2)
		var x := at.x + (5.0 - w) * 0.5 * p
		draw_rect(Rect2(x, at.y + float(row) * p, w * p, p), col if row != 1 else col.lightened(0.45))
